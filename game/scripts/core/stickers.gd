class_name Stickers
extends RefCounted
## 야장 표지에 붙는 스티커: 도감이 자란 자취다(결정 기록 2026-11-28: 보상은 야장 꾸미기나 도감 정보).
## 조건은 도감 기록(Collection)만 보고 정한다. 상태가 없는 값과 함수만 둔다 (단위 시험 대상).

## [id, 무엇을 세는지, 몇]. 처음 몇 장은 금방 붙고, 나머지는 한 계절이나 한 해를 두고 모인다.
const LIST := [
	["feather", "found", 1], ["bingo", "lines", 1], ["bird", "found", 5], ["camera", "full", 1], ["moon", "night", 3], ["binoculars", "seen", 10],
	["star", "stars", 100], ["film", "full", 10], ["snow", "winter", 6], ["blossom", "spring", 6], ["sun", "summer", 6], ["maple", "autumn", 6],
	["wing", "found", 20],
]
## 표지 그림(67×89칸) 안에서 붙는 자리의 왼쪽 위 칸, 붙이는 차례대로 (디자인 원본 배치값). 제목과 웃는 도장을 가리지 않는다.
const AT := {
	"feather": Vector2i(30, 45), "bingo": Vector2i(1, 53), "camera": Vector2i(46, 66), "bird": Vector2i(18, 70), "star": Vector2i(0, 1),
	"binoculars": Vector2i(46, 47), "moon": Vector2i(50, 1), "film": Vector2i(48, 32), "wing": Vector2i(32, 70), "snow": Vector2i(1, 32),
	"blossom": Vector2i(16, 54), "sun": Vector2i(30, 31), "maple": Vector2i(1, 43),
}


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
			return c.slot_species("phase", "night")
		"winter", "spring", "summer", "autumn":
			return c.slot_species("season", what)
	return 0


## 이번에 새로 붙일 스티커들 (이미 붙인 것은 뺀다).
static func earned(c: Collection) -> Array[String]:
	var out: Array[String] = []
	for s: Array in LIST:
		if not c.stickers.has(s[0]) and count(c, s[1]) >= int(s[2]):
			out.append(String(s[0]))
	return out
