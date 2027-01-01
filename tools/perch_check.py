#!/usr/bin/env python3
"""기기마다 새 오는 확률이 같은지, 앉은 새를 별 셋으로 담을 수 있는지 보는 검사.

게임은 어떤 새가 올지를 화면과 상관없이 정하고, 그 새를 지금 보이는 횃대에 앉힌다(bird_spawner.gd).
그래서 어느 기기에서든 그 장소에 오는 모든 종이 앉을 자리가 화면 안(위·아래 버튼 줄은 빼고)에 있어야 확률이 같다.
이 도구는 여러 기기 화면마다 게임과 같은 규칙으로 배경 벌·배율·보이는 곳을 계산하고,
종마다 앉을 자리가 있는지 본다. 그 자리의 새를 괄호 가운데에 크게 담을 수 있는지도 본다(shot.gd의 별 셋). 벌마다 그 벌을 쓰는 기기 모두에 늘 보이는 '새 놓을 곳'(안전 영역)도 알려 준다.
계절에만 있는 횃대(perches.json의 seasons)가 있는 장소는 계절마다 그때 오는 새로 따로 본다. 횃대가 같은 계절은 한꺼번에 본다.

사용법: python3 tools/perch_check.py [서식지 ...] [--draw 그림.png]   (하나라도 빠지면 종료 코드 1)
  서식지: 장소 이름(tidal_flat)이나 그 폴더. 적지 않으면 있는 곳을 다 본다. 색표(palettes.json)가 없는 곳을 적으면 멈춘다
  --draw: 벌마다 늘 보이는 새 놓을 곳(빨간 테두리)과 횃대(파랑)를 배경 위에 그린 그림을 만든다. 횃대가 계절마다 다르면 계절마다 한 줄씩 (디자인 세션용)
"""
import json
import math
import os
import random
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
GAME = ROOT / "game"
SETS = ("portrait", "square", "landscape")
LABEL = {"portrait": "세로형", "square": "정사각형", "landscape": "가로형"}
MARGIN = 3.0      # bird_spawner.gd MARGIN
BIRD_CELL = 0.8   # 배경 칸 1.25배
LENSES = (64.0, 42.0, 28.0)                     # shot.gd LENSES
BIG, CENTER, EDGE = 0.48, 0.16, 0.6             # shot.gd BIG_SHARE, CENTER_SHARE, EDGE
OVER = 0.25                                     # capture_ui.gd OVER
STARS_MIN = 0.5   # 앉을 자리 가운데 적어도 이만큼에서는 별 셋을 받을 수 있어야 한다
JOBS = int(os.environ.get("NEARWINGS_JOBS", "3"))   # 한꺼번에 보는 장소와 계절
SEASONS = {"spring": (3, 4, 5), "summer": (6, 7, 8), "autumn": (9, 10, 11), "winter": (12, 1, 2)}   # seasons.gd of_month
SEASON_KO = {"spring": "봄", "summer": "여름", "autumn": "가을", "winter": "겨울"}

# 이름, 너비, 높이, 1dp 화소 수, 노치 높이(dp, 없으면 0) (스크린샷 기기 9종 + 그 밖에 흔한 비율)
DEVICES = [
    ("폰 1080x2400", 1080, 2400, 2.625),
    ("폰 1080x2340", 1080, 2340, 2.625),
    ("폰 16:9 1080x1920", 1080, 1920, 2.625),
    ("아이폰 1179x2556", 1179, 2556, 3.0, 59),
    ("아이폰 1320x2868", 1320, 2868, 3.0, 62),
    ("아이폰 750x1334", 750, 1334, 2.0),
    ("플립 1080x2640", 1080, 2640, 2.625),
    ("폴더블 바깥 816x2260", 816, 2260, 2.625),
    ("폴더블 바깥 832x2268", 832, 2268, 2.625),
    ("폴더블 바깥 904x2316", 904, 2316, 2.625),
    ("폴더블 펼침 1812x2176", 1812, 2176, 2.625),
    ("폴더블 펼침 2160x2400", 2160, 2400, 2.625),
    ("폴더블 펼침 가로 2400x2160", 2400, 2160, 2.625),
    ("펼친 폴더블 가로 2208x1840", 2208, 1840, 2.625),
    ("창 나누기 1080x1150", 1080, 1150, 2.625),
    ("태블릿 나누기 1280x1600", 1280, 1600, 2.0),
    ("태블릿 세로 1600x2560", 1600, 2560, 2.0),
    ("태블릿 세로 3:2 1600x2400", 1600, 2400, 2.0),
    ("태블릿 세로 4:3 1536x2048", 1536, 2048, 2.0),
    ("태블릿 가로 2560x1600", 2560, 1600, 2.0),
    ("태블릿 가로 4:3 2048x1536", 2048, 1536, 2.0),
    ("가로 16:9 1920x1080", 1920, 1080, 1.5),
]


def png_size(path: Path):
    return Image.open(path).size


def visible(path: Path):
    """그림에서 빈 둘레를 뺀 사각형 (species_db.gd used_rect)."""
    return Image.open(path).convert("RGBA").getchannel("A").getbbox()


def load(habitat: Path):
    sets = {}
    for s in SETS:
        if (habitat / s / "index.png").exists():
            sets[s] = {
                "size": png_size(habitat / s / "index.png"),
                "perches": json.loads((habitat / s / "perches.json").read_text(encoding="utf-8"))["perches"],
            }
    species = json.loads((GAME / "data" / "species.json").read_text(encoding="utf-8"))
    species = species["species"] if isinstance(species, dict) else species
    life = json.loads((GAME / "data" / "life.json").read_text(encoding="utf-8"))["species"]
    species = [sp for sp in species if any(life[sp["id"]]["months"].get(habitat.name, []))]   # 이 장소에 오는 새만
    birds = GAME / "assets" / "birds"
    for sp in list(species):   # 철마다 모습이 다른 새는 모습마다 따로 본다
        sp["night_on"] = life.get(sp["id"], {}).get("night_on", [])
        sp["months"] = life[sp["id"]]["months"][habitat.name]
        for look, at in life.get(sp["id"], {}).get("looks", {}).items():
            if "acts" in at:
                species.append({**sp, "id": f"{sp['id']}-{look}", "ko": f"{sp['ko']}({look})", "feet_x": at["feet_x"], "feet_row": at["feet_row"]})
    for sp in species:
        sp["stand"] = png_size(birds / f"{sp['id']}.png")
        sp["ahead"] = abs(sp["stand"][0] / 2 - sp["feet_x"])   # 두 발의 가운데가 그림 가운데에서 벗어난 칸 (species_db.gd feet_ahead)
        swim = birds / f"{sp['id']}_swim.png"
        sp["swim"] = png_size(swim) if swim.exists() else None
        sp["seen"] = {False: visible(birds / f"{sp['id']}.png"), True: visible(swim) if swim.exists() else None}   # 헤엄치는지 → 눈에 보이는 곳
    return sets, species


def by_season(sets, species):
    """횃대가 같은 계절끼리 묶는다: [(계절들, 벌마다 그때의 횃대, 그때 오는 종)]"""
    groups = []
    for season in SEASONS:
        now = {s: {**d, "perches": [p for p in d["perches"] if season in p.get("seasons", [season])]} for s, d in sets.items()}
        same = next((g for g in groups if g[1] == now), None)
        if same:
            same[0].append(season)
        else:
            groups.append(([season], now))
    return [(seasons, now, [sp for sp in species if any(sp["months"][m - 1] for s in seasons for m in SEASONS[s])]) for seasons, now in groups]


def choose(w, h, sets):
    a = w / h
    return min(sets, key=lambda s: abs(math.log(a / (sets[s]["size"][0] / sets[s]["size"][1]))))


def bag_scale(vw, vh):
    """bag_layout.gd와 같은 셈: 가방 한 칸이 배경 몇 칸인지 (세로로 긴 화면은 시안 배치, 넓은 화면은 한 줄 배치)."""
    if vw / vh < 0.75:
        return min(min(1.0, vh / 480.0), min(1.0, (vw - 10.0) / 206.0))
    target = vh * (1.0 - 1160.0 / 2400.0)
    group = 89 * 0.8 + 1.6 + 76 / 5.0     # 가장 큰 도구 그림 + 간격 + 이름표 (가방 칸)
    return min(1.0, target / (26 + group + 2 * 14 + 42))


def landing_rect(w, h, dens, scene, notch=0):
    """layout.gd·main.gd·capture_ui.gd·bag_layout.gd와 같은 셈: 꽉 채우는 배율, 가운데 창, 위 버튼 줄과
    아래 셔터 줄(닫힌 가방 윗단 16칸과 화살표 위)을 뺀 곳. 아이폰의 홈 막대(34)는 셔터 줄보다 낮아 셈에 들지 않는다."""
    px = max(w / scene[0], h / scene[1])
    vw, vh = w / px, h / px
    x0, y0 = (scene[0] - vw) / 2, (scene[1] - vh) / 2
    dp = lambda v: max(1, round(v * dens))
    top = notch * dens + dp(64)
    k = max(round(px), math.ceil(dp(64) / 22))
    arrows_top = (vh - 28 * bag_scale(vw, vh)) * px
    shutter_bottom = min(arrows_top - dp(14), h - dp(20))
    bottom = round(shutter_bottom - 22 * k) - dp(8)
    play = (x0, y0 + top / px, x0 + vw, y0 + bottom / px)
    inner = (play[0] + MARGIN, play[1] + MARGIN, play[2] - MARGIN, play[3] - MARGIN)
    return px, (x0, y0, x0 + vw, y0 + vh), inner


def bounds(p):
    if p["shape"] == "area":
        return tuple(p["rect"])
    if p["shape"] == "segment":
        a, b = p["a"], p["b"]
        return (min(a[0], b[0]), min(a[1], b[1]), max(a[0], b[0]), max(a[1], b[1]))
    return (p["a"][0], p["a"][1], p["a"][0], p["a"][1])


def point_on(p, rng, inset):
    if p["shape"] == "point":
        return tuple(p["a"])
    if p["shape"] == "segment":
        t = rng.random()
        a, b = p["a"], p["b"]
        return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
    r = p["rect"]
    side = min(inset, (r[2] - r[0]) / 2)
    return (rng.uniform(r[0] + side, r[2] - side), rng.uniform(r[1], r[3]))


def seats(sp, perches, inner, rng, tries, once=False):
    """이 종이 inner 안에 앉는 자리들 (find_spot과 같은 조건): (횃대 id, 눈에 보이는 새의 사각형들). once면 횃대마다 하나만."""
    for p in perches:
        if p["kind"] not in sp["perches"] or sp["stand"][0] > p["max_w"]:
            continue
        water = p["kind"] == "water"
        if water and sp["swim"] is None:
            continue
        b = bounds(p)
        g = (b[0] - 1, b[1] - 1, b[2] + 1, b[3] + 1)
        if not (inner[0] - MARGIN < g[2] and g[0] < inner[2] + MARGIN and inner[1] < g[3] and g[1] < inner[3]):
            continue
        sw, sh = sp["swim"] if water else sp["stand"]
        below = 0 if water else sh - 1 - sp.get("feet_row", sh - 1)   # 발끝 줄 아래로 내려가는 꼬리
        # 발에서 그림 왼쪽·오른쪽 끝까지 (bird.gd spot_on). 발을 둔 채 돌아서도 들어가야 하니 넓은 쪽으로 재고, 줄기에서는 줄기를 보는 쪽만
        back = sp["feet_x"] - sp["stand"][0] / 2 + sw / 2
        wide = max(back, sw - back)
        lw, rw = {"left": (back, sw - back), "right": (sw - back, back)}.get(p.get("face"), (wide, wide))
        x0 = inner[0] - MARGIN * (p.get("face") == "left")    # 줄기 쪽은 화면 끝까지 (bird_spawner.gd _room)
        x1 = inner[2] + MARGIN * (p.get("face") == "right")
        for _ in range(tries):
            x, y = point_on(p, rng, sp["ahead"] * BIRD_CELL)
            y += 0.0 if "face" in p else 0.6
            r = (x - lw * BIRD_CELL, y - (sh - below) * BIRD_CELL, x + rw * BIRD_CELL, y + below * BIRD_CELL)
            if r[0] >= x0 and r[1] >= inner[1] and r[2] <= x1 and r[3] <= inner[3]:
                u = sp["seen"][water]
                top, bottom = (y - (sh - below - v) * BIRD_CELL for v in (u[1], u[3]))
                left = (x + (u[0] - back) * BIRD_CELL, top, x + (u[2] - back) * BIRD_CELL, bottom)
                right = (x + (back - u[2]) * BIRD_CELL, top, x + (back - u[0]) * BIRD_CELL, bottom)
                yield p["id"], {"left": [left], "right": [right]}.get(p.get("face"), [left, right])
                if once:
                    break


def spots(sp, perches, inner, rng):
    """이 종이 앉을 수 있는 횃대 id들."""
    return [i for i, _ in seats(sp, perches, inner, rng, 300, once=True)]


def three_stars(bird, view, inner, px, dens):
    """이 새를 어느 렌즈로든 크게, 가운데에, 잘리지 않게 담을 수 있는지 (capture_ui.gd _place_finder, shot.gd grade와 같은 셈)."""
    x, y = (bird[0] + bird[2]) / 2, (bird[1] + bird[3]) / 2
    gap = max(1, round(4 * dens)) / px
    band = (inner[1] - MARGIN, inner[3] + MARGIN)
    for lens in LENSES:
        side = min(lens, 0.8 * min(view[2] - view[0], view[3] - view[1]))
        beyond = min(view[0], side * OVER)
        near = side / 2 + (gap if beyond < gap else -beyond)
        fx = min(max(x, view[0] + near), view[2] - near)
        fy = min(max(y, band[0] + side / 2), max(band[0] + side / 2, band[1] - side / 2))
        whole = bird[0] >= fx - side / 2 - EDGE and bird[2] <= fx + side / 2 + EDGE and bird[1] >= fy - side / 2 - EDGE and bird[3] <= fy + side / 2 + EDGE
        if whole and max(bird[2] - bird[0], bird[3] - bird[1]) >= side * BIG and max(abs(x - fx), abs(y - fy)) <= side * CENTER:
            return True
    return False


def star_share(sp, perches, view, inner, px, dens, seed):
    """앉을 자리 가운데 별 셋을 받을 수 있는 자리의 비율. 뽑는 자리는 종과 기기마다 따로 정해져 있어서, 새를 더해도 다른 새의 값은 그대로다."""
    birds = [b for _, boxes in seats(sp, perches, inner, random.Random(seed), 300) for b in boxes]
    return sum(three_stars(b, view, inner, px, dens) for b in birds) / max(1, len(birds))


def check(title: str, sets, species):
    """이 횃대들로 기기마다 본다: (알릴 글, 빠진 종이 있는 기기 수, 벌마다 늘 보이는 새 놓을 곳)"""
    rng = random.Random(1)
    bad = 0
    safe = {}
    says = [f"[{title}] 기기마다 고른 벌과 앉을 자리가 없는 종"]
    for name, w, h, dens, *notch in DEVICES:
        s = choose(w, h, sets)
        px, view, inner = landing_rect(w, h, dens, sets[s]["size"], *notch)
        missing = [sp["ko"] for sp in species if not spots(sp, sets[s]["perches"], inner, rng)]
        for sp in species:   # 밤에 정해 둔 곳에만 앉는 새는 그곳도 화면에 있어야 한다 (bird_spawner.gd _only_now)
            if sp["night_on"] and not spots(sp, [p for p in sets[s]["perches"] if p["kind"] in sp["night_on"]], inner, rng):
                missing.append(sp["ko"] + "(밤)")
        share = {sp["ko"]: star_share(sp, sets[s]["perches"], view, inner, px, dens, f"{name} {sp['ko']}") for sp in species if sp["ko"] not in missing}
        dim = [f"{ko} {v * 100:.0f}%" for ko, v in share.items() if v < STARS_MIN]
        bad += bool(missing or dim)
        prev = safe.get(s)
        safe[s] = inner if prev is None else (max(prev[0], inner[0]), max(prev[1], inner[1]), min(prev[2], inner[2]), min(prev[3], inner[3]))
        vis = f"{view[2] - view[0]:.0f}×{view[3] - view[1]:.0f}"
        says.append(f"  {'ok' if not missing and not dim else '!!'} {name:<26} {LABEL[s]:<5} 한 칸 {px:4.2f}화소, 보이는 칸 {vis:<8}"
                    + (f" 빠진 종: {', '.join(missing)}" if missing else "") + (f" 별 셋을 받기 어려운 종: {', '.join(dim)}" if dim else ""))
    says.append(f"[{title}] 벌마다 늘 보이는 새 놓을 곳 (위 기기 모두에서, 위·아래 버튼 줄과 가장자리 {MARGIN:.0f}칸 뺌)")
    for s in SETS:
        if s not in safe:
            continue
        r = safe[s]
        size = sets[s]["size"]
        everywhere = [sp["ko"] for sp in species if not spots(sp, sets[s]["perches"], r, rng)]
        says.append(f"  {LABEL[s]} {size[0]}×{size[1]}: x {r[0]:.0f}~{r[2]:.0f}, y {r[1]:.0f}~{r[3]:.0f}"
                    f" ({(r[2] - r[0]) / size[0] * 100:.0f}%×{(r[3] - r[1]) / size[1] * 100:.0f}%)"
                    + (f", 이 안에 자리가 없는 종: {', '.join(everywhere)}" if everywhere else f", {len(species)}가지 모두 자리 있음"))
    return "\n".join(says), bad, safe


def draw(habitat: Path, rows, out: Path, k: int = 2) -> None:
    """벌마다 배경(2배) 위에 늘 보이는 새 놓을 곳과 횃대를 그린다. rows: [(이름, 바탕에 깔 계절, 벌마다의 횃대, 새 놓을 곳)]"""
    font = ImageFont.truetype(str(GAME / "assets/fonts/Galmuri11-ksx1001.ttf"), 22)
    gap, head = 24, 40
    sheets = []
    for name, season, sets, safe in rows:
        tiles = []
        for s in SETS:
            if s not in sets:
                continue
            im = Image.open(habitat / s / f"baked_{season}_day.png").convert("RGB")
            im = im.resize((im.width * k, im.height * k), Image.NEAREST)
            d = ImageDraw.Draw(im)
            for p in sets[s]["perches"]:
                b = [v * k for v in bounds(p)]
                if p["shape"] == "area":
                    d.rectangle(b, outline=(40, 90, 200), width=2)
                elif p["shape"] == "segment":
                    d.line([p["a"][0] * k, p["a"][1] * k, p["b"][0] * k, p["b"][1] * k], fill=(40, 90, 200), width=4)
                else:
                    d.ellipse([b[0] - 5, b[1] - 5, b[0] + 5, b[1] + 5], fill=(40, 90, 200))
            r = [v * k for v in safe[s]]
            for i in range(3):
                d.rectangle([r[0] - i, r[1] - i, r[2] + i, r[3] + i], outline=(220, 40, 40))
            tiles.append((f"{LABEL[s]} {sets[s]['size'][0]}×{sets[s]['size'][1]} {name}", im))
        row = Image.new("RGB", (sum(t.width for _, t in tiles) + gap * (len(tiles) + 1), max(t.height for _, t in tiles) + head + gap), (46, 41, 34))
        d = ImageDraw.Draw(row)
        x = gap
        for label, t in tiles:
            d.text((x, 8), label, fill=(246, 241, 230), font=font)
            row.paste(t, (x, head))
            x += t.width + gap
        sheets.append(row)
    sheet = Image.new("RGB", (sheets[0].width, sum(r.height for r in sheets)))
    y = 0
    for r in sheets:
        sheet.paste(r, (0, y))
        y += r.height
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    print(f"그림: {out}")


def main() -> None:
    picture = None
    if "--draw" in sys.argv:
        i = sys.argv.index("--draw")
        picture = Path(sys.argv[i + 1])
        del sys.argv[i:i + 2]
    homes = GAME / "assets" / "habitats"
    habitats = [homes / a if (homes / a / "palettes.json").exists() else Path(a) for a in sys.argv[1:]] or sorted(homes.iterdir())
    missing = [str(h) for h in habitats if len(sys.argv) > 1 and not (h / "palettes.json").exists()]
    if missing:   # 아무것도 안 보고 통과했다고 하지 않는다
        sys.exit(f"앉을 자리 검사: 볼 장소가 없다: {', '.join(missing)}")
    jobs = []   # 장소와, 횃대가 다른 계절마다 하나
    for h in habitats:
        if (h / "palettes.json").exists():
            rows = by_season(*load(h))
            jobs += [(h, seasons, "" if len(rows) == 1 else " " + "·".join(SEASON_KO[s] for s in seasons), sets, species) for seasons, sets, species in rows]
    with ProcessPoolExecutor(JOBS) as pool:
        done = list(pool.map(check, [h.name + when for h, _, when, _, _ in jobs], [j[3] for j in jobs], [j[4] for j in jobs]))
    for says, _, _ in done:
        print(says)
    bad = sum(n for _, n, _ in done)
    if picture:   # 장소를 여럿 적으면 마지막 것만 그린다
        h = jobs[-1][0]
        draw(h, [(when, "summer" if "summer" in seasons else seasons[0], sets, safe) for (place, seasons, when, sets, _), (_, _, safe) in zip(jobs, done) if place == h], picture)
    print("앉을 자리 검사:", "통과" if not bad else f"기기 {bad}곳에서 빠지거나 별 셋을 못 받는 종이 있다")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
