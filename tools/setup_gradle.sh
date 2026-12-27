#!/usr/bin/env bash
# Gradle 빌드(스토어용 AAB) 준비. 윈도우(Git Bash)와 리눅스에서 돌고, 여러 번 돌려도 된다. 모두 $GRADLE_DIR에 둔다(tools/env.sh).
#   - Godot 안드로이드 빌드 템플릿 원본(android_source.zip, 템플릿 묶음에서 범위 요청으로 받는다)
#   - 진짜 안드로이드 SDK: 명령줄 도구, platform-tools, 플랫폼·빌드 도구(Godot 템플릿 config.gradle의 값)
#   - AAB 검사(tools/aab_check.py)에 쓰는 bundletool
#   - 광고 플러그인(Poing Studios의 AdMob 플러그인). 광고를 넣는 판(tools/build_aab.sh ads)에만 쓴다
#   - 엔진의 함수 이름(네이티브 디버그 심볼). Godot이 공식 템플릿과 같은 빌드로 내는 것에서 arm64 것만 받아 이름만 남긴다
# 윈도우에서는 안드로이드 스튜디오의 SDK에 더 깔지 않고 따로 둔다. SDK 라이선스는 안드로이드 스튜디오에서 동의한 것을 쓴다.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
source "$ROOT/tools/env.sh"
REL="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable"
CLT_VER="16111833"   # cmdline-tools 23.0
BT_VER="1.18.3"
ADS_VER="5.1.0"      # 플러그인이 쓰는 광고 SDK의 판은 tools/android_source.py에 적는다. 게임이 부르는 법은 core/ads.gd
ADS_SHA="f7fdf644d50c0e231d8f02ae044057e489d0bcafcf50e908a4858477e7ee05ee"
NDK_VER="r29"        # 템플릿 config.gradle의 ndkVersion(29.0.14206865). 통째로 깔지 않고 도구 둘만 꺼내 쓴다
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

if [[ ! -f "$ADS_DIR/poing-godot-admob-ads-release.aar" ]]; then
  echo "== 광고 플러그인 받는 중"
  curl -sSL --fail -o "$DL/ads.zip" \
    "https://github.com/poingstudios/godot-admob-plugin/releases/download/v${ADS_VER}/android-template-v${GODOT_VERSION}.zip"
  echo "$ADS_SHA *$DL/ads.zip" | sha256sum -c -
  mkdir -p "$ADS_DIR"
  unzip -q -o -j "$DL/ads.zip" ads/libs/poing-godot-admob-ads-release.aar ads/libs/poing-godot-admob-core-release.aar -d "$ADS_DIR"
fi

if [[ ! -f "$SYMBOLS/arm64-v8a/libgodot_android.so.sym" ]]; then
  echo "== 엔진의 함수 이름 받는 중"
  if [[ "${OS:-}" == "Windows_NT" ]]; then
    NDK="windows"; NDK_FILES=(bin/llvm-objcopy.exe bin/llvm-symbolizer.exe bin/libwinpthread-1.dll)
  else
    NDK="linux"; NDK_FILES=(bin/llvm-objcopy bin/llvm-symbolizer)
  fi
  py "$ROOT/tools/rangezip.py" "https://dl.google.com/android/repository/android-ndk-${NDK_VER}-${NDK}.zip" "$(native "$DL")" "${NDK_FILES[@]}"
  py "$ROOT/tools/rangezip.py" "$REL/Godot_native_debug_symbols.${GODOT_VERSION}.stable.template_release.android.zip" "$(native "$DL")" \
    arm64-v8a/libc++_shared.so arm64-v8a/libgodot_android.so
  mkdir -p "$GRADLE_DIR/ndk" "$SYMBOLS/arm64-v8a"
  mv "$DL/android-ndk-${NDK_VER}/toolchains/llvm/prebuilt/${NDK}-x86_64/bin/"* "$GRADLE_DIR/ndk/"
  chmod +x "$GRADLE_DIR/ndk/"llvm-*
  for lib in libc++_shared.so libgodot_android.so; do   # Gradle의 debugSymbolLevel 'SYMBOL_TABLE'이 하는 일과 같다
    "$GRADLE_DIR/ndk/llvm-objcopy" --strip-debug "$(native "$DL/arm64-v8a/$lib")" "$(native "$SYMBOLS/arm64-v8a/$lib.sym")"
  done
fi

# 빌드가 끝나고 1분 뒤에는 Gradle이 메모리에 남지 않게 한다 (기본은 세 시간)
printf 'org.gradle.daemon.idletimeout=60000\nkotlin.compiler.execution.strategy=in-process\n' > "$GRADLE_DIR/gradle-home/gradle.properties"
ls "$GRADLE_SDK/platforms" "$GRADLE_SDK/build-tools" "$TPL" "$SYMBOLS/arm64-v8a"
[[ -d "$GRADLE_SDK/platforms/android-36" && -d "$GRADLE_SDK/build-tools/36.1.0" ]] || { echo "SDK 패키지를 깔지 못했다"; exit 1; }
(cd "$GRADLE_DIR" && rm -rf dl)   # 받은 압축 파일
echo "== 준비 끝: $GRADLE_DIR"
