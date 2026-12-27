#!/usr/bin/env bash
# GitHub의 맥에 깔린 Xcode 가운데 가장 새 정식판을 고른다. 앱스토어는 Xcode 26 이상으로 지은 것만 받는다.
# 남이 만든 액션(setup-xcode)을 쓰지 않으려고 여기서 고른다: 나중에 서명 열쇠를 쓰는 작업도 이 스크립트를 부른다.
set -euo pipefail
xcode="$(python3 -I - <<'PY'
import glob, re
found = []
for path in glob.glob("/Applications/Xcode_*.app"):
    m = re.fullmatch(r"/Applications/Xcode_(\d+(?:\.\d+)*)\.app", path)   # 베타와 RC는 이름에 다른 글이 붙어 빠진다
    if m:
        found.append((tuple(int(x) for x in m.group(1).split(".")), path))
print(max(found)[1] if found else "")
PY
)"
if [[ -n "$xcode" ]]; then sudo xcode-select -s "$xcode"; fi
xcodebuild -version
major="$(xcodebuild -version | sed -nE '1s/^Xcode ([0-9]+).*/\1/p')"
if (( ${major:-0} < 26 )); then echo "::error::Xcode 26 이상이 있어야 한다 (지금 ${major:-모름})"; exit 1; fi
