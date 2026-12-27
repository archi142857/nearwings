#!/usr/bin/env bash
# 앱 묶음을 잠그고 연다 (.github/workflows/ios-release.yml). 공개 레포의 산출물은 GitHub에 로그인한 누구나 받는데,
# 애플 약관은 앱을 스토어와 TestFlight 말고 다른 길로 남이 받게 두지 말라고 한다(개발자 약관 7.6).
# 짓는 작업에는 열쇠를 두지 않고 공개키로 잠그기만 한다. 여는 열쇠는 App Store Connect API 키라 비밀값을 더 만들지 않는다.
#   bash tools/ios_lock.sh cert <키.p8>                      자물쇠(그 키의 인증서)를 한 줄로 찍는다
#   bash tools/ios_lock.sh lock <자물쇠> <파일> <잠근 파일>
#   bash tools/ios_lock.sh open <키.p8> <잠근 파일> <파일>
#   bash tools/ios_lock.sh try                               버리는 키로 셋을 이어 해 보고, 다른 키로는 안 열리는지 본다
set -euo pipefail
ssl=openssl   # 맥에 딸려 오는 것은 LibreSSL이다. OpenSSL 3이 있으면 그것을 쓴다 (잠글 때와 열 때가 같게)
for found in /opt/homebrew/opt/openssl@3/bin/openssl /usr/local/opt/openssl@3/bin/openssl; do
  if [[ -x "$found" ]]; then ssl="$found"; break; fi
done
umask 077
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
fail() { echo "::error::$1" >&2; exit 1; }
cert() {
  printf '[req]\nprompt = no\ndistinguished_name = dn\n[dn]\nCN = ios-archive\n' > "$work/req.cnf"
  "$ssl" req -x509 -new -key "$1" -sha256 -days 2 -config "$work/req.cnf" -out "$work/made.pem"
  base64 < "$work/made.pem" | tr -d '\r\n'
}
lock() {
  [[ -n "$1" ]] || fail "자물쇠가 비어 있다 (앞 작업 lock의 출력을 본다)"
  printf '%s' "$1" | base64 --decode > "$work/lock.pem"
  "$ssl" cms -encrypt -binary -stream -aes256 -outform DER -in "$2" -out "$3" "$work/lock.pem"
}
unlock() { "$ssl" cms -decrypt -binary -inform DER -inkey "$1" -in "$2" -out "$3"; }
case "${1:-} $#" in
  "cert 2") cert "$2"; echo ;;
  "lock 4") lock "$2" "$3" "$4" ;;
  "open 4") unlock "$2" "$3" "$4" ;;
  "try 1")
    for name in ours other; do "$ssl" genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -pkeyopt ec_param_enc:named_curve -out "$work/$name.p8"; done
    head -c 3000000 /dev/urandom > "$work/file"
    lock "$(cert "$work/ours.p8")" "$work/file" "$work/locked"
    unlock "$work/ours.p8" "$work/locked" "$work/opened"
    cmp "$work/file" "$work/opened" || fail "열었더니 다르다"
    if unlock "$work/other.p8" "$work/locked" "$work/stolen" 2>/dev/null; then fail "다른 키로도 열린다"; fi
    echo "잠그고 열기: 통과" ;;
  *) fail "쓰는 법은 tools/ios_lock.sh 머리에 있다" ;;
esac
