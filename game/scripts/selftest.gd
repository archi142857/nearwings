extends Node
## 자체 시험 (--selftest): 실제 입력을 흉내 내서 가방 메뉴, 카메라, 셔터, 뷰파인더, 쌍안경, 도감, 수채 도판, 뒤로 가기를
## 차례로 해 보고, 그때마다 맞는 소리가 났는지 본다(_heard).
## 실행: tools/check.sh 가 가상 화면에서 돌린다. 하나라도 틀리면 종료 코드 1.
## --expect_set=<벌 이름>을 주면 그 화면에서 그 벌을 골랐는지도 본다. --rotate면 화면을 돌려 본다.
## --splash_live면 로딩 화면을 띄운 채 시작해서 눌러 넘기기부터 해 본다. 소리가 켜져 있으면(기본) 음악과 가방 먹먹함도
## 보고, --sound=0이면 아무 소리도 나지 않는지 본다. 끝으로 게임 시각이 기기 시계를 따르는지 본다.

var main: Node
var failures: Array[String] = []


func run(main_node: Node) -> void:
	main = main_node
	var vs: Vector2 = main.view_px
	var cu: CanvasLayer = main.capture_ui
	var bag: CanvasLayer = main.bag

	# 0. (--splash_live) 로딩 화면: 켜면 덮여 있다가, 위로 밀면(누르면) 바로 사라지고 그 손가락은 게임에 가지 않는다
	if is_instance_valid(main.splash):
		var sp: CanvasLayer = main.splash
		await _frames(4)
		_check(is_instance_valid(sp) and sp.t < SplashPlan.FADE_START, "켜면 로딩 화면이 덮여 있다")
		var frames := 0
		var sec := 0.0   # 로딩 화면이 세는 시간 (느린 프레임은 1/30초로 친다)
		_press(Vector2(vs.x * 0.5, vs.y * 0.62), true)
		while is_instance_valid(sp) and frames < 60:
			await _frames(1)
			frames += 1
			sec += minf(get_process_delta_time(), 1.0 / 30.0)
			if frames <= 6:
				_move(Vector2(vs.x * 0.5, vs.y * (0.62 - 0.06 * frames)), Vector2(0.0, -vs.y * 0.06))
		_press(Vector2(vs.x * 0.5, vs.y * 0.26), false)
		_check(not is_instance_valid(sp), "누르면 로딩 화면이 사라진다 (%d프레임)" % frames)
		_check(sec <= SplashPlan.SKIP_FADE + 0.1, "누르면 %.2f초에 걸쳐 바로 사라진다 (%d프레임, %.2f초)" % [SplashPlan.SKIP_FADE, frames, sec])
		await _wait(0.6)
		_check(bag.is_closed(), "로딩 화면을 누른 손가락으로 가방이 열리지 않는다")
		_heard("로딩 화면", ["jingle_launch"])
		if bool(App.settings["sound"]):
			_check(not main.sound.players["jingle_launch"].playing, "소리: 넘기면 로딩 징글이 줄어 멈춘다")
	await _frames(15)
	for key: String in PixelArt.FONTS:   # 내보낸 앱에는 .ttf가 없다. 글꼴을 원본에서 읽으면 이름표와 도감 글이 비어 나온다 (0.1.8~0.1.10)
		_check(int(PixelArt.text(key, "새 Bird", Color.BLACK)["w"]) > 0, "글꼴 %s로 글이 그려진다" % key)

	# 1. 기본 화면에는 뷰파인더와 셔터가 없고, 맨 아래에 가방 윗단이 보인다
	_check(not cu.finder.visible and not cu.shutter.visible, "기본 화면에는 뷰파인더와 셔터가 없다")
	_check(bag.is_closed() and bag.bag_rect_px().position.y < vs.y and bag.bag_rect_px().position.y > vs.y * 0.9, "맨 아래에 가방 윗단만 보인다")

	# 2. 배경 벌: 화면 비율에 맞는 벌을 골랐고, 장면이 화면을 꽉 채우며 가운데에 놓였다
	var want := String(App.args.get("expect_set", ""))
	if want != "":
		_check(main.scene_set == want, "배경 벌: %s를 골라야 하는데 %s" % [want, main.scene_set])
	var scene := Rect2(Vector2.ZERO, main.scene_cells)
	var view: Rect2 = main.view_rect()
	_check(scene.grow(0.01).encloses(view), "장면이 화면을 꽉 채운다: 장면 %s, 보이는 곳 %s" % [str(scene), str(view)])
	_check(view.get_center().distance_to(scene.get_center()) < 1.0, "보이는 곳이 장면 가운데: %s" % str(view.get_center()))
	if App.args.has("hour"):
		var want_phase := TimeOfDay.phase(float(App.args["hour"]))
		_check(main.background.shown().has(want_phase), "시각 %s시 배경: %s를 그려야 하는데 %s" % [App.args["hour"], want_phase, str(main.background.shown())])
	_check(main.spawner.active_birds().size() <= BirdRules.MAX_BIRDS + 1, "새는 많아야 %d마리 (떠나는 새 하나 더)" % BirdRules.MAX_BIRDS)

	# 3. 옆으로 밀거나 조금만 위로 밀면 장면은 그대로고 가방도 닫힌 채다
	var cam_before: Vector2 = main.camera.position
	await _drag(Vector2(vs.x * 0.8, vs.y * 0.5), Vector2(-vs.x * 0.5, -vs.y * 0.05))
	await _wait(0.6)
	_check(main.camera.position.distance_to(cam_before) < 0.01 and bag.is_closed(), "옆으로 밀어도 장면이 그대로다")
	await _drag(Vector2(vs.x * 0.5, vs.y * 0.55), Vector2(0.0, -vs.y * 0.12))
	await _until(func() -> bool: return bag.is_closed(), 3.0)
	_check(bag.is_closed() and main.camera.position.distance_to(cam_before) < 0.01, "1/4보다 덜 밀면 닫힌 채로 돌아온다")
	await _drag(Vector2(vs.x * 0.5, vs.y - 3.0), Vector2(0.0, -vs.y * 0.4))
	await _wait(0.6)
	_check(bag.is_closed(), "맨 아래 가장자리에서 시작한 밀기는 받지 않는다 (홈 제스처 자리)")
	_heard("덜 밀고 놓기", ["sfx_bag_drag"], ["sfx_bag_open", "sfx_bag_close"])

	# 4. 위로 밀면 가방이 열리고 시선이 화면 높이만큼 내려간다
	await _open_bag(vs)
	_check(bag.is_open(), "위로 밀면 가방이 열린다")
	_check(absf(main.camera.position.y - main.cam_base.y - main.view_cells.y) < 1.0, "시선이 화면 높이만큼 내려갔다")
	var top_share: float = bag.top_px() / vs.y
	_check(top_share > 0.4 and top_share < 0.6, "열린 가방은 화면 아래쪽 반쯤 (윗단 %.2f)" % top_share)
	_heard("가방 열기", ["sfx_bag_drag", "sfx_bag_open", "sfx_tool_settle"], ["sfx_bag_close"])
	if bool(App.settings["sound"]):   # 공원 음악과 환경음이 돌고, 가방을 열면 World 버스가 먹먹해진다
		_check(main.sound.music.park.playing, "소리: 공원 음악이 돈다")
		_check(main.sound.ambience.loops["amb_urban_river_park_bed"].playing, "소리: 환경음이 돈다")
		_check(not main.sound.ambience.loops["amb_urban_river_park_night"].playing, "소리: 낮에는 풀벌레를 돌리지 않는다")
		_check(_world_hz() < 1500.0, "소리: 가방을 열면 공원 소리가 먹먹하다 (%.0f Hz)" % _world_hz())
	else:
		_check(main.sound.music.park == null and main.sound.ambience.loops.is_empty(), "소리를 끄면 음악과 환경음을 만들지도 않는다")

	# 5. 가방에서 도감을 누르면 도감이 열리고, 뒤로 가기로 닫으면 가방이 그대로 있다
	await _click(bag.item_center("dogam"))
	await _wait(main.sound.music.bank.dex_sec + 0.3)
	_check(main.dex_ui.is_open(), "가방에서 도감 열기")
	_heard("도감 열기", ["sfx_tool_press", "sfx_take_dogam", "sfx_dex_open"])
	if bool(App.settings["sound"]):
		_check(main.sound.music.dex.playing and main.sound.music.park.stream_paused, "소리: 도감을 펴면 도감 곡으로 바뀐다")
		_check(_world_hz() > 15000.0, "소리: 도감 곡은 먹먹하지 않다 (%.0f Hz)" % _world_hz())
		for b in ["Ambience", "Birds"]:
			_check(_bus_db(b) < -15.0, "소리: 도감을 보는 동안 공원 소리는 작다 (%s %.0fdB)" % [b, _bus_db(b)])
	main.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(2)
	_check(not main.dex_ui.is_open() and bag.is_open(), "뒤로 가기로 도감만 닫힌다")
	await _wait(main.sound.music.bank.dex_sec + 0.2)
	_heard("도감 덮기", ["sfx_dex_close"])
	if bool(App.settings["sound"]):
		_check(not main.sound.music.dex.playing and not main.sound.music.park.stream_paused, "소리: 도감을 덮으면 공원 음악으로 돌아온다")
		_check(_world_hz() < 1500.0, "소리: 다시 가방 속처럼 먹먹하다 (%.0f Hz)" % _world_hz())
		_check(_bus_db("Birds") > -0.1, "소리: 공원 소리가 제 크기로 돌아온다")

	# 6. 카메라를 누르면 가방이 닫히고 뷰파인더와 셔터가 나온다
	await _click(bag.item_center("camera"))
	await _until(func() -> bool: return bag.is_closed(), 3.0)
	_check(main.tool == "camera" and cu.finder.visible and cu.shutter.visible, "카메라를 꺼내면 뷰파인더와 셔터가 나온다")
	_heard("카메라 꺼내기", ["sfx_tool_press", "sfx_take_camera", "sfx_bag_close"])
	if bool(App.settings["sound"]):
		_check(_world_hz() > 15000.0, "소리: 가방을 닫으면 다시 또렷하다 (%.0f Hz)" % _world_hz())
	_check(cu.shutter.get_rect().end.y <= bag.hint_top_px() + 1.0, "셔터는 가방 윗단·화살표 위에 있다")
	var day_hour: float = main.clock_hour   # 해가 지면 괄호와 화살표가 밝은 색으로 바뀌고, 날이 밝으면 돌아온다
	main.clock_hour = 22.0
	await _wait(main.LINE_SEC + 0.2)
	_check(cu.finder.color.is_equal_approx(PixelArt.COL["tag"]) and bag.arrows_lit.visible and bag.arrows.modulate.a < 0.01, "밤에는 괄호와 화살표가 밝다")
	main.clock_hour = day_hour
	await _wait(main.LINE_SEC + 0.2)
	_check(cu.finder.color.is_equal_approx(PixelArt.COL["ink"]) and not bag.arrows_lit.visible, "낮에는 괄호와 화살표가 먹색이다")

	# 7. 앉은 새에 맞추고 셔터를 누르면 도감에 오른다 (앉은 새가 보일 때까지 최대 10초 기다린다)
	var target: Bird = null
	var waited := 0.0
	while target == null and waited < 10.0:
		for b in main.spawner.active_birds():
			if b.state == Bird.State.PERCHED and main.play_rect().encloses(b.drawn_rect()):
				target = b
				break
		if target == null:
			await _wait(0.2)
			waited += 0.2
	if target == null:
		failures.append("셔터: 화면 안에 앉은 새가 없어 시험하지 못했다")
	else:
		_check(_feet_on_perch(target), "앉은 %s의 발이 앉은 점에 있다" % target.sp["ko"])
		var r: Rect2 = target.drawn_rect()
		cu.move_finder_to((r.get_center() - main.view_rect().position) * main.bg_px)
		var count_before := int(main.collection.entry(target.sp["id"]).get("photo", 0))
		await _click(cu.shutter.get_rect().get_center())
		var count_after := int(main.collection.entry(target.sp["id"]).get("photo", 0))
		_check(count_after == count_before + 1 and main.collection.has_photo(target.sp["id"]), "셔터: %s 찍기 ('사진')" % target.sp["ko"])
		await _wait(0.6)
		_heard("새로 찾은 새 찍기", ["sfx_shutter", "jingle_new", "sfx_stamp"], ["sfx_photo_again", "sfx_photo_empty", "jingle_page"])

	# 8. 빈 곳을 짧게 누르면 뷰파인더가 그 자리로 온다
	var fc0: Vector2 = cu.finder.get_rect().get_center()
	var tap := Vector2(vs.x * (0.75 if fc0.x < vs.x * 0.5 else 0.25), vs.y * 0.45)
	await _click(tap)
	var fc: Vector2 = cu.finder.get_rect().get_center()
	_check(fc.distance_to(tap) < maxf(vs.x, vs.y) * 0.12, "짧게 누르기: 뷰파인더 %s, 누른 곳 %s" % [str(fc.round()), str(tap.round())])

	# 9. 빈 곳을 누른 채 아래로 끌면 뷰파인더가 손가락을 따라온다
	var from := Vector2(vs.x * (0.25 if fc.x > vs.x * 0.5 else 0.75), vs.y * 0.3)
	var by := Vector2(0.0, vs.y * 0.15)
	await _drag(from, by)
	var after: Vector2 = cu.finder.get_rect().get_center()
	_check(after.distance_to(from + by) < maxf(vs.x, vs.y) * 0.12, "빈 곳에서 끌기: 뷰파인더 %s, 손가락 %s" % [str(after.round()), str((from + by).round())])

	# 10. 뷰파인더를 잡고 끌면 따라온다 (위로 끌어도 가방이 열리지 않는다)
	var start: Vector2 = cu.finder.get_rect().get_center()
	var move := Vector2(vs.x * 0.5, vs.y * 0.3) - start
	if move.length() < vs.x * 0.1:
		move = Vector2(vs.x * 0.2, -vs.y * 0.05)
	await _drag(start, move)
	var moved: Vector2 = cu.finder.get_rect().get_center()
	_check((moved - start).dot(move.normalized()) > move.length() * 0.5 and bag.is_closed(), "뷰파인더 끌기: %s → %s (끈 거리 %s)" % [str(start.round()), str(moved.round()), str(move.round())])

	# 11. 가방을 열고 아래로 밀면 닫히고, 위쪽 흐린 바닥을 눌러도 닫힌다. 카메라는 그대로 들고 있다
	await _open_bag(vs)
	_check(not cu.finder.visible, "가방을 열면 뷰파인더와 셔터가 숨는다")
	await _drag(Vector2(vs.x * 0.5, vs.y * 0.25), Vector2(0.0, vs.y * 0.35))
	await _until(func() -> bool: return bag.is_closed(), 3.0)
	_check(bag.is_closed() and cu.finder.visible, "아래로 밀면 닫히고 카메라는 그대로")
	await _open_bag(vs)
	await _click(Vector2(vs.x * 0.5, bag.top_px() * 0.4))
	await _until(func() -> bool: return bag.is_closed(), 3.0)
	_check(bag.is_closed(), "흐린 바닥을 누르면 닫힌다")
	await _open_bag(vs)
	main.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _until(func() -> bool: return bag.is_closed(), 3.0)
	_check(bag.is_closed(), "뒤로 가기로 가방이 닫힌다")

	# 12. 뒤로 가기: 든 도구를 넣으면 뷰파인더와 셔터가 사라진다
	main.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(2)
	_check(main.tool == "" and not cu.finder.visible and not cu.shutter.visible, "뒤로 가기로 카메라를 넣는다")
	_heard("카메라 넣기", ["sfx_ui_back"])

	# 13. 쌍안경: 가방에서 꺼내면 장면이 2배가 되고, 끄는 방향으로 시야가 옮겨 가며, 새를 겨눈 곳에 1초쯤 두면 '동정'
	await _open_bag(vs)
	await _click(bag.item_center("binoculars"))
	await _until(func() -> bool: return bag.is_closed() and main.bino_amount >= 0.999, 3.0)
	_check(main.tool == "binoculars" and not cu.finder.visible and not cu.shutter.visible, "쌍안경을 들면 뷰파인더와 셔터가 없다")
	_check(absf(main.camera.zoom.x - main.bg_px * Binoculars.ZOOM) < 0.01, "쌍안경 시야는 장면 2배 (%.2f, 배경 칸 %.2f화소)" % [main.camera.zoom.x, main.bg_px])
	var aim0: Vector2 = main.bino_aim
	await _drag(Vector2(vs.x * 0.4, vs.y * 0.45), Vector2(vs.x * 0.15, 0.0))
	_check(main.bino_aim.x > aim0.x + 1.0 and bag.is_closed(), "끄는 방향으로 시야가 옮겨 간다 (%.1f → %.1f)" % [aim0.x, main.bino_aim.x])
	await _drag(Vector2(vs.x * 0.5, vs.y * 0.6), Vector2(0.0, -vs.y * 0.3))
	await _wait(0.4)
	_check(bag.is_closed(), "쌍안경을 들었을 때 화면 가운데에서 위로 밀면 가방 대신 시야가 옮겨 간다")
	var bird: Bird = null
	var waited2 := 0.0
	while bird == null and waited2 < 10.0:
		for b in main.spawner.active_birds():
			if b.state == Bird.State.PERCHED and main.play_rect().encloses(b.drawn_rect()):
				bird = b
				break
		if bird == null:
			await _wait(0.2)
			waited2 += 0.2
	if bird == null:
		failures.append("쌍안경: 화면 안에 앉은 새가 없어 시험하지 못했다")
	else:
		_check(_feet_on_perch(bird), "앉은 %s의 발이 앉은 점에 있다" % bird.sp["ko"])
		var photographed: bool = main.collection.has_photo(bird.sp["id"])
		main.bino_aim = bird.drawn_rect().get_center()
		await _wait(Binoculars.HOLD_SEC * 0.5)
		_check(not main.collection.has_seen(bird.sp["id"]), "쌍안경: 겨누자마자는 알아보지 않는다")
		await _wait(Binoculars.HOLD_SEC * 0.8)
		_check(main.collection.has_seen(bird.sp["id"]), "쌍안경: %s를 1초쯤 겨누면 '동정'" % bird.sp["ko"])
		await _wait(0.2)
		_check(main.bino_ui.tag_visible() and main.bino_ui.tag.name_text == Texts.name(bird.sp), "쌍안경: 이름표 '%s'" % main.bino_ui.tag.name_text)
		_check(main.bino_ring >= 1.0, "쌍안경: 동정한 새가 고리 안에 있는 동안 고리는 다 찬 채")
		await _wait(0.6)
		_check(int(main.collection.entry(bird.sp["id"]).get("seen", 0)) == 1, "쌍안경: 계속 겨누고 있어도 한 번만 센다")
		_heard("쌍안경으로 알아보기", ["jingle_page" if photographed else "sfx_binoculars_id", "sfx_stamp"])
	await _drag(Vector2(vs.x * 0.5, bag.hint_top_px() + 4.0), Vector2(0.0, -vs.y * 0.36))
	await _until(func() -> bool: return bag.is_open() and not bag.is_settling(), 4.0)
	_check(bag.is_open() and main.bino_amount < 0.01 and absf(main.camera.zoom.x - main.bg_px) < 0.01, "가방 자리에서 위로 밀면 가방이 열리고 쌍안경 시야가 걷힌다")
	main.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _until(func() -> bool: return bag.is_closed() and main.bino_amount >= 0.999, 3.0)
	_check(main.tool == "binoculars" and main.bino_amount >= 0.999, "가방을 닫으면 쌍안경을 그대로 들고 있다")
	main.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _wait(Binoculars.RAISE_SEC + 0.2)
	_check(main.tool == "" and main.bino_amount <= 0.0 and absf(main.camera.zoom.x - main.bg_px) < 0.01, "뒤로 가기로 쌍안경을 넣으면 맨눈으로 돌아온다")

	# 14. 도감 쪽: 찾은 새의 칸을 누르면 펼쳐지고 받은 도장이 찍힌다. 그림판을 누르면 수채 도판이 붙고, 다시 누르거나
	#     뒤로 가면 도판만 떨어진다. 도판이 붙은 채 '‹ 도감'을 누르면 격자로 돌아간다
	var dex: CanvasLayer = main.dex_ui
	await _open_bag(vs)
	await _click(bag.item_center("dogam"))
	await _frames(5)
	main.sound.played.clear()
	await _open_page()
	_check(dex.page_open() and not dex.plate_open(), "도감: 찾은 새의 칸을 누르면 도감 쪽이 펼쳐진다")
	await _wait(0.8)
	_heard("도감 쪽 펼치기", ["sfx_dex_card", "sfx_dex_detail", "sfx_stamp"])
	var board: Vector2 = Rect2(dex.page["board"]).get_center() * dex.u
	await _click(board)
	await _wait(0.3)
	var paper: Rect2 = dex.plate_card.get_global_rect()
	_check(dex.plate_open() and dex.plate.modulate.a == 1.0, "도판: 그림판을 누르면 붙는다")
	_check(paper.has_point(board) and paper.position.x >= 0.0 and paper.end.x <= vs.x, "도판: 그림판 자리에, 화면 폭 안에 붙는다 %s" % str(paper))
	_heard("도판 붙이기", ["sfx_plate_on"])
	await _click(board)
	await _wait(0.4)
	_check(dex.page_open() and not dex.plate_open() and not dex.plate.visible, "도판: 다시 누르면 떨어진다")
	_heard("도판 떼기", ["sfx_plate_off"])
	await _click(board)
	main.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _wait(0.4)
	_check(dex.page_open() and not dex.plate_open() and not dex.plate.visible, "도판: 뒤로 가기로 도판만 떨어진다")
	await _click(board)
	await _click(Rect2(dex.page["back"]).get_center() * dex.u)
	_check(dex.is_open() and not dex.page_open() and not dex.plate.visible, "도판이 붙어 있어도 '‹ 도감'을 누르면 격자로 돌아간다")
	await _click(dex.band_back.get_center())
	_check(not dex.is_open() and bag.is_open(), "'‹ 가방'을 누르면 도감을 덮는다")
	main.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _until(func() -> bool: return bag.is_closed(), 3.0)

	# 15. (--rotate) 화면을 돌리면 벌과 가방 배치를 다시 고르고, 앉아 있던 새는 새 장면 안에 다시 앉는다
	if App.args.has("rotate"):
		var before_set: String = main.scene_set
		var size: Vector2i = main.get_tree().root.size
		main.get_tree().root.size = Vector2i(size.y, size.x)   # 기기를 돌린 것처럼 창 크기만 바꾼다
		await _frames(20)
		var want2 := Layout.choose_set(Vector2(size.y, size.x), main.set_sizes)
		_check(main.scene_set == want2, "돌린 뒤 배경 벌: %s → %s (기대 %s)" % [before_set, main.scene_set, want2])
		var scene2 := Rect2(Vector2.ZERO, main.scene_cells)
		var seated := 0
		for b in main.spawner.active_birds():
			if b.state == Bird.State.PERCHED:
				seated += 1
				_check(scene2.encloses(b.drawn_rect()), "돌린 뒤 %s가 장면 안에 앉아 있다" % b.sp["ko"])
		_check(seated > 0, "돌린 뒤에도 앉아 있는 새가 있다")
		var vs2: Vector2 = main.view_px
		await _open_bag(vs2)
		var br: Rect2 = bag.bag_rect_px()
		_check(bag.is_open() and br.position.x >= 0.0 and br.end.x <= vs2.x + 1.0, "돌린 뒤 가방이 화면 안에 열린다: %s" % str(br))
		await _click(bag.item_center("dogam"))   # 도판을 붙인 채 돌리면 새 화면 폭에 맞춰 다시 붙는다
		await _frames(5)
		await _open_page()
		await _click(Rect2(dex.page["board"]).get_center() * dex.u)
		main.get_tree().root.size = size
		await _wait(0.3)
		var again: Rect2 = dex.plate_card.get_global_rect()
		_check(dex.plate_open() and again.has_point(Rect2(dex.page["board"]).get_center() * dex.u) and again.end.x <= size.x, "도판을 붙인 채 돌려도 그림판 자리에 있다: %s" % str(again))

	# 16. 게임 시각은 기기 시계다 (결정 기록 2026-10-23). --hour로 멈춘 것을 풀면 기기 시각으로 간다
	main.clock_frozen = false
	await _frames(2)
	var dh := absf(main.clock_hour - TimeOfDay.real_hour())
	_check(minf(dh, 24.0 - dh) < 1.0 / 60.0, "게임 시각은 기기 시계 (%s, 기기 %s)" % [TimeOfDay.format(main.clock_hour), TimeOfDay.format(TimeOfDay.real_hour())])

	_heard("끝", [])
	for f in failures:
		printerr("자체 시험 실패: " + f)
	print("자체 시험 %s (배경 %s)" % ["통과" if failures.is_empty() else "실패 %d건" % failures.size(), main.scene_set])
	App.quit(0 if failures.is_empty() else 1)


func _open_bag(vs: Vector2) -> void:
	await _drag(Vector2(vs.x * 0.5, vs.y * 0.62), Vector2(0.0, -vs.y * 0.36))
	await _until(func() -> bool: return main.bag.is_open() and not main.bag.is_settling(), 4.0)


## 도감 격자에서 찾은 새 가운데 첫 칸을 누른다.
func _open_page() -> void:
	var dex: CanvasLayer = main.dex_ui
	for i in main.db.list.size():
		if main.collection.is_found(main.db.list[i]["id"]):
			var card: Control = dex.grid.get_child(i)
			dex.scroll.ensure_control_visible(card)
			await _frames(2)
			await _click(card.get_global_rect().get_center())
			return


## 그려진 그림의 발끝 줄에서 앉은 점의 양옆 두 칸 안에 발이 있는지 (좌우를 뒤집은 그림도). 헤엄치는 새는 발이 물속이라 보지 않는다.
func _feet_on_perch(b: Bird) -> bool:
	if b.sprite.texture != b.sp["tex"]["stand"]:
		return true
	var img: Image = b.sprite.texture.get_image()
	var w := img.get_width()
	var left := false
	var right := false
	for c in w:
		if img.get_pixel(w - 1 - c if b.sprite.flip_h else c, SpeciesDB.feet_row(b.sp)).a > 0.5:
			var off: float = (b.position.x + b.sprite.position.x - b.feet.x) / b.bird_cell + c + 0.5
			left = left or (off < 0.3 and off > -2.0)
			right = right or (off > -0.3 and off < 2.0)
	return left and right


## 앞에서 부른 뒤로 want의 소리가 모두 났고 no의 소리는 나지 않았는지. 소리를 끈 판이면 아무 소리도 없어야 한다.
func _heard(what: String, want: Array, no: Array = []) -> void:
	var played: Dictionary = main.sound.played
	if bool(App.settings["sound"]):
		for id: String in want:
			_check(played.has(id), "소리 (%s): %s가 나야 한다" % [what, id])
		for id: String in no:
			_check(not played.has(id), "소리 (%s): %s가 나면 안 된다" % [what, id])
	else:
		_check(played.is_empty(), "소리를 끄면 아무 소리도 나지 않는다 (%s: %s)" % [what, str(played.keys())])
	played.clear()


## 공원 소리의 저역 통과 (가방을 열면 내려간다).
func _world_hz() -> float:
	return (AudioServer.get_bus_effect(AudioServer.get_bus_index("World"), 0) as AudioEffectLowPassFilter).cutoff_hz


func _bus_db(bus: String) -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))


func _check(cond: bool, what: String) -> void:
	if not cond:
		failures.append(what)


func _frames(n: int) -> void:
	for i in n:
		await main.get_tree().process_frame


func _wait(sec: float) -> void:
	await main.get_tree().create_timer(sec).timeout


## cond가 참이 될 때까지 (최대 sec초) 기다린다.
func _until(cond: Callable, sec: float) -> void:
	var t := 0.0
	while not cond.call() and t < sec:
		await _wait(0.05)
		t += 0.05
	await _frames(2)


func _press(pos: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = pos
	e.global_position = pos
	Input.parse_input_event(e)


func _move(pos: Vector2, rel: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.global_position = pos
	e.relative = rel
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(e)


func _click(pos: Vector2) -> void:
	_press(pos, true)
	await _frames(2)
	_press(pos, false)
	await _frames(3)


func _drag(from: Vector2, by: Vector2) -> void:
	_press(from, true)
	await _frames(2)
	var steps := 6
	for i in steps:
		_move(from + by * (i + 1) / steps, by / steps)
		await _frames(1)
	_press(from + by, false)
	await _frames(3)
