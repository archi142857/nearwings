class_name Stickers
extends RefCounted
## 야장 표지에 붙는 스티커: 도감이 자란 자취다(결정 기록 2026-11-28: 보상은 야장 꾸미기나 도감 정보).
## 조건은 도감 기록(Collection)만 보고 정한다. 상태가 없는 값과 함수만 둔다 (단위 시험 대상).

const ALL := 0   # 도감의 모든 종. 종을 더하면 따라 는다

## [id, 무엇을 세는지, 몇]. 붙기 쉬운 것부터. 첫 장은 첫 새에 붙고, 나머지는 며칠에서 석 달, 계절 것은 한 해를 두고 모인다
## (새가 35종, 42종으로 늘 때 쌍안경과 별을, 49종으로 늘 때 계절 넷과 별을, 56종으로 늘 때 별을, 63종으로 늘 때 쌍안경을, 70종으로 늘 때 계절 넷과 쌍안경과 별을 올렸다. 하루 10분씩 하는 사람이 며칠째에 받는지는 tools/play_days.py로 잰다). 앞의 조건으로 붙은 것은 떼지 않는다.
const LIST := [
	["feather", "found", 1], ["bird", "found", 15], ["moon", "night", 5], ["camera", "full", 3], ["film", "full", 10],
	["snow", "winter", 35], ["blossom", "spring", 35], ["sun", "summer", 35], ["maple", "autumn", 35],
	["binoculars", "seen", 40], ["star", "stars", 450], ["bingo", "lines", 100], ["wing", "found", ALL],
]
## 표지 그림(67×89칸) 안에서 붙는 자리의 왼쪽 위 칸, 붙이는 차례대로 (디자인 원본 배치값). 제목과 웃는 도장을 가리지 않는다.
const AT := {
	"feather": Vector2i(30, 45), "bingo": Vector2i(1, 53), "camera": Vector2i(46, 66), "bird": Vector2i(18, 70), "star": Vector2i(0, 1),
	"binoculars": Vector2i(46, 47), "moon": Vector2i(50, 1), "film": Vector2i(48, 32), "wing": Vector2i(32, 70), "snow": Vector2i(1, 32),
	"blossom": Vector2i(16, 54), "sun": Vector2i(30, 31), "maple": Vector2i(1, 43),
}


static var _all := 0


## 그 스티커에 몇이 있어야 하는지. s: LIST의 하나.
static func need(s: Array) -> int:
	if int(s[2]) != ALL:
		return s[2]
	if _all == 0:
		_all = JSON.parse_string(FileAccess.get_file_as_string("res://data/species.json"))["species"].size()
	return _all


static func count(c: Collection, what: String) -> int:
	match what:
		"found":
			return c.found_count()
		"seen":
			return c.seen_count()
		"full":
			return c.full_count()
		"stars":
			return c.total_stars()
		"lines":
			return int(c.bingo["lines"])
		"night":
			return c.met_count("night")
		"winter", "spring", "summer", "autumn":
			return c.met_count(what)
	return 0


## 이번에 새로 붙일 스티커들 (이미 붙인 것은 뺀다).
static func earned(c: Collection) -> Array[String]:
	var out: Array[String] = []
	for s: Array in LIST:
		if not c.stickers.has(s[0]) and count(c, s[1]) >= need(s):
			out.append(String(s[0]))
	return out
