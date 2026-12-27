class_name BirdMind
extends RefCounted
## 앉은 새의 마음: 경계심과 다음에 할 행동. 그림과 화면은 모른다 (단위 시험 대상).
##
## 경계심(alarm 0~1)은 막 내려앉았을 때 조금 높고, 가만히 두면 풀린다. 뷰파인더가 새 곁에서 휙 움직이거나 셔터를
## 이어 누르면 오른다. 낮으면(CALM) 행동을 하고, 조금 오르면(WATCH) 두리번거리기만 하고, 더 오르면(ALERT) 경계 자세를
## 보인다. 끝까지 오르면 날아가는데(flushed), 경계 자세를 ALERT_MIN_SEC 보인 뒤에만 그런다. 갑자기 사라지면 억울하기 때문이다.
## 쌍안경은 멀리서 보는 도구라 새를 놀라게 하지 않는다. 새가 오는 확률은 이 값과 상관없다(결정 기록 2026-11-28).

enum Mood { CALM, WATCH, ALERT }

const CALM_BELOW := 0.30        # 이보다 낮으면 행동을 한다
const ALERT_AT := 0.60          # 이만큼 오르면 경계 자세
const ALERT_OFF := 0.42         # 이만큼 내려오면 경계 자세를 푼다
const CALM_RATE := 0.085         # 가만히 두면 1초에 이만큼 풀린다 (예민한 새는 천천히)
const ALERT_MIN_SEC := 0.9      # 경계 자세를 적어도 이만큼 보인 뒤에만 날아간다
const SHOT := 0.08              # 셔터 소리 한 번에 오르는 정도
const SHOT_WARY := 0.24         # 예민한 새일수록 더
const MOVE_FROM := 90.0         # 뷰파인더가 이보다 빨리(배경 칸/초) 움직이면 새가 신경 쓴다
const MOVE_RATE := 1.1          # 그때 1초에 오르는 정도 (예민한 정도를 곱한다)
const JUMP := 0.05              # 새 바로 곁으로 뷰파인더를 한 번에 옮겼을 때
const JUMP_WARY := 0.12
const NEAR := 26.0              # 새에서 이만큼(배경 칸) 안에서 움직일 때만
const REST_MIN := 1.6           # 행동과 행동 사이 (초)
const REST_MAX := 4.2
const FIRST_REST := 2.4         # 내려앉고 첫 행동까지 (초, 여기에 REST_MIN~MAX의 반을 더한다)
const SPECIAL_CHANCE := 0.34    # 할 수 있는 자리에서 다음 행동이 대표 행동일 확률
const ACT_MIN := 2.6            # 행동 하나를 이어 하는 시간 (초)
const ACT_MAX := 4.6

var wary := 0.4                 # 예민한 정도 (0.1~0.9, data/life.json)
var alarm := 0.3
var mood := Mood.WATCH
var alert_t := 0.0              # 경계 자세를 보인 시간
var act := ""                   # 지금 하는 행동 (행동 id, 없으면 "")
var act_t := 0.0
var act_sec := 0.0
var rest := 3.0
var spooked := false            # 이번에 머무는 동안 한 번이라도 경계했다


func _init(wariness := 0.4) -> void:
	wary = clampf(wariness, 0.0, 1.0)
	alarm = 0.26 + 0.24 * wary
	mood = Mood.WATCH if alarm >= CALM_BELOW else Mood.CALM


## 새로 내려앉았다: 하던 행동은 잊고, 첫 행동까지 쉬는 시간을 정한다.
func settle(rng: RandomNumberGenerator) -> void:
	act = ""
	rest = FIRST_REST + rng.randf_range(REST_MIN, REST_MAX) * 0.5


## 셔터 소리를 들었다.
func hear_shutter() -> void:
	_raise(SHOT + SHOT_WARY * wary)


## 뷰파인더가 새 곁(NEAR)에서 speed(배경 칸/초)로 delta초 동안 움직였다.
func see_move(speed: float, delta: float) -> void:
	if speed > MOVE_FROM:
		_raise(MOVE_RATE * wary * minf((speed - MOVE_FROM) / MOVE_FROM, 1.5) * delta)


## 뷰파인더가 새 바로 곁으로 한 번에 옮겨 왔다.
func see_jump() -> void:
	_raise(JUMP + JUMP_WARY * wary)


func _raise(by: float) -> void:
	alarm = minf(alarm + by, 1.2)


## 놀라서 날아갈 때인지. 경계 자세를 먼저 보인다.
func flushed() -> bool:
	return alarm >= 1.0 and mood == Mood.ALERT and alert_t >= ALERT_MIN_SEC


## 한 프레임. options: 지금 자리에서 할 수 있는 행동 [{"id": ..., "special": bool}, ...].
func tick(delta: float, rng: RandomNumberGenerator, options: Array) -> void:
	if alarm < 1.0 or mood != Mood.ALERT:   # 날아가기로 했으면 풀리지 않는다
		alarm = maxf(0.0, alarm - CALM_RATE * (1.2 - 0.6 * wary) * delta)
	if mood == Mood.ALERT:
		alert_t += delta
		if alarm < ALERT_OFF:
			mood = Mood.WATCH
			rest = maxf(rest, 1.2)
	elif alarm >= ALERT_AT:
		mood = Mood.ALERT
		alert_t = 0.0
		spooked = true
		stop_act(rng)
	else:
		mood = Mood.CALM if alarm < CALM_BELOW else Mood.WATCH
	if act != "":
		act_t += delta
		if act_t >= act_sec:
			stop_act(rng)
		return
	if mood != Mood.CALM:
		return
	rest -= delta
	if rest <= 0.0:
		start_act(pick(rng, options), rng)


## 다음 행동 고르기: 대표 행동은 SPECIAL_CHANCE, 나머지는 흔한 행동. 할 수 있는 것이 없으면 "".
static func pick(rng: RandomNumberGenerator, options: Array) -> String:
	var common := []
	var special := []
	for o: Dictionary in options:
		(special if o["special"] else common).append(String(o["id"]))
	if not special.is_empty() and (common.is_empty() or rng.randf() < SPECIAL_CHANCE):
		return special[rng.randi_range(0, special.size() - 1)]
	return common[rng.randi_range(0, common.size() - 1)] if not common.is_empty() else ""


func start_act(id: String, rng: RandomNumberGenerator) -> void:
	if id == "":
		rest = rng.randf_range(REST_MIN, REST_MAX)
		return
	act = id
	act_t = 0.0
	act_sec = rng.randf_range(ACT_MIN, ACT_MAX)


func stop_act(rng: RandomNumberGenerator) -> void:
	act = ""
	act_t = 0.0
	rest = rng.randf_range(REST_MIN, REST_MAX)
