"""스토어용 AAB 확인. 사용법: python3 -I tools/aab_check.py <aab> <업로드 키 파일> <비밀번호>

- 업로드 키로 서명했는지(jarsigner, 인증서 지문이 키 파일과 같은지)
- bundletool validate, 매니페스트(패키지, 버전, min/target SDK, 디버그 아님, 권한, 이름)
- 네이티브 라이브러리가 16KB 페이지에 맞춰 있는지(ELF LOAD 정렬), 번들 설정
Play Console 조건: targetSdk 36 이상(2026-08-31부터), 디버그 빌드 아님, 64비트, 16KB 페이지.
"""
import re
import struct
import subprocess
import sys
import zipfile
from pathlib import Path

aab, keystore, password = Path(sys.argv[1]), sys.argv[2], sys.argv[3]
BUNDLETOOL = Path("/home/claude/tools/bundletool.jar")
if not BUNDLETOOL.exists():
    BUNDLETOOL = Path.home() / "nearwings-tools" / "bundletool.jar"
WANT = {"package": "com.nearwings.app", "minSdk": 24, "targetSdk": 36}
bad = []


def run(cmd: list[str]) -> str:
    r = subprocess.run(cmd, capture_output=True, text=True)
    out = "\n".join(l for l in (r.stdout + r.stderr).splitlines() if not l.startswith("Picked up"))
    if r.returncode != 0:
        bad.append(f"명령 실패: {' '.join(cmd[:4])} …\n{out[-800:]}")
    return out


def ok(cond: bool, good: str, fail: str) -> None:
    print(("ok  " if cond else "!!  ") + (good if cond else fail))
    if not cond:
        bad.append(fail)


# 서명
# -strict는 AGP가 서명한 AAB의 항목 순서(META-INF/MANIFEST.MF가 맨 앞이 아님)를 경고로 실패 처리해서 쓰지 않는다
v = run(["jarsigner", "-verify", str(aab)])
ok("jar verified" in v, "jarsigner: 서명 확인", "jarsigner 확인 실패: " + v[-300:])
cert = run(["keytool", "-printcert", "-jarfile", str(aab)])
key = run(["keytool", "-list", "-v", "-keystore", keystore, "-storepass", password])
fp = lambda s: set(re.findall(r"SHA256: ([0-9A-F:]{95})", s))
ok(bool(fp(cert)) and fp(cert) == fp(key), "업로드 키 인증서와 같다 " + next(iter(fp(key)), "")[:23] + "…",
   "서명 인증서가 업로드 키와 다르다")

# bundletool
run(["java", "-jar", str(BUNDLETOOL), "validate", f"--bundle={aab}"])
man = run(["java", "-jar", str(BUNDLETOOL), "dump", "manifest", f"--bundle={aab}"])
attr = lambda name: (re.search(rf'{name}="([^"]*)"', man) or [None, None])[1]
ok(attr("package") == WANT["package"], f"패키지 {attr('package')}", f"패키지가 {attr('package')}")
print(f"    versionCode {attr('android:versionCode')}, versionName {attr('android:versionName')}")
mn, tg = int(attr("android:minSdkVersion") or 0), int(attr("android:targetSdkVersion") or 0)
ok(mn == WANT["minSdk"] and tg >= WANT["targetSdk"], f"minSdk {mn}, targetSdk {tg}", f"SDK 값이 이상하다: min {mn}, target {tg}")
ok('android:debuggable="true"' not in man, "디버그 빌드 아님", "android:debuggable=true (Play에 못 올린다)")
perms = sorted(set(re.findall(r'<uses-permission[^>]*android:name="([^"]+)"', man)))
print("    권한:", ", ".join(p.split(".")[-1] for p in perms) or "없음")
ok("com.google.android.gms.permission.AD_ID" not in perms, "광고 ID 권한 없음(데이터 보안 답과 맞다)", "광고 ID 권한이 들어 있다")
ok(not any("LOCATION" in p for p in perms), "위치 권한 없음(지금 판)", "위치 권한이 들어 있다")
cfg = run(["java", "-jar", str(BUNDLETOOL), "dump", "config", f"--bundle={aab}"])
print("    번들 설정:", " ".join(cfg.split())[:240])

# 네이티브 라이브러리: 64비트, 16KB 정렬
with zipfile.ZipFile(aab) as z:
    libs = [n for n in z.namelist() if n.startswith("base/lib/") and n.endswith(".so")]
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
        ok(min(aligns) >= 16384, f"{n.split('/')[-1]}: LOAD 정렬 {min(aligns)}", f"{n}: LOAD 정렬 {min(aligns)} < 16KB")
    pck = [(n, z.getinfo(n).file_size) for n in z.namelist() if n.endswith(".pck")]
    for n, s in pck:
        print(f"    {n}: {s / 1e6:.1f}MB")
print(f"    AAB {aab.stat().st_size / 1e6:.1f}MB")
if bad:
    print("AAB 확인 실패:")
    for b in bad:
        print("   ", b)
    sys.exit(1)
print("ok AAB 확인: 업로드 키 서명, 릴리스, targetSdk·16KB 조건")
