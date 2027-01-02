"""스토어 스크린샷. 한국어판과 영어판을 따로, 디버그 표시 없이(--ui=0), 알파 없는 24비트 PNG로 찍는다.
화면은 게임을 그대로 찍은 것이다(글씨 덧붙임·기기 틀 없음).

사용법: python3 -I tools/store_shots.py [play|iphone|ipad] [장면 키 …]   → build/store[_iphone|_ipad]/<ko|en>/<번호> <이름>.png
  play    Play 스토어 휴대전화(`07_Play 스토어.md`): 9:16, 1800×3200(짧은 변 1080 이상). 배경 한 칸 7.5화소, 새·UI 한 칸 6화소(정수)라
          이름표·도장·도감 쪽이 깨끗하다. 1dp = 4.375화소(폭 411dp, 흔한 폰과 같다). 안 적으면 이것이다
  iphone  앱스토어의 큰 아이폰(`09_앱스토어.md` '스크린샷'): 1320×2868, 440×956pt. 카메라 자리와 홈 막대 자리를 비운다
  ipad    앱스토어의 13인치 아이패드: 2064×2752, 1032×1376pt
움직임이 다 끝난 뒤를 찍으려고 프레임 대신 게임 시간(--at)으로 찍는다.
"""
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))   # -I 로 돌리면 이 폴더가 빠진다
import godot_run
STORES = {   # 이름: (폭, 높이, 1dp의 화소 수, 위아래로 비울 자리 dp, 결과 폴더)
    "play": (1800, 3200, 4.375, "", "store"),
    "iphone": (1320, 2868, 3.0, "62,34", "store_iphone"),
    "ipad": (2064, 2752, 2.0, "24,20", "store_ipad"),
}
STORE = sys.argv.pop(1) if len(sys.argv) > 1 and sys.argv[1] in STORES else "play"
W, H, DENSITY, SAFE = STORES[STORE][:4]
OUT = ROOT / "build" / STORES[STORE][4]
SAVE = "--save=user://store_save.json"
FOUND = "--found=pica_serica,hypsipetes_amaurotis,parus_cinereus,passer_montanus,streptopelia_orientalis,anas_platyrhynchos,ardea_cinerea,suthora_webbiana,sittiparus_varius,garrulus_glandarius,aegithalos_caudatus"
SEEN = "--seen=pica_serica,hypsipetes_amaurotis,parus_cinereus,streptopelia_orientalis,ardea_cinerea,suthora_webbiana,poecile_palustris,sittiparus_varius,garrulus_glandarius"
# (키, 한국어 이름, 영어 이름, 게임 인자). 순서가 스토어에 올릴 순서다. 다섯 장소와 네 계절이 다 보이게 골랐다: 새는 그 달에 그곳에서 볼 수 있는 것만 쓴다(life.json 'months')
# 새가 앉는 자리는 --seed가 정한다. 새를 앉히는 셈(bird_spawner.gd)이나 횃대를 고치면 자리가 바뀌니 씨앗을 다시 고른다
# 앉은 새는 1.5초 뒤부터 돌아설 수 있어서(bird.gd) 그 전에 찍는다. 그래야 두 언어의 그림이 같다
SCENES = [
    ("binoculars", "쌍안경으로 관찰", "Seen with binoculars",   # 벚꽃 핀 하천 공원의 아래쪽 나뭇가지 (도감 글이 '나무 위'라고 한다)
     ["--tool=binoculars", "--birds=hypsipetes_amaurotis", "--aim_at=0.3", "--at=1.4", "--fresh", SAVE, "--month=4", "--drift=petal", "--hour=10", "--seed=7"]),
    ("camera", "카메라로 찍어 한 쪽 완성", "Camera photo",   # 벼를 벤 늦가을 논
     ["--place=farmland", "--tool=camera", "--lens=0", "--birds=grus_japonensis", "--seen=grus_japonensis", "--shoot_at=0.4", "--at=1.4", "--fresh", SAVE,
      "--month=11", "--drift=none", "--hour=11", "--seed=4"]),
    ("page", "도감 쪽", "Field guide page",
     ["--dex", "--detail=pica_serica", FOUND, SEEN, "--fresh", SAVE, "--month=5", "--at=1.6"]),
    ("plate", "수채 도판", "Watercolour plate",
     ["--dex", "--detail=hypsipetes_amaurotis", "--plate", FOUND, SEEN, "--fresh", SAVE, "--month=5", "--at=1.6"]),
    ("guide", "도감", "Field guide",
     ["--dex", FOUND, SEEN, "--fresh", SAVE, "--month=5", "--at=1.0"]),
    ("here", "지금 오는 새", "Here now",   # 가방과 그 위의 목록. 찾은 새가 있어야 색이 보인다
     ["--bag=1", FOUND, SEEN, "--fresh", SAVE, "--month=5", "--hour=11", "--at=1.0"]),
    ("dusk", "해 질 녘 갯벌", "Mudflats at dusk",   # 칠면초가 분홍으로 물든 늦여름. 마도요가 펄에 서 있고 왜가리가 지나간다
     ["--place=tidal_flat", "--birds=numenius_arquata", "--pass=ardea_cinerea", "--month=8", "--drift=none", "--hour=18.7", "--at=0.8", "--seed=1"]),
    ("night", "눈 온 밤 숲", "Woods on a snowy night",   # 밤에만 오는 새 한 마리 (두 마리는 드물고 앞 장면에 이미 둘이다)
     ["--place=mountain_forest", "--birds=strix_nivicolum", "--month=1", "--drift=snow", "--hour=22", "--at=1.0", "--seed=1"]),
    ("sunrise", "해 뜨는 바다", "Sunrise over the sea",   # 겨울 아침의 갯바위. 수컷이 물에 비친 햇빛 앞에 서 있다
     ["--place=sea", "--birds=histrionicus_histrionicus", "--month=1", "--drift=none", "--hour=5.75", "--at=1.0", "--seed=1"]),
]
if STORE == "play":   # Play 는 여덟 장까지다: 도감 쪽과 수채 도판이 이미 있는 '도감' 자리에 바다를 둔다
    sea = SCENES.pop()
    SCENES = [sea if s[0] == "guide" else s for s in SCENES]
# 화면의 모양이 다르면 같은 씨앗이라도 새가 다른 데 앉을 수 있다: 그 기기에서만 바꾸는 인자. 보기: {"ipad": {"camera": ["--seed=11"]}}
ONLY = {}


def shoot(out: Path, lang: str, args: list[str]) -> list[str]:
    if out.exists():
        out.unlink()
    args = [a.replace("store_save", f"store_{STORE}_{lang}_{out.stem[:2]}") for a in args]   # 여럿을 같이 찍어도 기록이 섞이지 않게
    cmd = ["--rendering-driver", "opengl3", "--audio-driver", "Dummy", "--resolution", f"{W}x{H}", "--position", "0,0", "--",
           f"--capture={out}", f"--density={DENSITY}", "--seed=7", "--sound=0", "--ui=0", "--prewarm", f"--lang={lang}", *args]
    if SAFE:
        cmd.append(f"--safe={SAFE}")
    if not any(a.startswith("--hour=") for a in args):
        cmd.insert(cmd.index("--prewarm"), "--hour=12")
    r = godot_run.run(cmd, timeout=400)
    errors = [l for l in r.stdout.splitlines() if ("ERROR" in l or "SCRIPT ERROR" in l) and "ALSA" not in l and "audio" not in l.lower()]
    if out.exists() and not flatten(out):
        errors.append("ERROR 투명한 화소가 있다")
    return errors


## 두 스토어 모두 알파가 없는 그림만 받는다. 게임 화면은 다 불투명하므로 알파만 떼어 낸다.
def flatten(path: Path) -> bool:
    im = Image.open(path)
    if im.mode == "RGB":
        return True
    im = im.convert("RGBA")
    opaque = im.getchannel("A").getextrema() == (255, 255)
    im.convert("RGB").save(path, optimize=True)
    return opaque


def sheet() -> Path:
    """한눈에 보는 그림: 위 줄 한국어, 아래 줄 영어 (4분의 1 크기). 스토어에는 올리지 않는다."""
    from PIL import ImageDraw, ImageFont
    th_w, th_h, gap, label = W // 4, H // 4, 24, 44
    rows = [(lang, sorted((OUT / lang).glob("*.png"))) for lang in ["ko", "en"]]
    n = max(len(files) for _, files in rows)
    S = Image.new("RGB", (gap + n * (th_w + gap), gap + len(rows) * (th_h + label + gap)), (46, 41, 34))
    d = ImageDraw.Draw(S)
    font = ImageFont.truetype(str(ROOT / "game/assets/fonts/Galmuri11-ksx1001.ttf"), 22)
    for r, (lang, files) in enumerate(rows):
        y = gap + r * (th_h + label + gap)
        for i, f in enumerate(files):
            x = gap + i * (th_w + gap)
            S.paste(Image.open(f).convert("RGB").resize((th_w, th_h), Image.BOX), (x, y))
            d.text((x, y + th_h + 10), f.stem, fill=(246, 241, 230), font=font)
    out = OUT / "00 한눈에.png"
    S.save(out)
    return out


def main() -> int:
    want = set(sys.argv[1:])
    bad = 0
    jobs = []
    for lang in ["ko", "en"]:
        d = OUT / lang
        d.mkdir(parents=True, exist_ok=True)
        names = [f"{i:02d} {ko if lang == 'ko' else en}.png" for i, (_, ko, en, _) in enumerate(SCENES, 1)]
        for old in d.glob("*.png"):   # 순서나 이름이 바뀌기 전에 찍은 것이 한눈에 그림에 섞이지 않게 치운다
            if old.name not in names:
                old.unlink()
        jobs += [(d / name, lang, scene[3] + ONLY.get(STORE, {}).get(scene[0], [])) for name, scene in zip(names, SCENES) if not want or scene[0] in want]
    with ThreadPoolExecutor(godot_run.JOBS) as pool:
        for (out, lang, _), errors in zip(jobs, pool.map(lambda j: shoot(*j), jobs)):
            ok = out.exists() and Image.open(out).size == (W, H) and Image.open(out).mode == "RGB" and out.stat().st_size < 8_000_000
            bad += (not ok) or bool(errors)
            print(("ok  " if ok and not errors else "!!  ") + f"{lang} {out.name} {out.stat().st_size // 1024 if out.exists() else 0}KB", *errors[:2])
    print(f"한눈에: {sheet()}")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
