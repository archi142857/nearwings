#!/usr/bin/env python3
"""아이폰 판을 맥의 시뮬레이터에서 본다: 시뮬레이터용으로 짓고, 자체 시험을 돌리고, 화면을 찍는다.
서명도 열쇠도 쓰지 않고 애플에 보내는 것도 없다. 맥에서만 된다(.github/workflows/ios-look.yml이 부른다).

사용법: python3 -I tools/ios_look.py build <Xcode 프로젝트 폴더> <짓는 폴더>
        python3 -I tools/ios_look.py test|pictures <짓는 폴더> <결과 폴더> [pro|small|fold|pad ...]   (안 적으면 다)
결과: 기기마다 그림(PNG), 기록(test.txt, pictures.txt)과 앱의 기록(*.log). 줄 앞의 ok는 된 것, !!는 안 된 것, ..는 알리기만 하는 것이다. !!가 하나라도 있으면 1로 끝난다.
둘을 나눈 까닭: GitHub의 맥은 그림을 찍다가 끊길 때가 있다. 나눠 두면 그때도 자체 시험의 결과가 남는다.
GitHub Actions에서는 결과를 실행 화면에도 짧게 남긴다(tell). 그것은 로그인하지 않아도 보인다. 그림은 로그인해야 받을 수 있다.

아이폰의 Godot은 print를 애플의 기록 장치(os_log)로만 보내고, quit()으로 끝나지 않는다.
그래서 기록은 엔진이 앱 폴더의 파일에 적게 하고(--log-file), 앱이 끝났는지는 프로세스로 본다.
"""
import json
import os
import platform
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

APP = "com.nearwings.app"
EXE = "nearwings"   # 앱 묶음 안 실행 파일의 이름
ICON = Path(__file__).resolve().parent.parent / "game/icon.png"
SLOW = 2 if platform.machine() == "x86_64" else 1   # GitHub의 인텔 맥은 느리다. 기다리는 한도를 이만큼 늘린다
DEAF = re.compile(r"RPC ?timeout|deadlocked", re.I)   # 시뮬레이터의 소리 장치가 10초쯤 답하지 않으면 iOS가 앱을 끝내며 적는 말 (AURemoteIO::Start의 _ReportRPCTimeout)
LATE = "사진첩이 답하지 않았다"   # 자체 시험이 저장해 본 그림에 iOS가 1분 넘게 답하지 않으면 실패한 줄에 적는 말 (game/scripts/selftest.gd)
PAPER = (239, 230, 210)   # 실행 화면과 로딩 화면의 바탕색 (ios_project.py의 PAPER)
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
    ("pad", (r"iPad Pro 13-inch \(M(\d+)\)$", r"iPad Pro .*$", r"iPad .*$"), "square"),
]


def tell(kind: str, words: str) -> None:
    """GitHub Actions의 실행 화면에 한 토막을 남긴다. kind: notice, warning, error"""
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
        self.said = out / "none"
        self.woke = ""   # 사진첩을 깨우는 데 걸린 시간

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
        t = time.time()
        try:   # 사진첩은 처음 쓸 때 만들어진다. 느린 맥에서는 한참 걸려서, 자체 시험이 저장해 보기 전에 그림 한 장을 넣어 깨워 둔다
            simctl("addmedia", self.udid, str(ICON), wait=180)
            self.woke = f"사진첩 깨우기 {time.time() - t:.0f}초"
        except (Failed, subprocess.TimeoutExpired):
            self.woke = f"사진첩을 깨우지 못했다 ({time.time() - t:.0f}초)"
        self.home = Path(simctl("get_app_container", self.udid, APP, "data").strip())   # 앱이 파일을 적는 폴더 (user://가 이 안에 있다)

    def start(self, args: list[str], log: str) -> None:
        self.stop()
        simctl("terminate", self.udid, APP, check=False)   # 앞에 켠 앱이 다 꺼진 것을 보고 켠다. 안 그러면 wait()가 그것이 꺼지는 것을 새로 켠 앱이 꺼진 것으로 안다
        for _ in range(60):
            if not self.alive():
                break
            time.sleep(0.5)
        self.said = self.home / "Documents" / f"said_{log}.txt"
        self.said.parent.mkdir(parents=True, exist_ok=True)
        self.said.unlink(missing_ok=True)
        with (self.out / f"{log}.console.log").open("wb") as console:   # 시스템이 적는 줄만 나온다
            self.running = subprocess.Popen(["xcrun", "simctl", "launch", "--console-pty", "--terminate-running-process", self.udid, APP,
                                             "--log-file", str(self.said), "--", *args], stdout=console, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL)

    def stop(self) -> None:
        if self.said.exists():
            shutil.copy(self.said, self.out / f"{self.said.stem.removeprefix('said_')}.log")
        if self.running and self.running.poll() is None:
            self.running.kill()
        self.running = None

    def lines(self) -> list[str]:
        """앱이 지금까지 적은 줄들."""
        try:
            return self.said.read_text(encoding="utf-8", errors="replace").splitlines()
        except OSError:
            return []

    def alive(self) -> bool:
        """앱이 켜져 있는지. 시뮬레이터의 앱은 맥의 프로세스다. simctl launch는 앱이 켜져 있어도 끝날 수 있어서 믿지 않는다."""
        return subprocess.run(["pgrep", "-x", EXE], capture_output=True).returncode == 0

    def wait(self, done, limit: float, quiet: float = 0.0) -> bool:
        """done()이 참이 될 때까지 기다린다. limit초가 지나거나, quiet초 동안 새로 적은 줄이 없거나, 앱이 꺼지면 그때의 답을 준다."""
        began = moved = time.time()
        size, seen, gone = -1, False, 0
        while time.time() - began < limit * SLOW:
            if done():
                return True
            now = self.said.stat().st_size if self.said.exists() else 0
            if now != size:
                size, moved = now, time.time()
            if quiet and time.time() - moved > quiet * SLOW:
                break
            if self.alive():
                seen, gone = True, 0
            elif seen or time.time() - began > 60 * SLOW:
                gone += 1
                if gone >= 3:
                    break
            time.sleep(1)
        return bool(done())

    def follow(self, args: list[str], log: str, done, limit: float, quiet: float, begun, notes: list[str]) -> bool:
        """앱을 켜고 done()을 기다린다. 할 일을 시작하기 전에(begun()이 거짓) 앱이 꺼지면 까닭을 적고 한 번 더 켠다.
        GitHub의 맥에서는 소리 장치가 답하지 않아 켜지던 앱이 꺼질 때가 있다(DEAF). 게임이 고칠 수 없는 것이라 알리기만 한다. 다른 까닭이면 다시 켜서 되더라도 안 된 것으로 친다."""
        for left in (1, 0):
            t = time.time()
            self.start(args, log)
            if self.wait(done, limit, quiet):
                return True
            if not left or self.alive() or begun():
                return False
            words = self.last_words(t)
            deaf = any(DEAF.search(s) for s in words)
            notes.append(f"{'..' if deaf else '!!'}  {log}: 켜지다가 꺼져서 한 번 더 켰다 ({time.time() - t:.0f}초, {'시뮬레이터의 소리 장치가 답하지 않았다' if deaf else '까닭을 모른다'})")
            notes += [f"      {s[:200]}" for s in words]
        return False

    def last_words(self, since: float, n=12) -> list[str]:
        """멈춘 까닭을 볼 줄들: 앱이 켜져 있는지, 마지막에 적은 n줄, 앱이 꺼졌으면 어디서 멈췄는지(since 뒤의 충돌 기록)나 시스템이 적은 까닭."""
        on = self.alive()
        console = self.out / f"{self.said.stem.removeprefix('said_')}.console.log"
        out = ["앱: 아직 켜져 있다" if on else "앱: 꺼졌다", *self.lines()[-n:]]
        out += [f"콘솔: {s}" for s in console.read_text(encoding="utf-8", errors="replace").splitlines()[-4:]]
        if on:
            return out
        reports = Path.home() / "Library/Logs/DiagnosticReports"
        for _ in range(40):   # 충돌 기록은 앱이 꺼지고 조금 뒤에 나온다
            new = [f for f in reports.glob(f"{EXE}*.ips") if f.stat().st_mtime >= since]
            if new:
                break
            time.sleep(1)
        else:
            return out + ["충돌 기록이 없다"] + self.system_says(since)
        f = max(new, key=lambda p: p.stat().st_mtime)
        shutil.copy(f, self.out)
        try:
            body = json.loads(f.read_text(encoding="utf-8", errors="replace").split("\n", 1)[1])
            frames = body["threads"][body.get("faultingThread", 0)]["frames"][:14]
            out.append(f"충돌: {json.dumps(body.get('exception'))[:200]} {json.dumps(body.get('termination'))[:200]}")
            out += [f"  {x.get('symbol', '?')[:120]}" for x in frames]
        except (ValueError, KeyError, IndexError) as e:
            out.append(f"충돌 기록을 읽지 못했다 ({f.name}: {e})")
        return out

    def system_says(self, since: float) -> list[str]:
        """시스템의 기록에서 이 앱이 끝난 까닭을 적은 줄들."""
        ends = " OR ".join(f'eventMessage CONTAINS[c] "{w}"' for w in ("terminat", "exited", "watchdog", "killed", "fatal", "abort", "timeout", "deadlock"))
        try:
            text = simctl("spawn", self.udid, "log", "show", "--last", f"{int((time.time() - since) / 60) + 2}m", "--style", "compact",
                          "--predicate", f'(eventMessage CONTAINS "{APP}" OR process == "{EXE}") AND ({ends})', wait=120, check=False)
        except subprocess.TimeoutExpired:
            return ["시스템의 기록을 읽지 못했다"]
        rows = [s for s in text.splitlines()[1:] if s.strip()]
        (self.out / "system.log").write_text("\n".join(rows) + "\n", encoding="utf-8")
        own = [s for s in rows if f" {EXE}[" in s]   # 앱이 스스로 적은 줄이 먼저다. 뒤의 것은 앱이 꺼진 것을 알리는 줄들이다
        return [f"시스템: {s}" for s in dict.fromkeys([s for s in own if DEAF.search(s)][-3:] + own[-3:] + [s for s in rows if s not in own][-5:])]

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


def whole(home: Path, name: str) -> Path | None:
    """앱 폴더에 다 적힌 PNG가 있으면 그 자리."""
    f = next(iter(home.rglob(name)), None)
    return f if f and f.read_bytes()[-8:-4] == b"IEND" else None


def selftest(phone: Phone, name: str, want: str, notes: list[str]) -> None:
    """자체 시험을 돌린다. 안 된 것이 사진첩이 답하지 않은 것뿐이면 게임이 고칠 수 없는 것이라, 알리고 처음부터 한 번 더 돌린다. 그때도 그러면 안 된 것으로 친다."""
    over = lambda: any(re.search(r"자체 시험 (통과|실패 \d+건)", s) for s in phone.lines())
    begun = lambda: any(re.match(r"[\d.]+초 \d+프레임 ", s) for s in phone.lines())
    for log in ("selftest", "selftest_again"):
        t = time.time()
        ended = phone.follow([*SELFTEST, *([f"--expect_set={want}"] if want else [])], log, over, 1500, 200, begun, notes)
        lines = phone.lines()
        said = list(dict.fromkeys(s.strip() for s in lines if "자체 시험" in s or re.match(r"\s*(ERROR|SCRIPT ERROR)", s)))
        bad = [s for s in said if "자체 시험 실패:" in s]
        if log == "selftest_again" or not ended or not bad or not all(LATE in s for s in bad):
            break
        notes.append(f"..  {name}: 시뮬레이터의 사진첩이 답하지 않아 자체 시험을 한 번 더 돌렸다 ({time.time() - t:.0f}초, {phone.woke})")
    ok = any("자체 시험 통과" in s for s in said)
    if not ok:
        phone.screenshot("selftest_stuck")
    steps = [(float(m[1]), int(m[2])) for s in lines if (m := re.match(r"([\d.]+)초 (\d+)프레임 ", s))]
    pace = f", 본 것 {len(steps)}가지, 초당 {(steps[-1][1] - steps[0][1]) / max(0.1, steps[-1][0] - steps[0][0]):.0f}장" if steps else ""
    notes.append(f"{'ok' if ok else '!!'}  {name}: " + (said[-1] if ended and said else "자체 시험이 끝나지 않았다") + f" ({time.time() - t:.0f}초{pace}, {phone.woke})")
    notes += [f"      {s[:200]}" for s in (said[:-1] if ended else said)[:20]]
    if not ended:   # 어디까지 했고 왜 멈췄는지
        notes += [f"      {s[:200]}" for s in phone.last_words(t)]


def looks(png: Path) -> str:
    """화면 그림이 무엇인지: 검정, 종이(실행 화면이나 로딩 화면), 그 밖(폰의 홈 화면이나 공원)."""
    import numpy as np
    from PIL import Image
    with Image.open(png) as im:
        a = np.asarray(im.convert("RGB").resize((90, 180))).astype(int)
    if (a.max(axis=2) < 16).mean() > 0.6:
        return "검정"
    return "종이" if (abs(a - np.array(PAPER)).max(axis=2) < 14).mean() > 0.6 else "그 밖"


def opening(phone: Phone, notes: list[str]) -> None:
    """켜지는 동안 화면을 잇따라 찍어, 실행 화면이 뜬 뒤에 검은 화면이 끼는지 본다. 알리기만 한다. 그 앞의 검은 화면은 앱이 뜨기 전 iOS의 것이다.
    Godot는 실행 화면을 걷는 그 차례에 첫 프레임까지 그려 내보내서 둘이 같이 바뀐다(2026-12-31에 세 기기에서 재 보니 끼지 않았다)."""
    phone.start(["--prewarm", "--fresh", SAVE, "--sound=0", *SCENES["park"]], "opening")
    began, seen, steps = time.time(), [], []
    while time.time() - began < 100 * SLOW and not ("종이" in seen and seen[-1] == "그 밖"):
        at, shot = time.time() - began, f"opening_{len(seen):02}"
        phone.screenshot(shot)
        if not (phone.out / f"{shot}.png").exists():
            break
        seen.append(looks(phone.out / f"{shot}.png"))
        if len(seen) < 2 or seen[-1] != seen[-2]:
            steps.append(f"{at:.0f}초 {seen[-1]}")
        else:
            (phone.out / f"{shot}.png").unlink()   # 바뀐 때의 그림만 남긴다
    black = "종이" in seen and "검정" in seen[seen.index("종이"):]
    notes.append(f"      켜지는 장면: {', '.join(steps)} (그림 {len(seen)}장, {time.time() - began:.0f}초){' ← 실행 화면 뒤에 검은 화면이 끼었다' if black else ''}")


def pictures(phone: Phone, name: str, notes: list[str]) -> None:
    began, got = time.time(), 0
    for scene, args in SCENES.items():
        t = time.time()
        shot = f"look_{scene}.png"
        if phone.follow(["--nosplash", "--prewarm", "--fresh", SAVE, "--sound=0", "--at=1.2", f"--capture=user://{shot}", *args], scene, lambda: whole(phone.home, shot), 180, 0.0, lambda: False, notes):
            got += 1
            shutil.copy(whole(phone.home, shot), phone.out / f"{scene}.png")
            notes.append(f"      {scene}: {time.time() - t:.0f}초")
            phone.screenshot(f"real_{scene}")   # 아이폰에서는 찍은 뒤에도 그 화면이 떠 있다. 상단바, 홈 막대, 카메라 자리가 게임 위에 어떻게 겹치는지 본다
        else:
            notes.append(f"      {scene}: 그림이 나오지 않았다 ({time.time() - t:.0f}초)")
            notes += [f"        {s[:200]}" for s in phone.last_words(t, 4)]
    opening(phone, notes)
    notes.insert(0, f"{'ok' if got == len(SCENES) else '!!'}  {name}: 그림 {got}/{len(SCENES)}장 ({time.time() - began:.0f}초)")


def look(job: str, short: str, name: str, kind: str, want: str, runtime: str, app: Path, out: Path) -> list[str]:
    """기기 하나에서 자체 시험을 돌리거나(test) 그림을 찍는다(pictures). 결과: 기록할 줄들. '!!'로 시작하는 줄이 있으면 안 된 것이 있다."""
    out.mkdir(parents=True, exist_ok=True)
    phone = None
    notes = []
    try:
        phone = Phone(short, kind, runtime, out)
        phone.boot(app)
        if job == "test":
            selftest(phone, name, want, notes)
        else:
            pictures(phone, name, notes)
    except (Failed, subprocess.TimeoutExpired) as e:
        notes.insert(0, f"!!  {name}: {e}")
    finally:
        if phone:
            phone.stop()
        for what in ("shutdown", "delete") if phone else ():   # 만든 시뮬레이터는 치운다
            try:
                simctl(what, phone.udid, check=False)
            except subprocess.TimeoutExpired:
                pass
    return notes


def run(job: str, built: Path, out: Path, only: list[str]) -> int:
    app = find_app(built)
    runtime, runtime_name, phones = pick(json.loads(simctl("list", "-j")))
    phones = [p for p in phones if not only or p[0] in only]
    print(f"{runtime_name}: " + ", ".join(p[1] for p in phones))
    missing = [s for s in only or [p[0] for p in PHONES] if s not in [p[0] for p in phones]]
    if not phones:
        sys.exit(f"볼 수 있는 기기가 없다: {', '.join(missing)} ({runtime_name})")
    if missing:
        tell("warning", f"이 시뮬레이터에 없어서 건너뛴 기기: {', '.join(missing)} ({runtime_name})")
    out.mkdir(parents=True, exist_ok=True)
    text = [runtime_name]
    for short, name, kind, want in phones:
        notes = look(job, short, name, kind, want, runtime, app, out / short)
        print("\n".join(notes), flush=True)
        marks = {s[:2] for s in notes}
        tell("error" if "!!" in marks else "warning" if ".." in marks else "notice", "\n".join(notes))
        text += notes
        (out / f"{job}.txt").write_text("\n".join(text) + "\n", encoding="utf-8")
    return 1 if any(s.startswith("!!") for s in text) else 0


def main() -> None:
    job, first, second = sys.argv[1], Path(sys.argv[2]).resolve(), Path(sys.argv[3]).resolve()
    if job == "build":
        build(first, second)
    elif job in ("test", "pictures"):
        sys.exit(run(job, first, second, sys.argv[4:]))
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    guarded(main)
