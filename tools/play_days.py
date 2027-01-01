"""며칠을 하면 스티커가 붙고 도감이 얼마나 차는지 표로 낸다. 스티커, 표지 색, 빙고의 조건을 정하거나 바꿀 때 본다.

오는 새와 때, 행동, 별, 기록은 앱의 규칙 그대로이고, 새의 움직임은 시간만 세며, 사람이 하는 일은 흉내다 (game/tests/play_days.gd).
실행: python tools/play_days.py            표를 다 낸다 (윈도우 PC에서 30초쯤)
      python tools/play_days.py 보통 …     PLANS에서 고른 것만
      python tools/play_days.py quick      보통 사람의 두 주만 (몇 초)
      python tools/play_days.py check      이틀만 돌려 도구가 멈추지 않는지만 본다 (몇 초. tools/check.sh)
      NEARWINGS_JOBS=2 …                   한꺼번에 몇 개를 돌릴지 (기본 3)
Godot는 tools/godot_run.py와 같은 것을 쓴다(환경 변수 GODOT, 없으면 ~/nearwings-tools).
"""
import json
import os
import re
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))   # -I 로 돌리면 이 폴더가 빠진다
import godot_run

GODOT = godot_run.godot_path()
JOBS = int(os.environ.get("NEARWINGS_JOBS", "3"))
LIMIT = 5400        # 시험 장면이 이만큼(초) 안 끝나면 멈춘 것으로 친다
WINTER = [12, 28]
ANY = [8, 23]       # 하루 중 켜는 때
BASE = {"person": "normal", "players": 12, "days": 90, "minutes": 8, "start": WINTER, "hours": ANY}   # 한 번에 4분씩 두 번 켜는 사람을 8분 이어서 하는 것으로 친다 (재미 시험의 답이 한 번에 3~5분)
PLANS = [
    ("보통", BASE),
    ("낮에만", {**BASE, "hours": [9, 16]}),
    ("밤에만", {**BASE, "hours": [19, 23]}),
    ("느긋한 사람", {**BASE, "person": "slow", "days": 30}),
    ("열심인 사람", {**BASE, "person": "keen", "days": 30}),
    ("판을 다 채워야 넘기는 사람", {**BASE, "days": 60, "whole": True}),
    ("하루 한 번만", {**BASE, "minutes": 4}),
    ("다섯 장소를 하루씩", {**BASE, "places": ["urban_river_park", "mountain_forest", "farmland", "tidal_flat", "sea"]}),
    ("봄에 시작", {**BASE, "days": 5, "start": [3, 1]}),
    ("여름에 시작", {**BASE, "days": 5, "start": [6, 1]}),
    ("가을에 시작", {**BASE, "days": 5, "start": [9, 1]}),
]
QUICK = [("보통", {**BASE, "days": 14})]
CHECK = [("보통", {**BASE, "players": JOBS, "days": 2})]
SHOW = [1, 3, 5, 7, 14, 30, 60, 90]
ROWS = [("found", "찾은 종"), ("seen", "쌍안경으로 본 종"), ("full", "네 모습을 다 모은 종"), ("stars", "별"), ("night", "밤에 찍은 종"), ("season", "이 계절에 찍은 종"),
        ("lines", "빙고 줄"), ("boards", "넘긴 빙고판"), ("whole", "다 채운 빙고판"), ("shots", "찍은 사진"), ("most", "한 종을 가장 많이 찍은 수")]


def run(plans):
    """계획마다 [사람마다의 결과]. 사람을 JOBS개 프로세스에 나눈다. 켤 때 코드와 자료를 다 읽으므로 도는 동안 고쳐도 섞이지 않는다."""
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:   # 하나가 멈추면 나머지가 아직 기록 파일을 잡고 있다
        procs = []
        for j in range(JOBS):
            part = [{**p, "players": (p["players"] + j) // JOBS} for _, p in plans]
            plan, out = Path(tmp, f"plan{j}.json"), Path(tmp, f"out{j}.json")
            plan.write_text(json.dumps(part), encoding="utf-8")
            log = open(Path(tmp, f"log{j}.txt"), "w+", encoding="utf-8")
            procs.append((subprocess.Popen(
                [GODOT, "--headless", "--path", str(ROOT / "game"), "-s", "res://tests/play_days.gd", "--", str(j + 1), plan.as_posix(), out.as_posix()],
                stdout=log, stderr=subprocess.STDOUT), out, log))
        got = [[] for _ in plans]
        for proc, out, log in procs:
            proc.wait(LIMIT)
            log.seek(0)
            bad = [line for line in log if "SCRIPT ERROR" in line or "Parse Error" in line]
            log.close()
            if bad or not out.exists():
                sys.exit("시험 장면이 멈췄다: " + "".join(bad[:5]))
            for all_of, some in zip(got, json.loads(out.read_text(encoding="utf-8"))):
                all_of += some
    return got


def at(values, share):
    v = sorted(values)
    return v[min(len(v) - 1, int(share * len(v)))]


def day_cell(people, sticker, days):
    """그 스티커가 붙은 날: 가운데 사람 (열에 하나는 이보다 빠름~열에 하나는 이보다 느림)."""
    never = days + 1
    v = [p["stickers"].get(sticker, [never])[0] for p in people]
    lo, mid, hi = (str(at(v, q)) if at(v, q) <= days else f"{days}+" for q in (0.1, 0.5, 0.9))
    return mid if lo == hi else f"{mid} ({lo}~{hi})"


def count_cell(people, key, day):
    """그날까지 모인 수: 가운데 사람 (적은 쪽~많은 쪽)."""
    v = [p["days"][day - 1][key] for p in people]
    lo, mid, hi = at(v, 0.1), at(v, 0.5), at(v, 0.9)
    return mid if lo == hi else f"{mid} ({lo}~{hi})"


def table(head, rows):
    print("| " + " | ".join(head) + " |\n|" + " --- |" * len(head))
    for r in rows:
        print("| " + " | ".join(str(x) for x in r) + " |")
    print()


def main():
    only = sys.argv[1:]
    if "check" in only:
        shots = sum(p["days"][-1]["shots"] for p in run(CHECK)[0])
        if not shots:
            sys.exit("며칠 재기: 이틀 동안 사진이 한 장도 없다")
        print(f"며칠 재기: 통과 ({JOBS}명이 이틀 동안 사진 {shots}장)")
        return
    plans = QUICK if "quick" in only else [p for p in PLANS if not only or p[0] in only]
    began = time.time()
    got = run(plans)
    src = (ROOT / "game/scripts/core/stickers.gd").read_text(encoding="utf-8")
    stickers = re.findall(r'\["(\w+)", "(\w+)", (\w+)\]', src)
    names = dict(re.findall(r'"(\w+)": \["([^"]+)", "[^"]+"\]', (ROOT / "game/scripts/core/texts.gd").read_text(encoding="utf-8").split("const STICKERS")[1].split("\n}")[0]))
    print("스티커가 며칠째에 붙는지: 가운데 사람 (빠른 쪽~느린 쪽). +가 붙은 것은 그날까지 안 붙었다\n")
    long = [(n, p, g) for (n, p), g in zip(plans, got) if p["days"] > 5]
    table(["스티커", "조건"] + [f"{n} {p['players']}명" for n, p, _ in long],
          [[names.get(s, s), f"{what} {need}"] + [day_cell(g, s, p["days"]) for _, p, g in long] for s, what, need in stickers])
    first = [p["stickers"] for p in got[0]]
    print(f"첫날 붙는 장수 ({plans[0][0]}):", " ".join(f"{at([sum(d == 1 for d, _ in s.values()) for s in first], q)}" for q in (0.1, 0.5, 0.9)), "(적은 쪽, 가운데, 많은 쪽)\n")
    for (n, p), g in zip(plans, got):
        days = [d for d in SHOW if d <= p["days"]]
        print(f"{n}: {p['players']}명, 하루 {p['minutes']}분, {p['start'][0]}월 {p['start'][1]}일부터, {p['hours'][0]}~{p['hours'][1]}시 사이 한 번. 그날까지 모인 것: 가운데 사람 (적은 쪽~많은 쪽)\n")
        table([""] + [f"{d}일" for d in days], [[name] + [count_cell(g, key, d) for d in days] for key, name in ROWS])
    print(f"({time.time() - began:.0f}초)")


if __name__ == "__main__":
    main()
