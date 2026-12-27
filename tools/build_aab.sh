#!/usr/bin/env bash
# 스토어용 AAB(릴리스, 서명 없음)와, 같은 내용의 시험용 APK(디버그 서명) 만들기
#   → build/nearwings-<버전>-<번호>-unsigned.aab, build/nearwings-<버전>-<번호>.apk
# 사용법: tools/build_aab.sh [커밋]   안 적으면 HEAD. 커밋하지 않은 변경은 들어가지 않는다.
#         tools/build_aab.sh now      커밋하지 않은 지금 파일로 시험용 APK만 만든다 (이름 끝에 -now).
#         … ads를 덧붙이면 광고 플러그인과 광고 SDK를 넣는다 (이름에 -ads). 없으면 게임에 광고 코드가 있어도 광고가 나오지 않고 인터넷 권한도 없다.
# Gradle 빌드라 tools/setup_gradle.sh를 먼저 돌린다. 버전 번호(versionCode)는 build_apk.sh와 같다(2026-01-01부터 지난 분).
# 업로드 키는 읽지 않는다. 서명은 키를 가진 사람이 따로 한다(docs/development.md '스토어용 AAB').
# 커밋을 $GRADLE_DIR/work에 풀어 거기서 만든다. 저장소와 Godot 편집기 설정을 건드리지 않고, 윈도우에서도 경로에 한글이 없다.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
source "$ROOT/tools/env.sh"
cd "$ROOT"
[[ -f "$GRADLE_DIR/bundletool.jar" && -f "$SYMBOLS/arm64-v8a/libgodot_android.so.sym" ]] || { echo "tools/setup_gradle.sh를 먼저 돌린다"; exit 1; }
COMMIT=HEAD
ADS=""
for a in "$@"; do if [[ "$a" == ads ]]; then ADS=-ads; else COMMIT="$a"; fi; done
[[ "$COMMIT" == now ]] || COMMIT="$(git rev-parse --short "$COMMIT^{commit}")"
(cd "$GRADLE_DIR" && rm -rf work && mkdir -p work/src work/tmp)
WORK="$GRADLE_DIR/work"
mkdir -p build
if [[ "$COMMIT" == now ]]; then
  git ls-files -z -co --exclude-standard | tar --null --ignore-failed-read -T - -c | tar -x -C "$WORK/src"
else
  git -c core.autocrlf=false archive "$COMMIT" | tar -x -C "$WORK/src"
fi
[[ -n "$ADS" ]] || rm -f "$WORK/src/game/assets/licenses/ads_android.json"   # 광고 SDK의 오픈소스 알림 (tools/ads_notices.py)
VERSION="$(cat "$WORK/src/VERSION")"
CODE=$(( ($(date -u +%s) - 1767225600) / 60 ))
NAME="nearwings-${VERSION}-${CODE}${ADS}-unsigned.aab"
APK="nearwings-${VERSION}-${CODE}${ADS}.apk"
[[ "$COMMIT" != now ]] || APK="${APK%.apk}-now.apk"
echo "== $COMMIT → $NAME, $APK"

# 내보내기 설정: Gradle 빌드, AAB, 서명 안 함, 버전, 시스템 스플래시 바탕색(#EFE6D2, APK는 tools/splash_theme.py로 같은 값을 박는다)
CFG="$WORK/src/game/export_presets.cfg"
py "$ROOT/tools/android_source.py" "$GODOT_HOME/export_templates/${GODOT_VERSION}.stable/android_source.zip" "$WORK/android_source.zip" ${ADS:+"$(native "$ADS_DIR")"}
sed -i "/^\[preset.0.options\]/a gradle_build/android_source_template=\"$(native "$WORK/android_source.zip")\"" "$CFG"
sed -i -E "s/^version\/code=.*/version\/code=${CODE}/; s/^version\/name=.*/version\/name=\"${VERSION}\"/; s/^gradle_build\/use_gradle_build=.*/gradle_build\/use_gradle_build=true/; s/^package\/signed=.*/package\/signed=false/" "$CFG"
sed -i "/^\[preset.0.options\]/a gradle_build/export_format=1\ngradle_build/custom_theme_attributes={\n\"[splash]android:windowSplashScreenBackground\": \"#EFE6D2\"\n}" "$CFG"

# Godot는 이 폴더의 설정과 빌드 템플릿으로 돌린다 (윈도우는 APPDATA, 리눅스는 XDG_*).
# Godot는 adb 서버가 없으면 띄우고, 있던 것이라도 끝날 때 끈다. 에뮬레이터나 안드로이드 스튜디오가 쓰는 서버를 끄지 않게 빌드만 쓰는 포트를 준다.
# (끄지 않게 하는 설정 shutdown_adb_on_exit는 쓰지 않는다. 띄운 서버가 남아 있으면 윈도우의 Godot 실행 파일이 그것을 기다리느라 끝나지 않는다)
JAVA="$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")"
cat > "$GODOT_HOME/editor_settings-${GODOT_VERSION%.*}.tres" <<TRES
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$(native "$JAVA")"
export/android/android_sdk_path = "$(native "$GRADLE_SDK")"
TRES
CONFIG="$(native "$(dirname "$GODOT_HOME")")"
godot() {
  env APPDATA="$CONFIG" XDG_CONFIG_HOME="$CONFIG" XDG_DATA_HOME="$CONFIG" ANDROID_ADB_SERVER_PORT=5991 \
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

# 시험용 APK: 방금 만든 AAB를 저장소의 디버그 키로 서명한 APK 하나로 바꾼다. 스토어판과 내용이 같고, 이전 시험판 위에 깔린다
cp tools/keys/debug.keystore "$WORK/"
(cd "$WORK" && TMP="$(native "$WORK/tmp")" TEMP="$(native "$WORK/tmp")" TMPDIR="$(native "$WORK/tmp")" java -jar "$BUNDLETOOL" build-apks \
  --mode=universal --bundle="$NAME" --output=test.apks --ks=debug.keystore --ks-key-alias=androiddebugkey --ks-pass=pass:android --key-pass=pass:android)
unzip -p "$WORK/test.apks" universal.apk > "build/$APK"
apksigner verify "build/$APK"
py "$ROOT/tools/apk_selftest.py" "build/$APK"   # 내보낼 때 빠진 파일이 없는지
if [[ "$COMMIT" == now ]]; then
  py "$ROOT/tools/aab_check.py" "$WORK/$NAME"   # AAB는 남기지 않아도 권한과 조건은 본다
  NAME="$APK"
else
  py "$ROOT/tools/aab_symbols.py" "$WORK/$NAME" "$SYMBOLS"
  mv "$WORK/$NAME" "build/$NAME"
  py "$ROOT/tools/aab_check.py" "build/$NAME"
fi
(cd "$GRADLE_DIR" && rm -rf work)
ls -la "build/$NAME" "build/$APK"
sha256sum "build/$NAME"
