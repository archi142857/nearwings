class_name Here
extends RefCounted
## '지금 여기서': 이달 이 시간대에 올 수 있는 새들과 그 새에 붙이는 표시, 달이 바뀌며 달라지는 새. 가방 위의 목록(ui/here_list.gd),
## 쌍안경 이름표의 작은 줄, 달이 바뀐 뒤의 알림이 쓴다. 누가 얼마나 자주 오는지는 Arrivals 그대로이고 여기서는 보여 주기만 한다.
## 상태가 없는 함수만 둔다 (단위 시험 대상). place: 어느 장소인지 (""이면 갈 수 있는 장소 가운데 가장 잘 오는 곳).

const PHASES := ["dawn", "day", "evening", "night"]
const BUSY := 2          # 그 시간대에 이만큼 움직이고 낮보다 많이 움직이면 '때' 표시
const MANY := 4          # 그 달에 이만큼 볼 만하고
const MORE := 2          # 가장 드문 달보다 이만큼 많으면 '달' 표시
const SEEN_WELL := 3     # 달이 바뀐 알림: 이만큼은 되어야 '자주 보이는 새'다


## 그 달 그 시간대에 올 수 있는 새들: [{"sp", "mark"}]. '때' 표시, '달' 표시, 나머지 차례이고 그 안에서는 잘 오는 새부터.
static func birds(list: Array, month: int, phase: String, place := "") -> Array:
	var out := []
	for i in list.size():
		var sp: Dictionary = list[i]
		if many(sp, month, place) >= 1 and _busy(sp, phase) >= 1:
			var m := mark(sp, month, phase, place)
			out.append({"sp": sp, "mark": m, "at": [["phase", "month", ""].find(m), -Arrivals.weight(sp, month, [phase, phase, 0.0], place), i]})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"] < b["at"])
	return out


## 그 새에 붙이는 표시: "phase"(그 시간대에 활발한 새), "month"(그 달에 자주 보이는 새), ""(없음). 둘 다면 시간대 것만.
static func mark(sp: Dictionary, month: int, phase: String, place := "") -> String:
	if phase != "day" and _busy(sp, phase) >= BUSY and _busy(sp, phase) > _busy(sp, "day"):
		return "phase"
	var months := SpeciesDB.months_in(sp, place)
	if months.size() == 12 and many(sp, month, place) >= MANY and many(sp, month, place) >= int(months.min()) + MORE:
		return "month"
	return ""


## 달이 was에서 now로 바뀌면 달라지는 새들: {"kind": "new"(새로 온다) | "common"(자주 보인다) | "rare"(드물어졌다), "birds": [종]}.
## 앞의 것부터 하나만. 달라지는 새가 없으면 빈 사전. 장소를 가리지 않는다: 어느 한 곳에서라도 볼 수 있으면 온 것이다.
static func change(list: Array, was: int, now: int) -> Dictionary:
	var rules := {
		"new": func(a: int, b: int) -> bool: return a == 0 and b >= 1,
		"common": func(a: int, b: int) -> bool: return a < SEEN_WELL and b >= SEEN_WELL,
		"rare": func(a: int, b: int) -> bool: return a >= SEEN_WELL and b < SEEN_WELL,
	}
	for kind: String in rules:
		var hit := list.filter(func(sp: Dictionary) -> bool: return rules[kind].call(many(sp, was), many(sp, now)))
		if not hit.is_empty():
			return {"kind": kind, "birds": hit}
	return {}


## 그 달에 볼 만한 정도 (0~5).
static func many(sp: Dictionary, month: int, place := "") -> int:
	var months := SpeciesDB.months_in(sp, place)
	return int(months[month - 1]) if months.size() == 12 else 5


static func _busy(sp: Dictionary, phase: String) -> int:
	return int(sp.get("active", {}).get(phase, 3))
