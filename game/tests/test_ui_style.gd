extends "res://tests/test_case.gd"
## 누르는 자리(UiStyle): 보이는 것이 작아도 48dp까지 받고, 겹치면 가까운 쪽이다.

const DENSITY := 2.625   # 1080×2400 폰


func test_small_things_take_near_touches() -> void:
	var tab := Rect2(300, 200, 200, 72)   # 화면 화소. 높이가 27dp라 위아래로 27화소씩 더 받는다
	for p: Vector2 in [Vector2(310, 210), Vector2(400, 175), Vector2(400, 298)]:
		eq(UiStyle.touched([tab], p, 1.0, DENSITY), 0, "%s: 조금 비껴 눌러도 된다" % str(p))
	for p: Vector2 in [Vector2(400, 172), Vector2(400, 300), Vector2(299, 240), Vector2(501, 240)]:   # 폭은 48dp보다 넓어서 그대로다
		eq(UiStyle.touched([tab], p, 1.0, DENSITY), -1, "%s: 멀면 아니다" % str(p))


func test_nearest_wins() -> void:
	var tabs := [Rect2i(0, 0, 30, 18), Rect2i(30, 0, 30, 18)]   # UI 칸 (칸 하나가 4화소)
	eq(UiStyle.touched(tabs, Vector2(29, 9), 4.0, DENSITY), 0, "왼쪽 탭의 오른쪽 끝")
	eq(UiStyle.touched(tabs, Vector2(31, 9), 4.0, DENSITY), 1, "오른쪽 탭의 왼쪽 끝")
	eq(UiStyle.touched(tabs, Vector2(35, -6), 4.0, DENSITY), 1, "위로 조금 벗어나도 그 탭")
	eq(UiStyle.touched([Rect2i(), Rect2i(0, 0, 30, 18)], Vector2(1, 1), 4.0, DENSITY), 1, "없는 것(빈 사각형)은 건너뛴다")


func test_back_gesture_edges() -> void:
	for x: float in [2.0, 1078.0]:
		check(UiStyle.at_side(x, 1080.0, DENSITY), "화면 옆 끝 %.0f" % x)
	check(not UiStyle.at_side(540.0, 1080.0, DENSITY), "가운데는 아니다")
