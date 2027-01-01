#!/usr/bin/env python3
"""기기 크기별 화면 캡처. 사용자 화면에 띄우지 않고 찍는다(tools/godot_run.py).

결과: build/shots/<기기>.png 와 한눈에 보는 build/shots/sheet.png
사용법: python3 tools/screenshots.py [기기 이름 ...] [-- 게임 인자 ...]
"""
import math
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))   # -I 로 돌리면 이 폴더가 빠진다
import godot_run
OUT = ROOT / "build" / "shots"

# 이름, 너비, 높이, 1dp 화소 수
DEVICES = [
    ("phone_1080x2400", 1080, 2400, 2.625),   # 갤럭시 A·S FHD+ (기준 폰: 한 칸 5화소)
    ("phone_1080x2340", 1080, 2340, 2.625),   # 갤럭시 S 19.5:9 (한 칸 4.88화소)
    ("iphone_1179x2556", 1179, 2556, 3.0),    # 아이폰 (한 칸 5.33화소)
    ("flip_1080x2640", 1080, 2640, 2.625),    # 갤럭시 Z 플립 (22:9)
    ("fold_2160x2400", 2160, 2400, 2.625),    # 폴더블 펼침 세로
    ("fold_2400x2160", 2400, 2160, 2.625),    # 폴더블 펼침 가로
    ("tablet_1600x2560", 1600, 2560, 2.0),    # 태블릿 세로
    ("tablet_2560x1600", 2560, 1600, 2.0),    # 태블릿 가로
    ("split_1080x1150", 1080, 1150, 2.625),   # 창 나누기 (화면 절반)
    ("cover_904x2316", 904, 2316, 2.625),     # 폴더블 바깥 화면 (좁은 화면: 가방을 줄인다)
]


# 장면 말고 다른 화면도 찍어 본다: 이름, 기기, 게임 인자
FOUND = "--found=pica_serica,parus_cinereus,anas_platyrhynchos,ardea_cinerea,passer_montanus"   # '사진'
SEEN = "--seen=parus_cinereus,hypsipetes_amaurotis,ardea_cinerea,suthora_webbiana"                  # '관찰'
VARIANTS = [
    # 도감: 칸마다 '관찰'·'사진' 작은 도장, 도감 쪽(도감 글, 큰 도장, 날짜·횟수). 박새·왜가리는 둘 다 있어 한 쪽 완성.
    # 도감 쪽은 펼친 뒤 0.35·0.55초에 새 도장을 찍는다(--fresh라 모두 새 도장). 그림판에 붙인 수채 도판, 영어 화면
    ("dex_phone", "phone_1080x2400", ["--dex", FOUND, SEEN, "--save=user://shot_save.json"]),
    ("dex_fold_land", "fold_2400x2160", ["--dex", FOUND, SEEN, "--save=user://shot_save.json"]),
    ("detail_phone", "phone_1080x2400", ["--dex", "--detail=pica_serica", FOUND, SEEN, "--save=user://shot_save.json"]),
    ("detail_done_phone", "phone_1080x2400", ["--dex", "--detail=parus_cinereus", FOUND, SEEN, "--save=user://shot_save.json"]),
    ("detail_seen_cover", "cover_904x2316", ["--dex", "--detail=suthora_webbiana", FOUND, SEEN, "--save=user://shot_save.json"]),
    ("plate_phone", "phone_1080x2400", ["--dex", "--detail=hypsipetes_amaurotis", "--plate", FOUND, SEEN, "--save=user://shot_save.json"]),
    ("plate_cover", "cover_904x2316", ["--dex", "--detail=pica_serica", "--plate", FOUND, SEEN, "--save=user://shot_save.json"]),
    ("plate_fold", "fold_2160x2400", ["--dex", "--detail=parus_cinereus", "--plate", FOUND, SEEN, "--save=user://shot_save.json"]),
    ("plate_tablet_land", "tablet_2560x1600", ["--dex", "--detail=ardea_cinerea", "--plate", FOUND, SEEN, "--save=user://shot_save.json"]),
    ("plate_en_phone", "phone_1080x2400", ["--lang=en", "--dex", "--detail=suthora_webbiana", "--plate", FOUND, SEEN, "--save=user://shot_save.json"]),
    ("dex_en_phone", "phone_1080x2400", ["--lang=en", "--dex", FOUND, SEEN, "--save=user://shot_save.json"]),
    ("detail_en_phone", "phone_1080x2400", ["--lang=en", "--dex", "--detail=parus_cinereus", FOUND, SEEN, "--save=user://shot_save.json"]),
    # 쌍안경: 장면 2배, 두 원 시야(4px 칸 네 단 테두리), 겨눈 곳 고리, 알아본 새의 이름표('새로 찾았다!', 관찰 도장)
    ("binoculars_phone", "phone_1080x2400", ["--tool=binoculars", "--aim", "--fresh", "--save=user://shot_save.json"]),
    ("binoculars_look_phone", "phone_1080x2400", ["--tool=binoculars", SEEN]),   # 테두리 검사용 (첫 안내가 없는 화면)
    ("binoculars_hint_phone", "phone_1080x2400", ["--tool=binoculars", "--fresh", "--save=user://shot_save.json"]),
    ("binoculars_fold", "fold_2160x2400", ["--tool=binoculars", "--aim", "--fresh", "--save=user://shot_save.json"]),
    ("binoculars_tablet_land", "tablet_2560x1600", ["--tool=binoculars", "--aim", "--fresh", "--save=user://shot_save.json"]),
    ("binoculars_en_phone", "phone_1080x2400", ["--lang=en", "--tool=binoculars", "--aim", "--fresh", "--save=user://shot_save.json"]),
    ("binoculars_en_cover", "cover_904x2316", ["--lang=en", "--tool=binoculars", "--birds=suthora_webbiana", "--aim", "--fresh", "--save=user://shot_save.json"]),
    # 카메라를 든 화면 (뷰파인더·셔터), 찍은 뒤 이름표('새로 찾았다!', 사진 도장. 관찰이 있던 새는 '한 쪽 완성!')
    ("camera_phone", "phone_1080x2400", ["--tool=camera"]),
    # 밤에는 괄호, 고리, 가방 화살표를 밝은 색으로 그린다
    ("camera_night_phone", "phone_1080x2400", ["--tool=camera", "--hour=22"]),
    ("binoculars_night_phone", "phone_1080x2400", ["--tool=binoculars", "--hour=22"]),
    ("shoot_phone", "phone_1080x2400", ["--tool=camera", "--shoot", "--fresh", "--save=user://shot_save.json"]),
    ("shoot_done_phone", "phone_1080x2400", ["--tool=camera", "--birds=pica_serica", "--seen=pica_serica", "--shoot_at=0.5", "--at=1.4", "--fresh", "--save=user://shot_save.json"]),
    # 찍은 사진(인화지): 사진, 이름표, 별 셋, 도장. 폰, 폴더블 가로, 태블릿 가로, 영어
    ("print_phone", "phone_1080x2400", ["--tool=camera", "--birds=pica_serica", "--act=preen", "--shoot_at=1.2", "--at=3.4", "--save=user://shot_save.json"]),
    ("print_fold_land", "fold_2400x2160", ["--tool=camera", "--birds=ardea_cinerea", "--act=strike", "--shoot_at=1.2", "--at=3.4", "--save=user://shot_save.json"]),
    ("print_tablet_land", "tablet_2560x1600", ["--tool=camera", "--birds=anas_platyrhynchos", "--act=upend", "--shoot_at=1.2", "--at=3.4", "--save=user://shot_save.json"]),
    ("print_en_phone", "phone_1080x2400", ["--lang=en", "--tool=camera", "--birds=passer_montanus", "--act=dust", "--shoot_at=1.2", "--at=3.4", "--save=user://shot_save.json"]),
    # 못 찾은 새의 단서 쪽, 목표 쪽(탐조 빙고, 표지 색, 스티커)
    ("clue_phone", "phone_1080x2400", ["--dex", "--detail=ardea_cinerea", "--save=user://shot_save.json"]),
    ("clue_en_phone", "phone_1080x2400", ["--lang=en", "--dex", "--detail=ardea_cinerea", "--save=user://shot_save.json"]),
    ("goals_phone", "phone_1080x2400", ["--dex=goals", FOUND, SEEN, "--save=user://shot_save.json"]),
    ("goals_en_phone", "phone_1080x2400", ["--lang=en", "--dex=goals", FOUND, SEEN, "--save=user://shot_save.json"]),
    ("goals_tablet_land", "tablet_2560x1600", ["--dex=goals", FOUND, SEEN, "--save=user://shot_save.json"]),
    # 관찰 일지: 오늘 낮에 만난 새와 새로 찾은 새의 동그라미, 아직 아무것도 안 적힌 것
    ("diary_phone", "phone_1080x2400", ["--dex=diary", FOUND, SEEN, "--save=user://shot_save.json"]),
    ("diary_en_cover", "cover_904x2316", ["--lang=en", "--dex=diary", FOUND, SEEN, "--save=user://shot_save.json"]),
    ("diary_empty_phone", "phone_1080x2400", ["--dex=diary", "--save=user://shot_save.json"]),
    # 계절: 봄 벚꽃, 가을 낙엽, 겨울 눈
    ("spring_phone", "phone_1080x2400", ["--month=4", "--drift=petal"]),
    ("autumn_phone", "phone_1080x2400", ["--month=10", "--drift=leaf", "--hour=17"]),
    ("winter_phone", "phone_1080x2400", ["--month=1", "--drift=snow", "--hour=9"]),
    ("winter_night_fold", "fold_2160x2400", ["--month=1", "--hour=22"]),
    ("autumn_tablet_land", "tablet_2560x1600", ["--month=10", "--drift=leaf"]),
    # 날개 그림: 한 마리는 앉아 있고 한 마리는 지나간다
    ("fly_phone", "phone_1080x2400", ["--birds=parus_cinereus", "--pass=anas_platyrhynchos", "--at=0.3"]),
    ("fly_tablet_land", "tablet_2560x1600", ["--birds=pica_serica", "--pass=ardea_cinerea", "--at=0.3"]),
    # 가방 메뉴: 미는 중(25·50·75%), 다 연 것 (폰은 디자인 화면과 화소까지 같아야 한다), 넓은 화면은 도구가 한 줄,
    # 좁은 화면(폴더블 바깥 화면)은 가방을 줄인다
    ("bag_s25_phone", "phone_1080x2400", ["--bag=0.25"]),
    ("bag_half_phone", "phone_1080x2400", ["--bag=0.5"]),
    ("bag_s75_phone", "phone_1080x2400", ["--bag=0.75"]),
    ("bag_phone", "phone_1080x2400", ["--bag=1"]),
    ("bag_cover", "cover_904x2316", ["--bag=1"]),
    ("bag_fold", "fold_2160x2400", ["--bag=1"]),
    ("bag_fold_land", "fold_2400x2160", ["--bag=1"]),
    ("bag_tablet", "tablet_1600x2560", ["--bag=1"]),
    ("bag_tablet_land", "tablet_2560x1600", ["--bag=1"]),
    ("bag_night_phone", "phone_1080x2400", ["--bag=1", "--hour=23"]),
    ("bag_en_phone", "phone_1080x2400", ["--lang=en", "--bag=1"]),
    # 가방 위의 '지금 오는 새' 목록(다른 시간대를 고른 것, 두 단으로 줄어드는 좁은 화면, 옆에 자리가 많은 화면, 나눈 창)과 공원 이름표
    ("here_phone", "phone_1080x2400", ["--bag=1", "--month=12", "--here=evening", FOUND, SEEN]),
    ("here_night_phone", "phone_1080x2400", ["--bag=1", "--month=12", "--hour=22", FOUND, SEEN]),
    ("here_turning_phone", "phone_1080x2400", ["--bag=1", "--month=12", "--here_slid=0.45", FOUND, SEEN]),   # 쪽을 넘기는 도중: 새 칸만 움직인다
    ("here_en_cover", "cover_904x2316", ["--lang=en", "--bag=1", "--month=5", "--hour=19", FOUND, SEEN]),
    ("here_fold_land", "fold_2400x2160", ["--bag=1", "--month=5", FOUND, SEEN]),
    ("here_tablet_land", "tablet_2560x1600", ["--bag=1", "--month=10", FOUND, SEEN]),
    ("here_split", "split_1080x1150", ["--bag=1", "--month=10", FOUND, SEEN]),
    ("label_phone", "phone_1080x2400", ["--label", "--month=12", "--hour=17"]),
    ("label_en_cover", "cover_904x2316", ["--lang=en", "--label", "--month=9", "--hour=18.5"]),
    # 산과 숲: 낮과 밤, 넓은 화면, 가을과 겨울, 그곳의 목록과 이름표
    ("forest_phone", "phone_1080x2400", ["--place=mountain_forest"]),
    ("forest_night_phone", "phone_1080x2400", ["--place=mountain_forest", "--hour=22"]),
    ("forest_fold", "fold_2160x2400", ["--place=mountain_forest", "--month=4", "--drift=petal"]),
    ("forest_tablet_land", "tablet_2560x1600", ["--place=mountain_forest", "--month=10", "--drift=leaf"]),
    ("forest_winter_cover", "cover_904x2316", ["--place=mountain_forest", "--month=1", "--drift=snow", "--hour=9"]),
    ("forest_here_phone", "phone_1080x2400", ["--place=mountain_forest", "--bag=1", "--month=12", FOUND, SEEN]),
    ("forest_here_en_cover", "cover_904x2316", ["--place=mountain_forest", "--lang=en", "--bag=1", "--month=5", "--hour=22", FOUND, SEEN]),
    ("forest_label_phone", "phone_1080x2400", ["--place=mountain_forest", "--label", "--month=12", "--hour=17"]),
    # 논밭: 철마다 논이 다르다(물을 댄 봄, 벼가 선 여름, 벤 가을, 눈이 남은 겨울). 밤, 그곳의 목록과 이름표
    ("farm_phone", "phone_1080x2400", ["--place=farmland"]),
    ("farm_spring_tablet_land", "tablet_2560x1600", ["--place=farmland", "--month=4", "--hour=18.5"]),
    ("farm_autumn_fold", "fold_2160x2400", ["--place=farmland", "--month=10"]),
    ("farm_winter_cover", "cover_904x2316", ["--place=farmland", "--month=1", "--drift=snow", "--hour=9"]),
    ("farm_night_phone", "phone_1080x2400", ["--place=farmland", "--month=10", "--hour=22"]),
    ("farm_here_phone", "phone_1080x2400", ["--place=farmland", "--bag=1", "--month=12", FOUND, SEEN]),
    ("farm_here_en_cover", "cover_904x2316", ["--place=farmland", "--lang=en", "--bag=1", "--month=5", "--hour=22", FOUND, SEEN]),
    ("farm_label_phone", "phone_1080x2400", ["--place=farmland", "--label", "--month=12", "--hour=17"]),
    # 갯벌: 칠면초가 철마다 다르다(어린 싹의 봄, 자란 여름, 진홍색 가을, 줄기만 남은 겨울). 밤, 그곳의 목록과 이름표
    ("mud_phone", "phone_1080x2400", ["--place=tidal_flat"]),
    ("mud_spring_tablet_land", "tablet_2560x1600", ["--place=tidal_flat", "--month=4", "--hour=18.5"]),
    ("mud_autumn_fold", "fold_2160x2400", ["--place=tidal_flat", "--month=10"]),
    ("mud_winter_cover", "cover_904x2316", ["--place=tidal_flat", "--month=1", "--drift=snow", "--hour=9"]),
    ("mud_night_phone", "phone_1080x2400", ["--place=tidal_flat", "--month=10", "--hour=22"]),
    ("mud_here_phone", "phone_1080x2400", ["--place=tidal_flat", "--bag=1", "--month=12", FOUND, SEEN]),
    ("mud_here_en_cover", "cover_904x2316", ["--place=tidal_flat", "--lang=en", "--bag=1", "--month=5", "--hour=22", FOUND, SEEN]),
    ("mud_label_phone", "phone_1080x2400", ["--place=tidal_flat", "--label", "--month=12", "--hour=17"]),
    # 바다: 해당화와 해국, 바위 밑의 해조류가 철마다 다르다. 봄은 해가 물에서 뜨는 새벽. 밤, 그곳의 목록과 이름표
    ("sea_phone", "phone_1080x2400", ["--place=sea"]),
    ("sea_spring_tablet_land", "tablet_2560x1600", ["--place=sea", "--month=4", "--hour=6"]),
    ("sea_autumn_fold", "fold_2160x2400", ["--place=sea", "--month=10"]),
    ("sea_winter_cover", "cover_904x2316", ["--place=sea", "--month=1", "--drift=snow", "--hour=9"]),
    ("sea_night_phone", "phone_1080x2400", ["--place=sea", "--month=10", "--hour=22"]),
    ("sea_here_phone", "phone_1080x2400", ["--place=sea", "--bag=1", "--month=12", FOUND, SEEN]),
    ("sea_here_en_cover", "cover_904x2316", ["--place=sea", "--lang=en", "--bag=1", "--month=5", "--hour=22", FOUND, SEEN]),
    ("sea_label_phone", "phone_1080x2400", ["--place=sea", "--label", "--month=12", "--hour=17"]),
    # 설정: 가방 위 톱니를 눌러 여는 쪽(소리 크기, 진동, 링크), 출처와 라이선스. 시험용 표시(fps, 설정 버튼)는 --ui=1일 때만
    ("settings_phone", "phone_1080x2400", ["--bag=1", "--settings", "--prefs=music:0.6,ambience:0"]),
    ("settings_en_cover", "cover_904x2316", ["--lang=en", "--bag=1", "--settings", "--prefs=sfx:0,haptics:false,debug:true"]),
    ("settings_fold_land", "fold_2400x2160", ["--bag=1", "--settings"]),
    ("settings_split", "split_1080x1150", ["--bag=1", "--settings"]),
    ("credits_phone", "phone_1080x2400", ["--bag=1", "--settings=credits"]),
    ("credits_en_cover", "cover_904x2316", ["--lang=en", "--bag=1", "--settings=credits"]),
    ("debug_phone", "phone_1080x2400", ["--bag=1", "--ui=1"]),
    # 시간대: 기본 캡처는 정오(--hour=12)에 멈춰 찍고, 새벽·해 질 녘·밤은 따로 찍는다
    ("dawn_phone", "phone_1080x2400", ["--hour=5.75"]),
    ("dusk_phone", "phone_1080x2400", ["--hour=18.5"]),
    ("night_phone", "phone_1080x2400", ["--hour=23"]),
    ("night_tablet_land", "tablet_2560x1600", ["--hour=23"]),
    # 로딩 화면 (--splash=<초>에 멈춤): 첫 장면은 시스템 스플래시와, 이름이 뜬 마지막 장면은 디자인 화면과 견준다
    ("splash_first_phone", "phone_1080x2400", ["--splash=0"]),
    ("splash_reveal_phone", "phone_1080x2400", ["--splash=0.1"]),
    ("splash_move_phone", "phone_1080x2400", ["--splash=0.25"]),
    ("splash_ko_phone", "phone_1080x2400", ["--splash=0.6", "--lang=ko"]),
    ("splash_en_phone", "phone_1080x2400", ["--splash=0.6", "--lang=en"]),
    ("splash_ko_qhd", "qhd_1440x3120", ["--splash=0.6", "--lang=ko"]),
    ("splash_ko_cover", "cover_904x2316", ["--splash=0.6", "--lang=ko"]),
    ("splash_ko_fold", "fold_2160x2400", ["--splash=0.6", "--lang=ko"]),
    ("splash_ko_tablet_land", "tablet_2560x1600", ["--splash=0.6", "--lang=ko"]),
]
# 위에서 찍은 사진이 든 저장 파일로 여는 화면 (위를 다 찍은 뒤에 찍는다): 사진 쪽, 크게 보기
AFTER = [
    ("photos_phone", "phone_1080x2400", ["--dex", "--detail=pica_serica", "--photos", "--save=user://shot_print_phone.json"]),
    ("photos_fold_land", "fold_2400x2160", ["--dex", "--detail=ardea_cinerea", "--photos", "--save=user://shot_print_fold_land.json"]),
    ("photos_en_phone", "phone_1080x2400", ["--lang=en", "--dex", "--detail=passer_montanus", "--photos", "--save=user://shot_print_en_phone.json"]),
    ("goals_photo_phone", "phone_1080x2400", ["--dex=goals", "--save=user://shot_print_phone.json"]),   # 채운 칸에 남은 사진
    ("view_phone", "phone_1080x2400", ["--dex", "--detail=pica_serica", "--photos=common", "--save=user://shot_print_phone.json"]),
    ("view_tablet_land", "tablet_2560x1600", ["--dex", "--detail=anas_platyrhynchos", "--photos=special", "--save=user://shot_print_tablet_land.json"]),
]
# 로딩 화면 캡처에만 쓰는 기기 (기기별 게임 화면 목록에는 넣지 않는다)
EXTRA_DEVICES = [("qhd_1440x3120", 1440, 3120, 3.5)]


def capture(name, w, h, dens, extra, scene_args=("--prewarm", "--hour=12")):
    out = OUT / f"{name}.png"
    if out.exists():
        out.unlink()
    # 여럿을 같이 찍어도 도감 기록이 섞이지 않게 저장 파일을 따로 쓰고, 지난번 기록이 남지 않게 빈 도감에서 시작한다
    # (저장 파일을 안 적은 화면도 마찬가지다. 가방 속 도감에 스티커가 붙어 나오면 안 된다)
    raw = [*scene_args, *extra]
    if not any(a.startswith("--save=") for a in raw):
        raw.append("--save=user://shot_save.json")
    if "--save=user://shot_save.json" in raw and "--fresh" not in raw:
        raw.append("--fresh")
    # 계절은 여름에 세우고 흩날리는 것은 없앤다. 찍는 날에 따라 그림이 달라지면 견줄 수 없다
    for key, value in (("--month=", "7"), ("--drift=", "none")):
        if not any(a.startswith(key) for a in raw):
            raw.append(key + value)
    args = [a.replace("shot_save", f"shot_{name}") for a in raw]
    r = godot_run.run(["--rendering-driver", "opengl3", "--audio-driver", "Dummy", "--resolution", f"{w}x{h}", "--position", "0,0", "--",
                       f"--capture={out}", f"--density={dens}", "--seed=7", "--frames=40", "--sound=0", "--lang=ko", *args])
    errors = [l for l in r.stdout.splitlines() if ("ERROR" in l or "SCRIPT ERROR" in l) and "ALSA" not in l and "audio" not in l.lower()]
    ok = out.exists() and Image.open(out).size == (w, h)
    return ok, errors


HABITAT = ROOT / "game/assets/habitats/urban_river_park"
SET_LABEL = {"portrait": "세로형", "square": "정사각형", "landscape": "가로형"}


def scene_for(w, h):
    """게임과 같은 규칙으로 고른 배경 벌과 그 장면 크기 (layout.gd choose_set)."""
    sizes = {s: Image.open(HABITAT / s / "index.png").size for s in SET_LABEL if (HABITAT / s / "index.png").exists()}
    name = min(sizes, key=lambda s: abs(math.log((w / h) / (sizes[s][0] / sizes[s][1]))))
    return name, sizes[name]


def color_check():
    """기준 폰(한 칸 5화소, 세로형 240칸 가운데 216칸이 보임) 캡처의 배경 색이 구운 그림과 같은지 본다.
    색 공간 실수(어둡게·진하게 나오는 것)를 잡으려는 검사다. 새가 가린 점이 있을 수 있어 12점 중 9점 이상이면 통과."""
    shot = Image.open(OUT / "phone_1080x2400.png").convert("RGB")
    name, scene = scene_for(1080, 2400)
    ref = Image.open(HABITAT / name / "baked_summer_day.png").convert("RGB")
    px = max(1080 / scene[0], 2400 / scene[1])
    off = (round((scene[0] - 1080 / px) / 2), round((scene[1] - 2400 / px) / 2))   # 양쪽을 똑같이 자른 만큼
    # 화면 요소(가운데 뷰파인더, 아래 안내·셔터)를 피한 배경 점들
    cells = [(150, 70), (200, 100), (195, 160), (30, 190), (150, 255), (200, 255),
             (60, 280), (110, 300), (200, 310), (40, 345), (150, 350), (200, 375)]
    good = 0
    for cx, cy in cells:
        a = shot.getpixel((cx * 5 + 2, cy * 5 + 2))
        b = ref.getpixel((cx + off[0], cy + off[1]))
        good += max(abs(a[i] - b[i]) for i in range(3)) <= 3
    need = len(cells) - 3   # 새가 가린 점이 몇 개 있을 수 있다
    print(f"{'ok ' if good >= need else '!! '} 배경 색 확인: {good}/{len(cells)}점이 구운 그림과 같다")
    return good >= need


def bag_check():
    """폰에서 다 연 가방이 디자인 세션 화면(art/bag/bag_f4.png: 디자인 원본과 배치값으로 그린 가방 속 화면)과
    화소까지 같은지 본다. 도감은 디자인 화면의 초록 야장 대신 키트 그림을 넣었으니 가방 자리(위에서 1160화소부터)에서
    도감 자리만 빼고 견준다. 바닥은 디자인 화면을 만든 뒤 벌마다 새로 그려서 ground_check가 따로 본다."""
    shot = np.array(Image.open(OUT / "bag_phone.png").convert("RGB")).astype(int)
    ref = np.array(Image.open(ROOT / "art/bag/bag_f4.png").convert("RGB")).astype(int)
    diff = np.abs(shot - ref).max(-1) > 2
    mask = np.zeros_like(diff)
    mask[1160:2400, 25:1055] = True
    mask[1495:1990, 140:460] = False   # 도감 그림·그림자·이름표 (디자인 화면의 야장과 키트 그림 둘 다)
    bad = int((diff & mask).sum())
    ok = bad == 0
    print(f"{'ok ' if ok else '!! '} 가방 확인: 폰에서 연 가방이 디자인 화면과 {'같다' if ok else f'{bad}화소 다르다'} (도감 자리 빼고)")
    return ok


def bino_frame_check():
    """쌍안경 시야 테두리가 디자인 원본(art/binoculars/frame_phone_1080x2400_cells.png, 4px 칸 알파)과 같은지:
    원본에서 다 어두운 칸(알파 255)은 캡처에서 #1d1a16, 시야 안 칸(알파 0)은 #1d1a16이 아니어야 한다.
    가방 윗단·화살표(아래 160화소)와 고리, 배율과 도구 바꾸기 단추, '도구 넣기' 이름표는 빼고 본다(binoculars_look_phone: 겨누지 않은 화면)."""
    shot = np.array(Image.open(OUT / "binoculars_look_phone.png").convert("RGB")).astype(int)
    ref = np.array(Image.open(ROOT / "art/binoculars/frame_phone_1080x2400_cells.png").convert("RGBA"))[:, :, 3].astype(int)
    centre = shot[2::4, 2::4][: ref.shape[0], : ref.shape[1]]
    dark = np.all(centre == (0x1D, 0x1A, 0x16), axis=-1)
    use = np.ones_like(dark)
    use[(2400 - 160) // 4:] = False
    use[1200 // 4 - 12:1200 // 4 + 12, 540 // 4 - 12:540 // 4 + 12] = False   # 고리
    use[2080 // 4:2200 // 4, 780 // 4:930 // 4] = False                            # 도구 바꾸기 단추
    use[2080 // 4:2200 // 4, 150 // 4:300 // 4] = False                            # 배율 단추
    use[8:26, 12:72] = False                                                       # '도구 넣기' 이름표
    bad_dark = int(((ref == 255) & ~dark & use).sum())
    bad_in = int(((ref == 0) & dark & use).sum())
    ok = bad_dark == 0 and bad_in == 0
    print(f"{'ok ' if ok else '!! '} 쌍안경 테두리: 디자인 원본과 " + ("칸까지 같다" if ok else f"다르다 (어두워야 할 칸 {bad_dark}, 밝아야 할 칸 {bad_in})"))
    return ok


def ground_check():
    """폰에서 다 연 가방 위 바닥이 배치값(art/bag/design_layout.json 'focus_pull', 'bag_shadow_on_ground')대로인지 본다.
    구운 바닥(ground_summer_day.png)을 5화소 칸으로 키워 가우스 3.6화소로 흐리고 칸마다 평균 → 세 채널 평균 쪽으로 채도 18% 빼기 →
    16% 어둡게 → 가방 모양을 9화소 최댓값 거르기로 넓혀 16화소로 흐린 그림자(세기 0.28)를 곱한 것과 견준다.
    톱니 이름표와 '지금 오는 새' 종이가 놓이는 자리는 뺀다. 앱에는 손실 압축으로 넣어서(bake_palettes.py) 칸마다 색이 조금씩 다르다:
    스무 칸씩 평균 낸 차이는 2.5까지, 한 화소의 차이는 16까지 같다고 본다(종이가 톱니 옆까지 올라오면 위에 남는 바닥이 여덟 줄뿐이라
    압축 차이가 덜 지워진다: 바르게 그려도 2.0). 채도, 어둡기, 그림자, 흐림, 자리를 하나라도 틀리면 둘 가운데 하나를 넘는다(3.4부터)."""
    sys.path.insert(0, str(ROOT / "tools"))
    from bake_palettes import blur_cells
    from scipy import ndimage as ndi
    shot = np.array(Image.open(OUT / "bag_phone.png").convert("RGB")).astype(float)
    name, scene = scene_for(1080, 2400)
    g = np.array(Image.open(HABITAT / name / "ground_summer_day.png").convert("RGB"))
    x0 = (scene[0] - 216) // 2
    cells = blur_cells(g)[:480, x0:x0 + 216].astype(float)
    cells = cells + (cells.mean(-1, keepdims=True) - cells) * 0.18
    want = np.repeat(np.repeat(cells * 0.84, 5, 0), 5, 1)              # 2400 × 1080
    mask = np.zeros((2400 + 200, 1080 + 200))
    mask[100 + 1160:100 + 2400, 100 + 25:100 + 1055] = 1.0             # 가방 (화면 아래 끝까지)
    shadow = ndi.gaussian_filter(ndi.maximum_filter(mask, size=9), 16.0, mode="constant")[100:100 + 2400, 100:100 + 1080]
    want = want * (1.0 - 0.28 * shadow[..., None])
    look = np.zeros((2400, 1080), bool)                                # 가방 위 바닥과 가방 양옆 바닥
    look[:1160] = True
    look[1160:, :25] = True
    look[1160:, 1055:] = True
    look[:125, 940:1040] = False                                       # 톱니 이름표
    look[128:1160, 40:1045] = False                                    # 목록과 그 그림자 (새가 많으면 톱니 바로 아래까지 올라온다)
    look[40:1160, 40:935] = False                                      # 새가 더 많으면 종이가 좁아지며 톱니 옆까지 올라온다
    d = np.where(look[..., None], shot - want, 0.0)
    area = ndi.uniform_filter(look.astype(float), 100)
    near = look & (area > 0.2)
    mean = max(float(np.abs(ndi.uniform_filter(d[..., c], 100)[near] / area[near]).max()) for c in range(3))
    top = float(np.abs(d).max())
    ok = mean <= 2.5 and top <= 16.0
    print(f"{'ok ' if ok else '!! '} 바닥 확인: 다 연 가방 위 바닥이 배치값대로 흐리고 어둡다 (스무 칸 평균 {mean:.1f}, 한 화소 {top:.0f}까지 다름)")
    return ok


def splash_check():
    """로딩 화면: 폰(1080×2400, 2.625배)에서 이름까지 뜬 장면이 디자인 마지막 화면(art/splash/design/final_ko·en.png)과
    화소까지 같은지, 첫 장면이 디자인의 시스템 스플래시 화면(first.png)과 같은 자리·크기인지 본다.
    시스템은 그림을 부드럽게 늘리고 게임은 칸 경계만 섞어서 화소는 조금 다르니 3화소 흐린 뒤 평균 차이로 본다."""
    from PIL import ImageFilter
    ok = True
    for lang in ("ko", "en"):
        shot = np.array(Image.open(OUT / f"splash_{lang}_phone.png").convert("RGB")).astype(int)
        ref = np.array(Image.open(ROOT / f"art/splash/design/final_{lang}.png").convert("RGB")).astype(int)
        bad = int((np.abs(shot - ref).max(-1) > 0).sum())
        ok &= bad == 0
        print(f"{'ok ' if bad == 0 else '!! '} 로딩 화면 마지막({lang}): 디자인 화면과 {'같다' if bad == 0 else f'{bad}화소 다르다'}")
    blur = lambda path: np.array(Image.open(path).convert("RGB").filter(ImageFilter.GaussianBlur(3))).astype(float)
    d = np.abs(blur(OUT / "splash_first_phone.png") - blur(ROOT / "art/splash/design/first.png"))
    first_ok = d.mean() < 0.5 and d.max() < 40
    ok &= first_ok
    print(f"{'ok ' if first_ok else '!! '} 로딩 화면 첫 장면: 시스템 스플래시 화면과 평균 {d.mean():.2f}, 가장 큰 차이 {d.max():.0f} (흐린 뒤)")
    return ok


def sprite_color_check():
    """도감 상세(까치를 크게 그린 화면)에 까치 그림의 색이 그대로 다 나오는지 본다.
    셰이더에서 그림 색을 두 번 곱하는 실수(어두워짐)를 잡으려는 검사다."""
    shot = Image.open(OUT / "detail_phone.png").convert("RGB")
    have = set(shot.get_flattened_data())
    sprite = Image.open(ROOT / "game/assets/birds/pica_serica.png").convert("RGBA")
    want = {p[:3] for p in sprite.get_flattened_data() if p[3] == 255}
    missing = [c for c in want if c not in have]
    ok = not missing
    print(f"{'ok ' if ok else '!! '} 새 그림 색 확인: 까치 색 {len(want) - len(missing)}/{len(want)}개가 그대로 나온다")
    return ok


def sheet(names, labels=None):
    ims = [(n, Image.open(OUT / f"{n}.png").convert("RGB")) for n in names if (OUT / f"{n}.png").exists()]
    H = 640
    thumbs = [(n, im.resize((max(1, round(im.width * H / im.height)), H), Image.LANCZOS)) for n, im in ims]
    W = sum(t.width for _, t in thumbs) + 20 * (len(thumbs) + 1)
    S = Image.new("RGB", (W, H + 60), (46, 41, 34))
    d = ImageDraw.Draw(S)
    font = ImageFont.truetype(str(ROOT / "game/assets/fonts/Galmuri11-ksx1001.ttf"), 15)   # 한글 이름이 보이게
    x = 20
    for n, t in thumbs:
        S.paste(t, (x, 20))
        d.text((x, H + 22), (labels or {}).get(n, n), fill=(246, 241, 230), font=font)
        x += t.width + 20
    S.save(OUT / "sheet.png")


def main():
    args = sys.argv[1:]
    extra = []
    if "--" in args:
        i = args.index("--")
        args, extra = args[:i], args[i + 1:]
    OUT.mkdir(parents=True, exist_ok=True)
    chosen = [d for d in DEVICES if not args or d[0] in args]
    failed = 0
    jobs = [(name, f"{w}x{h} @{dens}", (name, w, h, dens, extra)) for name, w, h, dens in chosen]
    if not args:
        size = {d[0]: d[1:] for d in DEVICES + EXTRA_DEVICES}
        for name, dev, vargs in VARIANTS:
            w, h, dens = size[dev]
            hour = [] if any(a.startswith("--hour=") for a in vargs) else ["--hour=12"]
            jobs.append((name, f"({dev})", (name, w, h, dens, extra, ("--prewarm", *hour, *vargs))))
    after = [] if args else [(name, f"({dev})", (name, *size[dev], extra, ("--hour=12", *vargs))) for name, dev, vargs in AFTER]
    with ThreadPoolExecutor(godot_run.JOBS) as pool:
        for batch in (jobs, after):
            for (name, what, _), (ok, errors) in zip(batch, pool.map(lambda j: capture(*j[2]), batch)):
                print(f"{'ok ' if ok and not errors else '!! '} {name} {what}" + (f"  오류 {len(errors)}건: {errors[0]}" if errors else ""), flush=True)
                failed += (not ok) or bool(errors)
    names = [j[0] for j in jobs + after]
    if not extra and any(d[0] == "phone_1080x2400" for d in chosen):
        failed += not color_check()
    if not args and not extra:
        failed += not splash_check()
        failed += not sprite_color_check()
        failed += not bag_check()
        failed += not ground_check()
        failed += not bino_frame_check()
    size = {d[0]: d[1:3] for d in DEVICES + EXTRA_DEVICES}
    dev_of = {v[0]: v[1] for v in VARIANTS + AFTER}
    labels = {}
    for n in names:
        w, h = size[dev_of.get(n, n)]
        labels[n] = f"{n} · {SET_LABEL[scene_for(w, h)[0]]}"
    sheet(names, labels)
    print(f"화면 캡처: {OUT}/sheet.png")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
