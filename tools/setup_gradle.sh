#!/usr/bin/env bash
# Gradle 빌드(스토어용 AAB) 준비. 윈도우(Git Bash)와 리눅스에서 돌고, 여러 번 돌려도 된다. 모두 $GRADLE_DIR에 둔다(tools/env.sh).
#   - Godot 안드로이드 빌드 템플릿 원본(android_source.zip, 템플릿 묶음에서 범위 요청으로 받는다)
#   - 진짜 안드로이드 SDK: 명령줄 도구, platform-tools, 플랫폼·빌드 도구(Godot 템플릿 config.gradle의 값)
#   - AAB 검사(tools/aab_check.py)에 쓰는 bundletool
# 윈도우에서는 안드로이드 스튜디오의 SDK에 더 깔지 않고 따로 둔다. SDK 라이선스는 안드로이드 스튜디오에서 동의한 것을 쓴다.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
source "$ROOT/tools/env.sh"
REL="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable"
CLT_VER="16111833"   # cmdline-tools 23.0
BT_VER="1.18.3"
PACKAGES=("platform-tools" "platforms;android-36" "build-tools;36.1.0")
DL="$GRADLE_DIR/dl"
mkdir -p "$DL" "$GRADLE_DIR/gradle-home" "$GRADLE_DIR/android-home" "$GRADLE_SDK/cmdline-tools" "$GRADLE_SDK/licenses"

TPL="$GODOT_HOME/export_templates/${GODOT_VERSION}.stable"
if [[ ! -f "$TPL/android_source.zip" ]]; then
  echo "== 안드로이드 빌드 템플릿 원본 받는 중"
  mkdir -p "$TPL"
  py "$ROOT/tools/rangezip.py" "$REL/Godot_v${GODOT_VERSION}-stable_export_templates.tpz" "$(native "$DL")" \
    templates/android_source.zip templates/version.txt
  mv "$DL/templates/version.txt" "$DL/templates/android_source.zip" "$TPL/"
fi

if [[ ! -d "$GRADLE_SDK/cmdline-tools/latest" ]]; then
  echo "== 안드로이드 명령줄 도구 받는 중"
  if [[ "${OS:-}" == "Windows_NT" ]]; then CLT="commandlinetools-win-${CLT_VER}_latest.zip"; else CLT="commandlinetools-linux-${CLT_VER}_latest.zip"; fi
  curl -sSL --fail -o "$DL/$CLT" "https://dl.google.com/android/repository/$CLT"
  py -m zipfile -e "$(native "$DL/$CLT")" "$(native "$DL/clt")"
  mv "$DL/clt/cmdline-tools" "$GRADLE_SDK/cmdline-tools/latest"
  chmod +x "$GRADLE_SDK/cmdline-tools/latest/bin/"*
fi

if [[ ! -d "$GRADLE_SDK/platforms/android-36" || ! -d "$GRADLE_SDK/build-tools/36.1.0" ]]; then
  echo "== SDK 패키지 설치: ${PACKAGES[*]}"
  export ANDROID_USER_HOME="$(native "$GRADLE_DIR/android-home")"
  SDKM="$GRADLE_SDK/cmdline-tools/latest/bin/sdkmanager"
  if [[ "${OS:-}" == "Windows_NT" ]]; then
    SDKM="$SDKM.bat"
    cp "$ANDROID_SDK/licenses/android-sdk-license" "$GRADLE_SDK/licenses/"
  else
    yes | "$SDKM" --sdk_root="$GRADLE_SDK" --licenses >/dev/null 2>&1 || true
  fi
  printf '%s\n' "${PACKAGES[@]}" > "$DL/packages.txt"
  "$SDKM" --sdk_root="$(native "$GRADLE_SDK")" --package_file="$(native "$DL/packages.txt")" </dev/null 2>&1 \
    | tr '\r' '\n' | grep -i -E "error|fail|license.*not" || true
fi

if [[ ! -f "$GRADLE_DIR/bundletool.jar" ]]; then
  echo "== bundletool ${BT_VER} 받는 중"
  curl -sSL --fail -o "$DL/bundletool.jar" \
    "https://github.com/google/bundletool/releases/download/${BT_VER}/bundletool-all-${BT_VER}.jar"
  mv "$DL/bundletool.jar" "$GRADLE_DIR/bundletool.jar"
fi

# 빌드가 끝나고 1분 뒤에는 Gradle이 메모리에 남지 않게 한다 (기본은 세 시간)
printf 'org.gradle.daemon.idletimeout=60000\nkotlin.compiler.execution.strategy=in-process\n' > "$GRADLE_DIR/gradle-home/gradle.properties"
ls "$GRADLE_SDK/platforms" "$GRADLE_SDK/build-tools" "$TPL"
[[ -d "$GRADLE_SDK/platforms/android-36" && -d "$GRADLE_SDK/build-tools/36.1.0" ]] || { echo "SDK 패키지를 깔지 못했다"; exit 1; }
(cd "$GRADLE_DIR" && rm -rf dl)   # 받은 압축 파일
echo "== 준비 끝: $GRADLE_DIR"
