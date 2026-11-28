#!/usr/bin/env bash
# Gradle 빌드(스토어용 AAB) 준비. setup_workspace.sh 다음에 돌린다. 여러 번 돌려도 된다.
#   - 진짜 안드로이드 SDK: 명령줄 도구, platform-tools, 플랫폼·빌드 도구(Godot 템플릿 config.gradle의 값)
#   - Godot 안드로이드 빌드 템플릿 원본(android_source.zip, 템플릿 묶음에서 범위 요청으로 받는다)
# Godot의 빌드 템플릿(game/android/)은 tools/build_aab.sh가 그때그때 새로 깐다.
# 2026-11-28 기준 작업 공간에서 dl.google.com·services.gradle.org·Maven Central에 닿는다(그 전에는 막혀 있었다).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
source "$ROOT/tools/env.sh"
REL="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable"
CLT="commandlinetools-linux-16111833_latest.zip"   # cmdline-tools 23.0
PLATFORM="platforms;android-36"
BUILD_TOOLS="build-tools;36.1.0"

if [[ ! -f "$TEMPLATES/android_source.zip" ]]; then
  echo "== 안드로이드 빌드 템플릿 원본 받는 중"
  mkdir -p "$NEARWINGS_TOOLS/tpl_dl"
  python3 -I "$ROOT/tools/rangezip.py" "$REL/Godot_v${GODOT_VERSION}-stable_export_templates.tpz" \
    "$NEARWINGS_TOOLS/tpl_dl" templates/android_source.zip
  cp "$NEARWINGS_TOOLS/tpl_dl/templates/android_source.zip" "$TEMPLATES/"
fi

mkdir -p "$GRADLE_SDK/cmdline-tools"
if [[ ! -x "$GRADLE_SDK/cmdline-tools/latest/bin/sdkmanager" ]]; then
  echo "== 안드로이드 명령줄 도구 받는 중"
  curl -sSL --fail -o "$NEARWINGS_TOOLS/$CLT" "https://dl.google.com/android/repository/$CLT"
  rm -rf "$GRADLE_SDK/cmdline-tools/latest" "$NEARWINGS_TOOLS/clt_tmp"
  python3 -I -m zipfile -e "$NEARWINGS_TOOLS/$CLT" "$NEARWINGS_TOOLS/clt_tmp"
  mv "$NEARWINGS_TOOLS/clt_tmp/cmdline-tools" "$GRADLE_SDK/cmdline-tools/latest"
  chmod +x "$GRADLE_SDK/cmdline-tools/latest/bin/"*
fi
SDKM="$GRADLE_SDK/cmdline-tools/latest/bin/sdkmanager"
if [[ ! -d "$GRADLE_SDK/platforms/android-36" || ! -d "$GRADLE_SDK/build-tools/36.1.0" ]]; then
  echo "== SDK 패키지 설치: platform-tools, $PLATFORM, $BUILD_TOOLS"
  yes | "$SDKM" --sdk_root="$GRADLE_SDK" --licenses >/dev/null 2>&1 || true
  "$SDKM" --sdk_root="$GRADLE_SDK" --install "platform-tools" "$PLATFORM" "$BUILD_TOOLS" 2>&1 | grep -v -E "^\[|^Info:|^$" | tail -5
fi
# AAB 검사(tools/aab_check.py)에 쓰는 bundletool
BT_VER="1.18.3"
if [[ ! -f "$NEARWINGS_TOOLS/bundletool-${BT_VER}.jar" ]]; then
  echo "== bundletool ${BT_VER} 받는 중"
  curl -sSL --fail -o "$NEARWINGS_TOOLS/bundletool-${BT_VER}.jar" \
    "https://github.com/google/bundletool/releases/download/${BT_VER}/bundletool-all-${BT_VER}.jar"
fi
ln -sf "$NEARWINGS_TOOLS/bundletool-${BT_VER}.jar" "$NEARWINGS_TOOLS/bundletool.jar"
ls "$GRADLE_SDK/platforms" "$GRADLE_SDK/build-tools"
echo "== 준비 끝: $GRADLE_SDK"
