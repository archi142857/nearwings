#!/usr/bin/env python3
"""소리 넣기: 사운드 세션이 넘긴 폴더를 game/assets/audio/로 옮기고 가져오기 설정을 맞춘다.

넘겨받는 폴더(사용자 컴퓨터 `멀티 세션용 공유 폴더\\사운드\\<월일 주제>\\`)에는 게임용 파일(`게임용/`)과
소리마다의 값(`sounds.json`: 버스, 무작위 음높이와 음량, 루프와 박자, 섞는 규칙, 출처)이 들어 있다.

- `게임용/`의 파일을 그대로 옮긴다. sounds.json의 목록과 하나라도 다르면 멈춘다.
- sounds.json도 옮긴다. 게임은 이 값을 읽어서 소리를 튼다(core/sound_bank.gd).
- Ogg의 가져오기 설정(loop, loop_offset, bpm, beat_count, bar_beats)을 sounds.json 값으로 쓴다. WAV는 Godot 기본(QOA 압축).
- 목록에서 빠진 옛 파일은 이름만 알려 준다(지우지 않는다).
이어서 `godot --headless --path game --import`를 돌린다(tools/check.sh가 맨 처음에 한다).

사용법: python3 tools/sound_import.py "<넘겨받은 폴더>"
"""
import json
import re
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "game" / "assets" / "audio"
HEAD = '[remap]\n\nimporter="oggvorbisstr"\ntype="AudioStreamOggVorbis"\n\n'


def ogg_params(sound: dict) -> str:
    values = {
        "loop": str(bool(sound["loop"])).lower(),
        "loop_offset": sound.get("loop_offset", 0),
        "bpm": sound.get("bpm", 0),
        "beat_count": sound.get("beat_count", 0),
        "bar_beats": sound.get("bar_beats", 4),
    }
    return "[params]\n\n" + "".join(f"{k}={v}\n" for k, v in values.items())


def main() -> None:
    src = Path(sys.argv[1])
    text = (src / "sounds.json").read_text(encoding="utf-8")
    sounds = json.loads(text)["sounds"]
    files = {f: s for s in sounds for f in s["files"]}
    have = {p.relative_to(src / "게임용").as_posix() for p in (src / "게임용").rglob("*") if p.is_file()}
    if have != set(files):
        raise SystemExit(f"파일과 sounds.json이 다르다: {sorted(have ^ set(files))}")
    for f, sound in files.items():
        to = OUT / f
        to.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(src / "게임용" / f, to)
        if f.endswith(".ogg"):
            imp = to.with_name(to.name + ".import")
            head = re.split(r"(?m)^\[params\]", imp.read_text(encoding="utf-8"))[0] if imp.exists() else HEAD
            imp.write_text(head + ogg_params(sound), encoding="utf-8", newline="\n")
    (OUT / "sounds.json").write_text(text, encoding="utf-8", newline="\n")
    print(f"소리 {len(sounds)}가지, 파일 {len(files)}개를 {OUT.relative_to(ROOT).as_posix()}로 옮겼다")
    old = sorted(p.relative_to(OUT).as_posix() for p in OUT.rglob("*")
                 if p.suffix in (".ogg", ".wav") and p.relative_to(OUT).as_posix() not in files)
    if old:
        print("목록에 없는 옛 파일: " + ", ".join(old))


if __name__ == "__main__":
    main()
