class_name Seasons
extends RefCounted
## 계절과 그날의 하늘. 날짜는 기기 달력이다(결정 기록: 돌아올 이유는 계절 변화로 준다). 상태가 없는 함수만 둔다 (단위 시험 대상).

const ORDER := ["spring", "summer", "autumn", "winter"]
const LABELS := {"spring": "봄", "summer": "여름", "autumn": "가을", "winter": "겨울"}
## 흩날리는 것: 계절마다 [종류, 시작 월일, 끝 월일, 흩날릴 확률]. 6시간마다 다시 정한다.
const DRIFTS := [
	["petal", 325, 425, 0.75],    # 벚꽃 잎
	["fluff", 510, 610, 0.35],    # 버드나무 솜털
	["leaf", 1005, 1130, 0.60],   # 낙엽. 12월부터는 배경이 겨울이다
	["snow", 1206, 1231, 0.45],   # 눈
	["snow", 101, 228, 0.40],
]
const DRIFTS_IN := {"farmland": ["snow"], "tidal_flat": ["snow"], "sea": ["snow"]}   # 흩날리는 것이 정해진 장소. 논과 갯벌과 바닷가에는 벚나무, 버드나무, 잎을 많이 떨구는 나무가 없다. 적지 않은 장소에는 다 흩날린다


static func of_month(month: int) -> String:
	if month >= 3 and month <= 5:
		return "spring"
	if month >= 6 and month <= 8:
		return "summer"
	if month >= 9 and month <= 11:
		return "autumn"
	return "winter"


## 지금 그곳에 흩날리는 것: petal, fluff, leaf, snow, 없으면 "". 같은 날 같은 때에는 늘 같다.
static func drift(year: int, month: int, day: int, hour: float, place: String) -> String:
	var md := month * 100 + day
	for d: Array in DRIFTS:
		if md >= int(d[1]) and md <= int(d[2]) and d[0] in DRIFTS_IN.get(place, [d[0]]):
			var slot := int(fposmod(hour, 24.0) / 6.0)
			var r := RandomNumberGenerator.new()
			r.seed = hash("%d-%d-%d-%d" % [year, month, day, slot])
			return String(d[0]) if r.randf() < float(d[3]) else ""
	return ""


## 다음에 볼 수 있는 달: months(1~12월에 볼 만한 정도 0~5)에서 month부터 차례로 찾는다. 지금 볼 수 있으면 month, 없으면 0.
static func next_month(months: Array, month: int) -> int:
	for i in 12:
		var m := (month - 1 + i) % 12
		if m < months.size() and int(months[m]) > 0:
			return m + 1
	return 0


## 이달이 지나면 한동안 볼 수 없는지 (철새의 '곧 떠나요').
static func leaving_soon(months: Array, month: int) -> bool:
	if months.size() < 12 or int(months[month - 1]) == 0:
		return false
	return int(months[month % 12]) == 0
