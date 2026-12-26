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
