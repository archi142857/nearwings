#!/usr/bin/env bash
# 스토어용 AAB(릴리스, 업로드 키 서명) 만들기 → build/nearwings-<버전>-<번호>.aab
# Gradle 빌드라 tools/setup_gradle.sh를 먼저 돌린다. 버전 번호(versionCode)는 build_apk.sh와 같다(2026-01-01부터 지난 분).
# 업로드 키는 저장소 밖에 둔다: $NEARWINGS_KEYS/upload.properties(storeFile, keyAlias, storePassword)와 키 파일.
# 기본 NEARWINGS_KEYS는 작업 공간 /home/claude/keys. 사용자 컴퓨터에는 NearWings\서명 키\에 있다.
# Godot 빌드 템플릿(game/android/)은 저장소에 넣지 않고 빌드할 때마다 새로 깐다.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
source "$ROOT/tools/env.sh"
cd "$ROOT"
KEYS="${NEARWINGS_KEYS:-$(dirname "$NEARWINGS_TOOLS")/keys}"
PROPS="$KEYS/upload.properties"
[[ -f "$PROPS" ]] || { echo "업로드 키 설정이 없다: $PROPS (사용자 컴퓨터 NearWings\\서명 키\\)"; exit 1; }
prop() { grep -E "^$1=" "$PROPS" | head -1 | cut -d= -f2- | tr -d '\r'; }
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$KEYS/$(prop storeFile)"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER="$(prop keyAlias)"
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$(prop storePassword)"
[[ -x "$GRADLE_SDK/cmdline-tools/latest/bin/sdkmanager" ]] || { echo "tools/setup_gradle.sh를 먼저 돌린다"; exit 1; }

VERSION="$(cat VERSION)"
CODE=$(( ($(date -u +%s) - 1767225600) / 60 ))
OUT="$ROOT/build/nearwings-${VERSION}-${CODE}.aab"
mkdir -p build
SETTINGS="$HOME/.config/godot/editor_settings-${GODOT_VERSION%.*}.tres"
cp game/export_presets.cfg build/.export_presets.bak
cp "$SETTINGS" build/.editor_settings.bak
restore() {
  cp build/.export_presets.bak game/export_presets.cfg
  cp build/.editor_settings.bak "$SETTINGS"
}
trap restore EXIT

# 내보내기 설정: Gradle 빌드, AAB, 버전, 시스템 스플래시 바탕색(#EFE6D2, APK는 tools/splash_theme.py로 같은 값을 박는다)
sed -i -E "s/^version\/code=.*/version\/code=${CODE}/; s/^version\/name=.*/version\/name=\"${VERSION}\"/; s/^gradle_build\/use_gradle_build=.*/gradle_build\/use_gradle_build=true/" game/export_presets.cfg
sed -i "/^\[preset.0.options\]/a gradle_build/export_format=1\ngradle_build/custom_theme_attributes={\n\"[splash]android:windowSplashScreenBackground\": \"#EFE6D2\"\n}" game/export_presets.cfg
# 편집기 설정: 진짜 SDK로 (APK는 가짜 SDK로 만든다)
sed -i -E "s#^export/android/android_sdk_path = .*#export/android/android_sdk_path = \"${GRADLE_SDK}\"#" "$SETTINGS"

rm -rf game/android
"$GODOT" --headless --path game --import >/dev/null 2>&1 || true
"$GODOT" --headless --path game --install-android-build-template --export-release "Android" "$OUT" 2>&1 \
  > "$ROOT/build/aab_export.log" || true
grep -E "ERROR|error:|FAILURE|BUILD |What went wrong" -A3 "$ROOT/build/aab_export.log" | grep -v -i "adb stub" | head -40 || true
[[ -f "$OUT" ]] || { echo "AAB를 만들지 못했다"; exit 1; }
rm -rf game/android
python3 -I "$ROOT/tools/aab_check.py" "$OUT" "$GODOT_ANDROID_KEYSTORE_RELEASE_PATH" "$GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD"
ls -la "$OUT"
echo "$OUT"
