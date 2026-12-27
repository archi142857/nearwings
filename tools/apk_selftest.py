#!/usr/bin/env python3
"""만든 APK(AAB)에 든 게임 파일만으로 자체 시험을 돌린다. tools/build_apk.sh가 끝에 부른다.

Godot는 내보낼 때 그림·글꼴·소리의 원본을 빼고 가져온 파일(.godot/imported)만 넣는다. 원본을 바로 읽는 코드는
저장소에서는 되고 앱에서는 안 되는데, 엔진이 오류를 내지 않는다(0.1.8~0.1.10은 이름표와 도감 글이 비어 나왔다).
tools/check.sh는 저장소의 파일로 돌아서 이런 것을 못 본다.

사용법: python3 tools/apk_selftest.py <apk 또는 aab>
"""
import re
import sys
import tempfile
import zipfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))   # -I 로 돌리면 이 폴더가 빠진다
import godot_run

# 이름: 화면, 1dp 화소 수, 게임 인자 (글자가 든 그림이 언어마다 다르다)
RUNS = {
    "폰 한국어": ("1080x2400", "2.625", ["--lang=ko", "--splash_live"]),
    "바깥 화면 영어": ("904x2316", "2.625", ["--lang=en"]),
}


def extract(package: str, out: Path) -> int:
    """게임 파일(project.binary가 있는 폴더)을 out에 푼다. 결과: 파일 수."""
    with zipfile.ZipFile(package) as z:
        root = next(n for n in z.namelist() if n.endswith("assets/project.binary")).removesuffix("project.binary")
        names = [n for n in z.namelist() if n.startswith(root) and not n.endswith("/")]
        for n in names:
            p = out / n.removeprefix(root)
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_bytes(z.read(n))
    return len(names)


def selftest(name: str) -> tuple[bool, list[str]]:
    size, density, extra = RUNS[name]
    r = godot_run.run(["--rendering-driver", "opengl3", "--audio-driver", "Dummy", "--resolution", size, "--", f"--density={density}",
                       "--seed=7", "--prewarm", "--hour=12", "--fresh", f"--save=user://apk_selftest_{size}.json", *extra, "--ads", "--selftest"])
    lines = [s for s in r.stdout.splitlines() if "자체 시험" in s or (re.match("ERROR|SCRIPT ERROR", s) and not re.search("alsa|audio", s, re.I))]
    return len(lines) == 1 and "자체 시험 통과" in lines[0], lines


def main() -> None:
    with tempfile.TemporaryDirectory(prefix="nearwings_apk_") as tmp:
        count = extract(sys.argv[1], Path(tmp))
        godot_run.use_game(Path(tmp))
        with ThreadPoolExecutor(godot_run.JOBS) as pool:
            results = dict(zip(RUNS, pool.map(selftest, RUNS)))
    for name, (_, lines) in results.items():
        print(f"[앱 파일 {count}개, {name}] " + " / ".join(lines[:6] or ["시험이 끝나지 않았다"]))
    if not all(ok for ok, _ in results.values()):
        sys.exit("앱 파일로 돌린 자체 시험 실패")


if __name__ == "__main__":
    main()
