# 도구 위치. 다른 스크립트가 source 한다.
# NEARWINGS_TOOLS를 지정하지 않으면 /home/claude/tools(클라우드 작업 공간)나 ~/nearwings-tools를 쓴다.
GODOT_VERSION="4.7.2"
if [[ -z "${NEARWINGS_TOOLS:-}" ]]; then
  if [[ -d /home/claude ]]; then NEARWINGS_TOOLS=/home/claude/tools; else NEARWINGS_TOOLS="$HOME/nearwings-tools"; fi
fi
export NEARWINGS_TOOLS
if [[ "${OS:-}" == "Windows_NT" ]]; then   # 윈도우 Git Bash
  GODOT="${GODOT:-$NEARWINGS_TOOLS/godot/Godot_v${GODOT_VERSION}-stable_win64_console.exe}"
  py() { python -I -X utf8 "$@"; }         # -X utf8이 없으면 한글이 깨진다
  JOBS="${NEARWINGS_JOBS:-4}"              # 한꺼번에 돌릴 자체 시험 수
else
  GODOT="${GODOT:-$NEARWINGS_TOOLS/godot/Godot_v${GODOT_VERSION}-stable_linux.x86_64}"
  py() { python3 -I "$@"; }
  JOBS="${NEARWINGS_JOBS:-1}"
fi
if [[ "${OS:-}" == "Windows_NT" ]]; then   # 안드로이드 스튜디오가 깐 SDK를 그대로 쓴다
  ANDROID_SDK="$(cygpath -u "$LOCALAPPDATA")/Android/Sdk"
  TEMPLATES="$(cygpath -u "$APPDATA")/Godot/export_templates/${GODOT_VERSION}.stable"
  native() { cygpath -m "$1"; }            # Godot 설정 파일에 적을 경로 (D:/...)
  apksigner() { "$(ls -d "$ANDROID_SDK"/build-tools/*/ | sort -V | tail -n 1)apksigner.bat" "$@"; }
else
  ANDROID_SDK="$NEARWINGS_TOOLS/android-sdk"
  TEMPLATES="$HOME/.local/share/godot/export_templates/${GODOT_VERSION}.stable"
  native() { echo "$1"; }
fi
# 스토어용 AAB(Gradle 빌드)에 쓰는 것을 모아 둔 폴더. tools/setup_gradle.sh가 채운다: 진짜 SDK(sdk), bundletool.jar,
# Godot 설정과 빌드 템플릿(godot-home), Gradle이 받는 것(gradle-home), 엔진의 함수 이름(symbols)과 그것을 다루는 NDK 도구(ndk).
# 윈도우에서는 경로에 한글이 있으면 빌드 도구가 깨질 수 있어 사용자 폴더 밖에 둔다. 다른 곳에 두려면 NEARWINGS_GRADLE로 정한다.
if [[ "${OS:-}" == "Windows_NT" ]]; then GRADLE_DIR="${NEARWINGS_GRADLE:-/d/nearwings-gradle}"; else GRADLE_DIR="${NEARWINGS_GRADLE:-$NEARWINGS_TOOLS/gradle}"; fi
GRADLE_SDK="$GRADLE_DIR/sdk"
if [[ "${OS:-}" == "Windows_NT" ]]; then GODOT_HOME="$GRADLE_DIR/godot-home/Godot"; else GODOT_HOME="$GRADLE_DIR/godot-home/godot"; fi
ADS_DIR="$GRADLE_DIR/ads"                      # 광고 플러그인 (tools/build_aab.sh ads)
SYMBOLS="$GRADLE_DIR/symbols/$GODOT_VERSION"   # 엔진의 함수 이름(네이티브 디버그 심볼). tools/aab_symbols.py가 AAB에 넣는다
export BUNDLETOOL="$(native "$GRADLE_DIR/bundletool.jar")"   # tools/aab_check.py가 읽는다
