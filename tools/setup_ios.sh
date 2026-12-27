#!/usr/bin/env bash
# 맥에서 아이폰 판의 Xcode 프로젝트를 만드는 데 필요한 것을 받는다: Godot 편집기(맥)와 아이폰 템플릿 ios.zip. 여러 번 돌려도 된다.
# 템플릿은 1.3GB 묶음에서 그 파일 하나만 받고(tools/rangezip.py), 둘 다 공식 릴리스의 것인지 맞춰 본다.
# 받은 자리는 GODOT와 IOS_TEMPLATE로 알려 준다 (GitHub Actions에서는 $GITHUB_ENV에 적어 다음 단계가 읽는다).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
source "$ROOT/tools/env.sh"
REL="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable"
EDITOR_SHA512=38aa16e5bba2083941fc5b3e54be0089bd4cc35e32415f5b9fd9a8a6a7b9818255d44532ea8ef94b5aef56c4b407c2d634fa4f657e4ebe681ebbf59b7bac69ca   # 릴리스의 SHA512-SUMS.txt
TEMPLATE_SHA256=fd3280d10dc75356dded006f6f8813f40a5aebd32d128592b781256d8ffbdff4   # 묶음(SHA512-SUMS.txt의 export_templates.tpz)에서 꺼낸 templates/ios.zip
DIR="$NEARWINGS_TOOLS/ios"
APP="$DIR/Godot.app/Contents/MacOS/Godot"
mkdir -p "$DIR"
if [[ ! -x "$APP" ]]; then
  echo "== Godot ${GODOT_VERSION} 받는 중"
  curl -sSL --fail --retry 3 -o "$DIR/godot.zip" "$REL/Godot_v${GODOT_VERSION}-stable_macos.universal.zip"
  echo "$EDITOR_SHA512  $DIR/godot.zip" | shasum -a 512 -c -
  ditto -x -k "$DIR/godot.zip" "$DIR"
  rm "$DIR/godot.zip"
fi
if [[ ! -f "$DIR/templates/ios.zip" ]]; then
  echo "== 아이폰 템플릿 받는 중 (묶음에서 그 파일만)"
  py "$ROOT/tools/rangezip.py" "$REL/Godot_v${GODOT_VERSION}-stable_export_templates.tpz" "$DIR" templates/ios.zip
fi
echo "$TEMPLATE_SHA256  $DIR/templates/ios.zip" | shasum -a 256 -c -
"$APP" --version
{ echo "GODOT=$APP"; echo "IOS_TEMPLATE=$DIR/templates/ios.zip"; } | tee -a "${GITHUB_ENV:-/dev/null}"
