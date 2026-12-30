class_name Arrivals
extends RefCounted
## 출현표: 어떤 새가 올지의 무게. 달마다 볼 만한 정도(months 0~5)와 시간대마다 움직이는 정도(active 0~3)를 곱한다.
## 새가 얼마나 자주 오는지는 BirdRules가 정하고 여기서는 '누가'만 정한다. 화면, 도구, 보상과 상관없다(결정 기록 2026-11-28).
## 실제 개체 수 차이를 그대로 쓰면 흔한 새만 보이게 되므로 차이를 줄여 쓴다. 상태가 없는 함수만 둔다 (단위 시험 대상).

const MONTH_WEIGHT := [0.0, 0.18, 0.36, 0.58, 0.80, 1.0]
const ACTIVE_WEIGHT := [0.0, 0.12, 0.5, 1.0]
const PHASES := ["day", "dawn", "evening", "night"]


## 한 종의 무게. blend: TimeOfDay.blend 결과 [시간대 a, 시간대 b, 섞는 정도].
static func weight(sp: Dictionary, month: int, blend: Array) -> float:
	var months: Array = sp.get("months", [])
	var m := 1.0
	if months.size() == 12:
		m = MONTH_WEIGHT[clampi(int(months[clampi(month, 1, 12) - 1]), 0, 5)]
	return m * lerpf(_active(sp, String(blend[0])), _active(sp, String(blend[1])), float(blend[2]))


## 그 달 그 시간대에 올 수 있는 새인지. '지금 오는 새' 목록(Here.birds)과 같은 말이다.
static func can_come(sp: Dictionary, month: int, phase: String) -> bool:
	return weight(sp, month, [phase, phase, 0.0]) > 0.0


static func _active(sp: Dictionary, phase: String) -> float:
	var a: Dictionary = sp.get("active", {})
	return ACTIVE_WEIGHT[clampi(int(a.get(phase, 3)), 0, 3)] if not a.is_empty() else 1.0


## 지금 또 와도 되는 새들. 혼자 지내는 새(alone: 그 달들)는 같은 종이 화면에 있는 동안 뺀다. here: 화면에 있는 종의 ID들
static func free_to_come(list: Array, month: int, here: Array) -> Array:
	return list.filter(func(sp: Dictionary) -> bool: return not (sp["id"] in here and month in sp.get("alone", [])))


## 다음에 올 새의 번호. 그 달 그 시간대에 올 새가 없으면 그 달에 있는 새 가운데서, 그것도 없으면 아무 새나 고른다.
static func pick(list: Array, month: int, hour: float, roll: float) -> int:
	var blend := TimeOfDay.blend(hour)
	var now := TimeOfDay.phase(hour)
	for b: Array in [blend, ["", "", 0.0]]:   # 빈 시간대는 움직이는 정도를 보지 않는다
		var w := []
		var sum := 0.0
		for sp: Dictionary in list:
			var x := weight(sp, month, b) if b[0] == "" or _active(sp, now) > 0.0 else 0.0   # 앞뒤 시간대가 섞이는 때에도 지금 쉬는 새는 오지 않는다
			w.append(x)
			sum += x
		if sum > 0.0:
			var left := clampf(roll, 0.0, 0.999999) * sum
			for i in w.size():
				left -= w[i]
				if left < 0.0:
					return i
			return w.size() - 1
	return clampi(int(roll * list.size()), 0, list.size() - 1)
