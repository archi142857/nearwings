#!/usr/bin/env python3
"""아이폰 판을 맥의 시뮬레이터에서 본다: 시뮬레이터용으로 짓고, 자체 시험을 돌리고, 화면을 찍는다.
서명도 열쇠도 쓰지 않고 애플에 보내는 것도 없다. 맥에서만 된다(.github/workflows/ios-look.yml이 부른다).

사용법: python3 -I tools/ios_look.py build <Xcode 프로젝트 폴더> <짓는 폴더>
        python3 -I tools/ios_look.py run <짓는 폴더> <결과 폴더>
결과: 기기마다 그림(PNG), 기록(look.txt)과 앱이 내보낸 줄(*.log). 자체 시험이 한 기기에서라도 안 되면 1로 끝난다.
GitHub Actions에서는 결과를 실행 화면에도 짧게 남긴다(tell). 그것은 로그인하지 않아도 보인다. 그림은 로그인해야 받을 수 있다.
"""
import json
import os
import platform
import re
import shutil
import subprocess
import sys
import threading
import time
from pathlib import Path

APP = "com.nearwings.app"
SLOW = 2 if platform.machine() == "x86_64" else 1   # GitHub의 인텔 맥은 느리다. 기다리는 한도를 이만큼 늘린다
SAVE = "--save=user://look.json"
FOUND = "--found=pica_serica,hypsipetes_amaurotis,parus_cinereus,passer_montanus,streptopelia_orientalis,anas_platyrhynchos,ardea_cinerea"
SEEN = "--seen=pica_serica,hypsipetes_amaurotis,parus_cinereus,streptopelia_orientalis,ardea_cinerea"
SELFTEST = ["--seed=7", "--prewarm", "--hour=12", "--fresh", SAVE, "--selftest", "--nodraw", "--say"]   # GitHub의 맥은 CPU로 그려서, 그리면서 하면 몇 시간이 걸린다
SCENES = {   # 이름: 게임 인자 (game/scripts/app.gd)
    "park": ["--birds=pica_serica", "--hour=11", "--seed=3"],
    "bag": ["--bag=1", "--hour=11"],
    "camera": ["--tool=camera", "--birds=pica_serica", "--hour=15", "--seed=11"],
    "binoculars": ["--tool=binoculars", "--birds=hypsipetes_amaurotis", "--hour=10", "--seed=7"],
    "guide": ["--dex", FOUND, SEEN],
    "page": ["--dex", "--detail=pica_serica", FOUND, SEEN],
    "settings": ["--settings"],
}
PHONES = [   # 짧은 이름, 기기 이름(앞의 것부터, 번호가 가장 큰 것), 맞는 배경 벌
    ("pro", (r"iPhone (\d+) Pro$", r"iPhone (\d+)$"), "portrait"),
    ("small", (r"iPhone SE \((\d).. generation\)$", r"iPhone (\d+)e$"), "portrait"),
    ("fold", (r"iPhone.* (?:Duo|Fold|Ultra)\b.*$",), ""),
    ("pad", (r"iPad Pro 13-inch \(M(\d+)\)$", r"iPad Pro .*$", r"iPad .*$"), "portrait"),
]


def tell(kind: str, words: str) -> None:
    """GitHub Actions의 실행 화면에 한 토막을 남긴다. kind: notice, error"""
    if os.environ.get("GITHUB_ACTIONS"):
        print(f"::{kind}::" + words.replace("%", "%25").replace("\r", "").replace("\n", "%0A"), flush=True)


def guarded(job) -> None:
    """job()이 글을 남기고 멈추면 그 글을 실행 화면에도 남긴다."""
    try:
        job()
    except SystemExit as e:
        if isinstance(e.code, str):
            tell("error", e.code[-3000:])
        raise


class Failed(Exception):
    """기기 하나에서 할 일 하나가 안 되었다."""


def simctl(*args: str, wait: float = 120, check: bool = True) -> str:
    done = subprocess.run(["xcrun", "simctl", *args], capture_output=True, text=True, timeout=wait * SLOW)
    if check and done.returncode:
        raise Failed(f"simctl {args[0]}: {(done.stderr or done.stdout).strip()[:300]}")
    return done.stdout


def pick(found: dict) -> tuple[str, str, list[tuple[str, str, str, str]]]:
    """가장 새 iOS와, 거기서 켤 수 있는 기기: (짧은 이름, 기기 이름, 기기 종류, 배경 벌)."""
    runtimes = [r for r in found["runtimes"] if r.get("isAvailable") and "iOS" in r["name"]]
    if not runtimes:
        sys.exit("iOS 시뮬레이터가 없다")
    best = max(runtimes, key=lambda r: [int(x) for x in re.findall(r"\d+", r["version"])])
    can = {t["identifier"] for t in best.get("supportedDeviceTypes") or []}
    kinds = [(t["name"], t["identifier"]) for t in found["devicetypes"] if not can or t["identifier"] in can]
    out = []
    for short, rules, want in PHONES:
        for rule in rules:
            hits = [(int((m.groups() or (0,))[0] or 0), n, i) for n, i in kinds if (m := re.match(rule, n))]
            if hits:
                out.append((short, *max(hits)[1:], want))
                break
    return best["identifier"], best["name"], out


class Phone:
    def __init__(self, short: str, kind: str, runtime: str, out: Path):
        self.udid = simctl("create", f"NearWings {short}", kind, runtime).strip()
        self.out = out
        self.home = out
        self.running: subprocess.Popen | None = None
        self.lines: list[str] = []

    def boot(self, app: Path) -> None:
        simctl("boot", self.udid, check=False)
        simctl("bootstatus", self.udid, "-b", wait=420)
        for left in (2, 1, 0):   # 막 켠 시뮬레이터는 앱을 받지 못할 때가 있다
            try:
                simctl("install", self.udid, str(app), wait=240)
                break
            except (Failed, subprocess.TimeoutExpired):
                if not left:
                    raise
                time.sleep(15)
        simctl("privacy", self.udid, "grant", "photos-add", APP, check=False)   # 자체 시험이 저장을 누를 때 허락을 묻는 창에서 멈추지 않게
        self.home = Path(simctl("get_app_container", self.udid, APP, "data").strip())   # 앱이 파일을 적는 폴더 (user://가 이 안에 있다)

    def start(self, args: list[str], log: str) -> None:
        self.stop()
        self.lines = lines = []
        self.running = subprocess.Popen(["xcrun", "simctl", "launch", "--console-pty", "--terminate-running-process", self.udid, APP, "--", *args],
                                        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL)

        def read(stream) -> None:
            with (self.out / f"{log}.log").open("w", encoding="utf-8") as f:
                for raw in stream:
                    line = raw.decode("utf-8", errors="replace").rstrip("\r\n")
                    lines.append(line)
                    f.write(line + "\n")
                    f.flush()

        threading.Thread(target=read, args=(self.running.stdout,), daemon=True).start()

    def stop(self) -> None:
        if self.running and self.running.poll() is None:
            self.running.kill()
        self.running = None

    def wait(self, done, limit: float) -> bool:
        """done()이 참이 될 때까지 기다린다. 앱이 꺼지거나 시간이 다 되면 그때의 답을 준다."""
        end = time.time() + limit * SLOW
        while time.time() < end:
            if done():
                return True
            if self.running is None or self.running.poll() is not None:
                time.sleep(1)
                return bool(done())
            time.sleep(0.5)
        return bool(done())

    def last_words(self, since: float, n=12) -> list[str]:
        """멈춘 까닭을 볼 줄들: 앱이 끝난 값, 마지막에 내보낸 n줄, 앱이 죽었으면 어디서 죽었는지 (since 뒤의 충돌 기록)."""
        code = self.running.poll() if self.running else None
        out = [f"앱: {'아직 켜져 있다' if code is None else f'끝났다 ({code})'}", *self.lines[-n:]]
        reports = Path.home() / "Library/Logs/DiagnosticReports"
        for f in sorted(reports.glob("nearwings*.ips"), key=lambda p: p.stat().st_mtime)[-1:]:
            if f.stat().st_mtime < since:
                continue
            try:
                body = json.loads(f.read_text(encoding="utf-8", errors="replace").split("\n", 1)[1])
                frames = body["threads"][body.get("faultingThread", 0)]["frames"][:14]
                out.append(f"충돌: {json.dumps(body.get('exception'))[:200]} {json.dumps(body.get('termination'))[:200]}")
                out += [f"  {x.get('symbol', '?')[:120]}" for x in frames]
            except (ValueError, KeyError, IndexError) as e:
                out.append(f"충돌 기록을 읽지 못했다 ({f.name}: {e})")
        return out

    def screenshot(self, name: str) -> None:
        """폰 화면 그대로: 상단바와 홈 막대, 둥근 모서리와 노치까지."""
        try:
            simctl("io", self.udid, "screenshot", "--type=png", "--mask=black", str(self.out / f"{name}.png"), wait=60)
        except (Failed, subprocess.TimeoutExpired) as e:
            print(f"    {name}: 화면을 찍지 못했다 ({e})")


def build(project: Path, out: Path) -> None:
    arch = platform.machine()   # 시뮬레이터의 앱은 그 맥의 것으로 짓는다 (인텔 맥 x86_64, 애플 칩 arm64)
    out.mkdir(parents=True, exist_ok=True)
    cmd = ["xcodebuild", "-project", str(project / "nearwings.xcodeproj"), "-scheme", "nearwings", "-configuration", "Debug",
           "-sdk", "iphonesimulator", "-destination", "generic/platform=iOS Simulator", "-derivedDataPath", str(out),
           f"ARCHS={arch}", "ONLY_ACTIVE_ARCH=NO", "CODE_SIGNING_ALLOWED=NO", "build"]
    done = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
    (out / "xcodebuild.log").write_text(done.stdout, encoding="utf-8")
    if done.returncode:
        bad = [s for s in done.stdout.splitlines() if re.search(r"error:|Undefined symbol|ld: ", s)]
        sys.exit("짓지 못했다\n" + "\n".join(bad[:30] or done.stdout.splitlines()[-30:]))
    print(f"지음: {find_app(out)} ({arch})")


def find_app(out: Path) -> Path:
    apps = sorted((out / "Build" / "Products").glob("*-iphonesimulator/*.app"))
    if not apps:
        sys.exit(f"지은 앱이 없다: {out}")
    return apps[0]


def look(short: str, name: str, kind: str, want: str, runtime: str, app: Path, out: Path) -> list[str]:
    """기기 하나를 본다. 결과: 기록할 줄들. 첫 줄이 '!!'로 시작하면 자체 시험이 안 되었다."""
    out.mkdir(parents=True, exist_ok=True)
    phone = Phone(short, kind, runtime, out)
    notes = []
    try:
        phone.boot(app)
        t = time.time()
        phone.start([*SELFTEST, *([f"--expect_set={want}"] if want else [])], "selftest")
        over = lambda: any(re.search(r"자체 시험 (통과|실패 \d+건)", s) for s in phone.lines)
        phone.wait(over, 600)
        said = [s for s in phone.lines if "자체 시험" in s or re.match(r"(ERROR|SCRIPT ERROR)", s)]
        ok = any("자체 시험 통과" in s for s in said)
        if not ok:
            phone.screenshot("selftest_stuck")
        notes.append(f"{'ok' if ok else '!!'}  {name}: " + (said[-1] if said else "자체 시험이 끝나지 않았다") + f" ({time.time() - t:.0f}초)")
        notes += [f"      {s}" for s in said[:-1][:20]]
        if not over():   # 끝까지 못 갔다: 어디까지 했고 왜 멈췄는지
            notes += [f"      {s[:200]}" for s in phone.last_words(t)]
        for scene, args in SCENES.items():
            t = time.time()
            phone.start(["--nosplash", "--prewarm", "--fresh", SAVE, "--sound=0", "--at=1.2", f"--capture=user://look_{scene}.png", *args], scene)
            shot = lambda: next(iter(phone.home.rglob(f"look_{scene}.png")), None)
            if phone.wait(shot, 120):
                time.sleep(1)
                shutil.copy(shot(), out / f"{scene}.png")
                notes.append(f"      {scene}: {time.time() - t:.0f}초")
            else:
                notes.append(f"      {scene}: 그림이 나오지 않았다 ({time.time() - t:.0f}초)")
                notes += [f"        {s[:200]}" for s in phone.last_words(t, 4)]
        # 폰 화면 그대로 한 장씩: 켜지는 장면, 공원, 도감 (상단바, 홈 막대, 카메라 자리가 게임 위에 어떻게 겹치는지)
        phone.start(["--prewarm", "--fresh", SAVE, *SCENES["park"]], "real_park")
        for sec, shot_name in ((0.7, "real_start"), (12, "real_park")):
            time.sleep(sec * SLOW)
            phone.screenshot(shot_name)
        phone.start(["--nosplash", "--fresh", SAVE, *SCENES["guide"]], "real_guide")
        time.sleep(12 * SLOW)
        phone.screenshot("real_guide")
    except (Failed, subprocess.TimeoutExpired) as e:
        notes.insert(0, f"!!  {name}: {e}")
    finally:
        phone.stop()
        try:
            simctl("shutdown", phone.udid, check=False)
        except subprocess.TimeoutExpired:
            pass
    return notes


def run(built: Path, out: Path) -> int:
    app = find_app(built)
    runtime, runtime_name, phones = pick(json.loads(simctl("list", "-j")))
    print(f"{runtime_name}: " + ", ".join(p[1] for p in phones))
    out.mkdir(parents=True, exist_ok=True)
    text = [runtime_name]
    for short, name, kind, want in phones:
        notes = look(short, name, kind, want, runtime, app, out / short)
        print("\n".join(notes), flush=True)
        tell("error" if notes[0].startswith("!!") else "notice", "\n".join(notes))
        text += notes
        (out / "look.txt").write_text("\n".join(text) + "\n", encoding="utf-8")
    return 1 if any(s.startswith("!!") for s in text) else 0


def main() -> None:
    job, first, second = sys.argv[1], Path(sys.argv[2]).resolve(), Path(sys.argv[3]).resolve()
    if job == "build":
        build(first, second)
    elif job == "run":
        sys.exit(run(first, second))
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    guarded(main)
