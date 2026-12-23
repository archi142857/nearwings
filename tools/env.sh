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
GRADLE_SDK="$NEARWINGS_TOOLS/android-sdk-gradle"   # Gradle 빌드(AAB)용 진짜 SDK. tools/setup_gradle.sh가 깐다
