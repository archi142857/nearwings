#!/usr/bin/env bash
# 아이폰 판을 서명 없이 묶고, 배포 서명을 넣어 TestFlight에 올린다. 맥에서만 돈다 (.github/workflows/ios-release.yml).
#   bash tools/ios_release.sh archive <프로젝트 폴더> <묶음.xcarchive> <팀 ID>
#   bash tools/ios_release.sh export <묶음.xcarchive> <키.p8> <팀 ID>    파일(.ipa)로 내보내 서명과 판을 본다
#   bash tools/ios_release.sh upload <묶음.xcarchive> <키.p8> <팀 ID>    App Store Connect에 올린다
# export와 upload는 환경 변수 KEY_ID, ISSUER_ID도 읽는다 (App Store Connect API 키의 값).
#
# 묶을 때 서명하려면 개발 인증서와 등록한 기기가 있어야 하는데 맥도 기기도 없다. 그래서 서명 없이 묶고, 배포 서명은 내보낼 때
# 애플 서버에서 받는다. 내보내기는 앱에 적힌 서명을 바꿔 넣는 것이라, 인증서가 필요 없는 임시 서명(-)을 먼저 해 둔다.
set -euo pipefail
fail() { echo "::error::$1"; exit 1; }
# xcodebuild가 멈춘 까닭을 실행 화면에 남긴다: broke <할 말> <기록>. 기록은 로그인해야 보이지만 실행 화면은 누구나 본다
broke() {
  local why; why="$(grep -E "error:|Undefined symbol|ld: " "$2" | sort -u | head -20)" || why="$(tail -n 20 "$2")"
  tail -n 200 "$2"
  why="$(sed 's/%/%25/g' <<< "$why")"
  fail "$1%0A${why//$'\n'/%0A}"
}
[[ $# -eq 4 ]] || fail "쓰는 법은 tools/ios_release.sh 머리에 있다"
version() { /usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" -c "Print :CFBundleVersion" "$1/Info.plist" | tr '\n' ' '; }
tell() { echo "$1"; [[ -z "${GITHUB_ACTIONS:-}" ]] || echo "::notice::$1"; }

if [[ "$1" == archive ]]; then
  project="$2"; archive="$3"; team="$4"
  xcodebuild -project "$project/nearwings.xcodeproj" -scheme nearwings -configuration Release -destination "generic/platform=iOS" \
    -derivedDataPath "$archive.build" -archivePath "$archive" CODE_SIGNING_ALLOWED=NO archive > "$archive.log" 2>&1 \
    || broke "묶지 못했다" "$archive.log"
  app="$archive/Products/Applications/nearwings.app"; info="$archive/Info.plist"
  [[ -f "$app/nearwings.pck" ]] || fail "앱에 게임이 들어 있지 않다: $app"
  [[ -f "$app/PrivacyInfo.xcprivacy" ]] || fail "앱에 개인정보 알림(PrivacyInfo.xcprivacy)이 없다"
  /usr/libexec/PlistBuddy -c "Print :ApplicationProperties" "$info" >/dev/null || fail "앱 묶음이 아니다: 앱 말고 다른 것이 들어갔는지 본다"
  for item in "$app"/Frameworks/*; do [[ ! -e "$item" ]] || codesign --force --sign - --timestamp=none "$item"; done   # 안쪽부터
  codesign --force --sign - --timestamp=none "$app"
  /usr/libexec/PlistBuddy -c "Delete :ApplicationProperties:Team" "$info" 2>/dev/null || true
  /usr/libexec/PlistBuddy -c "Add :ApplicationProperties:Team string $team" "$info"
  tell "묶었다: 판 $(version "$app")앱 $(du -sh "$app" | cut -f1), $(lipo -archs "$app/nearwings")"
  exit 0
fi

[[ "$1" == export || "$1" == upload ]] || fail "모르는 일: $1"
mode="$1"; archive="$2"; key="$3"; team="$4"
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
cat > "$work/options.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>method</key><string>app-store-connect</string>
<key>destination</key><string>$mode</string>
<key>signingStyle</key><string>automatic</string>
<key>teamID</key><string>$team</string>
<key>manageAppVersionAndBuildNumber</key><false/>
<key>uploadSymbols</key><true/>
</dict></plist>
PLIST
xcodebuild -exportArchive -archivePath "$archive" -exportOptionsPlist "$work/options.plist" -exportPath "$work/out" \
  -allowProvisioningUpdates -authenticationKeyPath "$key" -authenticationKeyID "$KEY_ID" -authenticationKeyIssuerID "$ISSUER_ID" \
  > "$work/log" 2>&1 || broke "애플 서버의 서명을 받거나 올리지 못했다" "$work/log"
if [[ "$mode" == upload ]]; then
  tell "App Store Connect에 올렸다: 판 $(version "$archive/Products/Applications/nearwings.app"). 처리가 끝나면 TestFlight에 나온다"
  exit 0
fi
ipa="$(find "$work/out" -name '*.ipa' | head -1)"
[[ -n "$ipa" ]] || fail "내보낸 파일이 없다"
unzip -q "$ipa" -d "$work/ipa"
app="$work/ipa/Payload/nearwings.app"
codesign --verify --deep --strict "$app" || fail "서명이 맞지 않는다"
codesign -d --entitlements - --xml "$app" 2>/dev/null > "$work/have.plist"
python3 -I - "$work/have.plist" "$team.com.nearwings.app" <<'PY' || fail "배포 서명이 아니다"
import plistlib, sys
have = plistlib.load(open(sys.argv[1], "rb"))
sys.exit(have.get("application-identifier") != sys.argv[2] or bool(have.get("get-task-allow")))
PY
tell "서명 확인 통과: 판 $(version "$app")파일 $(du -h "$ipa" | cut -f1)"
