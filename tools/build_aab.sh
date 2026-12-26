#!/usr/bin/env bash
# 스토어용 AAB(릴리스, 서명 없음) 만들기 → build/nearwings-<버전>-<번호>-unsigned.aab
# 사용법: tools/build_aab.sh [커밋]   안 적으면 HEAD. 커밋하지 않은 변경은 들어가지 않는다.
# Gradle 빌드라 tools/setup_gradle.sh를 먼저 돌린다. 버전 번호(versionCode)는 build_apk.sh와 같다(2026-01-01부터 지난 분).
# 업로드 키는 읽지 않는다. 서명은 키를 가진 사람이 따로 한다(docs/development.md '스토어용 AAB').
# 커밋을 $GRADLE_DIR/work에 풀어 거기서 만든다. 저장소와 Godot 편집기 설정을 건드리지 않고, 윈도우에서도 경로에 한글이 없다.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
source "$ROOT/tools/env.sh"
cd "$ROOT"
[[ -f "$GRADLE_DIR/bundletool.jar" && -f "$SYMBOLS/arm64-v8a/libgodot_android.so.sym" ]] || { echo "tools/setup_gradle.sh를 먼저 돌린다"; exit 1; }
COMMIT="$(git rev-parse --short "${1:-HEAD}^{commit}")"
(cd "$GRADLE_DIR" && rm -rf work && mkdir -p work/src work/tmp)
WORK="$GRADLE_DIR/work"
mkdir -p build
git -c core.autocrlf=false archive "$COMMIT" | tar -x -C "$WORK/src"
VERSION="$(cat "$WORK/src/VERSION")"
CODE=$(( ($(date -u +%s) - 1767225600) / 60 ))
NAME="nearwings-${VERSION}-${CODE}-unsigned.aab"
echo "== $COMMIT → $NAME"

# 내보내기 설정: Gradle 빌드, AAB, 서명 안 함, 버전, 시스템 스플래시 바탕색(#EFE6D2, APK는 tools/splash_theme.py로 같은 값을 박는다)
CFG="$WORK/src/game/export_presets.cfg"
sed -i -E "s/^version\/code=.*/version\/code=${CODE}/; s/^version\/name=.*/version\/name=\"${VERSION}\"/; s/^gradle_build\/use_gradle_build=.*/gradle_build\/use_gradle_build=true/; s/^package\/signed=.*/package\/signed=false/" "$CFG"
sed -i "/^\[preset.0.options\]/a gradle_build/export_format=1\ngradle_build/custom_theme_attributes={\n\"[splash]android:windowSplashScreenBackground\": \"#EFE6D2\"\n}" "$CFG"

# Godot는 이 폴더의 설정과 빌드 템플릿으로 돌린다 (윈도우는 APPDATA, 리눅스는 XDG_*)
JAVA="$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")"
cat > "$GODOT_HOME/editor_settings-${GODOT_VERSION%.*}.tres" <<TRES
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$(native "$JAVA")"
export/android/android_sdk_path = "$(native "$GRADLE_SDK")"
TRES
CONFIG="$(native "$(dirname "$GODOT_HOME")")"
godot() {
  env APPDATA="$CONFIG" XDG_CONFIG_HOME="$CONFIG" XDG_DATA_HOME="$CONFIG" \
    TMP="$(native "$WORK/tmp")" TEMP="$(native "$WORK/tmp")" TMPDIR="$(native "$WORK/tmp")" \
    GRADLE_USER_HOME="$(native "$GRADLE_DIR/gradle-home")" ANDROID_USER_HOME="$(native "$GRADLE_DIR/android-home")" \
    "$GODOT" --headless --path "$(native "$WORK/src/game")" "$@"
}
# 처음 가져온 뒤 Godot가 끝나면서 죽을 때가 있어(가져오기는 다 된 뒤다) 그때는 한 번 더 돌려 확인한다
godot --import >"$ROOT/build/aab_import.log" 2>&1 || godot --import >>"$ROOT/build/aab_import.log" 2>&1 \
  || { echo "가져오기가 끝나지 않았다 (build/aab_import.log)"; exit 1; }
godot --install-android-build-template --export-release "Android" "$(native "$WORK/$NAME")" >"$ROOT/build/aab_export.log" 2>&1 || true
grep -E "ERROR|error:|FAILURE|BUILD |What went wrong" -A3 "$ROOT/build/aab_export.log" | head -40 || true
[[ -f "$WORK/$NAME" ]] || { echo "AAB를 만들지 못했다 (build/aab_export.log)"; exit 1; }
py "$ROOT/tools/aab_symbols.py" "$WORK/$NAME" "$SYMBOLS"
mv "$WORK/$NAME" "build/$NAME"
py "$ROOT/tools/aab_check.py" "build/$NAME"
py "$ROOT/tools/apk_selftest.py" "build/$NAME"   # 내보낼 때 빠진 파일이 없는지
(cd "$GRADLE_DIR" && rm -rf work)
ls -la "build/$NAME"
sha256sum "build/$NAME"
