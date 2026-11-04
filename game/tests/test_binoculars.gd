extends "res://tests/test_case.gd"
## 쌍안경(Binoculars, 결정 기록 2026-11-04): 겨누기, 시야가 맨눈 장면 밖으로 나가지 않기, 가운데 새 고르기, 시야 원.

const VIEW := Rect2(12, 0, 216, 480)   # 1080×2400 폰에서 보이는 세로형 장면 (배경 칸)


func test_camera_stays_inside_naked_eye_view() -> void:
	var half := VIEW.size / Binoculars.ZOOM * 0.5
	for a in [VIEW.position, VIEW.end, VIEW.get_center(), Vector2(0, 0), Vector2(999, -50)]:
		var aim := Binoculars.clamp_aim(a, VIEW)
		check(VIEW.grow(0.001).has_point(aim), "겨눈 곳은 맨눈 장면 안 %s" % str(aim))
		var c := Binoculars.camera_center(aim, VIEW)
		var win := Rect2(c - half, half * 2.0)
		check(VIEW.grow(0.001).encloses(win), "시야는 맨눈 장면 밖이 보이지 않는다 %s" % str(win))
	eq(Binoculars.camera_center(VIEW.get_center(), VIEW), VIEW.get_center(), "가운데를 겨누면 시야도 가운데")


func test_edge_birds_can_be_aimed() -> void:
	# 장면 가장자리에 앉은 새: 시야는 멈춰도 겨눈 곳(고리)이 새까지 간다
	var bird := Rect2(VIEW.position + Vector2(4, 90), Vector2(14, 14))
	var aim := VIEW.get_center()
	for i in 200:   # 새 쪽으로 조금씩 끈다 (화소)
		aim = Binoculars.look(aim, (bird.get_center() - aim).limit_length(3.0) * 10.0, 10.0, VIEW)
		if Binoculars.pick_centered(aim, [bird]) == 0:
			break
	var half := VIEW.size / Binoculars.ZOOM * 0.5
	check(Binoculars.camera_center(aim, VIEW).x > bird.end.x, "시야는 장면 가장자리에서 멈춰 새가 화면 가운데에 오지 않는다")
	check(Binoculars.camera_center(aim, VIEW).x - half.x >= VIEW.position.x - 0.001, "시야 왼쪽 끝은 맨눈 장면 안")
	eq(Binoculars.pick_centered(aim, [bird]), 0, "끌어서 가장자리 새를 겨눌 수 있다")


func test_drag_moves_view_the_same_way() -> void:
	var a := Binoculars.look(VIEW.get_center(), Vector2(50, 0), 10.0, VIEW)
	check(a.x > VIEW.get_center().x, "오른쪽으로 끌면 오른쪽을 본다")
	near(a.x - VIEW.get_center().x, 5.0, 1e-6, "끈 화소 ÷ 배율만큼")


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
