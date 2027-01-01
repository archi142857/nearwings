#!/usr/bin/env bash
# 자동 검사: 리소스 가져오기 → 단위 시험 → 기기마다 앉을 자리 → 자체 시험(입력 흉내) → 소리 → 기기 크기별 화면 캡처.
# 사용법: tools/check.sh [--no-shots]   (윈도우는 Git Bash에서. 창은 사용자 화면에 뜨지 않는다: tools/godot_run.py)
set -euo pipefail
SHOTS="${1:-}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
source "$ROOT/tools/env.sh"
cd "$ROOT"
"$GODOT" --headless --path game --import >/dev/null 2>&1 || true
unit="$("$GODOT" --headless --path game -s res://tests/run_tests.gd 2>&1 || true)"
echo "$unit" | grep -v -E "^Godot Engine|^\s*$" | grep -v -E "^\s+(at:|GDScript backtrace|\[[0-9]+\])" | head -40
if echo "$unit" | grep -q -E "SCRIPT ERROR|^ERROR|실패 [1-9]|단위 시험 0개"; then echo "단위 시험 실패"; exit 1; fi
# 게임 스크립트 오류: 창 없이 잠깐 켜 본다. 여기서 안 거르면 자체 시험이 시간 제한까지 멈춰 있는다
errs="$("$GODOT" --headless --path game --quit-after 5 -- --sound=0 2>&1 | grep -E "^(ERROR|SCRIPT ERROR)" || true)"
if [[ -n "$errs" ]]; then echo "$errs" | head -5; echo "게임 스크립트 오류"; exit 1; fi
# 기기마다 새 오는 확률이 같으려면 어느 화면에서나 모든 종이 앉을 자리가 있어야 한다
py tools/perch_check.py | tail -n 5
# 스티커 조건을 정할 때 쓰는 도구가 앱의 코드를 그대로 돌린다. 앱을 고치다 멈추지 않았는지 이틀만 돌려 본다
py tools/play_days.py check
# 자체 시험: 가상 화면에서 입력을 흉내 내 가방 여닫기·카메라·셔터·배경 벌·뷰파인더·도감·뒤로 가기를 해 본다 (벌 세 가지를 다 거친다)
# 태블릿은 세로로 시작해 가로로 돌려 본다(벌이 바뀌고 앉은 새를 다시 앉힌다)
# 폰은 로딩 화면을 띄운 채 시작해서 눌러 넘기기부터 해 본다. 노치와 홈 막대가 있는 폰으로 친다
# 소리는 기본으로 켜져 있고, 태블릿 세로는 소리를 끈 채 해 본다. 광고는 가짜로 해 본다(--ads)
# 폴더블은 논밭에서, 태블릿 세로는 갯벌에서, 태블릿 가로는 산과 숲에서 시작한다. 어디서 시작하든 도중에 다른 장소에 다 다녀온다
DEVS=("1080x2400 2.625 portrait --splash_live --safe=59,34" "2400x2160 2.625 square --place=farmland" "1600x2560 2.0 portrait --rotate --sound=0 --place=tidal_flat" "2560x1600 2.0 landscape --place=mountain_forest")
LOGS="$(mktemp -d)"
trap 'rm -rf "$LOGS"' EXIT
for i in "${!DEVS[@]}"; do
  set -- ${DEVS[$i]}
  py tools/godot_run.py --rendering-driver opengl3 --audio-driver Dummy --resolution "$1" -- --density="$2" --seed=7 --prewarm --hour=12 \
    --fresh --save="user://selftest_$i.json" --expect_set="$3" "${@:4}" --ads --selftest >"$LOGS/$i" 2>&1 &
  (( (i + 1) % JOBS )) || wait
done
wait
for i in "${!DEVS[@]}"; do
  set -- ${DEVS[$i]}
  out="$(cat "$LOGS/$i")"
  echo "$out" | grep -E "자체 시험" | sed "s/^/[$1] /"
  errs="$(echo "$out" | grep -E "^(ERROR|SCRIPT ERROR)" | grep -v -i -E "alsa|audio" || true)"
  if [[ -n "$errs" ]]; then echo "$errs" | head -5 | sed "s/^/[$1] /"; echo "엔진 오류 ($1)"; exit 1; fi
  echo "$out" | grep -q "자체 시험 통과" || { echo "자체 시험 실패 ($1)"; exit 1; }
done
# 소리: 무비 메이커로 실제 섞여 나온 소리를 잰다 (음악과 환경음, 가방을 열면 먹먹해짐, 도감 곡, 셔터와 징글)
py tools/audio_check.py
if [[ "$SHOTS" != "--no-shots" ]]; then
  py tools/screenshots.py
fi
