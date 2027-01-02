#!/usr/bin/env python3
"""들판 자료 넣기: 넘겨받은 폴더(그림, 글)를 게임 자료로 옮긴다.

받는 폴더의 꼴 (있는 것만 옮기니 묶음이 하나 늘 때마다 다시 돌리면 된다):
  그림/birds/<종>_<행동>1.png, 2.png    행동 그림 두 장 (크기와 발 자리가 같다)
  그림/birds/<종>_<행동>_water1.png, 2.png   물 위와 뭍에서 모습이 다른 행동의 물 위 그림
  그림/birds/<종>.png, _fly1, _fly2, _swim   새로 들어오는 종의 그림
  그림/birds/<종>_dive1.png, 2.png      물에서 놀라면 날지 않고 잠수하는 새의 그림 두 장
  그림/birds/<종>-<모습>.png, <종>-<모습>_fly1.png, <종>-<모습>_<행동>1.png …   철마다 모습이 다른 새의 다른 모습 한 벌 (기본 모습에 있는 그림은 다 있어야 한다)
  그림/birds/배치.json                  행동마다 feet, seq, step, water(물 위 그림의 feet) / 새 종은 cells, feet_x, feet_row, fly_feet_row도
                                        dive: {feet} 잠수하는 그림의 발끝 점
                                        looks: {모습: 기본 모습과 다른 발 자리만 feet_x, feet_row, fly_feet_row, acts: {행동: {feet, water: {feet}}}, dive: {feet}}
  그림/plates/<종>.webp                 수채 도판
  그림/<장소>/palettes.json, <벌>/*.png, <벌>/perches.json   계절 배경의 원본 → assets/habitats/<장소>/
                                        (장소는 PLACES의 이름, 하천 공원은 '공원'이어도 된다. 옮긴 뒤 tools/bake_palettes.py로 굽는다)
  그림/ui/*.png                         카메라·도감 화면 그림 → assets/ui/field/
  글/글.json                            종마다 달·시간대·예민함·구별 포인트·단서·행동 글, 새 종의 이름과 도감 글, 빙고 문장
                                        looks: {모습: [그 모습인 달들]}. 행동의 when에는 시간대 이름과 달(1~12)을 섞어 적는다(["dawn", "day", 2, 3, 4])
                                        alone: 혼자 지내는 달들. 그 달에는 같은 종이 둘 오지 않는다
                                        months는 열두 칸이면 하천 공원의 것이다. 장소마다 다르면 장소.json에 적는다
  글/장소.json                          종마다 months: {장소: 열두 달}, add_perches: 그 장소들에 가려고 더하는 횃대
  글/구별할 곳.json                     species: {종: {그림: [[x, y, 화살표가 오는 쪽]]}} 구별 포인트가 있는 칸. 그림은 이름에서 종 뒤에 붙는 말이다("", "_swim", "-eclipse")
                                        marks: {종: {모습: {ko, en}}} 그 모습일 때만 쓰는 구별 포인트

쓰는 곳: game/data/life.json, species.json, dex_ko.json, dex_en.json, bingo.json과 game/assets/birds, plates, ui/field.
행동이 어느 칸(흔한·대표)에 들고 어디서 나오는지는 아래 ACTS에 있다. 이어서 `godot --headless --path game --import`를 돌린다.

사용법: python3 tools/life_import.py "<넘겨받은 폴더>"
"""
import json
import re
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))   # -I 로 돌리면 이 폴더가 빠진다
from bake_palettes import lossy

DATA = ROOT / "game" / "data"
BIRDS = ROOT / "game" / "assets" / "birds"
PLATES = ROOT / "game" / "assets" / "plates"
FIELD = ROOT / "game" / "assets" / "ui" / "field"
HABITATS = ROOT / "game" / "assets" / "habitats"
PLATE_QUALITY = 0.75   # 도판을 앱에 넣을 때의 손실 압축 품질. 무손실이면 앱에 한 장 0.9MB가 들고, 이러면 0.15MB다
HOME = "urban_river_park"
PLACES = {"공원": HOME, HOME: HOME, "mountain_forest": "mountain_forest", "farmland": "farmland", "tidal_flat": "tidal_flat", "sea": "sea"}   # 받는 폴더 이름 → 장소 (core/places.gd)

# 종 → (흔한 행동, 대표 행동, 대표 행동이 나오는 횃대, 나머지 값)
# air: 지나가면서 공중에서 한다 / hover: 한자리에 떠 있다 / circle: 떠 있는 대신 그 자리에서 크게 맴돈다 / drop: 한 바퀴 하는 동안 화면 높이의 몇 배를 떨어진다 / rise: 셋째 칸의 횃대까지 떨어졌다가 처음 높이로 다시 오른다
# places: 대표 행동을 하는 장소 (없으면 어디서나). 새가 오는 곳인데 할 자리가 없으면 적는다. 도감의 빈칸이 하는 곳을 알려 준다 (test_every_act_has_a_spot) / pass: 앉지 않고 지나가기만 하는 비율
# flap_hz: 1초에 날갯짓하는 횟수 (없으면 비행 유형마다 정해진 값) / silent: 날개 소리 없이 난다
# gait: 땅에서 "hop" 뛰거나 "walk" 걷는다 (없으면 20cm보다 작은 새만 뛴다). flap_hz, silent, gait는 species.json에 적는다
ACTS = {
    "pica_serica": ("preen", "hop", ["ground", "grass", "mud", "sand"], {}),
    "hypsipetes_amaurotis": ("crest", "berry", [], {}),
    "parus_cinereus": ("preen", "crack", ["branch", "bench"], {}),
    "passer_montanus": ("peck", "dust", ["ground", "grass"], {}),
    "streptopelia_orientalis": ("preen", "bow", [], {}),
    "corvus_macrorhynchos": ("preen", "wipe", ["lamp", "branch"], {"flap_hz": 4, "places": ["urban_river_park", "mountain_forest", "farmland"]}),   # 바다에는 부리를 닦을 가지가 없다
    "poecile_palustris": ("peck", "cache", ["branch"], {}),
    "anas_platyrhynchos": ("nap", "upend", ["water"], {"places": ["urban_river_park"]}),   # 논밭에는 깊은 물이 없다
    "ardea_cinerea": ("hunch", "strike", ["shallow"], {}),
    "suthora_webbiana": ("fluff", "split", ["reed"], {"places": ["urban_river_park", "farmland"]}),   # 산과 숲에는 갈대와 풀밭이 없다
    "anas_zonorhyncha": ("preen", "flap", ["water"], {"places": ["urban_river_park"]}),
    "ardea_alba": ("preen", "gulp", ["shallow"], {}),
    "falco_tinnunculus": ("preen", "hover", [], {"air": True, "hover": True, "pass": 0.6}),
    "dendrocopos_major": ("climb", "drum", ["trunk"], {}),
    "hirundo_rustica": ("preen", "skim", [], {"air": True, "pass": 0.6, "places": ["urban_river_park"]}),
    "alcedo_atthis": ("bob", "catch", [], {}),
    "larus_crassirostris": ("nap", "skyward", [], {"pass": 0.3, "flap_hz": 3.3}),
    "fulica_atra": ("preen", "weed", ["water"], {}),
    "phalacrocorax_carbo": ("preen", "dry", ["post", "lamp", "rock", "breakwater"], {"flap_hz": 5}),
    "phoenicurus_auroreus": ("bob", "quiver", [], {}),
    "nycticorax_nycticorax": ("hunch", "neck", [], {}),
    "otus_semitorques": ("blink", "turn", ["branch"], {"silent": True}),
    "sittiparus_varius": ("tilt", "husk", ["branch"], {}),
    "emberiza_elegans": ("crest", "seed", ["ground", "grass"], {}),
    "garrulus_glandarius": ("preen", "acorn", ["ground"], {"flap_hz": 6.5, "gait": "hop"}),
    "aegithalos_caudatus": ("hang", "feather", ["branch"], {}),
    "phasianus_colchicus": ("rake", "whirr", ["ground", "grass"], {}),
    "strix_nivicolum": ("stretch", "pellet", ["branch"], {"flap_hz": 4, "silent": True}),
    "anas_crecca": ("sift", "dance", ["water"], {"flap_hz": 9, "places": ["urban_river_park"]}),
    "aythya_ferina": ("nap", "throw", ["water"], {"flap_hz": 8.5}),
    "tachybaptus_ruficollis": ("peer", "sun", ["water"], {"flap_hz": 9}),
    "yungipicus_kizuki": ("tap", "red", ["trunk"], {}),
    "picus_canus": ("hide", "lick", ["trunk"], {}),
    "cyanopica_cyanus": ("tail", "kaki", ["ground", "grass"], {"flap_hz": 8, "gait": "hop"}),
    "turdus_naumanni": ("pause", "toss", ["ground", "grass"], {"flap_hz": 9, "gait": "hop"}),
    "aix_galericulata": ("shake", "sail", ["water"], {"flap_hz": 8.5}),
    "mergus_merganser": ("peer", "salute", ["water"], {"flap_hz": 7}),
    "buteo_japonicus": ("scan", "soar", [], {"air": True, "hover": True, "circle": True, "pass": 0.5, "flap_hz": 3.5}),
    "lanius_bucephalus": ("swing", "impale", ["branch", "bush"], {}),
    "sitta_europaea": ("down", "wedge", ["trunk"], {}),
    "fringilla_montifringilla": ("crest", "elm", ["branch"], {}),
    "bubo_bubo": ("ears", "throat", ["branch", "rock"], {"flap_hz": 3.5, "silent": True}),
    "egretta_garzetta": ("dash", "stir", ["shallow"], {"flap_hz": 4}),
    "motacilla_alba": ("wag", "leap", ["ground", "grass", "mud", "sand"], {}),
    "eophona_migratoria": ("stretch", "maple", ["branch"], {}),
    "oriolus_chinensis": ("sing", "larva", ["branch"], {}),
    "ninox_japonica": ("look", "wing", ["branch"], {"flap_hz": 5.5, "silent": True}),
    "phylloscopus_inornatus": ("flick", "glean", ["branch"], {}),
    "turdus_hortulorum": ("pause", "bundle", ["ground", "grass"], {"flap_hz": 9, "gait": "hop"}),
    "troglodytes_troglodytes": ("perk", "nook", ["rock", "ground"], {"flap_hz": 9, "places": ["mountain_forest"]}),   # 그림에 바위가 있어서 공원의 자전거길에는 어울리지 않는다
    "regulus_regulus": ("flutter", "crown", ["branch", "bush"], {}),
    "periparus_ater": ("crest", "cone", ["branch"], {}),
    "chloris_sinica": ("sing", "dandelion", ["grass"], {"places": ["urban_river_park", "farmland"]}),
    "spinus_spinus": ("threat", "alder", ["branch"], {}),
    "motacilla_grandis": ("wag", "dip", ["shallow"], {}),
    "spodiopsar_cineraceus": ("wipe", "probe", ["ground", "grass"], {"flap_hz": 9}),
    "anser_albifrons": ("graze", "whiffle", [], {"air": True, "drop": 0.25, "pass": 0.4, "flap_hz": 4.5}),
    "anser_serrirostris": ("guard", "chase", [], {"pass": 0.3, "flap_hz": 4.5}),
    "grus_japonensis": ("tuck", "duet", [], {"pass": 0.15, "flap_hz": 3}),
    "antigone_vipio": ("dig", "prance", [], {"pass": 0.15, "flap_hz": 3.3}),
    "aegypius_monachus": ("huddle", "soar", [], {"air": True, "hover": True, "circle": True, "pass": 0.5}),
    "corvus_frugilegus": ("caw", "probe", ["paddy"], {"pass": 0.3, "flap_hz": 4}),
    "alauda_arvensis": ("crouch", "skysong", [], {"air": True, "hover": True, "pass": 0.35, "gait": "walk"}),
    "emberiza_rustica": ("crest", "under", ["ground", "grass", "paddy"], {}),
    "coccothraustes_coccothraustes": ("look", "crush", ["branch", "ground"], {}),
    "turdus_eunomus": ("tilt", "worm", ["grass"], {"flap_hz": 9, "gait": "hop", "places": ["urban_river_park", "farmland"]}),   # 탁 트인 잔디밭에서 하는 행동이다
    "pyrrhula_pyrrhula": ("sing", "bud", ["branch"], {}),
    "dendrocopos_leucotos": ("peel", "roll", ["trunk"], {}),
    "tetrastes_bonasia": ("still", "catkin", ["branch"], {"flap_hz": 9}),
    "astur_gentilis": ("aim", "pluck", ["ground", "paddy"], {"pass": 0.3, "flap_hz": 4.5, "places": ["mountain_forest", "farmland"]}),   # 하천 공원에는 이 새가 앉는 흙이 없다
    "tadorna_tadorna": ("sweep", "pump", [], {"pass": 0.3, "flap_hz": 5}),
    "haematopus_ostralegus": ("pipe", "pry", ["mud"], {"flap_hz": 6.5}),
    "pluvialis_squatarola": ("pause", "rinse", ["shallow"], {"flap_hz": 7.5}),
    "numenius_arquata": ("poke", "crab", [], {"flap_hz": 5.5}),
    "calidris_alpina": ("stitch", "nap", [], {"flap_hz": 9, "gait": "walk"}),
    "saundersilarus_saundersi": ("preen", "swoop", ["mud"], {"air": True, "drop": 0.3, "rise": True, "pass": 0.6, "flap_hz": 3.8}),
    "chroicocephalus_ridibundus": ("call", "paddle", ["mud", "shallow"], {"pass": 0.3, "flap_hz": 3.5}),
    "histrionicus_histrionicus": ("preen", "nod", ["water"], {"flap_hz": 9}),
    "mergus_serrator": ("peer", "curtsy", ["water"], {"flap_hz": 8}),
    "urile_pelagicus": ("preen", "gulp", ["water"], {"flap_hz": 7.5}),
    "gavia_arctica": ("flap", "side", ["water"], {"flap_hz": 7}),
    "larus_vegae": ("salt", "shell", [], {"air": True, "drop": 0.12, "pass": 0.3, "flap_hz": 3, "places": ["sea"]}),   # 갯벌의 펄에서는 조개가 깨지지 않는다
    "monticola_solitarius": ("quiver", "bash", ["rock"], {"flap_hz": 9, "gait": "hop"}),
    "falco_peregrinus": ("scan", "stoop", ["water", "paddy", "mud"], {"air": True, "drop": 0.45, "rise": True, "pass": 0.5, "flap_hz": 5.5}),
    "upupa_epops": ("fan", "flip", ["grass"], {"flap_hz": 7}),
    "thinornis_dubius": ("tremble", "feign", ["shallow"], {"flap_hz": 9, "gait": "walk", "places": ["urban_river_park"]}),   # 그림에 자갈밭이 있어서 논과 펄에는 어울리지 않는다
    "motacilla_cinerea": ("wag", "parachute", [], {"air": True, "drop": 0.2, "pass": 0.35}),
    "tarsiger_cyanurus": ("twitch", "sally", ["branch", "bush", "log", "rock"], {"flap_hz": 9}),
    "turdus_pallidus": ("pause", "rustle", ["ground"], {"flap_hz": 9, "gait": "hop", "places": ["mountain_forest"]}),   # 낙엽이 쌓인 숲 바닥에서 하는 행동이다
    "anthus_hodgsoni": ("wag", "stroll", ["branch"], {"gait": "walk"}),
    "otus_sunia": ("slim", "sing", ["branch"], {"flap_hz": 7, "silent": True}),
    "numenius_madagascariensis": ("guard", "lift", ["mud", "shallow"], {"flap_hz": 5}),
    "limosa_lapponica": ("drill", "worm", ["mud", "shallow"], {"flap_hz": 7}),
    "calidris_tenuirostris": ("jab", "gulp", ["mud", "shallow"], {"flap_hz": 7}),
    "xenus_cinereus": ("scurry", "rinse", ["shallow"], {"flap_hz": 8}),
    "numenius_phaeopus": ("pick", "screw", ["mud"], {"flap_hz": 6, "places": ["tidal_flat"]}),   # 논에는 펄이 없다
    "tringa_nebularia": ("bob", "dash", ["shallow"], {"flap_hz": 6.5}),
    "anarhynchus_mongolus": ("tremble", "lunge", ["mud"], {"flap_hz": 7.5, "gait": "walk"}),
    "larus_canus": ("dab", "bathe", ["water"], {"pass": 0.3, "flap_hz": 3.4}),
    "larus_schistisagus": ("yawn", "ice", ["sand"], {"pass": 0.3, "flap_hz": 3}),
    "synthliboramphus_antiquus": ("peer", "plunge", ["water"], {"flap_hz": 9}),
    "cerorhinca_monocerata": ("shake", "wingdive", ["water"], {"flap_hz": 9}),
    "podiceps_cristatus": ("quill", "sway", ["water"], {"flap_hz": 8}),
    "podiceps_nigricollis": ("nap", "spring", ["water"], {"flap_hz": 9}),
    "calidris_alba": ("skip", "surf", ["sand", "shallow"], {"flap_hz": 9, "gait": "walk"}),
}
# 땅을 헤치거나 두드리고, 땅에 있는 흙과 낙엽, 마른풀, 뽑은 깃털을 함께 그린 행동. 포장된 길(core/perches.gd PAVED)에서는 하지 않는다
SOIL = {"rake", "dust", "toss", "bundle", "probe", "under", "pluck", "tremble", "rustle"}
# 부리로 발 앞의 바닥을 쪼거나 먹이를 바닥에 내리치는 행동. 바위나 방파제 끝처럼 부리 끝이 허공에 뜨는 자리에서는 돌아서서 하고, 그래도 허공이면 하지 않는다 (core/perches.gd LEDGE)
PECKS = {"peck", "crack", "bash", "pick", "dab"}
POSES = ("", "_fly1", "_fly2", "_swim")
WAYS = {"N", "NE", "E", "SE", "S", "SW", "W", "NW"}   # 구별할 곳을 짚는 화살표가 오는 쪽 (ui/pixel_art.gd FROM)


def read(path: Path, empty):
    return json.loads(path.read_text(encoding="utf-8")) if path.exists() else empty


def write(path: Path, data) -> None:
    """한 줄에 하나씩 쓰되, 수만 든 배열과 구별할 곳([x, y, "NE"]), 그런 배열을 묶은 배열은 한 줄로 접는다."""
    text = json.dumps(data, ensure_ascii=False, indent=1)
    text = re.sub(r'\[\s+(\d+),\s+(\d+),\s+("[NESW]{1,2}")\s+\]', r"[\1, \2, \3]", text)
    for item in (r"-?[\d.]+", r"\[[-\d., ]*\]", r'\[\d+, \d+, "[NESW]+"\]'):
        text = re.sub(rf"\[\s+({item}(?:,\s+{item})*)\s+\]", lambda m: "[" + re.sub(r"\s+", " ", m.group(1)) + "]", text)
    path.write_text(text + "\n", encoding="utf-8", newline="\n")


def copy_png(src: Path, to: Path) -> tuple:
    """딸린 정보를 뺀 RGBA PNG로 옮기고 크기를 돌려준다."""
    clean = Image.fromarray(np.array(Image.open(src).convert("RGBA")))
    to.parent.mkdir(parents=True, exist_ok=True)
    clean.save(to, optimize=True)
    return clean.size


def copy_pair(sp: str, act: str, feet: list, art: Path) -> None:
    """행동 그림 두 장을 옮긴다. 크기가 같고 발끝 점이 그림 안에 있어야 한다."""
    files = [art / f"{sp}_{act}{n}.png" for n in (1, 2)]
    missing = [f.name for f in files if not f.exists()]
    if missing:
        raise SystemExit(f"그림이 없다: {', '.join(missing)}")
    sizes = {copy_png(f, BIRDS / f.name) for f in files}
    if len(sizes) != 1:
        raise SystemExit(f"{sp} {act}: 두 장의 크기가 다르다 {sizes}")
    w, h = sizes.pop()
    if not (0 <= feet[0] <= w and 0 <= feet[1] < h):
        raise SystemExit(f"{sp} {act}: 발끝 점 {feet}이 그림({w}×{h}) 밖")


def put_acts(sp: str, entry: dict, given: dict, art: Path) -> None:
    common, special, where, extra = ACTS[sp]
    old = {a["id"]: a for a in entry.get("acts", [])}
    out = []
    for slot, act in (("common", common), ("special", special)):
        a = old.get(act, {"id": act})
        a["slot"] = slot
        a["on"] = where if slot == "special" else []
        for key, acts in (("soil", SOIL), ("pecks", PECKS)):
            a.pop(key, None)
            if act in acts:
                a[key] = True
        for key in ("air", "hover", "circle", "drop", "rise", "places"):
            a.pop(key, None)
            if slot == "special" and extra.get(key):
                a[key] = extra[key]
        g = given.get(act)
        if g:
            copy_pair(sp, act, g["feet"], art)
            if not g["seq"] or any(s[0] not in (0, 1, 2) or s[1] <= 0 for s in g["seq"]):
                raise SystemExit(f"{sp} {act}: seq가 이상하다")
            for key in ("feet", "seq", "step", "water"):
                a.pop(key, None)
                if g.get(key):
                    a[key] = g[key]
            if "water" in a:
                copy_pair(sp, act + "_water", a["water"]["feet"], art)
        out.append(a)
    entry["acts"] = out
    entry.pop("pass", None)
    if extra.get("pass"):
        entry["pass"] = extra["pass"]


def put_dive(sp: str, entry: dict, given: dict, art: Path) -> None:
    """놀라면 잠수하는 새: 그림 두 장과 발끝 점."""
    if given:
        copy_pair(sp, "dive", given["feet"], art)
        entry["dive"] = {"feet": given["feet"]}


def put_looks(sp: str, entry: dict, row: dict, given: dict, art: Path) -> None:
    """철마다 모습이 다른 새: 모습마다 그림 한 벌과 발 자리를 옮긴다. 배치.json에 없는 발 자리는 기본 모습과 같은 것으로 친다."""
    for look, g in given.items():
        name = f"{sp}-{look}"
        to = entry.setdefault("looks", {}).setdefault(look, {"months": []})
        for pose in POSES:
            if (BIRDS / f"{sp}{pose}.png").exists():
                if not (art / f"{name}{pose}.png").exists():
                    raise SystemExit(f"그림이 없다: {name}{pose}.png")
                copy_png(art / f"{name}{pose}.png", BIRDS / f"{name}{pose}.png")
        for key in ("feet_row", "feet_x", "fly_feet_row"):
            to[key] = g.get(key, row[key])
        to["acts"] = {}
        for a in entry["acts"]:
            if "seq" not in a:
                continue
            at = g.get("acts", {}).get(a["id"], {})
            to["acts"][a["id"]] = {"feet": at.get("feet", a["feet"])}
            copy_pair(name, a["id"], to["acts"][a["id"]]["feet"], art)
            if "water" in a:
                to["acts"][a["id"]]["water"] = {"feet": at.get("water", a["water"])["feet"]}
                copy_pair(name, a["id"] + "_water", to["acts"][a["id"]]["water"]["feet"], art)
        if "dive" in entry:
            put_dive(name, to, g.get("dive", entry["dive"]), art)


def put_words(sp: str, entry: dict, w: dict, months_at: dict) -> list:
    """글과 달, 시간대를 옮긴다. 그림이 아직 없는 모습은 달을 적지 않고 그 이름을 돌려준다."""
    waiting = []
    for key in ("active", "wary", "mark", "hint"):
        if key in w:
            entry[key] = w[key]
    if months_at:
        entry["months"] = months_at
    elif "months" in w:
        entry["months"] = {HOME: w["months"]}
    if set(entry["months"]) - set(PLACES.values()) or any(len(m) != 12 for m in entry["months"].values()):
        raise SystemExit(f"{sp}: months는 장소마다 열두 칸이어야 한다 {entry['months']}")
    if w:   # 빈 것은 적지 않는다: when이 없으면 아무 때나, night_on이 없으면 앉던 데 다, alone이 없으면 같은 종이 둘 와도 된다
        for key in ("night_on", "alone"):
            entry.pop(key, None)
            if w.get(key):
                entry[key] = w[key]
        if set(entry.get("alone", [])) - set(range(1, 13)):
            raise SystemExit(f"alone에는 달(1~12)만 적는다 {entry['alone']}")
        for look, months in w.get("looks", {}).items():
            if (BIRDS / f"{sp}-{look}.png").exists():
                entry.setdefault("looks", {}).setdefault(look, {})["months"] = months
            else:
                waiting.append(f"{sp}-{look}")
        worn = [m for look in entry.get("looks", {}).values() for m in look["months"]]
        if len(worn) != len(set(worn)) or set(worn) - set(range(1, 13)):
            raise SystemExit(f"looks의 달이 겹치거나 1~12가 아니다 {worn}")
    for a in entry["acts"]:
        t = w.get("acts", {}).get(a["id"])
        if t:
            a["name"], a["desc"] = t["name"], t["desc"]
            a.pop("when", None)
            if t.get("when"):
                if set(t["when"]) - set(entry["active"]) - set(range(1, 13)):
                    raise SystemExit(f"{a['id']}: when에는 시간대 이름과 달(1~12)만 적는다 {t['when']}")
                a["when"] = t["when"]
    return waiting


def put_points(sp: str, entry: dict, points: dict, marks: dict) -> None:
    """구별 포인트가 있는 칸과, 그 모습일 때만 쓰는 구별 포인트. 앉은 그림과 헤엄 그림마다 있어야 하고, 짚는 칸이 비어 있으면 안 된다."""
    if points:
        pictures = {""} | {f"-{look}" for look in entry.get("looks", {})}
        pictures |= {f"{p}_swim" for p in pictures if (BIRDS / f"{sp}{p}_swim.png").exists()}
        if set(points) != pictures:
            raise SystemExit(f"{sp}: 구별할 곳은 그림마다 적는다 {sorted(set(points) ^ pictures)}")
        for name, spots in points.items():
            seen = np.array(Image.open(BIRDS / f"{sp}{name}.png").convert("RGBA"))[:, :, 3]
            for x, y, way in spots:
                if way not in WAYS or not (0 <= x < seen.shape[1] and 0 <= y < seen.shape[0]) or seen[y, x] == 0:
                    raise SystemExit(f"{sp}{name}: 짚는 칸 {[x, y, way]}이 이상하다 (그림 {seen.shape[1]}×{seen.shape[0]})")
        entry["points"] = points
    for look, says in marks.items():
        entry["looks"][look]["mark"] = says


def species_line(sp: dict) -> str:
    return "  " + json.dumps(sp, ensure_ascii=False)


def main() -> None:
    src = Path(sys.argv[1])
    art = src / "그림" / "birds"
    layout = read(art / "배치.json", {})
    words = read(src / "글" / "글.json", {})
    told = words.get("species", {})
    lives = read(src / "글" / "장소.json", {}).get("species", {})
    where = read(src / "글" / "구별할 곳.json", {})
    species = read(DATA / "species.json", None)
    life = read(DATA / "life.json", {"species": {}})
    dex = {lang: read(DATA / f"dex_{lang}.json", None) for lang in ("ko", "en")}
    known = {s["id"]: s for s in species["species"]}

    added = []
    waiting = []
    for sp in ACTS:
        g, w = layout.get(sp, {}), told.get(sp, {})
        if sp not in known:   # 새로 들어오는 종: 그림, 배치값, 글이 다 있을 때만
            if not (art / f"{sp}.png").exists() or "feet_x" not in g or "base" not in w:
                continue
            b = w["base"]
            row = {"id": sp, **{k: b[k] for k in ("ko", "en", "sci", "length_cm")}, "cells": g["cells"],
                   "season": b["season"], "flight": b["flight"]}
            if "speed" in b:
                row["speed"] = b["speed"]
            if (art / f"{sp}_swim.png").exists():
                row["swims"] = True
            row["perches"] = b["perches"]
            known[sp] = row
            species["species"].append(row)
            added.append(b["ko"])
        for pose in POSES:
            if (art / f"{sp}{pose}.png").exists():
                copy_png(art / f"{sp}{pose}.png", BIRDS / f"{sp}{pose}.png")
        row = known[sp]
        for key in ("cells", "feet_row", "feet_x", "fly_feet_row"):
            if key in g:
                row[key] = g[key]
        for key in ("season", "perches"):
            if w.get("base", {}).get(key):
                row[key] = w["base"][key]
        row["perches"] += [p for p in lives.get(sp, {}).get("add_perches", []) if p not in row["perches"]]
        for key in ("flap_hz", "silent", "gait"):
            if key in ACTS[sp][3]:
                row[key] = ACTS[sp][3][key]
            else:
                row.pop(key, None)
        entry = life["species"].setdefault(sp, {"months": {HOME: [3] * 12}, "active": {"day": 3, "dawn": 2, "evening": 2, "night": 0},
                                                "wary": 0.4, "mark": {"ko": "", "en": ""}, "hint": {"ko": "", "en": ""}})
        put_acts(sp, entry, g.get("acts", {}), art)
        put_dive(sp, entry, g.get("dive", {}), art)
        put_looks(sp, entry, row, g.get("looks", {}), art)
        waiting += put_words(sp, entry, w, lives.get(sp, {}).get("months", {}))
        put_points(sp, entry, where.get("species", {}).get(sp, {}), where.get("marks", {}).get(sp, {}))
        for lang in dex:
            if "dex" in w:
                dex[lang]["species"][sp] = w["dex"][lang]
        plate = src / "그림" / "plates" / f"{sp}.webp"
        if plate.exists():
            shutil.copyfile(plate, PLATES / plate.name)
            lossy(PLATES / plate.name, PLATE_QUALITY)

    head = json.dumps(species["note"], ensure_ascii=False)
    rows = ",\n".join(species_line(s) for s in species["species"])
    (DATA / "species.json").write_text(f'{{\n "note": {head},\n "species": [\n{rows}\n ]\n}}\n', encoding="utf-8", newline="\n")
    life["note"] = ("들판 자료. months: 장소마다, 1~12월에 거기서 만날 만한 정도(0 없음~5 아주 흔함. 적지 않은 장소에는 오지 않는다). active: 시간대마다 움직이는 정도(0 안 보임~3). "
                    "wary: 사람에게 예민한 정도(0~1). mark: 구별 포인트. points: 앉은 그림과 헤엄 그림에서 그것이 있는 칸 [x, y, 화살표가 오는 쪽]. hint: 못 찾았을 때의 단서. pass: 앉지 않고 지나가기만 하는 비율. "
                    "night_on: 밤에 앉는 횃대(없으면 앉던 데 다). alone: 같은 종이 둘 오지 않는 달. "
                    "looks: 철마다 다른 모습(months 그 모습인 달, 발 자리, acts 행동마다의 발끝 점, mark 그 모습일 때만 쓰는 구별 포인트). 그림은 <종>-<모습>.png처럼 따로 있다. "
                    "dive: 물에서 놀라면 날지 않고 잠수하는 새. 그 그림(<종>_dive)의 발끝 점. "
                    "acts: 행동(slot 흔한·대표, on 나오는 횃대(빈 칸은 어디서나), when 하는 시간대와 달(적지 않은 쪽은 아무 때나), places 하는 장소(없으면 어디서나), soil 흙이나 낙엽을 뒤져서 포장된 길에서는 안 함, pecks 바닥을 쪼아서 부리 끝이 횃대 안에 올 때만 함, feet 그림 속 발끝 점, seq [그림 번호, 밀리초, 띄우는 칸], "
                    "step 한 바퀴에 나아가는 칸(0보다 작으면 줄기를 내려간다), water 물 위 그림(<행동>_water)의 발끝 점, air 날면서, hover 떠서, circle 맴돌면서, drop 화면 높이의 몇 배를 떨어지면서, rise 떨어졌다가 다시 오르면서). tools/life_import.py가 쓴다.")
    write(DATA / "life.json", {"note": life["note"], "species": {k: life["species"][k] for k in ACTS if k in life["species"]}})
    for lang, d in dex.items():
        write(DATA / f"dex_{lang}.json", d)
    if "bingo" in words:
        tasks = read(DATA / "bingo.json", {"tasks": {}})["tasks"] | words["bingo"]
        write(DATA / "bingo.json", {"note": "탐조 빙고의 목표 문장 (core/bingo.gd). tools/life_import.py가 쓴다.", "tasks": tasks})
    ui = sorted((src / "그림" / "ui").glob("*.png"))
    for f in ui:
        copy_png(f, FIELD / f.name)
    for name, place in PLACES.items():
        given = src / "그림" / name
        for f in sorted(given.rglob("*")):   # 색 번호 그림(회색 PNG)과 자료는 그대로 옮긴다
            if f.is_file():
                to = HABITATS / place / f.relative_to(given)
                to.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(f, to)
    drawn = sum(1 for e in life["species"].values() for a in e["acts"] if "seq" in a)
    print(f"종 {len(species['species'])}가지(새로 {', '.join(added) or '없음'}), 그림 있는 행동 {drawn}가지, 글 {len(told)}종, 화면 그림 {len(ui)}장")
    if waiting:
        print(f"그림이 아직 없어 넣지 않은 모습: {', '.join(waiting)}")


if __name__ == "__main__":
    main()
