"""스토어용 AAB 확인. 사용법: source tools/env.sh 다음에 python3 -I tools/aab_check.py <aab>

- bundletool validate, 매니페스트(패키지, 버전, min/target SDK, 디버그 아님, 권한), 번들 설정
- 광고가 든 판이면 광고 SDK의 오픈소스 알림이 들어 있고 라이브러리의 판이 그대로인지(tools/ads_notices.py). 광고가 없는 판에는 없어야 한다
- 네이티브 라이브러리가 64비트이고 16KB 페이지에 맞춰 있는지(ELF LOAD 정렬)
- 라이브러리의 함수 이름(네이티브 디버그 심볼): 있으면 라이브러리와 같은 빌드인지 build-id로 본다
- 서명: 없으면 없다고 적는다. 있으면 jarsigner로 확인하고 인증서 지문을 적는다(키 파일은 쓰지 않는다)
Play Console 조건: targetSdk 36 이상(2026-08-31부터), 디버그 빌드 아님, 64비트, 16KB 페이지, 업로드 키 서명.
"""
import os
import re
import struct
import subprocess
import sys
import zipfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))   # -I 로 돌리면 이 폴더가 빠진다
import ads_notices

aab = Path(sys.argv[1])
BUNDLETOOL = os.environ["BUNDLETOOL"]   # tools/env.sh가 정한다
ENGLISH = "-J-Duser.language=en"        # 한국어 윈도우에서도 같은 말로 나오게
WANT = {"package": "com.nearwings.app", "minSdk": 24, "targetSdk": 36}
bad = []


def run(cmd: list[str]) -> str:
    r = subprocess.run(cmd, capture_output=True, text=True, errors="replace")
    out = "\n".join(l for l in (r.stdout + r.stderr).splitlines() if not l.startswith("Picked up"))
    if r.returncode != 0:
        bad.append(f"명령 실패: {' '.join(cmd[:4])} …\n{out[-800:]}")
    return out


def bundletool(*args: str) -> list[str]:
    return ["java", "-jar", BUNDLETOOL, *args, f"--bundle={aab}"]


def ok(cond: bool, good: str, fail: str) -> None:
    print(("ok  " if cond else "!!  ") + (good if cond else fail))
    if not cond:
        bad.append(fail)


def build_id(elf: bytes) -> str:
    phoff, phentsize, phnum = struct.unpack_from("<Q", elf, 0x20)[0], *struct.unpack_from("<HH", elf, 0x36)
    for i in range(phnum):
        kind, _, pos, _, _, size = struct.unpack_from("<IIQQQQ", elf, phoff + i * phentsize)
        end = pos + size
        while kind == 4 and pos < end:  # PT_NOTE
            owner, desc, note = struct.unpack_from("<III", elf, pos)
            pos += 12
            is_id = note == 3 and elf[pos:pos + owner] == b"GNU\0"
            pos += owner + 3 & ~3
            if is_id:
                return elf[pos:pos + desc].hex()
            pos += desc + 3 & ~3
    return ""


with zipfile.ZipFile(aab) as z:
    names = z.namelist()
signed = any(re.fullmatch(r"META-INF/[^/]+\.(RSA|DSA|EC)", n) for n in names)
# 자바를 띄우는 것이 오래 걸려 한꺼번에 돌린다
jobs = {"validate": bundletool("validate"), "manifest": bundletool("dump", "manifest"), "config": bundletool("dump", "config")}
if signed:
    # -strict는 항목 순서(META-INF/MANIFEST.MF가 맨 앞이 아님)나 스스로 서명한 인증서도 실패로 쳐서 쓰지 않는다
    jobs["verify"] = ["jarsigner", ENGLISH, "-verify", str(aab)]
    jobs["cert"] = ["keytool", ENGLISH, "-printcert", "-jarfile", str(aab)]
with ThreadPoolExecutor() as pool:
    out = dict(zip(jobs, pool.map(run, jobs.values())))

man = out["manifest"]
attr = lambda name: (re.search(rf'{name}="([^"]*)"', man) or [None, None])[1]
ok(not bad and attr("package") == WANT["package"], f"bundletool validate, 패키지 {attr('package')}", f"패키지가 {attr('package')}")
print(f"    versionCode {attr('android:versionCode')}, versionName {attr('android:versionName')}")
mn, tg = int(attr("android:minSdkVersion") or 0), int(attr("android:targetSdkVersion") or 0)
ok(mn == WANT["minSdk"] and tg >= WANT["targetSdk"], f"minSdk {mn}, targetSdk {tg}", f"SDK 값이 이상하다: min {mn}, target {tg}")
ok('android:debuggable="true"' not in man, "디버그 빌드 아님", "android:debuggable=true (Play에 못 올린다)")
# 앱이 저에게만 보내는 신호를 지키려고 androidx가 넣는 것. 폰의 무엇을 여는 권한이 아니라서 세지 않는다
OWN = WANT["package"] + ".DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION"
perms = sorted(set(re.findall(r'<uses-permission[^>]*android:name="([^"]+)"', man)) - {OWN})
ads = 'android:name="org.godotengine.plugin.v2.PoingGodotAdMob"' in man   # 광고를 넣은 판 (tools/build_aab.sh ads)
# 광고 SDK가 쓰는 것: 인터넷 둘, 광고 소식을 나중에 보내는 WorkManager의 둘
ADS_NEED = {"INTERNET", "ACCESS_NETWORK_STATE", "WAKE_LOCK", "FOREGROUND_SERVICE"}
allowed = {f"android.permission.{p}" for p in {"VIBRATE"} | (ADS_NEED if ads else set())}
print("    광고:", f"있음, 앱 번호 {(re.search(r'ca-app-pub-[0-9]+~[0-9]+', man) or ['없음'])[0]}" if ads else "없음")
ok(set(perms) <= allowed, "권한: " + (", ".join(p.split(".")[-1] for p in perms) or "없음") + " (데이터 보안 답과 맞다)",
   "더 들어간 권한: " + ", ".join(sorted(set(perms) - allowed)))
if ads:
    changed = ads_notices.check(aab)
    ok(not changed, "광고 SDK의 오픈소스 알림이 라이브러리와 맞다", f"알림을 다시 만든다 (tools/ads_notices.py {aab}): {', '.join(changed[:12])}")
else:
    ok(not ads_notices.inside(aab), "광고 SDK의 오픈소스 알림 없음", "광고가 없는 판에 광고 SDK의 알림이 들어 있다")
print("    번들 설정:", " ".join(out["config"].split())[:240])

# 네이티브 라이브러리: 64비트, 16KB 정렬, 함수 이름
with zipfile.ZipFile(aab) as z:
    libs = [n for n in names if n.startswith("base/lib/") and n.endswith(".so")]
    abis = sorted({n.split("/")[2] for n in libs})
    ok("arm64-v8a" in abis, "ABI: " + ", ".join(abis), "arm64-v8a 라이브러리가 없다")
    for n in libs:
        data = z.read(n)
        assert data[:4] == b"\x7fELF" and data[4] == 2, n
        phoff, phentsize, phnum = struct.unpack_from("<Q", data, 0x20)[0], *struct.unpack_from("<HH", data, 0x36)
        aligns = []
        for i in range(phnum):
            off = phoff + i * phentsize
            if struct.unpack_from("<I", data, off)[0] == 1:  # PT_LOAD
                aligns.append(struct.unpack_from("<Q", data, off + 48)[0])
        abi, lib = n.split("/")[2:]
        ok(min(aligns) >= 16384, f"{lib}: LOAD 정렬 {min(aligns)}", f"{n}: LOAD 정렬 {min(aligns)} < 16KB")
        sym = [s for s in names if s.startswith(f"BUNDLE-METADATA/com.android.tools.build.debugsymbols/{abi}/{lib}.")]
        if sym:
            ok(build_id(data) != "" and build_id(data) == build_id(z.read(sym[0])), f"{lib}: 함수 이름 있음, 같은 빌드", f"{n}: 함수 이름이 다른 빌드의 것이다")
        else:
            print(f"    {lib}: 함수 이름 없음 (콘솔의 오류 보고를 바로 읽지 못한다)")

# 서명
if signed:
    ok("jar verified" in out["verify"], "jarsigner: 서명 확인", "jarsigner 확인 실패: " + out["verify"][-300:])
    cert = sorted(set(re.findall(r"SHA256: ([0-9A-F:]{95})", out["cert"])))
    ok(bool(cert), "인증서 SHA-256 " + ", ".join(cert), "인증서를 읽지 못했다")
else:
    print("    서명 없음 (Play에 올리기 전에 업로드 키로 서명한다)")
print(f"    AAB {aab.stat().st_size / 1e6:.1f}MB")
if bad:
    print("AAB 확인 실패:")
    for b in bad:
        print("   ", b)
    sys.exit(1)
print("ok AAB 확인: 릴리스, targetSdk·16KB 조건, " + ("서명됨" if signed else "서명 없음"))
