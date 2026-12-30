#!/usr/bin/env python3
"""아이폰 판의 Xcode 프로젝트를 만든다. 서명하지 않고, 앱으로 짓지도 않는다(그것은 맥의 xcodebuild다. tools/ios_look.py).

게임 폴더의 사본에 아이폰 내보내기 설정을 적고 Godot로 내보낸다. 이 설정을 game/export_presets.cfg에 같이 두지 않는 것은,
거기 있으면 안드로이드만 만드는 PC의 Godot도 아이폰 템플릿을 찾기 때문이다. 윈도우와 맥에서 된다(4분쯤).
사진첩 저장과 공유 창을 맡는 부품(ios/nearwings_ios.m)은 맥에서만 지을 수 있다. 윈도우에서 만든 프로젝트에는 그것이 빠진다.

사용법: python3 -I tools/ios_project.py <결과 폴더> [빌드 번호] [--plain] [--release]
        --plain: 맥에서도 부품을 뺀다 (부품이 지어지지 않을 때 나머지를 보려고)
        --release: 앱스토어에 올릴 판 (tools/ios_release.sh). 안 적으면 시뮬레이터에서 볼 디버그 판이다
환경 변수: GODOT(편집기), IOS_TEMPLATE(공식 내보내기 템플릿 묶음에 든 templates/ios.zip)
"""
import os
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))   # -I 로 돌리면 이 폴더가 빠진다
import godot_run
import ios_look

APP = "com.nearwings.app"
TEAM = "0000000000"        # 서명할 때 맥이 진짜 팀으로 바꾼다. 비워 두면 Godot가 내보내지 않는다
ICON = ROOT / "art" / "splash" / "icon_b_paper_1x.png"   # 아이콘 B, 128칸
PAPER = (0.9372549, 0.9019608, 0.8235294)                # project.godot의 boot_splash/bg_color
FIRST_PT = 192             # 켜지는 첫 장면의 원 지름 (안드로이드의 시스템 스플래시와 같다, core/splash_plan.gd)
FILES = "ios"              # 게임 사본 안에서 아이폰에만 쓰는 것을 두는 곳. 그림은 게임 묶음에 넣지 않는다
PART = "nearwings_ios"     # 아이폰 부품 (ios/nearwings_ios.m)
MIN_IOS = "15.0"           # Godot가 내보내는 프로젝트와 같게
PHOTOS = {                 # 사진첩에 처음 저장할 때 iOS가 허락을 물으며 보여 주는 이유
    "en": "NearWings uses this to save photos you take in the game to your photo library. It cannot see your other photos.",
    "ko": "게임에서 찍은 사진을 사진첩에 저장할 때 써요. 사진첩에 있는 다른 사진은 볼 수 없어요.",
}
UNUSED = ("NSCameraUsageDescription", "NSMicrophoneUsageDescription", "NSPhotoLibraryUsageDescription")   # Godot가 빈 글로 넣는 것

PRESET = """[preset.0]

name="iOS"
platform="iOS"
runnable=true
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter="*.json,*.txt"
exclude_filter="tests/*,{files}/*.png,assets/licenses/*_android.json"
export_path=""

[preset.0.options]

custom_template/debug="{template}"
custom_template/release="{template}"
architectures/arm64=true
application/app_store_team_id="{team}"
application/bundle_identifier="{app}"
application/short_version="{version}"
application/version="{build}"
application/targeted_device_family=2
application/export_project_only=true
icons/icon_1024x1024="res://{files}/icon_1024.png"
storyboard/image_scale_mode=1
storyboard/custom_image@2x="res://{files}/launch@2x.png"
storyboard/custom_image@3x="res://{files}/launch@3x.png"
storyboard/use_custom_bg_color=true
storyboard/custom_bg_color=Color({paper}, 1)
"""


def pictures(out: Path) -> None:
    """앱 아이콘(한 칸 8화소)과, 앱이 켜지는 동안 iOS가 보여 주는 그림(게임의 첫 장면과 같은 원)을 만든다."""
    out.mkdir(parents=True, exist_ok=True)
    icon = Image.open(ICON).convert("RGB")
    icon.resize((1024, 1024), Image.Resampling.NEAREST).save(out / "icon_1024.png")   # 앱스토어는 투명한 칸이 없는 것만 받는다
    fine = 8
    big = np.asarray(icon.resize((icon.width * fine, icon.height * fine), Image.Resampling.NEAREST)).astype(np.uint8)
    n = big.shape[0]
    y, x = np.mgrid[0:n, 0:n] + 0.5
    round_ = (np.hypot(x - n / 2, y - n / 2) <= n / 2).astype(np.uint8) * 255
    first = Image.fromarray(np.dstack([big, round_]), "RGBA")
    for scale in (2, 3):
        size = FIRST_PT * scale
        first.resize((size, size), Image.Resampling.BOX).save(out / f"launch@{scale}x.png")


def part(out: Path) -> None:
    """아이폰 부품을 xcframework(기기 arm64, 시뮬레이터 arm64와 x86_64)로 짓고, 게임이 읽을 .gdextension을 곁에 적는다."""
    source = ROOT / "ios" / f"{PART}.m"
    with tempfile.TemporaryDirectory(prefix="nearwings_part_") as tmp:
        libs = []
        for sdk, suffix, archs in (("iphoneos", "", ["arm64"]), ("iphonesimulator", "-simulator", ["arm64", "x86_64"])):
            folder = Path(tmp) / sdk
            folder.mkdir()
            objects = []
            for arch in archs:
                objects.append(str(folder / f"{arch}.o"))
                run("xcrun", "--sdk", sdk, "clang", "-x", "objective-c", "-fobjc-arc", "-fmodules", "-Os", "-Wall", "-Werror",
                    "-target", f"{arch}-apple-ios{MIN_IOS}{suffix}", "-c", str(source), "-o", objects[-1])
            lib = folder / f"lib{PART}.a"
            run("xcrun", "libtool", "-static", "-o", str(lib), *objects)
            libs += ["-library", str(lib)]
        run("xcodebuild", "-create-xcframework", *libs, "-output", str(out / f"{PART}.xcframework"))
    (out / f"{PART}.gdextension").write_text(f"""[configuration]

entry_symbol = "{PART}_init"
compatibility_minimum = "4.7"

[libraries]

ios.debug = "res://{FILES}/{PART}.xcframework"
ios.release = "res://{FILES}/{PART}.xcframework"
""", encoding="utf-8")


def run(*cmd: str) -> None:
    done = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
    if done.returncode:
        sys.exit(f"{cmd[0]} 실패\n{done.stdout[-4000:]}")


def korean(game: Path) -> None:
    """한국어 자리를 알린다: 앱 이름이 한국어로도 나오고, 설정 앱에서 이 앱의 언어를 고를 수 있다. 게임 글은 전과 같이 core/texts.gd가 정한다."""
    (game / FILES / "ko.po").write_text('msgid ""\nmsgstr ""\n"Language: ko\\n"\n"Content-Type: text/plain; charset=UTF-8\\n"\n', encoding="utf-8")
    with (game / "project.godot").open("a", encoding="utf-8") as f:
        f.write(f'\n[internationalization]\n\nlocale/translations=PackedStringArray("res://{FILES}/ko.po")\n')


def tidy(out: Path) -> None:
    """내보낸 앱 정보에서 쓰지 않는 허락(카메라, 마이크, 사진첩 읽기)을 빼고, 사진첩에 더하는 이유를 두 언어로 적는다.
    프로젝트의 언어 목록에 한국어도 넣는다(Godot는 영어만 적는다)."""
    app = out / "nearwings"
    info_path = app / "nearwings-Info.plist"
    info = plistlib.loads(info_path.read_bytes())
    for key in UNUSED:
        info.pop(key, None)
    info["NSPhotoLibraryAddUsageDescription"] = PHOTOS["en"]
    info_path.write_bytes(plistlib.dumps(info, sort_keys=False))
    for lang, words in PHOTOS.items():
        strings = app / f"{lang}.lproj" / "InfoPlist.strings"
        kept = [s for s in strings.read_text(encoding="utf-8").splitlines() if not s.startswith(UNUSED)]
        strings.write_text("\n".join([*kept, f'NSPhotoLibraryAddUsageDescription = "{words}";']) + "\n", encoding="utf-8")
    project = out / "nearwings.xcodeproj" / "project.pbxproj"
    text, n = re.subn(r"(knownRegions = \(\n)(\s*)", r"\1\2ko,\n\2", project.read_text(encoding="utf-8"), count=1)
    if n != 1:
        sys.exit("프로젝트의 언어 목록을 찾지 못했다 (Godot의 아이폰 템플릿이 달라졌다)")
    project.write_text(text, encoding="utf-8")


def godot(game: Path, *args: str) -> tuple[int, str]:
    """끝난 번호와 기록."""
    done = subprocess.run([godot_run.godot_path(), "--headless", "--path", str(game), *args],
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding="utf-8", errors="replace")
    return done.returncode, done.stdout


def main() -> None:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    plain = "--plain" in sys.argv
    kind = "release" if "--release" in sys.argv else "debug"
    out = Path(args[0]).resolve()
    build = args[1] if len(args) > 1 else "1"
    template = Path(os.environ["IOS_TEMPLATE"]).resolve()
    if not template.is_file():
        sys.exit(f"아이폰 템플릿이 없다: {template}")
    out.mkdir(parents=True, exist_ok=True)
    if any(out.iterdir()):
        sys.exit(f"빈 폴더를 준다: {out}")
    with tempfile.TemporaryDirectory(prefix="nearwings_ios_", ignore_cleanup_errors=True) as tmp:
        game = Path(tmp) / "game"
        shutil.copytree(ROOT / "game", game, ignore=shutil.ignore_patterns(".godot", "tests", "export_presets.cfg"))
        pictures(game / FILES)
        korean(game)
        if sys.platform == "darwin" and not plain:
            part(game / FILES)
        else:
            print("아이폰 부품을 빼고 만든다" + ("" if plain else " (맥에서만 지을 수 있다)"))
        (game / "export_presets.cfg").write_text(PRESET.format(
            files=FILES, template=template.as_posix(), team=TEAM, app=APP, build=build,
            version=(ROOT / "VERSION").read_text(encoding="utf-8").strip(), paper=", ".join(map(str, PAPER))), encoding="utf-8")
        godot(game, "--import")   # 처음 들일 때는 아직 모르는 클래스가 있어 오류 줄이 나오고, 다 들인 뒤 편집기가 닫히다 멈추기도 한다. 결과는 내보낼 때 본다
        code, log = godot(game, f"--export-{kind}", "iOS", str(out / "nearwings.xcodeproj"))
    ours = re.compile(rf"\(macos\..*{PART}\.gdextension|(dynamic library not found|Error loading extension): 'res://{FILES}/{PART}\.gdextension'")   # 부품은 아이폰용뿐이라 맥의 편집기는 늘 이렇게 적는다
    bad = list(dict.fromkeys(s.strip() for s in log.splitlines() if re.match(r"\s*(ERROR|SCRIPT ERROR)", s) and not ours.search(s)))
    broken = [s for s in bad if re.search(r"SCRIPT ERROR|Parse Error|Failed to load|Failed loading|Error importing|Cannot open file", s)]
    if code or broken or not (out / "nearwings.xcodeproj" / "project.pbxproj").is_file() or not (out / "nearwings.pck").is_file():
        sys.exit(f"Xcode 프로젝트를 제대로 만들지 못했다 (Godot {code})\n" + "\n".join((broken or bad)[:10] or log.splitlines()[-10:]))
    tidy(out)
    print(f"Xcode 프로젝트: {out / 'nearwings.xcodeproj'}")
    if bad:
        print("\n".join("  " + s for s in bad[:20]))
        ios_look.tell("warning", "Godot가 적은 오류 줄 (프로젝트는 나왔다)\n" + "\n".join(bad[:20]))


if __name__ == "__main__":
    ios_look.guarded(main)
