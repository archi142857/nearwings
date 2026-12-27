extends "res://tests/test_case.gd"
## 흩날리는 것(Drift): 오래 켜 두어도 화면 어디에나 고르게 내린다.

const VIEW := Rect2(0, 0, 240, 480)


func test_stays_even() -> void:
	seed(5)
	for kind: String in ["snow", "petal"]:
		var d := Drift.new()
		d.set_kind(kind, VIEW)
		var n := {Vector2i(0, 0): 0, Vector2i(1, 0): 0, Vector2i(0, 1): 0, Vector2i(1, 1): 0}
		for i in 4000:   # 400초
			d._process(0.1)
			if i > 1500 and i % 20 == 0:   # 처음 뿌린 것이 다 지나간 뒤
				for b in d.bits:
					if VIEW.has_point(Vector2(b["x"], b["y"])):
						n[Vector2i(int(b["x"] > 120.0), int(b["y"] > 240.0))] += 1
		var all: float = n.values().reduce(func(a: int, b: int) -> int: return a + b)
		for q: Vector2i in n:
			check(n[q] / all > 0.17, "%s: 네 곳 가운데 %s에도 내린다 (%.2f)" % [kind, str(q), n[q] / all])
		d.free()


## 보는 동안 날씨가 바뀌면 위에서부터 내려오기 시작하고, 그치면 내리던 것만 마저 떨어진다. 화면이 바뀌면 벌써 내리던 것처럼 뿌린다.
func test_weather_changes_slowly() -> void:
	seed(5)
	var d := Drift.new()
	d.set_kind("", VIEW)
	d.set_kind("snow", VIEW)
	var n := d.bits.size()
	check(n > 20 and d.bits.all(func(b: Dictionary) -> bool: return b["y"] <= d.area.position.y), "내리기 시작할 때 화면에는 아직 눈이 없다 (%d조각)" % n)
	for i in 600:
		d._process(0.1)
	check(d.bits.any(func(b: Dictionary) -> bool: return b["y"] > VIEW.size.y * 0.8), "아래까지 내려온다")
	d.set_kind("", VIEW)
	eq(d.bits.size(), n, "그쳐도 내리던 눈은 남는다")
	for i in 100:
		d._process(0.1)
	check(not d.bits.is_empty() and d.bits.size() < n, "땅에 닿은 것부터 사라진다 (%d조각)" % d.bits.size())
	d.set_kind("snow", VIEW)
	d.set_kind("", VIEW)
	for i in 2000:
		if d.kind != "":
			d._process(0.1)
	check(d.bits.is_empty() and d.kind == "", "다 떨어지면 끝난다")
	d.set_kind("snow", VIEW)
	d.set_kind(d.wanted, Rect2(0, 0, 480, 240))
	check(d.bits.any(func(b: Dictionary) -> bool: return b["y"] > 120.0), "화면을 돌리면 온 화면에 뿌린다")
	d.free()
