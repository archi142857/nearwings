extends "res://tests/test_case.gd"
## 쌍안경(Binoculars, 결정 기록 2026-11-04): 풍경이 손가락을 따라오기, 가장자리까지 겨누기, 가운데 새 고르기, 시야 원.

const VIEW := Rect2(12, 0, 216, 480)   # 1080×2400 폰에서 보이는 세로형 장면 (배경 칸)


func test_scene_follows_finger() -> void:
	var c := VIEW.get_center()
	for d in [Vector2(50, 0), Vector2(-30, 0), Vector2(0, 40), Vector2(12, -70)]:   # 끈 화소
		var spot := Vector2(100, 200)                                    # 장면의 어느 점
		var before := (spot - c) * 10.0                                  # 그 점의 화면 자리 (화면 가운데에서)
		var after := (spot - Binoculars.look(c, d, 10.0, VIEW)) * 10.0
		check((after - before).is_equal_approx(d), "풍경이 손가락만큼 따라온다: %s 끌면 %s" % [str(d), str(after - before)])


func test_edge_birds_can_be_centred() -> void:
	for at in [Vector2(VIEW.position.x + 10, 60), Vector2(VIEW.end.x - 10, 60), Vector2(32, 399), Vector2(120, VIEW.position.y + 22)]:
		eq(Binoculars.clamp_aim(at, VIEW), at, "가장자리 새 %s도 화면 가운데에 온다" % str(at))
	for a in [Vector2(-999, -999), Vector2(999, 999), VIEW.position, VIEW.end]:
		var held := Binoculars.clamp_aim(a, VIEW)
		check(VIEW.encloses(Rect2(held, Vector2.ZERO).grow(Binoculars.RING_CELLS)), "겨눈 곳 고리는 맨눈 장면을 벗어나지 않는다 %s" % str(a))


func test_pick_centered_prefers_nearest() -> void:
	var aim := Vector2(100, 200)
	var near_bird := Rect2(95, 195, 12, 12)     # 가운데가 (101, 201)
	var far_bird := Rect2(90, 190, 30, 30)      # 가운데가 (105, 205)
	var away := Rect2(150, 150, 10, 10)
	eq(Binoculars.pick_centered(aim, [far_bird, near_bird, away]), 1, "겨눈 곳에 가장 가까운 새")
	eq(Binoculars.pick_centered(aim, [away]), -1, "겨눈 곳에 새가 없으면 -1")
	eq(Binoculars.pick_centered(Vector2(93.5, 200), [near_bird]), 0, "그림 둘레 2칸까지는 넉넉하게 본다")
	eq(Binoculars.pick_centered(Vector2(92.5, 200), [near_bird]), -1, "그보다 멀면 아니다")


func test_view_circles() -> void:
	for vs in [Vector2(1080, 2400), Vector2(2560, 1600), Vector2(2160, 2400), Vector2(904, 2316)]:
		var cc := Binoculars.circles(vs)
		check(Binoculars.in_view(vs * 0.5, vs), "%s 화면 가운데는 시야 안" % str(vs))
		check(not Binoculars.in_view(Vector2(vs.x * 0.5, 2.0), vs), "%s 위 가운데(두 원이 만나는 곳)는 시야 밖" % str(vs))
		near((cc["left"] as Vector2).y, vs.y * 0.5, 1e-6, "두 원은 화면 가운데 높이")
		near(((cc["left"] as Vector2) + (cc["right"] as Vector2)).x * 0.5, vs.x * 0.5, 1e-6, "좌우 대칭")
