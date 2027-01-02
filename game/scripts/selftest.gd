extends Node
## 자체 시험 (--selftest): 실제 입력을 흉내 내서 가방 메뉴, 설정, 카메라(렌즈, 초점, 별, 인화지), 새의 경계심과 행동, 쌍안경, 도감
## (설명·사진·단서·목표 쪽, 수채 도판), 뒤로 가기를 차례로 해 보고, 그때마다 맞는 소리가 났는지 본다(_heard).
## 실행: tools/check.sh 가 가상 화면에서 돌린다. 하나라도 틀리면 종료 코드 1.
## --expect_set=<벌 이름>을 주면 그 화면에서 그 벌을 골랐는지도 본다. --rotate면 화면을 돌려 본다.
## --splash_live면 로딩 화면을 띄운 채 시작해서 눌러 넘기기부터 해 본다. 소리가 켜져 있으면(기본) 음악과 가방 먹먹함도
## 보고, --sound=0이면 아무 소리도 나지 않는지 본다. 끝으로 게임 시각이 기기 시계를 따르는지 본다.
## --nodraw면 화면을 그리지 않는다: 맥의 시뮬레이터는 CPU로 그려서 한 장에 몇 초씩 걸린다. --say면 본 것마다 한 줄씩 적는다.

var main: Node
var failures: Array[String] = []


func run(main_node: Node) -> void:
	main = main_node
	RenderingServer.render_loop_enabled = not App.args.has("nodraw")
	Share.dir = main.collection.path.get_basename() + "_share"
	var vs: Vector2 = main.view_px
	var cu: CanvasLayer = main.capture_ui
	var bag: CanvasLayer = main.bag

	# 0. (--splash_live) 로딩 화면: 켜면 덮여 있다가, 위로 밀면(누르면) 바로 사라지고 그 손가락은 게임에 가지 않는다
	if is_instance_valid(main.splash):
		var sp: CanvasLayer = main.splash
		await _frames(1)
		_check(sp.visible and not main.background.visible and not bag.visible, "첫 프레임에는 로딩 그림만 그린다")
		await _frames(3)
		_check(main.background.visible and bag.visible and not main.dex_ui.visible, "그다음에 공원을 켠다")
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

	# 1. 공원이 보이면 여기가 어디이고 언제인지 이름표가 뜬다. 뷰파인더와 셔터는 없고, 맨 아래에 가방 윗단이 보인다
	_check(main.here_label.busy and main.here_label.told == [main.place, main.month, TimeOfDay.phase(main.sky_hour)], "공원이 보이면 이름표가 뜬다")
	var name_tag := Rect2(main.here_label.tag.pic.position, main.here_label.tag.pic.size)
	_check(Rect2(0.0, UiStyle.insets().y, vs.x, vs.y).encloses(name_tag), "공원 이름표가 화면 안에 있다 %s" % str(name_tag))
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
	var dice: int = App.rng.state
	var here: Array = main.spawner.active_birds().map(func(b: Bird) -> String: return b.sp["id"])
	var alone: Array = main.db.list.filter(func(sp: Dictionary) -> bool: return main.month in sp["alone"] and not sp["id"] in here and Arrivals.weight(sp, main.month, TimeOfDay.blend(main.sky_hour), main.place) > 0.0)
	if not alone.is_empty():   # 혼자 지내는 새가 다 벌써 와 있는 수도 있다
		var picks := func() -> int: return range(600).filter(func(_i: int) -> bool: return main.spawner.next_species()["id"] == alone[0]["id"]).size()
		var loner: Bird = main.spawner._make(alone[0])
		var with_loner: int = picks.call()
		loner.free()
		var without: int = picks.call()
		_check(with_loner == 0 and without > 0, "혼자 지내는 새가 와 있으면 같은 종은 또 안 온다 (%s %d번, 없을 때 %d번)" % [alone[0]["ko"], with_loner, without])
	var owl: Bird = main.spawner._make(main.db.by_id["otus_semitorques"])
	var heard: Dictionary = main.sound.played.duplicate()
	for what: String in ["in", "out", "pass", "flush"]:
		main.sound.play_bird(owl, what)
	_check(main.sound.played == heard, "큰소쩍새는 소리 없이 난다")
	owl.free()
	main.sound.played.clear()
	for row: Array in [["ardea_cinerea", "shallow", "flush", ["sfx_flush_slow", "act_splash_small"], ["sfx_flush_big", "sfx_flush_water"]],
			["buteo_japonicus", "branch", "flush", ["sfx_flush_slow"], ["sfx_flush_big", "act_splash_small"]],
			["anas_zonorhyncha", "water", "flush", ["sfx_flush_water"], ["sfx_flush_slow", "act_splash_small"]],
			["aix_galericulata", "water", "act:shake:1", ["act_ruffle_water"], ["act_ruffle"]],
			["aix_galericulata", "branch", "act:shake:1", ["act_ruffle"], ["act_ruffle_water"]],
			["antigone_vipio", "paddy", "act:dig:1", ["act_dig"], ["act_dig_water"]],
			["antigone_vipio", "shallow", "act:prance:1", ["act_prance_water"], ["act_prance"]],
			["dendrocopos_leucotos", "trunk", "act:roll:1", ["act_roll"], ["act_drum"]],
			["astur_gentilis", "ground", "act:pluck:2", ["act_quill"], ["act_pluck"]],
			["numenius_arquata", "mud", "act:poke:2", ["act_poke_deep"], ["act_poke", "act_poke_deep_water"]],
			["tadorna_tadorna", "shallow", "act:sweep:1", ["act_sweep_water"], ["act_sweep"]],
			["thinornis_dubius", "shallow", "act:tremble:1", ["act_tremble_water"], ["act_tremble"]],
			["thinornis_dubius", "grass", "act:tremble:1", ["act_tremble"], ["act_tremble_water"]],
			["limosa_lapponica", "mud", "act:worm:2", ["act_worm_mud"], ["act_worm", "act_worm_water"]],
			["limosa_lapponica", "shallow", "act:drill:1", ["act_drill_water"], ["act_drill"]],
			["larus_canus", "water", "act:dab:1", ["act_pick_water"], ["act_pick"]],
			["calidris_alba", "sand", "act:surf:1", ["act_surf"], ["act_surf_water"]],
			["calidris_alba", "shallow", "act:surf:1", ["act_surf_water"], ["act_surf"]]]:
		var one: Bird = main.spawner._make(main.db.by_id[row[0]])
		one.kind = row[1]
		main.sound.last_at.clear()   # 바로 앞에 낸 같은 소리는 겹치지 않게 막힌다 (SAME_SEC)
		main.sound.play_bird(one, row[2])
		_heard("%s, %s, %s" % [one.sp["ko"], row[1], row[2]], row[3], row[4])
		one.free()
	App.rng.state = dice   # 뒤의 시험이 늘 같은 새로 돌게

	# 2-1. 기본 화면의 뒤로 가기는 바로 끝내지 않고 한 번 알린다
	var left := [0]
	main.leave = func() -> void: left[0] += 1
	main.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _wait(0.3)
	_check(main.back_left > 0.0 and main.notice.busy and left[0] == 0, "뒤로 가기: 한 번은 알리기만 한다")
	main.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	_check(left[0] == 1, "뒤로 가기: 한 번 더 누르면 끝낸다")
	main.leave = App.quit
	main.back_left = 0.0

	# 3. 옆으로 밀거나 조금만 위로 밀면 장면은 그대로고 가방도 닫힌 채다
	var cam_before: Vector2 = main.camera.position
	await _drag(Vector2(vs.x * 0.8, vs.y * 0.5), Vector2(-vs.x * 0.5, -vs.y * 0.05))
	await _wait(0.6)
	_check(main.camera.position.distance_to(cam_before) < 0.01 and bag.is_closed(), "옆으로 밀어도 장면이 그대로다")
	await _drag(Vector2(vs.x * 0.5, vs.y * 0.55), Vector2(0.0, -vs.y * 0.12), 14)
	await _until(func() -> bool: return bag.is_closed(), 3.0)
	_check(bag.is_closed() and main.camera.position.distance_to(cam_before) < 0.01, "1/4보다 덜 밀고 멈췄다가 놓으면 닫힌 채로 돌아온다")
	_heard("덜 밀고 놓기", ["sfx_bag_drag"], ["sfx_bag_open", "sfx_bag_close"])

	# 3-1. 짧아도 휙 밀면 열리고, 휙 내리면 닫힌다. 맨 아래에 보이는 가방 윗단을 잡고 당겨도 열린다
	await _swipe(Vector2(vs.x * 0.5, vs.y * 0.6), Vector2(0.0, -vs.y * 0.2))
	await _until(func() -> bool: return bag.is_open(), 3.0)
	_check(bag.is_open(), "짧게 휙 밀어도 가방이 열린다")
	await _swipe(Vector2(vs.x * 0.5, vs.y * 0.2), Vector2(0.0, vs.y * 0.2))
	await _until(func() -> bool: return bag.is_closed(), 3.0)
	_check(bag.is_closed(), "짧게 휙 내려도 가방이 닫힌다")
	await _drag(Vector2(vs.x * 0.5, vs.y - 3.0), Vector2(0.0, -vs.y * 0.4))
	await _until(func() -> bool: return bag.is_open(), 3.0)
	_check(bag.is_open(), "맨 아래에 보이는 가방을 잡고 당겨도 열린다")
	main.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _until(func() -> bool: return bag.is_closed(), 3.0)
	await _drag(Vector2(vs.x * 0.5, vs.y - 3.0), Vector2(0.0, -vs.y * 0.4), 0, true)
	await _until(func() -> bool: return bag.is_closed(), 3.0)
	_check(bag.is_closed(), "폰이 손짓을 가져가면(홈으로 가기) 가방은 도로 닫힌다")
	main.sound.played.clear()

	# 4. 위로 밀면 가방이 열리고 시선이 화면 높이만큼 내려간다
	await _open_bag(vs)
	_check(bag.is_open(), "위로 밀면 가방이 열린다")
	_check(absf(main.camera.position.y - main.cam_base.y - main.view_cells.y) < 1.0, "시선이 화면 높이만큼 내려갔다")
	var top_share: float = bag.top_px() / vs.y
	_check(top_share > 0.4 and top_share < 0.6, "열린 가방은 화면 아래쪽 반쯤 (윗단 %.2f)" % top_share)
	_heard("가방 열기", ["sfx_bag_drag", "sfx_bag_open", "sfx_tool_settle"], ["sfx_bag_close"])
	if bool(App.settings["sound"]):   # 공원 음악과 환경음이 돌고, 가방을 열면 World 버스가 먹먹해진다
		_check(main.sound.music.park.playing, "소리: 공원 음악이 돈다")
		_check(_bed().playing, "소리: 환경음이 돈다")
		if main.place == Places.HOME:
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
	await _settings()

	# 6. 카메라를 누르면 가방이 닫히고 뷰파인더와 셔터가 나온다
	await _click(bag.item_center("camera"))
	await _until(func() -> bool: return bag.is_closed(), 3.0)
	_check(main.tool == "camera" and cu.finder.visible and cu.shutter.visible, "카메라를 꺼내면 뷰파인더와 셔터가 나온다")
	_heard("카메라 꺼내기", ["sfx_tool_press", "sfx_take_camera", "sfx_bag_close"])
	if bool(App.settings["sound"]):
		_check(_world_hz() > 15000.0, "소리: 가방을 닫으면 다시 또렷하다 (%.0f Hz)" % _world_hz())
	_check(cu.shutter.get_rect().end.y <= bag.hint_top_px() + 1.0, "셔터는 가방 윗단·화살표 위에 있다")
	for b: Control in [cu.shutter, cu.lens_btn, cu.swap_btn]:
		_check(not cu.hint.get_rect().intersects(b.get_rect()), "카메라 안내가 단추와 겹치지 않는다")
	_check(not main.bino_ui.hint.get_rect().intersects(cu.swap_btn.get_rect()), "쌍안경 안내가 도구 바꾸기 단추와 겹치지 않는다")
	var day_hour: float = main.sky_hour   # 해가 지면 괄호와 화살표가 밝은 색으로 바뀌고, 날이 밝으면 돌아온다
	main.sky_hour = 22.0
	await _wait(main.LINE_SEC + 0.2)
	_check(cu.finder.color.is_equal_approx(PixelArt.COL["tag"]) and bag.arrows_lit.visible and bag.arrows.modulate.a < 0.01, "밤에는 괄호와 화살표가 밝다")
	main.sky_hour = day_hour
	await _wait(main.LINE_SEC + 0.2)
	_check(cu.finder.color.is_equal_approx(PixelArt.COL["ink"]) and not bag.arrows_lit.visible, "낮에는 괄호와 화살표가 먹색이다")

	# 7. 앉은 새를 괄호에 두면 초점이 맞고, 셔터를 누르면 사진과 별이 도감의 그 모습 칸에 남고 인화지가 나온다
	var target := await _perched_bird(true)
	if target == null:
		_fail("셔터: 화면 안에 앉은 새가 없어 시험하지 못했다")
	else:
		var id: String = target.sp["id"]
		_keep_still(target)
		await _frames(2)
		_check(_feet_on_perch(target), "앉은 %s의 발이 앉은 점에 있다" % target.sp["ko"])
		var at: Vector2 = main.to_screen(target.seen_rect().get_center())   # 멀리 있던 뷰파인더가, 새를 조금 비껴 눌러도 닿는 순간 그 새에 맞는다
		cu.move_finder_to(vs - at)
		var beside: Vector2 = main.to_screen(target.seen_rect().position) - Vector2(1, 1) * cu.dp(5)
		if not cu.finder_hit(beside):
			_press(beside, true)
			await _frames(2)
			_check(cu.finder.get_rect().has_point(at) and main.focus_bird == target, "새를 누르면 닿는 순간 뷰파인더가 온다: %s, 새 %s" % [str(cu.finder.get_rect().get_center().round()), str(at.round())])
			_press(beside, false)
			await _frames(2)
		_aim_finder(target)
		await _until(func() -> bool: return main.focused, 2.0)
		_check(main.focused and main.focus_bird == target, "괄호 안에 새를 두면 초점이 맞는다")
		main.sound.played.erase("sfx_drag")
		_press(cu.shutter.get_rect().get_center(), true)
		await _frames(2)
		_check(int(main.collection.entry(id).get("photo", 0)) == 1, "셔터: 손가락이 닿는 순간 %s를 찍는다 ('사진')" % target.sp["ko"])
		_press(cu.shutter.get_rect().get_center(), false)
		await _frames(3)
		_check(int(main.collection.entry(id).get("photo", 0)) == 1, "셔터: 떼어도 한 번만 찍힌다")
		var rec: Dictionary = main.collection.slot(id, "perch")
		_check(int(rec.get("stars", 0)) >= 2, "또렷하게 가운데에 찍으면 별이 둘 이상이다 (%d)" % int(rec.get("stars", 0)))
		_check(PhotoStore.load_photo(main.collection.path, id, "perch") != null, "찍은 사진이 남는다")
		_check(cu.print_card.visible, "인화지가 나온다")
		_check(main.collection.bingo["done"].has(true), "맞는 빙고 칸이 채워진다")
		_check(main.collection.bingo["marks"].any(func(m: Dictionary) -> bool: return m.get("id", "") == id and m["date"] == Collection.today()), "그 칸에 채운 새와 날이 적힌다")
		await _wait(1.1)
		_heard("새로 찾은 새 찍기", ["sfx_focus", "sfx_shutter", "sfx_print", "sfx_star_1", "sfx_star_2", "jingle_new", "sfx_stamp"], ["sfx_photo_again", "sfx_photo_empty", "jingle_page"])

		# 7-0. 떠 있는 인화지를 누르면 그 사진이 크게 펼쳐진다. 닫으면 그 새의 사진 쪽, 한 번 더 닫으면 카메라를 든 채 공원이다
		var aimed: Vector2 = cu.finder.get_rect().get_center()
		await _click(cu.print_card.position + cu.print_card.pic.size * 0.5)
		var book: Node = main.dex_ui
		_check(book.view_open() and book.page_sp["id"] == id and book.view_slot == "perch", "인화지를 누르면 그 사진이 크게 펼쳐진다")
		main.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
		await _wait(0.4)
		_check(book.page_open() and not book.view_open() and book.page_kind == "photos", "크게 본 사진을 닫으면 그 새의 사진 쪽이다")
		await _click(_on_page("back"))
		_check(not book.is_open() and bag.is_closed() and main.tool == "camera" and cu.finder.visible
				and cu.finder.get_rect().get_center().distance_to(aimed) < 1.0, "한 번 더 닫으면 카메라를 든 채 공원이다")

		# 7-0-1. 별이 같은 사진은 도감에 안 남지만, 인화지를 누르면 그 사진이 보이고 도감 사진을 그것으로 바꿀 수 있다
		_keep_still(target)
		_aim_finder(target)
		for k in 3:   # 똑같이 두 번 찍으면 별도 같다
			await _until(func() -> bool: return main.focused, 2.0)
			await _click(cu.shutter.get_rect().get_center())
			await _wait(main.SHUTTER_SEC)
			if not main.print_of["kept"]:
				break
		var stars_then := int(main.collection.slot(id, "perch")["stars"])
		_check(not main.print_of["kept"] and int(main.print_of["rec"]["stars"]) == stars_then, "별이 같으면 먼저 찍은 사진이 남는다")
		await _click(cu.print_card.home + cu.print_card.pic.size * 0.5)
		await _wait(0.3)
		_check(book.view_open() and book.view_note == "kept_same" and book.view_swap.visible, "별이 같은 사진도 크게 보이고, 바꾸는 단추가 있다")
		var sheet: Rect2 = book.view_pic.get_global_rect()
		_check(Rect2(Vector2.ZERO, vs).encloses(sheet.merge(book.view_save.get_global_rect())) and sheet.encloses(book.view_swap.get_global_rect())
				and not book.view_swap.get_global_rect().intersects(book.view_photo.get_global_rect()), "바꾸는 단추가 종이 안, 사진 아래에 있다 %s" % str(sheet))
		var taken: Dictionary = book.just["rec"]
		await _click(book.view_swap.get_global_rect().get_center())
		_check(book.view_note == "swapped" and not book.view_swap.visible and book.view_pic.get_global_rect() == sheet and int(main.collection.slot(id, "perch")["n"]) == int(taken["n"]) and book.just.is_empty(),
				"'이 사진으로 바꾸기'를 누르면 도감 사진이 바뀐다")
		main.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
		await _wait(0.3)
		await _click(_on_page("back"))

		# 7-1. 렌즈 단추를 누르면 괄호가 좁아진다. 세 번 누르면 처음 렌즈로 돌아온다
		var wide: float = cu.finder.size.x
		await _click(cu.lens_btn.get_rect().get_center())
		await _wait(0.8)
		_check(cu.lens == 1 and cu.finder.size.x < wide * 0.8, "렌즈를 바꾸면 괄호가 좁아진다 (%.0f → %.0f)" % [wide, cu.finder.size.x])
		await _click(cu.lens_btn.get_rect().get_center())
		await _click(cu.lens_btn.get_rect().get_center())
		await _wait(0.8)
		_check(cu.lens == 0 and absf(cu.finder.size.x - wide) < 2.0, "세 번 누르면 처음 렌즈다")
		_heard("렌즈 바꾸기", ["sfx_lens"])

		# 7-2. 행동하는 새를 찍으면 그 행동의 칸에 남는다. 행동하는 사이사이 나오는 앉은 그림에서 눌러도 행동 그림으로 찍힌다
		var acts: Array = target.act_options()
		if not acts.is_empty():
			var rests := func(o: Dictionary) -> bool:   # 사이사이 앉은 그림이 나오는 행동인지
				return target.sp["acts"].any(func(a: Dictionary) -> bool: return a["id"] == o["id"] and a["seq"].any(func(s: Array) -> bool: return int(s[0]) == 0))
			var with_rest := acts.filter(rests)
			target.keep_doing((acts if with_rest.is_empty() else with_rest)[0]["id"])
			await _until(func() -> bool: return (target.act_picture() == 0) != with_rest.is_empty(), 8.0)
			target.set_process(false)   # 그 그림인 채로 찍는다
			var sits: bool = target.act_picture() == 0
			var slot := target.slot()
			_aim_finder(target)
			var aimed_at := target.shot_rect()
			await _click(cu.shutter.get_rect().get_center())
			_check(slot in ["common", "special"] and main.collection.has_slot(id, slot) and target.act_picture() > 0,
					"행동하는 %s를 %s에 찍으면 %s 칸에 남는다" % [target.sp["ko"], "앉은 그림일 때" if sits else "행동 그림일 때", slot])
			_check(target.seen_rect().grow(1.0).encloses(aimed_at) and aimed_at.grow(1.0).encloses(target.seen_rect()), "미리 보인 자리에 찍힌다 (%s, %s)" % [str(aimed_at), str(target.seen_rect())])
			target.set_process(true)
			_keep_still(target)
			await _wait(0.8)

		await _full_storage(target)

		# 7-3. 많이 놀라면 경계 자세를 먼저 보이고, 그래도 놀라게 하면 날아간다
		target.mind.alarm = 0.8
		await _frames(3)
		_check(target.is_alert() and target.state == Bird.State.PERCHED, "놀라면 먼저 경계한다")
		target.mind.alarm = 1.1
		await _wait(BirdMind.ALERT_MIN_SEC + 0.3)
		_check(not is_instance_valid(target) or target.fled, "그래도 놀라게 하면 날아간다")
		_check(App.buzzed.has("flush"), "놀라 날아가면 진동이 온다")
		main.sound.played.clear()

	# 8. 빈 곳을 짧게 누르면 뷰파인더가 그 자리로 온다. 오래 대고 있다가 떼면 그대로다(엄지를 올려 둔 것)
	await _birds(false)
	var fc0: Vector2 = cu.finder.get_rect().get_center()
	var tap := Vector2(vs.x * (0.75 if fc0.x < vs.x * 0.5 else 0.25), vs.y * 0.45)
	_press(tap, true)
	await _frames(2)
	await _until(func() -> bool: return Time.get_ticks_msec() - main.touch_ms > main.TAP_MS + 50, 3.0)   # 게임이 재는 시계로 (화면이 끊기면 0.5초를 기다려도 짧게 누른 것이 된다)
	_press(tap, false)
	await _frames(2)
	_check(cu.finder.get_rect().get_center().distance_to(fc0) < 1.0, "손가락을 오래 대고 있다가 떼면 겨눈 것이 그대로다")
	await _click(tap)
	var fc: Vector2 = cu.finder.get_rect().get_center()
	_check(fc.distance_to(tap) < maxf(vs.x, vs.y) * 0.12, "짧게 누르기: 뷰파인더 %s, 누른 곳 %s" % [str(fc.round()), str(tap.round())])

	# 8-1. 뷰파인더 안을 짧게 눌러도 누른 곳이 가운데로 온다 (괄호 가장자리에 걸친 새를 누를 때)
	var inside := fc + Vector2(cu.finder.size.x * (0.3 if fc.x < vs.x * 0.5 else -0.3), 0.0)
	await _click(inside)
	_check(cu.finder.get_rect().get_center().distance_to(inside) < 3.0, "뷰파인더 안을 짧게 누르기: %s, 누른 곳 %s" % [str(cu.finder.get_rect().get_center().round()), str(inside.round())])
	fc = cu.finder.get_rect().get_center()
	var hold: Vector2 = fc + Vector2(cu.finder.size.x * 0.25, 0.0)   # 가운데서 벗어난 곳을 잡고 갔다가 되돌아와 뗀다: 튀지 않는다
	_press(hold, true)
	await _frames(2)
	for way: float in [1.0, -1.0]:
		_move(hold + Vector2(0.0, vs.y * 0.06 * (0.5 + way * 0.5)), Vector2(0.0, vs.y * 0.06 * way))
		await _frames(1)
	_press(hold, false)
	await _frames(3)
	_check(cu.finder.get_rect().get_center().distance_to(fc) < 3.0, "뷰파인더를 잡고 갔다가 되돌아와 떼면 제자리다: %s → %s" % [str(fc.round()), str(cu.finder.get_rect().get_center().round())])

	# 8-2. 날아가는 새의 꼬리 뒤를 누르면, 뗄 때 새가 앞으로 가 있어도 뷰파인더는 그 새에 있다 (누른 빈 곳으로 돌아가지 않는다)
	var flier: Bird = main.spawner._make(main.db.by_id["anas_platyrhynchos"])
	var sky: Rect2 = main.view_rect()
	flier.set_process(false)   # 화면이 느려도 누르는 동안 똑같이 0.15초만큼 날아가게 손으로 움직인다
	flier.pass_through(sky.position + sky.size * Vector2(0.0, 0.3), sky.position + sky.size * Vector2(1.0, 0.3))
	flier._process(flier.dur * 0.4)
	var tail := Vector2(flier.seen_rect().position.x, flier.seen_rect().get_center().y)
	var behind: Vector2 = main.to_screen(tail) - Vector2(cu.dp(15), 0.0)
	_press(behind, true)
	await _frames(2)
	flier._process(0.15)
	_lift(behind)
	await _frames(2)
	var flown: Vector2 = main.to_screen(flier.seen_rect().get_center())
	_check(cu.finder.get_rect().get_center().distance_to(flown) < 3.0, "날아가는 새를 누르면 뗀 뒤에도 뷰파인더가 그 새에 있다: %s, 새 %s" % [str(cu.finder.get_rect().get_center().round()), str(flown.round())])
	flier.queue_free()
	cu.move_finder_to(fc)
	for id: String in ["corvus_macrorhynchos", "garrulus_glandarius", "parus_cinereus"]:
		var comer: Bird = main.spawner._make(main.db.by_id[id])
		comer.set_process(false)
		comer._fly(Bird.State.ARRIVING, sky.position, sky.position, sky.position + Vector2(40.0, 0.0))
		_check(absf(comer.dur - comer.wing_at - Bird.WING_IN_SEC / comer.flap_speed()) < 0.001, "%s: 가까이서 날아와도 날개 소리가 앉는 순간에 끝난다" % comer.sp["ko"])
		comer.queue_free()

	# 바위 끝에 앉은 새는 안쪽을 보고 쪼고, 방파제 끝처럼 좁은 자리에서는 허공을 쪼지 않고 쉰다
	var gull: Bird = main.spawner._make(main.db.by_id["larus_canus"])
	gull.set_process(false)
	var did := []
	for row: Array in [["rock", 18.0, 0.0], ["rock", 18.0, 18.0], ["breakwater", 6.0, 3.0]]:   # 횃대, 너비, 선 자리
		gull._stop()
		gull.state = Bird.State.PERCHED
		gull.kind = row[0]
		gull.perch = {"kind": row[0], "id": row[0], "shape": "segment", "a": [sky.position.x, sky.position.y], "b": [sky.position.x + row[1], sky.position.y]}
		gull.feet = sky.position + Vector2(row[2], 0.0)
		gull.facing_left = row[2] == 0.0   # 바깥을 보고 있었다
		var can := gull.act_options().any(func(o: Dictionary) -> bool: return o["id"] == "dab")
		gull._begin_act("dab")
		did.append("쉰다" if not can else "왼쪽" if gull.facing_left else "오른쪽")
	_check(did == ["오른쪽", "왼쪽", "쉰다"], "갈매기는 바위의 왼쪽 끝과 오른쪽 끝에서 안쪽을 보고 쪼고, 방파제 끝에서는 쉰다 %s" % str(did))
	gull.queue_free()

	# 8-3. 물에 떠 있다 놀라면 날지 않고 잠수하는 새
	if main.place == Places.HOME:   # 떠 있을 만한 물은 하천에만 있다
		for id: String in ["aythya_ferina", "tachybaptus_ruficollis", "podiceps_cristatus"]:
			await _dive(id)

	# 8-4. 하늘을 맴도는 새와 머리를 아래로 두고 줄기를 내려가는 새
	await _circle()
	await _tumble()
	await _plunge()
	_gaits()
	_off_the_road()
	await _hush()
	if main.spawner.perches.items.any(func(p: Dictionary) -> bool: return p["kind"] == "trunk"):
		await _head_down()

	# 9. 빈 곳을 누른 채 끌면 뷰파인더가 손가락이 움직인 만큼만 움직인다(손가락이 새를 가리지 않는다). 위로 끌어도 가방이 열리지 않는다
	for up: bool in [false, true]:
		var before: Vector2 = cu.finder.get_rect().get_center()
		var from := Vector2(vs.x * (0.2 if before.x > vs.x * 0.5 else 0.8), vs.y * (0.6 if up else 0.4))
		var by := Vector2(0.0, vs.y * (-0.1 if up else 0.1))
		await _drag(from, by)
		var after: Vector2 = cu.finder.get_rect().get_center()
		_check((after - before).distance_to(by) < 6.0 and bag.is_closed(), "빈 곳에서 %s로 끌기: 뷰파인더가 %s 움직임, 손가락 %s" % ["위" if up else "아래", str((after - before).round()), str(by.round())])

	# 9-1. 단추 줄: 셔터를 살짝 비껴 눌러도 찍히고, 다른 빈 곳을 눌러도 뷰파인더가 튀지 않는다
	await _wait(main.SHUTTER_SEC)
	var kept: Vector2 = cu.finder.get_rect().get_center()
	var knob: Rect2 = cu.shutter.get_rect()
	var shot := _shots()
	await _click(Vector2(knob.end.x + cu.dp(8), knob.get_center().y))
	_check(_shots() == shot + 1, "셔터를 살짝 비껴 눌러도 찍힌다")
	await _wait(main.SHUTTER_SEC)
	if cu.swap_btn.position.x - knob.end.x > cu.dp(20):   # 아주 좁은 창에는 사이가 없다
		await _click(Vector2((knob.end.x + cu.swap_btn.position.x) * 0.5 + cu.dp(6), knob.get_center().y))
		_check(_shots() == shot + 1 and cu.finder.get_rect().get_center().distance_to(kept) < 1.0 and main.tool == "camera", "단추 사이를 눌러도 겨눈 것이 그대로다")

	# 9-2. 두 손가락: 한 손가락으로 뷰파인더를 끌면서 다른 손가락으로 셔터와 렌즈를 누른다. 셔터를 누른 채 다른 손가락으로 끌어도 된다
	await _wait(main.SHUTTER_SEC)
	var spot := Vector2(vs.x * (0.25 if kept.x > vs.x * 0.5 else 0.75), vs.y * 0.45)
	_finger(0, spot, true)
	await _frames(2)
	_check(cu.finder.get_rect().get_center().distance_to(kept) < 1.0, "두 손가락: 빈 곳에 엄지를 대도 겨눈 것이 그대로다")
	shot = _shots()
	_finger(1, knob.get_center(), true)
	await _frames(2)
	_check(_shots() == shot + 1, "두 손가락: 뷰파인더를 잡은 채 다른 손가락으로 셔터를 누른다")
	_finger(1, knob.get_center(), false)
	await _wait(main.SHUTTER_SEC)
	_finger(1, Vector2(knob.end.x + cu.dp(8), knob.get_center().y), true)
	await _frames(2)
	_check(_shots() == shot + 2, "두 손가락: 다른 손가락이 셔터를 살짝 비껴도 찍힌다")
	_finger(1, Vector2(knob.end.x + cu.dp(8), knob.get_center().y), false)
	_finger(1, cu.lens_btn.get_rect().get_center(), true)
	await _frames(2)
	_finger(1, cu.lens_btn.get_rect().get_center(), false)
	await _frames(2)
	_check(cu.lens == 1, "두 손가락: 뷰파인더를 잡은 채 렌즈를 한 칸 바꾼다 (%d)" % cu.lens)
	cu.set_lens(0)
	var held: Vector2 = cu.finder.get_rect().get_center()
	_finger_drag(0, spot, Vector2(0.0, -vs.y * 0.08))
	await _frames(2)
	_check(cu.finder.get_rect().get_center().y < held.y - vs.y * 0.05, "두 손가락: 셔터를 누른 뒤에도 뷰파인더가 첫 손가락을 따라온다")
	_finger(0, spot, false)
	await _wait(main.SHUTTER_SEC)
	shot = _shots()
	_finger(0, knob.get_center(), true)
	_finger(1, Vector2(vs.x - spot.x, vs.y * 0.4), true)
	await _frames(2)
	var fired := _shots() == shot + 1
	held = cu.finder.get_rect().get_center()
	_finger_drag(1, Vector2(vs.x - spot.x, vs.y * 0.4), Vector2(0.0, vs.y * 0.08))
	await _frames(2)
	_check(fired and cu.finder.get_rect().get_center().y > held.y + vs.y * 0.05, "두 손가락: 셔터를 누른 채 다른 손가락으로 뷰파인더를 끈다")
	_finger(1, Vector2(vs.x - spot.x, vs.y * 0.48), false)
	await _frames(2)
	var down := Time.get_ticks_msec()
	_finger(1, spot, true)
	await _frames(2)
	_check(main.second_ms >= down, "두 손가락: 둘째 손가락을 댄 때를 잰다")
	main.second_ms = Time.get_ticks_msec()
	_finger(1, spot, false)
	Input.flush_buffered_events()
	await _frames(2)
	_check(absf(cu.finder.get_rect().get_center().x - spot.x) < vs.x * 0.12, "두 손가락: 셔터를 누른 채 다른 손가락으로 짧게 누르면 그 자리로 온다")
	_finger(0, knob.get_center(), false)
	await _frames(2)
	_check(main.first_finger == -1 and main.second_finger == -1, "두 손가락: 다 떼면 처음으로 돌아간다")
	_finger(0, spot, true)
	await _frames(2)
	for to: String in ["binoculars", "camera"]:   # 한 손가락을 댄 채 다른 손가락으로 도구를 바꿔도 그 손가락으로 이어서 끈다
		_finger(1, cu.swap_btn.get_rect().get_center(), true)
		await _frames(2)
		_finger(1, cu.swap_btn.get_rect().get_center(), false)
		await _wait(Binoculars.RAISE_SEC + 0.2)
		var aim_at := func() -> Vector2: return main.bino_aim if to == "binoculars" else cu.finder.get_rect().get_center()
		var aim0: Vector2 = aim_at.call()
		_finger_drag(0, spot, Vector2(0.0, vs.y * 0.06))
		await _frames(2)
		_check(main.tool == to and aim0.distance_to(aim_at.call()) > 1.0, "두 손가락: 손가락을 댄 채 %s로 바꿔도 이어서 끈다 (%s → %s)" % [to, aim0.round(), aim_at.call().round()])
	_finger(0, spot, false)
	await _frames(2)

	# 10. 뷰파인더를 잡고 끌면 따라온다 (위로 끌어도 가방이 열리지 않는다)
	var start: Vector2 = cu.finder.get_rect().get_center()
	var move := Vector2(vs.x * 0.5, vs.y * 0.3) - start
	if move.length() < vs.x * 0.1:
		move = Vector2(vs.x * 0.2, -vs.y * 0.05)
	await _drag(start, move)
	var moved: Vector2 = cu.finder.get_rect().get_center()
	_check((moved - start).dot(move.normalized()) > move.length() * 0.5 and bag.is_closed(), "뷰파인더 끌기: %s → %s (끈 거리 %s)" % [str(start.round()), str(moved.round()), str(move.round())])
	for y: float in [0.3, 1.0]:   # 지금 누르면 받을 별은 셔터에 가리지 않는다: 아래에 자리가 없으면 괄호 위에 있다
		cu.move_finder_to(vs * Vector2(0.5, y))
		var stars: Rect2 = Rect2(cu.finder.global_position + cu.finder.stars_rect().position, cu.finder.stars_rect().size)
		_check(Rect2(Vector2.ZERO, vs).encloses(stars) and not stars.intersects(cu.shutter.get_global_rect()), "괄호의 별이 화면 안, 셔터 밖에 있다 (%s, 괄호 %s)" % [str(stars), "위" if cu.finder.above else "아래"])
	_check(cu.finder.above, "맨 아래로 내린 괄호의 별은 위에 있다")
	cu.move_finder_to(moved)
	await _birds(true)

	# 11. 가방을 열고 아래로 밀면 닫히고, 위쪽 흐린 바닥을 눌러도 닫힌다. 카메라는 그대로 들고 있다
	main.notice.clear()
	main.notice.hold = 0.0
	main.notice.say(Texts.get_text("tip_lens"))
	await _until(func() -> bool: return main.notice.busy, 2.0)
	await _open_bag(vs)
	_check(not cu.finder.visible, "가방을 열면 뷰파인더와 셔터가 숨는다")
	var read_for: float = main.notice.tag.t
	await _wait(0.5)
	_check(main.notice.busy and main.notice.tag.t == read_for, "알림은 가방에 가린 동안 시간이 가지 않는다 (%.2f초에서 %.2f초)" % [read_for, main.notice.tag.t])
	await _drag(Vector2(vs.x * 0.5, vs.y * 0.25), Vector2(0.0, vs.y * 0.35))
	await _until(func() -> bool: return bag.is_closed(), 3.0)
	_check(bag.is_closed() and cu.finder.visible, "아래로 밀면 닫히고 카메라는 그대로")
	await _open_bag(vs)
	await _click(Vector2(vs.x * 0.5, (bag.here.position.y if bag.here.has_room() else bag.top_px()) * 0.4))
	await _until(func() -> bool: return bag.is_closed(), 3.0)
	_check(bag.is_closed(), "흐린 바닥을 누르면 닫힌다")
	await _open_bag(vs)
	main.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _until(func() -> bool: return bag.is_closed(), 3.0)
	_check(bag.is_closed(), "뒤로 가기로 가방이 닫힌다")

	# 11-0. 셔터에 댄 채 위로 밀면 찍힌 다음 가방이 열린다. 누르다가 엄지가 조금 구른 것으로는 열리지 않는다
	var thumb: Vector2 = cu.shutter.get_rect().get_center()
	for up: float in [cu.dp(main.SHUTTER_PULL_DP) * 0.7, vs.y * 0.36]:
		await _wait(main.SHUTTER_SEC)
		var shots := _shots()
		await _drag(thumb, Vector2(0.0, -up))
		_check(_shots() == shots + 1, "셔터에서 %d화소 위로 밀면 한 번 찍힌다" % int(up))
		_check(bag.is_closed() == (up < vs.y * 0.3), "셔터에서 %d화소 위로 밀면 가방이 %s" % [int(up), "닫힌 채다" if up < vs.y * 0.3 else "열린다"])
	await _until(func() -> bool: return bag.is_open() and not bag.is_settling(), 4.0)
	_check(bag.is_open() and main.touch == main.Touch.NONE and not main.on_shutter, "셔터에서 시작해 위로 밀어도 가방이 열린다")
	var tool_spot: Vector2 = bag.item_center("binoculars")
	main.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _until(func() -> bool: return bag.is_closed(), 3.0)

	# 11-0-1. 가방이 열리는 동안 도구를 누르면, 다 열렸을 때 그 도구를 누른 것이 된다
	await _swipe(Vector2(vs.x * 0.5, bag.hint_top_px() + 4.0), Vector2(0.0, -maxf(vs.y * 0.2, cu.dp(120))))   # 낮은 화면에서도 휙 민 것이 되게
	var moving: bool = not bag.is_open()
	_press(tool_spot, true)
	await _frames(1)
	_lift(tool_spot)
	await _until(func() -> bool: return bag.is_closed(), 3.0)
	_check(main.tool == "binoculars", "가방이 움직이는 동안(%s) 누른 도구를 꺼낸다" % str(moving))
	await _click(cu.swap_btn.get_rect().get_center())
	await _wait(Binoculars.RAISE_SEC + 0.3)
	_check(main.tool == "camera", "도구 바꾸기로 카메라에 돌아온다")

	# 11-1. 도구 바꾸기 단추: 카메라로 보던 곳을 그대로 쌍안경으로 보고, 다시 누르면 카메라로 돌아온다
	cu.move_finder_to(vs * Vector2(0.4, 0.42))
	var looked: Vector2 = cu.finder_world_rect().get_center()
	await _click(cu.swap_btn.get_rect().get_center())
	await _wait(Binoculars.RAISE_SEC + 0.3)
	_check(main.tool == "binoculars" and main.bino_amount >= 0.999, "단추를 누르면 바로 쌍안경으로 바뀐다")
	_check(main.bino_aim.distance_to(Binoculars.clamp_aim(looked, main.view_rect())) < 1.0, "보던 곳을 이어 본다 (%s, %s)" % [str(looked.round()), str(main.bino_aim.round())])
	await _zoom(vs)
	await _click(cu.swap_btn.get_rect().get_center())
	await _wait(Binoculars.RAISE_SEC + 0.3)
	_check(main.tool == "camera" and cu.finder.visible and main.bino_amount <= 0.0, "다시 누르면 카메라로 돌아온다")
	_heard("도구 바꾸기", ["sfx_take_binoculars", "sfx_take_camera", "sfx_lens"])

	# 12. 뒤로 가기: 든 도구를 넣으면 뷰파인더와 셔터가 사라진다
	main.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(2)
	_check(main.tool == "" and not cu.finder.visible and not cu.shutter.visible, "뒤로 가기로 카메라를 넣는다")
	_heard("카메라 넣기", ["sfx_ui_back"])

	# 13. 쌍안경: 가방에서 꺼내면 장면이 2배가 되고, 끌면 풍경이 손가락을 따라오며, 새를 가운데에 1초쯤 두면 '관찰'
	await _open_bag(vs)
	await _click(bag.item_center("binoculars"))
	await _until(func() -> bool: return bag.is_closed() and main.bino_amount >= 0.999, 3.0)
	_check(main.tool == "binoculars" and not cu.finder.visible and not cu.shutter.visible, "쌍안경을 들면 뷰파인더와 셔터가 없다")
	_check(absf(main.camera.zoom.x - main.bg_px * Binoculars.ZOOM) < 0.01, "가방에서 새로 든 쌍안경은 장면 2배 (%.2f, 배경 칸 %.2f화소)" % [main.camera.zoom.x, main.bg_px])
	var mark: Vector2 = main.bino_aim   # 장면의 한 점이 화면에서 손가락만큼 움직이는지 본다
	var mark_at: Vector2 = main.to_screen(mark)
	var pull := Vector2(vs.x * 0.15, 0.0)
	await _drag(Vector2(vs.x * 0.4, vs.y * 0.45), pull, 12)
	_check((main.to_screen(mark) - mark_at).distance_to(pull) < 3.0 and bag.is_closed(), "쌍안경: 풍경이 손가락을 따라온다 (%s 끌면 %s)" % [str(pull), str(main.to_screen(mark) - mark_at)])
	await _drag(Vector2(vs.x * 0.5, vs.y * 0.6), Vector2(0.0, -vs.y * 0.3))
	await _wait(0.4)
	_check(bag.is_closed(), "쌍안경을 들었을 때 화면 가운데에서 위로 밀면 가방 대신 시야가 옮겨 간다")
	main.bino_aim = main.view_rect().get_center()
	await _frames(2)
	await _swipe(vs * 0.5, Vector2(vs.x * 0.2, 0.0))
	var let_go: float = main.bino_aim.x
	await _until(func() -> bool: return main.bino_slide == Vector2.ZERO, 3.0)
	_check(main.bino_aim.x < let_go - 1.0 and main.bino_slide == Vector2.ZERO, "쌍안경: 휙 밀고 놓으면 조금 더 가서 선다 (%.1f → %.1f)" % [let_go, main.bino_aim.x])
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, 1)]:   # 끝까지 밀어도 고리는 화면 가운데이고, 배경 그림이 없는 옆은 어둡다
		main.bino_aim = main.view_rect().get_center() + corner * 9999.0
		await _frames(2)
		var ring_at: Vector2 = main.bino_ui.ring.get_rect().get_center()
		_check(ring_at.distance_to(vs * 0.5) <= main.ui_cell(), "쌍안경: 가장자리에서도 고리는 가운데다 %s" % str(ring_at))
		var seen := await _screen()
		var end_x: float = main.to_screen(Vector2(0.0 if corner.x < 0.0 else main.scene_cells.x, 0.0)).x   # 배경 그림의 끝
		if end_x < 0.0 or end_x > vs.x:   # 좁은 창에서는 끝까지 밀어도 그림이 더 넓다
			continue
		var out := seen.get_pixelv(Vector2(end_x + corner.x * 12.0, vs.y * 0.55))
		var lit := seen.get_pixelv(Vector2(end_x - corner.x * 15.0 * main.ui_cell(), vs.y * 0.55))
		_check(out.get_luminance() < 0.15 and lit.get_luminance() > 0.2, "쌍안경: 배경 그림의 끝에서 어두워진다 (밖 %s, 안 %s)" % [out.to_html(false), lit.to_html(false)])
	var bird := await _perched_bird()
	if bird == null:
		_fail("쌍안경: 화면 안에 앉은 새가 없어 시험하지 못했다")
	else:
		_keep_still(bird)
		await _frames(2)
		_check(_feet_on_perch(bird), "앉은 %s의 발이 앉은 점에 있다" % bird.sp["ko"])
		var photographed: bool = main.collection.has_photo(bird.sp["id"])
		main.sound.played.clear()
		main.bino_aim = bird.seen_rect().get_center() + Vector2(1.0, 0.0)
		await _wait(Binoculars.HOLD_SEC * 0.5)
		_check(not main.collection.has_seen(bird.sp["id"]), "쌍안경: 겨누자마자는 알아보지 않는다")
		main.spawner.set_process(false)   # 셋이 되어 먼저 온 새를 보내는 일이 없게
		var by: Bird = main.spawner._make(main.db.by_id["pica_serica"])   # 그 새 앞을 다른 새가 지나간다: 겨눈 점에 더 가깝다
		by.set_process(false)
		by.pass_through(main.bino_aim, main.bino_aim + Vector2(100.0, 0.0))
		by.feet += main.bino_aim - by.seen_rect().get_center()
		by._update()
		await _frames(2)
		_check(main.bino_target == bird and main.bino_hold > Binoculars.HOLD_SEC * 0.4, "쌍안경: 겨눈 새 앞을 다른 새가 지나가도 고리가 이어서 찬다 (%.2f초)" % main.bino_hold)
		by.queue_free()
		main.spawner.set_process(true)
		await _wait(Binoculars.HOLD_SEC * 0.8)
		_check(main.collection.has_seen(bird.sp["id"]), "쌍안경: %s를 1초쯤 겨누면 '관찰'%s" % [bird.sp["ko"], _aim_note(bird)])
		await _wait(0.2)
		_check(main.bino_ui.tag_visible() and main.bino_ui.tag.name_text == Texts.name(bird.sp), "쌍안경: 이름표 '%s'" % main.bino_ui.tag.name_text)
		_check(main.bino_ring >= 1.0, "쌍안경: 관찰한 새가 고리 안에 있는 동안 고리는 다 찬 채")
		await _wait(0.6)
		_check(int(main.collection.entry(bird.sp["id"]).get("seen", 0)) == 1, "쌍안경: 계속 겨누고 있어도 한 번만 센다")
		_heard("쌍안경으로 알아보기", ["jingle_page" if photographed else "sfx_binoculars_id", "sfx_stamp"])
		if is_instance_valid(bird):
			await _pointed_out(bird)
		if is_instance_valid(bird):   # 아는 새를 다시 알아보면, 지금 이 새가 많이 보이는 까닭이 작은 줄에 있다
			var at: Dictionary = bird.sp["months_at"]
			var months: Array = at[main.place]
			at[main.place] = range(1, 13).map(func(m: int) -> int: return 5 if m == main.month else 1)   # 이달에 특히 자주 보이는 새로 친다
			bird.remove_meta("seen")
			main._identify(bird)
			_check(main.bino_line == Texts.fmt("here_common", Texts.month_name(main.month)), "쌍안경: 다시 본 %s의 작은 줄 '%s'" % [bird.sp["ko"], main.bino_line])
			at[main.place] = months
		var who: String = bird.sp["ko"]
		var watched: Array = bird.act_options()
		if not watched.is_empty():   # 알아본 새가 행동하는 것을 지켜보면 도감의 그 칸에 이름이 적힌다
			var act_id: String = watched[0]["id"]
			bird.keep_doing(act_id)
			main.bino_aim = bird.seen_rect().get_center()
			await _wait(0.4)
			_check(main.collection.has_watched(bird.sp["id"], act_id), "쌍안경: %s의 행동(%s)을 지켜보면 적힌다" % [bird.sp["ko"], act_id])
			var high := []   # 이름표가 새의 발보다 얼마나 위에 있는지 (화면 화소)
			for i in 24:
				await _frames(2)
				if not is_instance_valid(bird) or bird.act.is_empty():
					break
				high.append(main.to_screen(bird.position).y - main.bino_ui.tag.anchor.y)
			_check(high.is_empty() or high.max() - high.min() < main.ui_cell(), "쌍안경: %s의 그림이 바뀌어도(%s) 이름표는 그 높이에 있다 %s" % [who, act_id, str([high.min(), high.max()] if not high.is_empty() else [])])
			main.sound.played.clear()
		if is_instance_valid(bird) and bird.state == Bird.State.PERCHED:
			_keep_still(bird)
			main.bino_aim = Binoculars.clamp_aim(bird.seen_rect().get_center() + Vector2(24.0, -14.0), main.view_rect())
			await _frames(3)   # 새가 앉은 그림으로 돌아온 다음 프레임에 이름표가 따라온다
			var top := bird.seen_rect()
			var above: Vector2 = main.to_screen(Vector2(top.get_center().x, top.position.y)) - Vector2(0.0, main.bino_ui.ABOVE_BIRD * main.ui_cell())
			_check(main.bino_named == bird and main.bino_ui.tag.anchor.distance_to(above) < main.ui_cell(), "쌍안경: 고리가 벗어나도 이름표는 그 새 위에 있다 %s" % str(main.bino_ui.tag.anchor - above))   # 헤엄치는 새는 한 프레임에 1화소쯤 움직인다
			await _click(main.to_screen(bird.seen_rect().get_center()))
			await _wait(0.6)
			_check(not is_instance_valid(bird) or main.bino_aim.distance_to(bird.seen_rect().get_center()) < 4.0, "쌍안경: 새를 누르면 시야가 그 새로 돌아간다 (%s)" % str(main.bino_aim.round()))
	await _drag(Vector2(vs.x * 0.5, bag.hint_top_px() + 4.0), Vector2(0.0, -vs.y * 0.36))
	await _until(func() -> bool: return bag.is_open() and not bag.is_settling(), 4.0)
	_check(bag.is_open() and main.bino_amount < 0.01 and absf(main.camera.zoom.x - main.bg_px) < 0.01, "가방 자리에서 위로 밀면 가방이 열리고 쌍안경 시야가 걷힌다")
	main.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _until(func() -> bool: return bag.is_closed() and main.bino_amount >= 0.999, 3.0)
	_check(main.tool == "binoculars" and main.bino_amount >= 0.999, "가방을 닫으면 쌍안경을 그대로 들고 있다")
	main.sound.played.clear()
	await _click(cu.put_btn.get_rect().get_center())
	await _wait(Binoculars.RAISE_SEC + 0.2)
	_check(main.tool == "" and main.bino_amount <= 0.0 and absf(main.camera.zoom.x - main.bg_px) < 0.01, "'‹ 도구 넣기'를 누르면 쌍안경을 넣고 맨눈으로 돌아온다")
	_check(not cu.put_btn.visible and not main.bino_ui.arrows.any(func(t: TextureRect) -> bool: return t.visible), "맨눈이면 '‹ 도구 넣기'도 구별할 곳의 화살표도 없다")
	_heard("쌍안경 넣기", ["sfx_ui_back"])

	# 14. 도감 쪽: 찾은 새의 칸을 누르면 펼쳐지고 받은 도장이 찍힌다. 그림판을 누르면 수채 도판이 붙고, 다시 누르거나
	#     뒤로 가면 도판만 떨어진다. 도판이 붙은 채 '‹ 도감'을 누르면 격자로 돌아간다
	var dex: CanvasLayer = main.dex_ui
	if not main.db.list.any(func(sp: Dictionary) -> bool: return sp["plate"] != "" and main.collection.is_found(sp["id"])):
		main.collection.see("pica_serica", Collection.today())   # 지금까지 만난 새가 모두 도판이 없는 종일 때
	await _open_bag(vs)
	await _click(bag.item_center("dogam"))
	await _frames(5)
	main.sound.played.clear()
	await _open_page(true, true)
	_check(dex.page_open() and not dex.plate_open(), "도감: 찾은 새의 칸을 누르면 도감 쪽이 펼쳐진다")
	await _pressed_looks()
	await _wait(0.8)
	_heard("도감 쪽 펼치기", ["sfx_dex_card", "sfx_dex_detail", "sfx_stamp"])
	var board := _on_page("board")
	await _click(board)
	await _wait(0.3)
	var paper: Rect2 = dex.plate_card.get_global_rect()
	_check(dex.plate_open() and dex.plate.modulate.a == 1.0, "도판: 그림판을 누르면 붙는다")
	_check(paper.has_point(board) and paper.position.x >= 0.0 and paper.end.x <= vs.x, "도판: 그림판 자리에, 화면 폭 안에 붙는다 %s" % str(paper))
	var tag := Rect2(dex.page_pic.global_position + Vector2(PixelArt.plate_tag_rect(dex.page["board"]).position) * dex.u, Vector2(PixelArt.plate_tag_rect(dex.page["board"]).size) * dex.u)
	_check(paper.encloses(tag) or dex.plate_side.get_global_rect().encloses(tag), "도판: 붙어 있는 동안 '수채 도판' 이름표가 옆으로 삐져나오지 않는다 %s" % str(tag))
	_heard("도판 붙이기", ["sfx_plate_on"])
	await _click(board)
	await _wait(0.4)
	_check(dex.page_open() and not dex.plate_open() and not dex.plate.visible, "도판: 다시 누르면 떨어진다")
	_heard("도판 떼기", ["sfx_plate_off"])
	await _drag(board, Vector2.ZERO, 0, true)
	_check(dex.page_open() and not dex.plate_open(), "도판: 폰이 손짓을 가져가면(화면 옆을 민 뒤로 가기) 붙지 않는다")
	var up := Vector2(0.0, -UiStyle.dp(40, App.density()))   # 쪽을 넘기려고 그림판 위를 끈다. 쪽이 화면보다 길면 손가락을 따라 밀린다
	await _drag(board, up, 12)
	_check(dex.page_open() and not dex.plate_open(), "도판: 쪽을 넘기려고 그림판 위를 끌면 붙지 않는다 (밀린 만큼 %d)" % dex.page_scroll.scroll_vertical)
	dex.page_scroll.scroll_vertical = 0
	await _frames(2)
	board = _on_page("board")
	await _click(board)
	main.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _wait(0.4)
	_check(dex.page_open() and not dex.plate_open() and not dex.plate.visible, "도판: 뒤로 가기로 도판만 떨어진다")
	await _click(board)
	await _click(_on_page("back"))
	_check(dex.is_open() and not dex.page_open() and not dex.plate.visible, "도판이 붙어 있어도 '‹ 도감'을 누르면 격자로 돌아간다")
	await _dex_pages(vs)
	await _click(dex.band_back.get_center())
	_check(not dex.is_open() and bag.is_open(), "'‹ 가방'을 누르면 도감을 덮는다")
	await _here(vs)
	await _go(vs)
	main.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _until(func() -> bool: return bag.is_closed(), 3.0)
	if main.ads is FakeAds:
		await _ads(vs)

	# 15. (--rotate) 화면을 돌리면 벌과 가방 배치를 다시 고르고, 앉아 있던 새는 새 장면 안에 다시 앉는다
	if App.args.has("rotate"):
		var before_set: String = main.scene_set
		var size: Vector2i = main.get_tree().root.size
		if not main.spawner.active_birds().any(func(b: Bird) -> bool: return b.state == Bird.State.PERCHED):
			_keep_still(_seat("pica_serica"))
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
		var lower := Vector2i(size.y, int(size.x * 0.85))   # 벌은 그대로이고 창만 낮아지면, 셔터 줄에 가리게 된 새만 옮겨 앉는다
		if Layout.choose_set(Vector2(lower), main.set_sizes) == main.scene_set:
			main.get_tree().root.size = lower
			await _frames(5)
			for b in main.spawner.active_birds():
				if b.state == Bird.State.PERCHED:
					_check(b.limits.grow(0.5).encloses(b.spot) and main.play_rect().grow(0.5).encloses(b.spot) or b.perch.has("face"), "창이 낮아져도 %s가 셔터 줄에 가리지 않는다" % b.sp["ko"])
			main.get_tree().root.size = Vector2i(size.y, size.x)
			await _frames(5)
		var vs2: Vector2 = main.view_px
		await _open_bag(vs2)
		var br: Rect2 = bag.bag_rect_px()
		_check(bag.is_open() and br.position.x >= 0.0 and br.end.x <= vs2.x + 1.0, "돌린 뒤 가방이 화면 안에 열린다: %s" % str(br))
		await _click(bag.item_center("dogam"))   # 도판을 붙인 채 돌리면 새 화면 폭에 맞춰 다시 붙는다
		await _frames(5)
		dex.page_pick = "photos"   # 접은 화면에서 '사진'을 골라 두고 펼친 것처럼. 도판을 붙이고 접으면 그림판이 있는 '설명' 쪽이어야 한다
		await _open_page(true, true)
		await _click(_on_page("board"))
		main.get_tree().root.size = size
		await _wait(0.3)
		var again: Rect2 = dex.plate_card.get_global_rect()
		_check(dex.plate_open() and again.has_point(_on_page("board")) and again.end.x <= size.x, "도판을 붙인 채 돌려도 그림판 자리에 있다: %s" % str(again))
		_check_true_size("도감을 편 채 돌리기", [dex.band, dex.tabs, dex.page_pic, dex.page_band, dex.plate_card] + ([dex.page_tabs] if dex.page_tabs.visible else []))
		if not main.collection.has_photo(dex.page_sp["id"]):   # 찍은 새에 도판이 없었다: 찍은 새의 쪽으로 간다
			for i in 3:
				if dex.page_open():
					main._go_back()
					await _frames(2)
			await _open_page()
		if main.collection.has_photo(dex.page_sp["id"]):   # 크게 본 사진도 그대로 떠 있다
			dex.show_page("photos")
			await _frames(2)
			dex.show_view(Shot.SLOTS.filter(func(s: String) -> bool: return dex.photos[s].visible)[0])
			var shown: String = dex.view_slot
			main.get_tree().root.size = Vector2i(size.y, size.x)
			await _wait(0.3)
			var big: Rect2 = dex.view_pic.get_global_rect().merge(dex.view_save.get_global_rect())
			_check(dex.view_open() and dex.view_slot == shown and Rect2(Vector2.ZERO, main.view_px).encloses(big), "크게 본 사진은 돌려도 화면 안에 그대로 있다: %s" % str(big))
			main.get_tree().root.size = size
			await _wait(0.3)
		else:
			_fail("돌리기: 사진이 있는 새가 없어 크게 본 사진을 시험하지 못했다")

	# 15-1. 앱으로 돌아오면, 그 계절에 없는 자리(물을 댄 논의 논바닥)에 앉은 새와 밤에는 안 오는 새가 앉아 있지 않다
	var seat_day := func() -> Bird:
		for sp in main.db.list:
			if int(sp["active"]["night"]) == 0 and Here.many(sp, main.month, main.place) > 0:
				main.spawner.waiting = sp
				var b: Bird = main.spawner._spawn(main.view_rect(), true)
				if b != null:
					return b
		return null
	var day_bird: Bird = seat_day.call()
	if day_bird != null:
		day_bird.perch["seasons"] = []
		main.spawner.come_back()
		_check(day_bird.is_queued_for_deletion(), "앉은 자리가 없어진 계절에 돌아오면 그 새는 없다")
		day_bird.perch.erase("seasons")
		day_bird = seat_day.call()
	_check(day_bird != null, "낮에 오는 새를 앉힌다")
	main.clock_frozen = true
	main.sky_hour = 23.0
	main.propagate_notification(NOTIFICATION_APPLICATION_RESUMED)
	await _frames(3)
	_check(not is_instance_valid(day_bird), "밤에 돌아오면 낮의 새는 없다")

	# 15-2. 아무도 안 움직이고 손도 안 대면 덜 그리고, 손을 대면 바로 제 빠르기로 돌아온다
	for i in 6:   # 화면을 돌려 본 뒤에는(--rotate) 도감이 펼쳐져 있다. 뒤로 가기로 하나씩 덮는다
		if dex.is_open() or bag.is_open():
			main.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
			await _wait(0.4)
	if main.tool != "":
		main._put_away()
	await _until(func() -> bool: return bag.is_closed() and main.here_label.done() and not main.notice.busy, 12.0)
	_check(bag.is_closed() and not dex.is_open(), "공원만 보이게 도감과 가방을 덮는다")
	_check(main.here_label.told == [main.place, main.month, "night"], "밤이 되면 공원 이름표가 다시 뜬다 %s" % str(main.here_label.told))
	for was in range(1, 13):   # 달이 바뀐 뒤 처음 공원을 보면 달라진 새를 한 번 알린다
		if not Here.change(main.db.list, was, main.month).is_empty():
			main.collection.month = was
			await _until(func() -> bool: return main.notice.busy, 2.0)
			_check(main.notice.busy and main.notice.now["text"].begins_with(Texts.month_name(main.month)) and main.collection.month == main.month, "달이 바뀌면 알린다: %s" % main.notice.now["text"])
			main.collection.tips.erase("here")
			main.collection.take_tip("here")
			main.propagate_notification(NOTIFICATION_APPLICATION_PAUSED)
			var reread := Collection.new()
			reread.load_file(main.collection.path)
			_check(reread.month == main.month and "here" in reread.tips, "새를 기록하지 않아도 앱을 떠날 때 적어서, 알린 달과 본 안내를 다시 켜도 되풀이하지 않는다 (%d월)" % reread.month)
			main.propagate_notification(NOTIFICATION_APPLICATION_RESUMED)
			main.notice.clear()
			break
	main.spawner.set_process(false)
	for b in main.spawner.active_birds():
		b.queue_free()
	main.drift.set_process(false)
	App.rest_left -= main.CALM_AFTER
	await _wait(main.STILL_AFTER + 0.2)
	_check(Engine.max_fps == main.CALM_FPS, "조용하면 덜 그린다 (초당 %d장까지)" % Engine.max_fps)
	var sitter := _seat("pica_serica")
	_keep_still(sitter)
	sitter.keep_doing("preen")
	await _wait(main.STILL_AFTER + 0.2)
	_check(not sitter.act.is_empty() and Engine.max_fps == main.CALM_FPS, "앉아서 그림만 바뀌는 행동을 하는 동안에도 덜 그린다 (%d장, %s)" % [Engine.max_fps, sitter.act.get("id", "")])
	sitter._end_act()
	sitter.hop_from = sitter.feet
	sitter.hop_to = sitter.feet
	sitter.hop_t = 0.0
	await _frames(2)
	_check(Engine.max_fps == main.full_fps, "새가 폴짝 뛰면 바로 제 빠르기다 (%d장)" % Engine.max_fps)
	_press(vs * Vector2(0.5, 0.3), true)
	await _frames(2)
	_check(Engine.max_fps == main.full_fps and main.full_fps == 60, "손을 대면 바로 제 빠르기다 (%d장)" % Engine.max_fps)
	_press(vs * Vector2(0.5, 0.3), false)
	main.spawner.set_process(true)
	main.drift.set_process(not main.drift.bits.is_empty())

	# 16. 게임 시각은 기기 시계다 (결정 기록 2026-10-23). --hour로 멈춘 것을 풀면 기기 시각을 오늘의 해에 맞춘 때로 간다
	main.clock_frozen = false
	await _frames(2)
	var today := Time.get_date_dict_from_system()
	var by_sun := TimeOfDay.sky_hour(TimeOfDay.real_hour(), TimeOfDay.sun_times(int(App.args.get("month", today["month"])), int(App.args.get("day", today["day"]))))
	var dh := absf(main.sky_hour - by_sun)
	_check(minf(dh, 24.0 - dh) < 2.0 / 60.0, "게임 시각은 기기 시계 (색표의 시각 %s, 기기 %s이면 %s)" % [TimeOfDay.format(main.sky_hour), TimeOfDay.format(TimeOfDay.real_hour()), TimeOfDay.format(by_sun)])

	_check(App.buzzed.has("shot") and App.buzzed.has("stamp"), "진동: 셔터와 도장에서 부른다 (%s)" % str(App.buzzed.keys()))
	_heard("끝", [])
	print("자체 시험 %s (배경 %s)" % ["통과" if failures.is_empty() else "실패 %d건" % failures.size(), main.scene_set])
	App.quit(0 if failures.is_empty() else 1)


## 하던 행동의 소리는 놀란 순간에 멎는다. 편히 떠날 때는 끝까지 난다.
func _hush() -> void:
	var b: Bird = main.spawner._make(main.db.by_id["dendrocopos_leucotos"])
	b.kind = "trunk"
	for how: String in ["alert", "out"]:
		main.sound.last_at.clear()
		main.sound.play_bird(b, "act:roll:1")
		if not main.sound.players.has("act_roll"):   # 소리를 꺼 두었다
			break
		var p: AudioStreamPlayer = main.sound.players["act_roll"]
		var full := p.volume_db
		main.sound.play_bird(b, how)
		await _wait(main.sound.HUSH_SEC + 0.1)
		_check(p.playing == (how == "out") and is_equal_approx(p.volume_db, full), "나무를 두드리다 %s (울림 %s, 크기 %.1f)" % ["놀라면 그 소리가 멎는다" if how == "alert" else "편히 떠나면 그 소리가 끝까지 난다", p.playing, p.volume_db])
		p.stop()
	b.free()
	main.sound.played.clear()


## 흰죽지와 논병아리, 뿔논병아리: 놀라면 경계한 뒤 잠수하는 그림 두 장을 차례로 보이고 물결만 남긴다. 편히 떠날 때는 날아간다.
## 새가 오가는 것을 멈춰 둔 동안(_birds(false)) 부른다. 화면이 느려도 그림을 하나씩 보게 손으로 움직인다.
func _dive(id: String) -> void:
	var b := _seat(id)
	if b == null:
		return
	var who: String = b.sp["ko"]
	var layer: Node = b.get_parent()
	var buzzes := int(App.buzzed.get("flush", 0))
	main.sound.played.clear()
	b.set_process(false)
	_keep_still(b)
	b.mind.alarm = 1.1
	b._process(0.02)
	main.spawner._process(0.0)
	_check(b.is_alert() and b.state == Bird.State.PERCHED, "%s: 놀라면 먼저 경계한다" % who)
	b._process(BirdMind.ALERT_MIN_SEC + 0.1)
	main.spawner._process(0.0)
	_check(b.state == Bird.State.DIVING and b.fled and not b.is_flying(), "%s: 그래도 놀라게 하면 날지 않고 잠수한다" % who)
	_check(int(App.buzzed.get("flush", 0)) == buzzes + 1, "%s: 잠수해도 진동이 온다" % who)
	main._mark_birds()
	_check("dive" in main.collection.tips or main.notice.has_tip("dive"), "처음 잠수하면 날아갔다고 하지 않고 잠수했다고 알린다")
	var pics: Array = []
	var big: Array = []
	var one: Array[Bird] = [b]
	for sec: float in [0.02, Bird.DIVE_SEC[0]]:
		b._process(sec)
		pics.append(b.sp["dive"]["tex"].find(b.sprite.texture))
		var r := b.shot_rect()
		var side := maxf(r.size.x, r.size.y) + 4.0
		var g: Dictionary = main._grade_all(one, Rect2(r.get_center() - Vector2(side, side) * 0.5, Vector2(side, side)))["grades"][0]
		big.append([g["hit"], g["center"], g["big"]])
	_check(pics == [0, 1] and b.slot() == "perch", "%s: 잠수하는 그림 두 장이 차례로 보인다 %s" % [who, str(pics)])
	_check(big == [[true, true, false], [true, true, false]], "%s: 잠수하는 순간은 찍히지만 '크게'는 받지 못한다 %s" % [who, str(big)])
	var at := b.position
	b._process(Bird.DIVE_SEC[1])
	await _frames(2)
	var rings := layer.get_children().filter(func(n: Node) -> bool: return n is Ripple)
	_check(not is_instance_valid(b) and rings.size() == 1 and rings[0].position == at, "%s: 있던 자리에 물결만 남는다" % who)
	await _until(func() -> bool: return layer.get_child_count() == 0, Ripple.sec() + 3.0)
	_check(layer.get_child_count() == 0, "%s: 물결도 사라진다" % who)
	_heard("%s의 잠수" % who, [{"aythya_ferina": "sfx_dive_big", "podiceps_cristatus": "sfx_dive_smooth"}.get(id, "sfx_dive_small")], main.sound.bank.sounds.keys().filter(func(s: String) -> bool: return s.begins_with("sfx_flush") or s.begins_with("sfx_wing")))
	var calm := _seat(id)
	if calm == null:
		return
	calm.set_process(false)
	_keep_still(calm)
	calm.leave(Vector2.ZERO)
	calm._process(Bird.GO_SEC)
	_check(calm.state == Bird.State.LEAVING and calm.is_flying() and not calm.fled, "%s: 놀라지 않고 떠날 때는 날아간다" % who)
	calm.queue_free()
	await _frames(2)
	main.sound.played.clear()


## 말똥가리: 지나가다 하늘에서 맴돌고 온 쪽으로 돌아간다. 도는 동안 화면 안에 있어서 찍을 수 있고, 늘 가는 쪽을 보며, 튀지 않고 움직인다.
## 달과 시간대를 가리지 않게 고쳐 띄우고, 손으로 움직인다.
func _circle() -> void:
	var sp: Dictionary = main.db.by_id["buteo_japonicus"].duplicate()
	var soar: Dictionary = sp["acts"].filter(func(a: Dictionary) -> bool: return a.get("circle", false))[0].duplicate()
	soar.merge({"phases": [], "months": []}, true)
	sp["acts"] = [soar]
	var view: Rect2 = main.view_rect()
	var b: Bird = main.spawner._spawn_passer(view, sp)
	b.set_process(false)
	var from_left := b.p0.x < b.p2.x
	var was := b.feet
	var secs := 0.0
	var out := 0.0
	var step := 0.0
	var backward := 0
	var shot := {}
	for i in 60 * 40:
		var acting := not b.act.is_empty()
		if not b._flying(1.0 / 60.0):
			break
		b._update()
		var by := b.feet - was
		was = b.feet
		step = maxf(step, by.length())
		if b.act.is_empty():
			continue
		secs += 1.0 / 60.0
		shot = main._bingo_shot(b, 3, 1, false, false)
		out = maxf(out, maxf(view.position.x - b.seen_rect().position.x, b.seen_rect().end.x - view.end.x))
		backward += int(acting and absf(by.x) > 0.05 and (by.x < 0.0) != b.facing_left)
	var who: String = sp["ko"]
	_check(secs > BirdSpawner.WHEEL_SEC[0] * Bird.WHEEL_TURNS - 0.1 and secs < BirdSpawner.WHEEL_SEC[1] * Bird.WHEEL_TURNS + 0.1, "%s: 하늘에서 한 바퀴 반을 맴돈다 (%.1f초)" % [who, secs])
	_check(out <= 0.0 and backward == 0 and step < 4.0, "%s: 맴도는 동안 화면 안에서 가는 쪽을 보고 튀지 않는다 (밖으로 %.1f칸, 뒤로 %d장, 한 장에 %.1f칸)" % [who, out, backward, step])
	_check((was.x < view.get_center().x) == from_left, "%s: 온 쪽으로 돌아간다" % who)
	_check(["fly", "fly3", "special3"].all(func(t: String) -> bool: return Bingo.matches(t, shot)), "%s: 맴도는 것을 찍으면 빙고의 '날고 있는 새'도 채워진다 (%s)" % [who, str(shot)])
	b.queue_free()
	await _frames(2)
	main.sound.played.clear()


## 떨어지면서 하는 행동(drop): 높게 곧게 날다가 한 바퀴 하는 동안만 화면 높이의 그만큼 내려가고, 낮게 곧게 난다. 앞으로 가는 빠르기는 그대로다.
## 제비의 행동에 값을 넣어 본다.
func _tumble() -> void:
	var sp: Dictionary = main.db.by_id["hirundo_rustica"].duplicate()
	var fall: Dictionary = sp["acts"].filter(func(a: Dictionary) -> bool: return a["air"])[0].duplicate()
	fall.merge({"phases": [], "months": [], "places": [], "drop": 0.25, "seq": [[1, 200], [2, 700], [1, 200], [2, 540]]}, true)
	sp["acts"] = [fall]
	var view: Rect2 = main.view_rect()
	main.sound.played.clear()
	var b: Bird = main.spawner._spawn_passer(view, sp)
	b.set_process(false)
	var from := b.feet
	var was := b.feet
	var paces := []
	var moved := [0.0, 0.0]   # 행동하지 않는 동안, 행동하는 동안 내려간 높이
	var frames := 0
	var loops := 0
	for i in 60 * 40:
		if not b._flying(1.0 / 60.0):
			break
		var acting := not b.act.is_empty()
		moved[int(acting)] += b.feet.y - was.y
		frames += int(acting)
		loops = maxi(loops, b.act_loop if acting else 0)
		paces.append(absf(b.feet.x - was.x))
		was = b.feet
	paces.pop_back()   # 마지막 한 장은 길 끝에서 잘린다
	var h := view.size.y * 0.25
	_check(absf(moved[0] + moved[1] - h) < 0.5 and moved[1] > h * 0.98, "떨어지는 행동: 하는 동안만 화면 높이의 4분의 1을 내려간다 (%.1f칸, 나머지에서 %.1f칸, 바라는 것 %.1f칸)" % [moved[1], moved[0], h])
	_check(absf(frames / 60.0 - SpeciesDB.loop_sec(fall)) < 0.07 and loops == 0, "떨어지는 행동: 한 바퀴만 한다 (%.2f초, %d바퀴 더)" % [frames / 60.0, loops])
	_check(not main.sound.played.has("sfx_wing_%s_pass" % main.sound.bank.wing[sp["flight"]]), "떨어지는 행동: 날개를 멈추고 구르니 날갯짓 소리를 내지 않는다")
	_check(paces.max() - paces.min() < 0.01, "떨어지는 행동: 앞으로 가는 빠르기는 그대로다 (한 장에 %.2f~%.2f칸)" % [paces.min(), paces.max()])
	_check(from.y >= main.spawner._high() - 0.01 and was.y <= view.position.y + view.size.y * 0.6 + 0.01, "떨어지는 행동: 떨어지기 전과 뒤 모두 찍을 수 있는 높이다 (%.0f~%.0f)" % [from.y, was.y])
	b.queue_free()
	await _frames(2)
	main.sound.played.clear()


## 내리꽂혔다가 다시 오르는 행동(rise): 그 행동의 횃대에 발끝이 닿을 때까지 떨어지고, 거기서 처음 높이로 다시 오른다. 여기 보이는 넓은 자리와 제비의 행동으로 해 본다.
func _plunge() -> void:
	var view: Rect2 = main.view_rect()
	var inner: Rect2 = main.play_rect().grow(-BirdSpawner.MARGIN)
	var seen: Array = main.spawner.perches.items.filter(func(p: Dictionary) -> bool: return p["shape"] == "area" and Perches.in_season(p, main.season) and inner.intersects(Perches.bounds(p)))
	if seen.is_empty():
		return
	var sp: Dictionary = main.db.by_id["hirundo_rustica"].duplicate()
	var dive: Dictionary = sp["acts"].filter(func(a: Dictionary) -> bool: return a["air"])[0].duplicate()
	dive.merge({"phases": [], "months": [], "places": [], "on": [seen[0]["kind"]], "drop": 0.3, "rise": true, "seq": [[1, 700], [2, 500]]}, true)
	sp["acts"] = [dive]
	var b: Bird = main.spawner._spawn_passer(view, sp)
	b.set_process(false)
	var from := b.feet
	var was := b.feet
	var low := b.feet
	var wrong := 0   # 행동하는 동안 오르거나, 그 밖의 때에 내려간 장
	var frames := 0
	var loops := 0
	for i in 60 * 40:
		if not b._flying(1.0 / 60.0):
			break
		var acting := not b.act.is_empty()
		wrong += int(b.feet.y < was.y - 0.01 if acting else b.feet.y > was.y + 0.01)
		frames += int(acting)
		loops = maxi(loops, b.act_loop if acting else 0)
		low = b.feet if b.feet.y > low.y else low
		was = b.feet
	var deep := minf(view.size.y * 0.3, low.y - main.spawner._high())
	_check(inner.intersection(Perches.bounds(seen[0])).grow(1.0).has_point(low), "내리꽂히는 행동: 다 내려간 곳이 %s 위다 %s" % [seen[0]["id"], low])
	_check(absf(low.y - from.y - deep) < 1.0 and wrong == 0, "내리꽂히는 행동: 하는 동안 내려가기만 하고 그 뒤에는 오르기만 한다 (%.1f칸, 바라는 것 %.1f칸, 거꾸로 %d장)" % [low.y - from.y, deep, wrong])
	_check(absf(was.y - from.y) < 0.5 and from.y >= main.spawner._high() - 0.01, "내리꽂히는 행동: 처음 높이로 돌아온다 (%.1f → %.1f)" % [from.y, was.y])
	_check(absf(frames / 60.0 - SpeciesDB.loop_sec(dive)) < 0.07 and loops == 0, "내리꽂히는 행동: 한 바퀴만 한다 (%.2f초, %d바퀴 더)" % [frames / 60.0, loops])
	b.queue_free()
	await _frames(2)
	main.sound.played.clear()


## 동고비: 줄기의 위쪽에 앉아 머리를 아래로 두고 내려가기만 하고, 줄기가 끝나면 거기 머문다.
func _head_down() -> void:
	var b := _seat("sitta_europaea")
	if b == null:
		return
	b.set_process(false)
	_keep_still(b)
	b.stay = 999.0
	b.keep_doing("down")
	var top := b.feet.y
	var was := top
	var up := 0.0
	for i in 60 * 90:
		b._process(1.0 / 60.0)
		up = maxf(up, was - b.feet.y)
		was = b.feet.y
		if b.act.is_empty():
			break
	var left := b.act_options().map(func(o: Dictionary) -> String: return o["id"])
	_check(b.act.is_empty() and was > top + 1.0 and up == 0.0 and not "down" in left, "%s: 줄기를 아래로만 내려가다 끝에서 멈춘다 (%.1f칸 내려감, 거꾸로 %.1f칸, 이어서 할 수 있는 행동 %s)" % [b.sp["ko"], was - top, up, str(left)])
	b.queue_free()
	await _frames(2)
	main.sound.played.clear()


## 저장 공간이 꽉 찼을 때: 앞의 기록은 그대로이고, 한 번 알리고, 공간을 비우고 돌아오면 그사이에 찍은 것까지 저장한다.
func _full_storage(target: Bird) -> void:
	var c: Collection = main.collection
	var id: String = target.sp["id"]
	var on_disk := func() -> int:
		var d := Collection.new()
		d.load_file(c.path)
		return int(d.entry(id).get("photo", 0))
	var photo := PhotoStore.file_for(c.path, id, "perch")
	PhotoStore.finish()
	await _until(func() -> bool: return main.notice.queue.is_empty() and not main.notice.busy, 25.0)
	var before: int = on_disk.call()
	for p: String in [c.path, photo]:   # 임시 파일 자리에 폴더를 두면 적지 못한다
		DirAccess.make_dir_recursive_absolute(p + SafeFile.TMP)
	_aim_finder(target)
	for k in 2:
		await _click(main.capture_ui.shutter.get_rect().get_center())
		await _wait(0.8)
	PhotoStore.save(c.path, id, "perch", Image.create_empty(20, 20, false, Image.FORMAT_RGB8))
	await _until(func() -> bool: return main.notice.busy, 4.0)
	_check(main.notice.busy and main.told_unsaved, "저장하지 못하면 알린다")
	_check(not main.notice.queue.any(func(n: Dictionary) -> bool: return n["text"] == Texts.get_text("not_saved")), "한 번만 알린다")
	_check(on_disk.call() == before and int(c.entry(id)["photo"]) >= before + 2, "앞의 기록은 그대로다 (파일 %d번, 지금 %d번)" % [on_disk.call(), int(c.entry(id)["photo"])])
	_check(PhotoStore.load_photo(c.path, id, "perch").get_width() == 20, "못 적은 사진도 앱이 켜져 있는 동안은 보인다")
	for p: String in [c.path, photo]:
		DirAccess.remove_absolute(p + SafeFile.TMP)
	main.propagate_notification(NOTIFICATION_APPLICATION_RESUMED)
	await _until(func() -> bool: return not main.told_unsaved, 2.0)
	_check(not main.told_unsaved and on_disk.call() == int(c.entry(id)["photo"]) and Image.load_from_file(photo).get_width() == 20,
			"돌아오면 그사이의 것까지 저장한다 (파일 %d번)" % on_disk.call())


## 가방을 연다: 맨손이면 화면 가운데서, 도구를 들었으면 닫힌 가방의 화살표 자리에서 위로 민다.
func _open_bag(vs: Vector2) -> void:
	var y: float = vs.y * 0.62 if main.tool == "" else main.bag.hint_top_px() + 4.0
	await _drag(Vector2(vs.x * 0.5, y), Vector2(0.0, -vs.y * 0.36))
	await _until(func() -> bool: return main.bag.is_open() and not main.bag.is_settling(), 4.0)


## 설정: 가방을 열면 톱니가 뜨고, 누르면 쪽이 열린다. 바꾼 값은 바로 듣고 파일에 남는다. 열린 가방에서 시작해 그대로 끝난다.
func _settings() -> void:
	var ui: CanvasLayer = main.settings_ui
	var sound_on := bool(App.settings["sound"])
	var at := func(id: String, x: float) -> Vector2:   # 그 줄에서 쪽 왼쪽부터 x칸 자리의 화면 점
		return ui.pic.global_position + Vector2(x, ui.rows[id].get_center().y) * ui.u
	var on_row := func(id: String) -> Vector2:
		return at.call(id, ui.rows[id].get_center().x)
	var bring := func(id: String) -> void:   # 낮은 화면(창 나누기)에서는 그 줄이 보이게 넘긴다
		ui.scroll.scroll_vertical = roundi(ui.rows[id].get_center().y * ui.u - ui.scroll.size.y * 0.5)
		await _frames(2)
	_check(ui.gear.visible and ui.gear.modulate.a == 1.0, "설정: 가방을 열면 톱니가 떠 있다")
	await _click(ui.gear_center())
	await _wait(main.sound.bank.dex_sec + 0.1)
	_check(ui.is_open() and main.bag.is_open(), "설정: 톱니를 누르면 열린다")
	_heard("설정 열기", ["sfx_dex_card"])
	for t: TextureRect in [ui.band, ui.pic]:
		ui._show(t, _long_pic())
	ui.on_resized()
	await _frames(2)
	_check_true_size("설정", [ui.band, ui.pic])
	_check(_world_hz() > 15000.0, "설정: 열어 둔 동안에는 가방 속이어도 먹먹하지 않다 (%.0f Hz)" % _world_hz())
	var bars_end: float = main.view_px.x - at.call("music", ui.bar_x + 96.0).x
	_check(bars_end >= UiStyle.dp(40, App.density()), "설정: 막대 끝이 화면 옆 '뒤로' 쓸기 자리 밖이다 (%d화소)" % int(bars_end))
	main.sound.others = true
	main.sound._refresh()
	await _click(at.call("music", ui.bar_x + (roundi(App.pref("music") * Prefs.STEPS) - 0.7) * ui.bar_step))
	_check(App.pref("music") == 1.0 and not main.sound.others and main.sound.music.on == sound_on, "설정: 다른 앱의 음악 때문에 쉬던 음악은 지금 크기를 다시 눌러도 켜진다 (%s)" % App.pref("music"))
	await _click(at.call("music", ui.bar_x - 4.0))
	_check(App.pref("music") == 0.0, "설정: 첫 막대 왼쪽을 누르면 0 (%s)" % App.pref("music"))
	await _drag(at.call("sfx", ui.bar_x + 95.0), Vector2(-50.0 * ui.u, 0.0))
	_check(is_equal_approx(App.pref("sfx"), 0.5), "설정: 효과음을 끌어서 반으로 (%s)" % App.pref("sfx"))
	await _drag(at.call("ambience", ui.bar_x + 4.0), Vector2.ZERO, 0, true)
	_check(App.pref("ambience") == 1.0, "설정: 폰이 손짓을 가져가면(화면 옆을 민 뒤로 가기) 소리 크기가 그대로다 (%s)" % App.pref("ambience"))
	await _wait(0.6)
	_check(absf(_bus_db("SFX") + 10.0) < 0.1 and absf(_bus_db("Birds") + 10.0) < 0.1, "설정: 효과음 반이면 −10dB (%.1f)" % _bus_db("SFX"))
	_heard("효과음 크기 바꾸기", ["sfx_tool_press"])
	if sound_on:
		_check(not main.sound.music.park.playing, "설정: 음악을 0으로 하면 멈춘다")
		_check(_bed().playing, "설정: 환경음은 그대로 돈다")
	await _click(at.call("sfx", ui.bar_x - 4.0))
	App.buzzed.clear()
	await _click(on_row.call("haptics"))
	_check(not App.pref("haptics") and App.buzzed.is_empty(), "설정: 진동을 끄면 울리지 않는다")
	await _drag(on_row.call("haptics"), Vector2(40.0 * ui.u, 0.0))
	_check(App.pref("haptics") and App.buzzed.has("stamp"), "설정: 진동을 옆으로 끌어서 켜면 한 번 울려 본다")
	_heard("효과음을 끈 채 누르기", [])
	# 언어: 누른 자리에서 화면의 글과 가방 그림이 바뀐다
	var pick := func(i: int) -> Vector2:
		return ui.pic.global_position + Vector2(ui.languages[i].get_center()) * ui.u
	var label: Image = main.bag.base_img
	for id: String in ["en", "ko"]:
		await _click(pick.call(Texts.LANGUAGES.keys().find(id)))
		await _frames(2)
		_check(App.pref("language") == id and Texts.current() == id, "설정: 언어를 %s로 바꾼다 (%s)" % [Texts.LANGUAGES[id], Texts.current()])
		_check((main.bag.items["camera"]["tag"].texture.resource_path != "") == (id == "ko"), "설정: 가방 이름표도 %s다" % Texts.LANGUAGES[id])   # 한국어 이름표만 파일로 있다
	_check(main.bag.base_img != label, "설정: 가방 그림을 다시 읽었다")
	await _click(pick.call(0))
	_check(App.pref("language") == "", "설정: 기기 언어를 다시 따른다")
	var saved := Prefs.new()
	saved.load_file(App.prefs.path)
	_check(saved.values == App.prefs.values and saved.values != Prefs.DEFAULTS, "설정: 파일에 남는다 %s" % str(saved.values))
	App.set_pref("sfx", 1.0)
	App.set_pref("music", 1.0)
	await bring.call("privacy")
	await _click(on_row.call("privacy"))
	_check(ui.last_link.ends_with("/privacy/"), "설정: 개인정보 처리방침을 누르면 웹 페이지를 연다 (%s)" % ui.last_link)
	ui.last_link = ""
	await _drag(on_row.call("terms"), Vector2.ZERO, 0, true)
	_check(ui.last_link == "", "설정: 폰이 손짓을 가져가면(화면 옆을 민 뒤로 가기) 웹 페이지를 열지 않는다 (%s)" % ui.last_link)
	var kept: Dictionary = App.prefs.values.duplicate()   # 상단바를 불러내는 첫 번째 '뒤로' 손짓은 앱에도 그대로 온다
	await bring.call("music")
	for id: String in ["music", "haptics"]:
		await _drag(Vector2(main.view_px.x - 2.0, on_row.call(id).y), Vector2(-main.view_px.x * 0.4, 0.0))
	_check(App.prefs.values == kept, "설정: 화면 옆 끝에서 민 것으로는 아무것도 바뀌지 않는다 %s" % str(App.prefs.values))
	await bring.call("version")
	_check(App.args.has("ui") or main.debug_ui.root == null, "설정: 시험용 표시는 켜기 전에는 만들지 않는다")
	for on in [true, false]:
		for i in ui.TAPS:
			await _click(on_row.call("version"))
		_check(main.debug_ui.visible == on, "설정: 버전을 일곱 번 누르면 시험용 표시가 %s" % ("나온다" if on else "사라진다"))
	await bring.call("howto")
	await _click(on_row.call("howto"))
	await _until(func() -> bool: return ui.waiting.is_empty(), 5.0)
	await _frames(2)
	var parts: Array = ui.text_box.get_children().filter(func(c: Control) -> bool: return c is Label).map(func(c: Label) -> String: return c.text)
	_check(ui.reading == "howto" and parts == Texts.how_to().map(func(p: Array) -> String: return p[1]), "설정: 하는 법이 열린다 (%d덩이)" % parts.size())
	var room: float = ui.text_box.size.y - ui.text_scroll.size.y
	if room > 40.0 * ui.u:   # 글 사이 빈틈에서 시작해도 끌린다
		var gap: Control = ui.text_box.get_children().filter(func(c: Control) -> bool: return not c is Label)[1]
		await _drag(gap.get_global_rect().get_center(), Vector2(0.0, -30.0 * ui.u))
		_check(ui.text_scroll.scroll_vertical > 0, "설정: 글 사이 빈틈에서 끌어도 넘어간다")
	await _click(ui.back_rect.get_center())
	await _frames(2)
	await bring.call("credits")
	await _click(on_row.call("credits"))
	_check(ui.reading == "credits", "설정: 출처와 라이선스가 열린다")
	await _until(func() -> bool: return ui.text_box.size.y > (1.0 + ui.AHEAD) * ui.text_scroll.size.y, 5.0)
	await _frames(3)
	var left: int = ui.waiting.size()
	await _frames(20)
	_check(left > 0 and ui.waiting.size() == left, "라이선스: 보이는 자리 가까이까지만 만든다 (남은 덩이 %d, 20장 뒤 %d)" % [left, ui.waiting.size()])
	await _until(func() -> bool:
		ui.text_scroll.scroll_vertical = int(ui.text_box.size.y)
		return ui.waiting.is_empty(), 60.0)
	await _frames(2)
	var text := ""
	for c in ui.text_box.get_children():
		if c is Label:
			text += c.text + "\n"
			_check(c.size.x <= main.view_px.x, "라이선스: 글이 화면 폭 안에 있다")
	var wants := ["SIL OPEN FONT LICENSE", "© 2019–2025 Lee Minseo", "Permission is hereby granted, free of charge", "FreeType", "Apache License"]   # 글꼴 라이선스는 내보낸 앱에서 빠지기 쉬운 .txt다
	if FileAccess.file_exists(Credits.ADS):
		wants.append_array(["Google Mobile Ads SDK", "The Chromium Authors"])
	for want: String in wants:
		_check(text.contains(want), "라이선스: '%s'가 있다" % want)
	await _click(ui.back_rect.get_center())
	_check(ui.is_open() and ui.reading == "", "설정: '‹ 설정'을 누르면 설정으로 돌아온다")
	main.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _wait(main.sound.bank.dex_sec + 0.1)
	_check(not ui.is_open() and main.bag.is_open(), "설정: 뒤로 가기로 닫으면 가방이 그대로 있다")
	_heard("설정 닫기", ["sfx_ui_back"])
	if sound_on:
		_check(main.sound.music.park.playing and _world_hz() < 1500.0, "설정: 닫으면 음악이 다시 돌고 가방 속처럼 먹먹하다")
		OS.set_environment(main.sound.OTHERS, "1")   # 다른 앱의 음악을 켠 채 돌아왔다
		main.propagate_notification(NOTIFICATION_APPLICATION_RESUMED)
		await _wait(0.7)
		_check(not main.sound.music.park.playing and _bed().playing, "소리: 듣던 음악이 있으면 우리 음악만 쉰다")
		main.sound.wake_music()
		await _wait(0.2)
		_check(main.sound.music.park.playing, "소리: 설정에서 음악 막대를 누르면 다시 튼다")
		OS.set_environment(main.sound.OTHERS, "")
	App.buzzed.clear()


## 도감 격자에서 찾은(found) 또는 못 찾은 새 가운데 첫 칸을 누른다. 사진이 있는 새를 먼저 고른다. plate면 수채 도판이 있는 새만.
func _open_page(found := true, plate := false) -> void:
	var dex: CanvasLayer = main.dex_ui
	var pick := -1
	for i in main.db.list.size():
		var id: String = main.db.list[i]["id"]
		if plate and main.db.list[i]["plate"] == "" or not found and main.collection.has_peeked(id):
			continue
		if main.collection.is_found(id) == found and (pick < 0 or (main.collection.has_photo(id) and not main.collection.has_photo(main.db.list[pick]["id"]))):
			pick = i
	if pick < 0:
		return
	var card: Control = dex.grid.get_child(pick)
	dex.scroll.ensure_control_visible(card)
	await _frames(2)
	await _click(card.get_global_rect().get_center())


## 도감 격자를 손가락으로 넘긴다: 칸 위에서 끌면 손가락만큼 따라오고 칸은 눌리지 않는다. 휙 밀면 미끄러지고, 미끄러질 때
## 누르면 서기만 한다. 살짝 흔들리며 누른 것은 누른 것이다. (0.2.1은 칸 사이 틈에서만 넘어갔다)
func _dex_scroll() -> void:
	var dex: CanvasLayer = main.dex_ui
	var list: TouchScroll = dex.scroll
	var bar := list.get_v_scroll_bar()
	var room: float = bar.max_value - bar.page
	var card: Vector2 = dex.grid.get_child(dex.grid.columns).get_global_rect().get_center()   # 둘째 줄 첫 칸 (낮은 화면에서는 첫 칸)
	if card.y > main.view_px.y - UiStyle.dp(40, App.density()):
		card = dex.grid.get_child(0).get_global_rect().get_center()
	var slip := UiStyle.dp(UiStyle.SLIP_DP, App.density())
	var by := minf(UiStyle.dp(120, App.density()), room)
	if room > slip * 3.0:
		await _drag(card, Vector2(0.0, -by - slip), 12)
		_check(absf(list.scroll_vertical - by) <= (by + slip) / 6.0 and not dex.page_open(), "도감: 칸 위에서 끌면 목록이 따라온다 (%d화소 끌어 %d)" % [int(by), list.scroll_vertical])
		await _drag(card, Vector2(0.0, by + slip), 12)
		_check(list.scroll_vertical <= (by + slip) / 6.0, "도감: 반대로 끌면 돌아온다 (%d)" % list.scroll_vertical)
		list.scroll_vertical = 0
		await _swipe(card, Vector2(0.0, -room * 0.2), 0.1, list)
		var let_go := list.scroll_vertical
		await _wait(0.15)
		_check(list.scroll_vertical > let_go and not dex.page_open(), "도감: 휙 밀고 놓으면 더 미끄러진다 (%d → %d)" % [let_go, list.scroll_vertical])
		await _click(card)
		var stood := list.scroll_vertical
		await _wait(0.15)
		_check(list.scroll_vertical == stood and not dex.page_open(), "도감: 미끄러질 때 누르면 서기만 한다 (%d → %d)" % [stood, list.scroll_vertical])
	list.scroll_vertical = 0
	await _frames(2)
	_check(dex.more.visible == (room > MoreMark.NEAR * dex.u), "도감: 아래에 더 있으면 표시가 있다 (남은 %d화소)" % int(room))
	list.scroll_vertical = 100000
	await _frames(2)
	_check(not dex.more.visible, "도감: 끝까지 내리면 표시가 없다")
	list.scroll_vertical = 0
	await _frames(2)
	await _drag(card, Vector2(slip * 3.0, 0.0))
	_check(not dex.page_open(), "도감: 칸 위에서 옆으로 끈 것은(화면 끝을 민 뒤로 가기) 누른 것이 아니다")
	await _drag(card, Vector2(0.0, slip * 0.6))
	_check(dex.page_open(), "도감: 살짝 흔들리며 눌러도 쪽이 펼쳐진다")
	main.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(3)


## 펼친 도감 쪽에서 그 이름의 자리(page의 back, board)의 화면 가운데.
func _on_page(part: String) -> Vector2:
	var dex: CanvasLayer = main.dex_ui
	var pic: TextureRect = dex.page_band if part == "back" else dex.page_pic   # 위 띠는 새 도장이 보이게 쪽이 내려가도 그 자리에 있다
	return pic.global_position + Rect2(dex.page[part]).get_center() * dex.u


## 쪽의 누를 수 있는 것은 누르고 있는 동안 내려앉고, 끌기 시작하거나 떼면 도로 올라온다. 위 띠는 쪽을 내려도 그 자리에 있다.
func _pressed_looks() -> void:
	var dex: CanvasLayer = main.dex_ui
	await _wait(0.8)   # 도장을 다 찍을 때까지
	dex.page_scroll.scroll_vertical = 0
	await _frames(2)
	for part: String in ["board", "back"]:
		var at := _on_page(part)
		_press(at, true)
		await _frames(2)
		_check(is_instance_valid(dex.sunk) and dex.sunk.is_visible_in_tree() and dex.sunk.get_global_rect().has_point(at), "도감: %s 를 누르고 있으면 내려앉는다" % part)
		var away := Vector2(0.0, UiStyle.dp(30, App.density()))
		for k in 3:
			_move(at + away * (k + 1) / 3.0, away / 3.0)
			await _frames(1)
		_check(not is_instance_valid(dex.sunk), "도감: %s 에서 끌면 도로 올라온다" % part)
		_press(at + away, false)
		await _frames(2)
		_check(dex.page_open() and not dex.plate_open(), "도감: %s 에서 끌다 떼면 아무 일도 없다" % part)
	dex.page_scroll.scroll_vertical = 100000
	await _frames(2)
	_check(dex.page_band.global_position.y == dex.top * dex.u, "도감 쪽: 내려 읽어도 위 띠가 그 자리에 있다")
	_check(not dex.page_more.visible, "도감 쪽: 끝까지 내리면 더 있다는 표시가 없다")
	dex.page_scroll.scroll_vertical = 0
	await _frames(2)


## 위 띠는 노치 아래에서 시작하고, 끝까지 내리면 마지막 것이 홈 막대 위로 올라온다 (--safe).
func _inside_safe_area(what: String, first: Control, scroll: ScrollContainer, last: Control) -> void:
	var ins := UiStyle.insets()
	_check(first.global_position.y >= ins.y, "%s: 위 띠가 노치 아래에 있다 (%.0f, 노치 %.0f)" % [what, first.global_position.y, ins.y])
	scroll.scroll_vertical = 100000
	await _frames(2)
	var end := last.get_global_rect().end.y
	_check(end <= main.view_px.y - ins.w, "%s: 끝까지 내리면 마지막 줄이 홈 막대 위에 있다 (%.0f, 화면 %.0f, 홈 막대 %.0f)" % [what, end, main.view_px.y, ins.w])
	scroll.scroll_vertical = 0
	await _frames(2)


## 그려 둔 칸이 하나도 없어도 화면에 보이는 칸만 그리고 바로 펼친다. 나머지는 한 프레임에 하나씩 채우고, 넘겨서 보이게 된 칸이 먼저다.
func _dex_opens_at_once() -> void:
	var dex: CanvasLayer = main.dex_ui
	var cards: int = dex.grid.get_child_count()
	dex.card_tex.clear()
	var began := Time.get_ticks_usec()
	dex.refresh()
	var took := (Time.get_ticks_usec() - began) / 1000.0
	var drawn: int = dex.card_tex.size()
	await _frames(2)
	var inside: Rect2 = dex.scroll.get_global_rect()
	var seen := func(list: Array) -> int: return list.filter(func(c: Control) -> bool: return inside.intersects(c.get_global_rect())).size()
	var blank := func() -> int: return seen.call(dex.bare.keys())
	var shown: int = seen.call(dex.grid.get_children())
	_check(blank.call() == 0 and drawn >= shown and drawn <= shown + dex.grid.columns, "도감: 화면에 보이는 칸만 그리고 바로 펼친다 (%d칸 가운데 %d칸, %.0f밀리초)" % [cards, drawn, took])
	dex.scroll.scroll_vertical = 100000
	await _frames(2)
	var left: int = blank.call()
	await _frames(left + 1)
	_check(blank.call() == 0, "도감: 끝까지 넘기면 거기 칸부터 채운다 (%d칸 남아 있었다)" % left)
	dex.scroll.scroll_vertical = 0
	await _frames(cards)
	_check(dex.bare.is_empty() and dex.grid.get_children().all(func(c: TextureButton) -> bool: return c.texture_pressed != null), "도감: 나머지 칸도 곧 다 채운다")
	var again := INF
	for i in 3:   # 시험하는 컴퓨터가 잠깐 바빠도 셋 가운데 하나는 제 빠르기다
		began = Time.get_ticks_usec()
		dex.refresh()
		again = minf(again, (Time.get_ticks_usec() - began) / 1000.0)
		await _frames(2)
	_check(dex.bare.is_empty() and again < 300.0, "도감: 다 그려 두었으면 목록으로 돌아올 때 멈추지 않는다 (%.0f밀리초)" % again)


## 도감의 새 쪽: 사진 쪽과 크게 보기, 못 찾은 새의 단서 쪽, 목표 쪽 (격자에서 시작해 격자로 돌아온다).
func _dex_pages(vs: Vector2) -> void:
	var dex: CanvasLayer = main.dex_ui
	await _dex_opens_at_once()
	await _inside_safe_area("도감 격자", dex.band, dex.scroll, dex.grid.get_child(-1))
	await _dex_scroll()
	await _open_page()
	await _wait(0.9)   # 도장을 다 찍을 때까지
	dex.page_scroll.scroll_vertical = 0   # 쪽이 긴 새는 새 도장이 보이게 스스로 내려가 있다
	await _frames(2)
	await _inside_safe_area("도감 쪽", dex.page_pic, dex.page_scroll, dex.page_pic)
	for t: TextureRect in [dex.band, dex.page_band]:   # 폭이 칸으로 나누어떨어지지 않는 화면(아이폰 1179화소)에서도 끝까지 이어지게
		_check(t.position.x == 0.0 and t.texture.get_width() > int(vs.x) / dex.u, "도감: 위 띠가 화면 오른쪽 끝까지 이어진다 (%d칸)" % t.texture.get_width())
	var open := PixelArt.half(dex._cells().x) > 0   # 두 쪽으로 펼친 화면은 탭이 없고 사진이 오른쪽에 같이 있다
	_check(dex.page_tabs.visible != open, "도감: 한 쪽이면 탭이 있고 펼치면 없다")
	if not open:
		await _click(dex.page_tabs.global_position + Rect2(dex.page_tab_rects[1]).get_center() * dex.u)
	await _frames(3)
	var slot := ""
	for s: String in Shot.SLOTS:
		if main.collection.has_slot(dex.page_sp["id"], s):
			slot = s
	_check((open or dex.page_kind == "photos") and slot != "" and dex.photos[slot].visible, "도감: '사진'을 누르면 찍은 사진이 칸에 있다")
	if slot != "":
		var at: Rect2 = dex.photos[slot].get_global_rect()
		_check(at.position.x >= 0.0 and at.end.x <= vs.x, "사진이 화면 폭 안에 있다 %s" % str(at))
		dex.page_scroll.ensure_control_visible(dex.photos[slot])
		await _frames(2)
		dex._show(dex.view_pic, _long_pic())
		await _click(dex.photos[slot].get_global_rect().get_center())
		await _wait(0.3)
		_check_true_size("크게 본 사진", [dex.view_pic])
		var paper: Rect2 = dex.view_pic.get_global_rect()
		_check(dex.view_open() and Rect2(Vector2.ZERO, vs).encloses(paper), "사진을 누르면 화면 안에 크게 보인다 %s" % str(paper))
		var blank: Rect2 = dex.view_paper.get_global_rect()
		_check(blank == Rect2(0.0, dex.page_band.get_global_rect().end.y, vs.x, dex.floor_y - blank.position.y), "크게 본 사진 뒤로 쪽의 글이 비치지 않는다 %s" % str(blank))
		var save: Rect2 = dex.view_save.get_global_rect()
		_check(dex.view_save.visible == Share.can_save() and Rect2(Vector2.ZERO, vs).encloses(save) and not save.intersects(paper), "'저장' 단추가 사진 아래 화면 안에 있다 %s" % str(save))
		if Share.can_save():   # 부품을 빼고 지은 아이폰 판에는 단추가 없다
			var asked := Time.get_ticks_msec()
			await _click(save.get_center())
			_check(dex.view_busy or dex.view_saved, "'저장'을 누르면 바로 만들기 시작한다")
			await _until(func() -> bool: return not dex.view_busy, 60.0)   # 막 켠 시뮬레이터의 사진첩은 처음 쓸 때 오래 걸린다
			var late := Share.saving != ""   # 그림을 받아 간 iOS의 사진첩이 아직 답하지 않았다 (느린 시뮬레이터). 이 말을 보고 tools/ios_look.py가 처음부터 한 번 더 돌린다
			_check(dex.view_open() and dex.view_saved and dex.view_save.disabled, "'저장'을 누르면 엽서 한 장이 남고 사진은 그대로 떠 있다 (%.1f초, %s %s)"
					% [(Time.get_ticks_msec() - asked) / 1000.0, "사진첩이 답하지 않았다" if late else "아직 만드는 중" if dex.view_busy else dex.view_failed, Share.answer])
			dex.show_view(slot)   # 저장할 자리가 없으면 못 했다고 잠깐 적는다. 바로 다시 누를 수 있다
			if not late:   # 앞의 저장이 안 끝났으면 다음 저장은 그것을 기다리기만 한다
				var stuck: String = Share.dir.path_join(Share.png_name(dex._postcard_name())) + SafeFile.TMP
				DirAccess.make_dir_recursive_absolute(stuck)
				await _click(dex.view_save.get_global_rect().get_center())
				await _until(func() -> bool: return not dex.view_busy, 10.0)
				_check(dex.view_failed == "save_failed" and not dex.view_save.disabled and not dex.view_saved, "저장하지 못하면 그렇게 적고, 다시 누를 수 있다")
				await _wait(dex.VIEW_FAIL_SEC + 0.2)
				_check(dex.view_failed == "", "조금 뒤에 단추의 글이 돌아온다")
				DirAccess.remove_absolute(stuck)
			var full: Vector2 = main.view_px   # 좁은 화면(접은 폴더블의 바깥 화면)에서 가장 긴 글을 적어 본다
			main.view_px.x = 226.0 * dex.u
			dex.view_failed = "save_denied"
			dex._lay_view_buttons()
			_check(dex.view_save.visible and dex.view_save.position.x >= 0.0 and dex.view_save.position.x + dex.view_save.size.x <= main.view_px.x
					and not (dex.view_send.visible and dex.view_send.position.x + dex.view_send.size.x > main.view_px.x), "좁은 화면: 저장하지 못한 이유가 화면 안에 있다")
			main.view_px = full
			dex.view_failed = ""
			dex._lay_view_buttons()
			_check(dex.view_save.visible and dex.view_send.visible == Share.can_send(), "저장과 보내기 단추가 돌아온다")
		var have := Shot.SLOTS.filter(func(s: String) -> bool: return dex.photos[s].visible)
		await _drag(vs * Vector2(0.4, 0.5), Vector2(vs.x * 0.3, 0.0))
		_check(dex.view_open() and dex.view_slot == have[maxi(0, have.find(slot) - 1)], "크게 본 사진을 옆으로 밀면 옆 사진이다 (%d장, %s → %s)" % [have.size(), slot, dex.view_slot])
		main.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
		await _wait(0.3)
		_check(dex.page_open() and not dex.view_open() and not dex.viewer.visible, "뒤로 가면 크게 본 사진만 닫힌다")
	# 쪽을 옆으로 밀면 앞뒤 새로 넘어가고, 위아래로 끌면 그대로다
	var at_i: int = main.db.list.find(dex.page_sp)
	var way := 1 if at_i + 1 < main.db.list.size() else -1
	await _drag(vs * Vector2(0.99 if way == 1 else 0.01, 0.7), Vector2(-way * vs.x * 0.3, 0.0))
	_check(main.db.list.find(dex.page_sp) == at_i and dex.page_open(), "도감: 화면 옆 끝에서 민 것은 뒤로 가기라 넘어가지 않는다")
	await _drag(vs * Vector2(0.5, 0.7), Vector2(-way * vs.x * 0.3, 0.0))
	await _slid()
	_check(main.db.list.find(dex.page_sp) == at_i + way and dex.page_open() and dex.page_scroll.position.x == 0.0 and not dex.page_under.visible,
			"도감: 옆으로 밀면 옆 새의 쪽이다 (%d → %d)" % [at_i + 1, main.db.list.find(dex.page_sp) + 1])
	await _drag(vs * Vector2(0.5, 0.7), Vector2(way * vs.x * 0.3, 0.0))
	await _slid()
	_check(main.db.list.find(dex.page_sp) == at_i, "도감: 반대로 밀면 되돌아온다")
	_check(open or dex.page_kind == "photos", "도감: 고른 '사진' 탭은 다른 새의 쪽을 지나도 그대로다")
	var slip := UiStyle.dp(UiStyle.SLIP_DP, App.density())   # 끄는 동안 쪽이 따라오고, 조금 끌다 멈춰 놓으면 제자리다
	var hold_at := vs * Vector2(0.5, 0.7)
	var pull := Vector2(-way * (slip + UiStyle.dp(24, App.density())), 0.0)
	_press(hold_at, true)
	await _frames(2)
	for k in 4:
		_move(hold_at + pull * (k + 1) / 4.0, pull / 4.0)
		await _frames(1)
	var followed: float = dex.page_scroll.position.x
	await _wait(0.2)
	await _frames(Glide.STILL)   # 한 장면이 0.2초를 다 잡아먹어도 멈춘 채로 몇 장은 그린다
	_press(hold_at + pull, false)
	await _slid()
	_check(absf(followed - pull.x - way * slip) < 2.0, "도감: 옆으로 끄는 동안 쪽이 손가락을 따라온다 (%.0f화소)" % followed)
	_check(main.db.list.find(dex.page_sp) == at_i and dex.page_scroll.position.x == 0.0 and not dex.page_under.visible, "도감: 조금만 끌다 놓으면 제자리로 돌아온다")
	if not open:
		await _click(dex.page_tabs.global_position + Rect2(dex.page_tab_rects[0]).get_center() * dex.u)
	await _frames(3)
	_check(dex.page_kind == "text" and dex.page_pick == "text", "도감: '설명'을 누르면 설명 쪽이다")
	await _drag(vs * Vector2(0.5, 0.7), Vector2(0.0, -vs.y * 0.2))
	await _frames(3)
	_check(main.db.list.find(dex.page_sp) == at_i and dex.page_open(), "도감: 위아래로 끌면 넘어가지 않는다")
	main.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(3)
	_check(dex.is_open() and not dex.page_open(), "다시 뒤로 가면 격자로 돌아온다")
	dex._show(dex.page_pic, _long_pic())
	await _open_page(false)
	_check(dex.page_open() and dex.page_kind == "clue" and not dex.page_tabs.visible, "못 찾은 새의 칸을 누르면 단서가 나온다")
	_check_true_size("도감 쪽", [dex.page_pic])
	main.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(3)
	main.collection.goals_new = true
	main.bag.refresh_news()
	_check(main.bag.news.visible, "목표에 안 본 것이 있으면 도감 이름표에 점이 찍힌다")
	main.collection.bingo["lines"] = maxi(int(main.collection.bingo["lines"]), Covers.need("moss"))
	var beside: float = (dex.tabs.global_position.y - dex.tabs_room.global_position.y) * 0.5   # 탭을 위아래로 조금 비껴 눌러도 된다
	await _click(dex.tabs.global_position + Vector2(Rect2(dex.tab_rects[1]).get_center().x * dex.u, -beside))
	await _frames(3)
	_check(dex.tab == "goals" and dex.goals_pic.visible and not dex.grid.visible, "'목표'를 누르면 빙고판이 나온다")
	_check(not open or dex.tabs.get_global_rect().end.x < vs.x * 0.5 - dex.u, "도감: 펼친 화면에서 탭이 접는 선에 걸치지 않는다")
	_check(not main.collection.goals_new, "목표를 보면 소식이 사라진다")
	dex.scroll.scroll_vertical = int(dex.goals["covers"]["moss"].position.y - 40) * dex.u
	await _frames(3)
	await _click(dex.goals_pic.global_position + Rect2(dex.goals["covers"]["moss"]).get_center() * dex.u)
	await _frames(3)
	_check(main.collection.cover == "moss", "열린 표지 색을 누르면 야장이 그 색이 된다 (%s)" % main.collection.cover)
	await _click(dex.goals_pic.global_position + Rect2(dex.goals["covers"]["night"]).get_center() * dex.u)
	await _frames(3)
	_check(main.collection.cover == "moss", "아직 안 열린 표지 색은 눌러도 그대로다")
	# '다음 판으로'는 한 번 누르면 묻고, 한 번 더 눌러야 바뀐다. 두었다가 누르면 다시 묻는다
	var bingo: Dictionary = main.collection.bingo
	for i: int in [0, 1, 2, 4]:   # 사진으로 채운 칸은 그대로 두고 한 줄을 더 채운다
		bingo["done"][i] = true
	dex.refresh()
	dex.scroll.scroll_vertical = int(dex.goals["next"].position.y - 60) * dex.u
	await _frames(3)
	var board_n := int(bingo["card"])
	var next_at: Vector2 = dex.goals_pic.global_position + Rect2(dex.goals["next"]).get_center() * dex.u
	await _click(next_at)
	_check(int(bingo["card"]) == board_n and bingo["done"][4] and dex.sure_left > 0.0, "'다음 판으로'를 한 번 누르면 묻기만 한다")
	await _wait(dex.SURE_SEC + 0.2)
	await _click(next_at)
	_check(int(bingo["card"]) == board_n and dex.sure_left > 0.0, "두었다가 누르면 다시 묻는다")
	await _click(next_at)
	_check(int(main.collection.bingo["card"]) == board_n + 1 and not main.collection.bingo["done"].has(true), "이어서 한 번 더 누르면 다음 판이다")
	var past: Dictionary = main.collection.past_boards()[-1]
	_check(past["card"] == board_n and past["done"] == bingo["done"], "지난 판은 채운 대로 남는다")
	await _past_boards(board_n, past)
	await _diary(vs)
	dex.scroll.scroll_vertical = 0
	await _frames(2)
	await _click(dex.tabs.global_position + Vector2(Rect2(dex.tab_rects[0]).get_center().x, Rect2(dex.tab_rects[0]).end.y) * dex.u + Vector2(0.0, beside))
	await _frames(3)
	_check(dex.tab == "birds" and dex.grid.visible, "'새'를 누르면 격자로 돌아온다")
	main.sound.played.clear()


## 지난 빙고판: 화살표로 앞뒤의 판을 보고, 칸을 채운 사진을 누르면 그 새의 쪽이 열린다. 다음 판으로 막 넘어온 목표 쪽에서 시작해 그대로 끝난다.
func _past_boards(n: int, past: Dictionary) -> void:
	var dex: CanvasLayer = main.dex_ui
	var arrow := func(which: String) -> Vector2: return dex.goals_pic.global_position + Rect2(dex.goals[which]).get_center() * dex.u
	await _frames(2)
	_check(dex.board_at == dex.boards.size() and dex.board_hint and dex.scroll.scroll_vertical == 0, "처음 다음 판으로 넘어오면 판 위에 지난 판을 보는 법이 있다")
	await _click(arrow.call("prev"))
	_check(dex.board_at == dex.boards.size() - 1 and dex.boards[dex.board_at]["card"] == n and not Rect2i(dex.goals["next"]).has_area(), "왼쪽 화살표를 누르면 지난 판이고, 다음 판 단추가 없다")
	var cells := range(9).filter(func(i: int) -> bool: return not past["marks"][i].is_empty())
	_check(not cells.is_empty() and range(9).all(func(i: int) -> bool: return dex.marks[i].visible == (i in cells)), "사진으로 채운 칸에 그 사진이 있다 %s" % str(cells))
	if not cells.is_empty():
		var pic: TextureRect = dex.marks[cells[0]]
		dex.scroll.ensure_control_visible(pic)
		await _frames(2)
		await _click(pic.get_global_rect().get_center())
		_check(dex.page_open() and dex.page_sp["id"] == past["marks"][cells[0]]["id"], "그 사진을 누르면 그 새의 쪽이 열린다")
		await _wait(1.0)   # 도장을 다 찍을 때까지
		main.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
		await _frames(3)
		_check(dex.is_open() and not dex.page_open() and dex.tab == "goals" and dex.board_at == dex.boards.size() - 1, "쪽을 닫으면 보던 지난 판이다")
		dex.scroll.scroll_vertical = 0
		await _frames(2)
	await _click(arrow.call("later"))
	_check(dex.board_at == dex.boards.size() and not dex.board_hint, "오른쪽 화살표를 누르면 지금 하는 판으로 돌아온다")


## 관찰 일지: 오늘 만난 새가 적혀 있고, 화살표로 달을 넘기고, 새 얼굴을 누르면 그 새의 쪽이 열리고 돌아오면 보던 자리다. 목표 쪽에서 시작해 일지에서 끝난다.
func _diary(vs: Vector2) -> void:
	var dex: CanvasLayer = main.dex_ui
	var c: Collection = main.collection
	var ids: Array = main.db.list.map(func(sp: Dictionary) -> String: return sp["id"])
	var today: Dictionary = c.diary.days[-1].duplicate(true)
	for n in range(20, 0, -1):   # 한참 전의 한 달: 스무 날
		c.diary.days.push_front({"date": "2020-02-%02d" % n, "met": {"day": ids.slice(n, n + 9), "night": ids.slice(n, n + 2)}, "new": ids.slice(n, n + 1), "acts": []})
	main.sound.played.clear()
	await _click(dex.tabs.global_position + Rect2(dex.tab_rects[2]).get_center() * dex.u)
	await _frames(3)
	_check(dex.tab == "diary" and dex.diary_box.visible and not dex.goals_pic.visible and not dex.grid.visible, "'일지'를 누르면 관찰 일지가 나온다")
	_heard("일지 펴기", ["sfx_dex_card"])
	_check(dex.month_at == dex.months.size() - 1 and dex.months[-1]["days"][0]["met"] == today["met"] and not today["met"].is_empty(), "가장 새 달의 맨 위에 오늘 만난 새가 있다 %s" % str(today["met"]))
	var turn := func(which: String) -> Vector2: return dex.diary_box.global_position + Rect2(dex.diary[which]).get_center() * dex.u
	var places := [dex.diary["prev"], dex.diary["later"]]
	for i: int in dex.months.size() - 1:
		await _click(turn.call("prev"))
	_check(dex.month_at == 0 and dex.months[0]["month"] == "2020-02" and dex.days.size() == 20 and [dex.diary["prev"], dex.diary["later"]] == places, "왼쪽 화살표를 누르면 지난달이고 화살표는 그 자리다")
	_check_true_size("일지", [dex.diary_head, dex.day_pics[0]])
	await _click(turn.call("prev"))
	_check(dex.month_at == 0, "첫 달에서는 더 넘어가지 않는다")
	await _until(func() -> bool: return dex.undrawn.is_empty(), 5.0)
	_check(dex.undrawn.is_empty(), "화면 밖의 날까지 다 그린다")
	await _drag(vs * Vector2(0.5, 0.75), Vector2(0.0, -vs.y * 0.3), 12)
	await _until(func() -> bool: return dex.scroll.speed == 0.0, 3.0)
	var down: int = dex.scroll.scroll_vertical
	_check(down > vs.y * 0.2 and not dex.page_open(), "새 얼굴 위에서 끌어도 넘어가기만 한다 (%d화소)" % down)
	var inside: Rect2 = dex.scroll.get_global_rect().grow(-20.0 * dex.u)
	for i: int in dex.days.size():
		var at: Vector2 = dex.day_pics[i].global_position + Rect2(dex.days[i]["faces"][1][0]).get_center() * dex.u
		if inside.has_point(at):
			await _click(at)
			_check(dex.page_open() and dex.page_sp["id"] == dex.days[i]["faces"][1][1], "새 얼굴을 누르면 그 새의 쪽이 열린다 (%s)" % dex.page_sp["ko"])
			break
	await _wait(1.0)   # 도장을 다 찍을 때까지
	main.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(3)
	_check(dex.is_open() and not dex.page_open() and dex.tab == "diary" and dex.month_at == 0 and dex.scroll.scroll_vertical == down, "쪽을 닫으면 일지의 보던 자리다 (%d → %d)" % [down, dex.scroll.scroll_vertical])
	dex.scroll.scroll_vertical = 0
	await _frames(2)
	await _click(turn.call("later"))
	_check(dex.month_at == 1, "오른쪽 화살표를 누르면 다음 달이다")


## 가방 위의 '지금 오는 새': 시간대 단추와 새 누르기, 밀어서 닫기. 열린 가방에서 시작해 그대로 끝난다.
func _here(vs: Vector2) -> void:
	var bag: CanvasLayer = main.bag
	var dex: CanvasLayer = main.dex_ui
	var list: HereList = bag.here
	if not list.has_room():
		_check(bag.top_px() < 150.0 * main.ui_cell(), "자리가 넉넉한데(%d칸) 목록이 없다" % int(bag.top_px() / main.ui_cell()))
		return
	var paper := Rect2(list.position, Vector2(list.sheet["paper"].size) * list.u)
	_check(list.visible and Rect2(0.0, UiStyle.insets().y, vs.x, bag.top_px()).encloses(paper) and paper.end.y <= bag.top_px() and not paper.intersects(main.settings_ui.gear_tag()),
			"목록이 가방 위에, 톱니를 피해 있다 %s" % str(paper))
	var now := TimeOfDay.phase(main.sky_hour)
	var here := func(p: String) -> Array: return Here.birds(main.db.list, main.month, p, main.place).map(func(b: Dictionary) -> String: return b["sp"]["id"])
	var ids := func() -> Array: return list.sheet["list"].map(func(sp: Dictionary) -> String: return sp["id"])
	_check(list.shown() == now and ids.call() == here.call(now), "가방을 열면 지금 올 수 있는 새들이 있다")
	_check("here" in main.collection.tips, "목록을 봤으면 목록이 생겼다는 안내는 하지 않는다")
	main.sound.played.clear()
	for found: bool in [true, false]:
		var at := range(list.sheet["birds"].size()).filter(func(i: int) -> bool: return main.collection.is_found(ids.call()[i]) == found)   # 첫 쪽의 새
		if at.is_empty():
			continue
		await _click(list.spot_center(["bird", at[0]]))
		_check(dex.page_open() and dex.page_sp["id"] == ids.call()[at[0]] and (dex.page_kind != "clue") == found, "목록의 새를 누르면 그 새의 %s이 열린다" % ("쪽" if found else "단서 쪽"))
		await _wait(0.9)
		await _click(_on_page("back"))
		_check(not dex.is_open() and bag.is_open(), "거기서 '‹ 가방'을 누르면 바로 가방이다")
	_heard("목록에서 새 누르기", ["sfx_dex_open", "sfx_dex_close"])
	await _turn_pages(vs)
	var other := "day" if now == "night" else "night"
	await _click(list.spot_center(["phase", other]))
	_check(list.shown() == other and ids.call() == here.call(other) and bag.is_open() and TimeOfDay.phase(main.sky_hour) == now, "시간대 단추를 누르면 목록만 그때로 바뀐다")
	for p: String in Places.open().filter(func(id: String) -> bool: return id != main.place):
		await _click(list.spot_center(["place", p]))
		_check(list.shown_place() == p and list.shown() == other and bag.is_open() and main.place != p, "장소 단추를 누르면 목록만 그곳으로 바뀐다")
	await _click(list.position + Vector2(3, 3) * list.u)
	_check(bag.is_open() and not dex.is_open(), "목록의 빈 자리를 눌러도 그대로다")
	await _drag(list.spot_center(["bird", 0]), Vector2(0.0, vs.y * 0.35))
	await _until(func() -> bool: return bag.is_closed(), 3.0)
	_check(bag.is_closed() and not dex.is_open(), "목록 위에서 아래로 밀어도 가방이 닫힌다")
	await _open_bag(vs)
	_check(list.shown() == now and list.shown_place() == main.place and ids.call() == here.call(now), "가방을 다시 열면 지금 있는 곳의 지금 시간대다")
	main.sound.played.clear()


## 목록이 여러 쪽이면 넘겨 본다: 단추, 옆으로 밀기, 다른 쪽의 새 누르기, 가방을 닫으면 첫 쪽. 첫 쪽에서 시작해 첫 쪽으로 끝난다.
func _turn_pages(vs: Vector2) -> void:
	var list: HereList = main.bag.here
	if not list.has_pages():
		_check(list.sheet["birds"].size() == list.sheet["list"].size(), "한 쪽이면 모든 새가 거기 있다")
		return
	var dex: CanvasLayer = main.dex_ui
	var shows := func() -> Array: return range(list.sheet["pages"]).filter(func(i: int) -> bool:   # 새 칸이 보이는 쪽들
		return list.windows[0].get_children().any(func(s: Sprite2D) -> bool: return s.visible and s.texture == list.pages.get(i, {}).get("cells_tex")))
	var mid := list.position + Vector2(list.sheet["paper"].size) * list.u * Vector2(0.5, 0.35)
	var wide := vs.x * 0.25
	main.sound.played.clear()
	await _drag(mid, Vector2(wide, 0.0))
	await _until(list.is_still, 1.0)
	_check(list.page == 0 and shows.call() == [0] and int(main.sound.played.get("sfx_dex_card", 0)) == 0, "첫 쪽에서 오른쪽으로 밀면 제자리로 돌아온다")
	await _click(list.spot_center(["page", 1]))
	_check(list.page == 1 and list.sheet["first"] == list.pages[0]["birds"].size() and main.bag.is_open(), "'›'를 누르면 다음 쪽이다")
	_check(list.pic.position == Vector2.ZERO and list.pic.texture == list.pages[1]["paper_tex"], "쪽을 넘겨도 종이는 제자리에 있다")
	await _until(list.is_still, 1.0)
	_check(shows.call() == [1], "다 넘어가면 그 쪽의 새만 보인다 %s" % str(shows.call()))
	var i: int = list.sheet["first"]
	await _click(list.spot_center(["bird", i]))
	_check(dex.page_open() and dex.page_sp["id"] == list.sheet["list"][i]["id"], "둘째 쪽의 새를 누르면 그 새의 도감 쪽이 열린다")
	await _wait(0.9)
	await _click(_on_page("back"))
	_check(not dex.is_open() and main.bag.is_open() and list.page == 1, "돌아오면 보던 쪽이다")
	await _drag(mid, Vector2(wide, 0.0))
	_check(list.page == 0 and not dex.is_open(), "오른쪽으로 밀면 앞 쪽이다")
	await _until(list.is_still, 1.0)
	await _drag(mid, Vector2(-wide, 0.0), 0, true)
	await _until(list.is_still, 1.0)
	_check(list.page == 0 and shows.call() == [0], "폰이 손짓을 가져가면 넘기지 않는다")
	await _drag(mid, Vector2(-wide, 0.0))
	_check(list.page == 1, "왼쪽으로 밀면 다음 쪽이다")
	await _until(list.is_still, 1.0)
	await _click(list.spot_center(["page", -1]))
	_check(list.page == 0, "'‹'를 누르면 앞 쪽이다")
	await _click(list.spot_center(["page", 1]))
	var turned := int(main.sound.played.get("sfx_dex_card", 0))
	_check(turned == (5 if bool(App.settings["sound"]) else 0), "소리를 켜 두면 넘길 때마다 소리가 난다 (%d번)" % turned)
	await _drag(mid, Vector2(0.0, vs.y * 0.35))
	await _until(func() -> bool: return main.bag.is_closed(), 3.0)
	await _open_bag(vs)
	_check(list.page == 0 and list.sheet["page"] == 0, "가방을 다시 열면 첫 쪽이다")
	_press(mid, true)
	await _frames(2)
	for k in 6:
		_move(mid + Vector2(-wide * (k + 1) / 6.0, 0.0), Vector2(-wide / 6.0, 0.0))
		await _frames(1)
	_check(list.slid > 0.0 and list.slid < 1.0 and shows.call() == [0, 1] and list.pic.position == Vector2.ZERO, "미는 동안 새 칸만 손가락을 따라온다 (%.2f, %s)" % [list.slid, str(shows.call())])
	main._go_back()
	await _until(func() -> bool: return main.bag.is_closed(), 3.0)
	_press(mid + Vector2(-wide, 0.0), false)
	await _open_bag(vs)
	_check(list.page == 0 and list.is_still(), "미는 도중에 뒤로 가면 가방만 닫히고 쪽은 넘어가지 않는다")


## 그 장소에서만 나는 먼 소리 가운데 가장 오래 나는 것.
func _far_sound(place: String) -> String:
	var all: Dictionary = main.sound.bank.sounds
	var sec := func(id: String) -> float: return all[id]["sec"].min()
	var here: Array = main.sound.bank.ids("amb_shot_").filter(func(id: String) -> bool: return all[id].get("places", []) == [place])
	here.sort_custom(func(a: String, b: String) -> bool: return sec.call(a) > sec.call(b))
	return here[0]


## 갈 수 있는 장소를 모두 다녀온다: 목록의 장소 단추를 누르면 그곳의 목록을 보고, 한 번 더 누르면 가방이 닫히며 고개를 들면 그 장소다. 있던 새는 두고 간다.
## 열린 가방에서 시작해 처음 장소에서 그대로 끝난다.
func _go(vs: Vector2) -> void:
	var from: String = main.place
	var list: HereList = main.bag.here
	for to: String in Places.open().filter(func(p: String) -> bool: return p != from) + ([from] if Places.open().size() > 1 else []):
		var what: String = Texts.pick(Texts.PLACES[to])
		if main.spawner.active_birds().is_empty():
			_seat("pica_serica")
		var had: Array = main.spawner.active_birds()
		var due: Dictionary = main.db.list[0].duplicate()   # 오기로 한 새. 가기 전에 앉아 버리지 않게 한다
		main.spawner.waiting = due
		main.spawner.waited = 0.0
		main.spawner.retry = 60.0
		if bool(App.settings["sound"]) and list.has_room():
			var far := _far_sound(main.place)   # 6초쯤 나는 먼 소리를 틀어 놓고 간다
			main.sound.ambience.last_shot = far
			main.sound.ambience.next_shot = 0.0   # 다른 먼 소리도 하나 겹쳐 난다
			main.sound.play(far)
		if list.has_room():
			var was: String = main.place
			await _click(list.spot_center(["place", to]))
			await _click(list.spot_center(["place", to]))
			_check(main.place == was and main.bag.is_open() or Time.get_ticks_msec() - list.picked_at > HereList.GO_WAIT, "%s: 장소 단추를 잇따라 두 번 눌러도 목록부터 본다" % what)
			await _wait(HereList.GO_WAIT / 1000.0)
			_check(main.place != was or main.background._ahead == Places.dir(to), "%s: 목록을 보는 동안 그곳의 그림을 미리 읽는다" % what)
			if main.place == was:   # 아주 느린 기기에서는 두 번째에 벌써 간다
				await _click(list.spot_center(["place", to]))
		else:   # 목록을 둘 자리가 없는 창
			main.go_to(to)
		_check(main.place == to and main.background.habitat_dir == Places.dir(to) and main.spawner.perches == main.set_perches[main.scene_set], "%s(으)로 간다" % what)
		# 새 장소의 첫 새가 마침 바로 올 수도 있어서(평균 9초에 한 마리), 새가 없는지가 아니라 두고 온 새가 따라왔는지를 본다
		_check(had.all(func(b: Variant) -> bool: return not is_instance_valid(b) or b.is_queued_for_deletion()) and not is_same(main.spawner.waiting, due) and main.spawner.first_in < 0.0, "%s: 있던 새와 오기로 한 새는 두고 간다" % what)
		await _until(func() -> bool: return main.bag.is_closed(), 3.0)
		_check(main.background._ahead == "" and main.background._read.is_empty() and main.background._reading.is_empty(), "%s: 미리 읽은 그림을 놓는다" % what)
		await _until(func() -> bool: return main.here_label.busy, 2.0)
		_check(main.bag.is_closed() and main.here_label.busy and main.here_label.told[0] == to, "%s: 가방이 닫히고 그곳의 이름표가 뜬다" % what)
		if bool(App.settings["sound"]):
			_check(int(main.sound.played.get("sfx_walk_" + to, 0)) == 1, "%s: 걸어가는 소리가 한 번 난다" % what)
			await _wait(main.sound.ambience.MOVE_SEC + 0.2)
			_check(main.sound.ambience.loops.keys().all(func(id: String) -> bool: return id.begins_with("amb_%s_" % to) or not main.sound.ambience.loops[id].playing), "%s: 다른 장소의 환경음은 멈춘다" % what)
			_check(main.sound.players.keys().all(func(id: String) -> bool: return not id.begins_with("amb_shot_") or to in main.sound.bank.sounds[id].get("places", [to]) or not main.sound.players[id].playing), "%s: 앞 장소의 먼 소리도 멈춘다" % what)
		main.propagate_notification(NOTIFICATION_APPLICATION_PAUSED)
		var reread := Collection.new()
		reread.load_file(main.collection.path)
		main.propagate_notification(NOTIFICATION_APPLICATION_RESUMED)
		_check(reread.place == to, "%s: 다시 켜면 그곳에서 시작한다" % what)
		await _open_bag(vs)
		_check(main.bag.here.sheet.is_empty() or main.bag.here.sheet["list"] == Here.birds(main.db.list, main.month, TimeOfDay.phase(main.sky_hour), to).map(func(b: Dictionary) -> Dictionary: return b["sp"]),
				"%s: 목록에는 그곳에 오는 새들이 있다" % what)
	main.sound.played.clear()


## 쌍안경의 배율: 단추는 2 → 3 → 4 → 2배이고, 두 손가락을 벌리면 커져서 떼면 가까운 배율에 선다. 카메라와 바꿔 들어도 그 배율이다.
## 2배인 쌍안경을 들고 시작해 4배로 끝난다.
func _zoom(vs: Vector2) -> void:
	var cu: CanvasLayer = main.capture_ui
	var times := func() -> float: return main.camera.zoom.x / main.bg_px
	var stands := func() -> bool: return main.bino_zoom == main.bino_step
	await _birds(false)
	for want: float in [3.0, 4.0, 2.0]:
		await _click(cu.lens_btn.get_rect().get_center())
		await _until(stands, 2.0)
		_check(absf(times.call() - want) < 0.01, "쌍안경: 배율 단추를 누르면 %d배 (%.2f)" % [int(want), times.call()])
	var mid := vs * Vector2(0.5, 0.4)
	var half := Vector2(minf(vs.x * 0.2, UiStyle.dp(80, App.density())), 0.0)
	_finger(0, mid - half, true)
	await _frames(2)
	_finger(1, mid + half, true)
	await _frames(2)
	for k in 5:
		_finger_drag(0, mid - half * (1.0 + 0.2 * k), -half * 0.2)
		_finger_drag(1, mid + half * (1.0 + 0.2 * k), half * 0.2)
		await _frames(1)
	await _frames(2)
	_check(main.touch == main.Touch.PINCH and times.call() > 3.8, "쌍안경: 두 손가락을 두 배로 벌리면 4배가 된다 (%.2f)" % times.call())
	_finger(1, mid + half * 2.0, false)
	await _frames(2)
	_finger(0, mid - half * 2.0, false)
	await _until(stands, 2.0)
	_check(absf(times.call() - 4.0) < 0.01 and main.touch == main.Touch.NONE and main.pinch.is_empty(), "쌍안경: 손가락을 떼면 그 배율에 선다 (%.2f)" % times.call())
	for to: String in ["camera", "binoculars"]:
		await _click(cu.swap_btn.get_rect().get_center())
		await _wait(Binoculars.RAISE_SEC + 0.3)
	_check(absf(times.call() - 4.0) < 0.01, "쌍안경: 카메라와 바꿔 들어도 보던 배율이다 (%.2f)" % times.call())
	await _birds(true)


## 도감의 광고 (--ads: 가짜 광고). 다섯 종을 찾기 전에는 아무것도 부르지 않는다. 그 뒤에는 도감을 펼칠 때 이미 와 있는 배너만 띠에 보이고,
## 단서 쪽의 단추로 광고를 끝까지 보면 그 새의 색이 드러난다. 닫힌 가방에서 시작해 그대로 끝난다.
func _ads(vs: Vector2) -> void:
	var dex: CanvasLayer = main.dex_ui
	var ui: CanvasLayer = main.settings_ui
	var c: Collection = main.collection
	var ads: FakeAds = main.ads
	var back := func() -> void:
		main.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
		await _frames(3)
	var open_dex := func() -> void:
		await _click(main.bag.item_center("dogam"))
		await _frames(5)
	if c.found_count() < Ads.FOUND_MIN:
		_check(ads.calls.is_empty() and not ui.rows.has(ui.REPORT), "광고: %d종을 찾기 전에는 아무것도 부르지 않는다 %s" % [Ads.FOUND_MIN, ads.calls])
	for sp in main.db.list:
		if c.found_count() < Ads.FOUND_MIN:
			c.see(sp["id"], Collection.today())
	# 펼칠 때 아직 안 온 배너는 그 번에는 보이지 않는다
	ads.load_sec = 1.0
	await _open_bag(vs)
	await open_dex.call()
	_check(dex.is_open() and not ads.has_banner(vs), "광고: 도감을 펼칠 때 배너가 아직 안 왔다 %s" % str(ads.calls))
	_check(ads.started and (ads.calls.is_empty() or ads.quiet >= Ads.QUIET_SEC), "광고: 손을 대고 있던 바로 뒤에는 켜지 않고 기다린다 %s" % str(ads.calls))   # 컴퓨터가 바쁘면 가방을 펼치는 사이에 이미 켜져 있다
	await _until(func() -> bool: return ads.has_banner(vs) and ads.has_reward(), 8.0)
	_check(ads.calls.has("rules") and ads.calls.find("rules") < mini(ads.calls.find("banner"), ads.calls.find("reward")), "광고: 등급은 첫 광고를 부르기 전에 넣는다 %s" % str(ads.calls))
	await _frames(3)
	_check(ads.has_banner(vs) and not dex.ad_band.visible and not ads.box.visible, "광고: 보는 중에 온 배너는 띄우지 않는다")
	await _click(dex.band_back.get_center())
	await _click(ui.gear_center())
	await _wait(0.3)
	_check(ui.is_open() and ui.rows.has(ui.REPORT), "광고: 설정에 '광고 신고'가 있다")
	await back.call()
	# 다시 펼치면 띠가 있고, 목록은 띠 위에서 끝난다
	ads.load_sec = FakeAds.LOAD_SEC
	await open_dex.call()
	var ad := ads.box.get_global_rect()
	var band: Rect2 = dex.ad_band.get_global_rect()
	var list: Rect2 = dex.scroll.get_global_rect()
	_check(dex.ad_band.visible and ads.box.visible and ad.size == ads.banner_px, "광고: 다시 펼치면 띠에 배너가 보인다 %s" % str(ad))
	_check(ad.size.x <= ceilf(Ads.WIDE_DP * App.density()) and absf(ad.get_center().x - vs.x * 0.5) <= App.density(), "광고: 배너는 %ddp를 넘지 않고 화면 가운데에 있다 %s" % [Ads.WIDE_DP, str(ad)])
	_check(ad.position.y >= band.position.y + AdBand.ROWS * dex.u and ad.end.y <= vs.y - maxf(UiStyle.insets().w, UiStyle.dp(AdBand.LOW_DP, App.density())),
			"광고: 배너는 띠의 천 아래, 홈 막대 위에 있다 (띠 %s, 배너 %s)" % [str(band), str(ad)])
	_check(list.end.y <= band.position.y and ad.position.y - list.end.y >= UiStyle.dp(8, App.density()), "광고: 누를 수 있는 것과 배너가 8dp 넘게 떨어져 있다 (목록 끝 %.0f)" % list.end.y)
	dex.scroll.scroll_vertical = 100000
	await _frames(2)
	_check(dex.grid.get_child(-1).get_global_rect().end.y <= band.position.y, "광고: 끝까지 내리면 마지막 칸이 띠 위로 올라온다")
	dex.scroll.scroll_vertical = 0
	await _click(band.position + Vector2(vs.x * 0.5, AdBand.ROWS * dex.u * 0.5))
	_check(dex.is_open() and not dex.page_open(), "광고: 띠를 눌러도 아무 일이 없다")
	# 단서 쪽의 단추: 중간에 닫으면 주지 않고, 끝까지 보면 색이 드러난다
	await _open_page(false)
	await _until(func() -> bool: return dex.page.has("watch"), 3.0)
	if not dex.page.has("watch"):
		_fail("광고: 단서 쪽에 단추가 없다")
		return
	_check(_on_page("watch").y < band.position.y - 12 * dex.u, "광고: 단추는 쪽을 내리지 않아도 보인다")
	var id: String = dex.page_sp["id"]
	var found := c.found_count()
	ads.skip = true
	ads.hold = true
	await _click(_on_page("watch"))
	_check(ads.full.visible and AudioServer.is_bus_mute(0), "광고: 단추를 누르면 광고가 뜨고, 그동안 게임 소리가 없다")
	ads.hold = false
	await _until(func() -> bool: return dex.watching == "", 5.0)
	_check(not AudioServer.is_bus_mute(0) and not c.has_peeked(id) and dex.page.has("watch"), "광고: 중간에 닫으면 색을 주지 않고 단추는 그대로다")
	ads.skip = false
	dex.page_box.custom_minimum_size.y += dex.page_scroll.size.y   # 낮은 창에서처럼 쪽을 조금 내린 채로 누른다
	await _frames(2)
	dex.page_scroll.scroll_vertical = 6 * dex.u
	ads.hold = true
	await _click(_on_page("watch"))   # 다음 것을 아직 받는 중이면 조금 기다렸다가 띄운다
	await _until(func() -> bool: return ads.full.visible, 3.0)
	var lowered: bool = dex.page_scroll.scroll_vertical > 0
	OS.set_environment(main.sound.OTHERS, "1")   # 광고 창이 뜨면 게임은 멈췄다가, 닫으면 돌아온다
	for what: int in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_RESUMED]:
		main.propagate_notification(what)
	OS.set_environment(main.sound.OTHERS, "")
	_check(ads.full.visible and not main.sound.others, "광고: 닫고 돌아올 때 나는 소리를 다른 앱의 음악으로 알지 않는다")
	ads.hold = false
	await _until(func() -> bool: return is_instance_valid(dex.unveil), 5.0)
	_check(c.has_peeked(id) and is_instance_valid(dex.unveil) and not dex.page.has("watch"), "광고: 끝까지 보면 단추가 없어지고 색이 퍼진다")
	_check(lowered and dex.page_scroll.scroll_vertical == 0, "광고: 내려 둔 쪽은 맨 위로 올라와 색이 퍼지는 그림이 보인다")
	var saved := Collection.new()
	saved.load_file(c.path)
	_check(saved.has_peeked(id) and not c.is_found(id) and c.found_count() == found, "광고: 색을 본 것은 바로 저장되고, 찾은 새로 치지 않는다")
	await _until(func() -> bool: return dex.unveil == null, 3.0)
	_check(dex.unveil == null and dex.watch_look == "after", "광고: 색이 다 퍼지면 단추 자리에 한 줄이 나온다")
	# 띄우지 못하면 그렇게 적는다. 쪽을 벗어나면 처음으로 돌아간다
	await back.call()
	await _open_page(false)
	await _until(func() -> bool: return dex.page.has("watch"), 3.0)
	_check(dex.page_sp["id"] != id and dex.page.has("watch"), "광고: 다른 새의 단서 쪽에도 단추가 있다")
	ads.fails = PackedStringArray(["show"])
	await _click(_on_page("watch"))
	await _until(func() -> bool: return dex.watch_failed, 3.0)
	_check(dex.watch_look == "failed" and not dex.page.has("watch") and not AudioServer.is_bus_mute(0) and not c.has_peeked(dex.page_sp["id"]), "광고: 띄우지 못하면 단추의 글이 바뀌고 눌리지 않는다")
	ads.fails = PackedStringArray()
	await back.call()
	_check(not dex.page_open() and not dex.watch_failed, "광고: 쪽을 벗어나면 못 띄운 표시가 사라진다")
	# 사진을 크게 보는 동안 광고는 숨고 띠는 남는다. 인화지로 연 쪽에는 띠가 없다
	await _open_page()
	dex.show_page("photos")
	await _frames(2)
	var slots := Shot.SLOTS.filter(func(s: String) -> bool: return dex.photos[s].visible)
	if slots.is_empty():
		_fail("광고: 사진이 있는 새가 없어 크게 본 사진을 시험하지 못했다")
		return
	dex.show_view(slots[0])
	await _wait(0.4)
	var big: Rect2 = dex.view_pic.get_global_rect().merge(dex.view_save.get_global_rect())
	_check(dex.view_open() and not ads.box.visible and dex.ad_band.visible and big.end.y <= band.position.y, "광고: 사진을 크게 보면 배너만 숨고, 사진은 띠 위에 있다 (%s)" % str(big))
	await back.call()
	await _wait(dex.AD_REST * 0.5)
	_check(not dex.view_open() and not ads.box.visible, "광고: 크게 본 사진을 닫자마자는 배너가 없다")
	await _wait(dex.AD_REST)
	_check(ads.box.visible, "광고: 조금 뒤에 배너가 돌아온다")
	var sp: Dictionary = dex.page_sp
	await back.call()
	await back.call()
	_check(not dex.is_open() and not ads.box.visible, "광고: 도감을 덮으면 배너도 없다")
	await back.call()
	await _until(func() -> bool: return main.bag.is_closed(), 3.0)
	dex.open_photo({"sp": sp, "slot": slots[0], "kept": true})
	await _wait(0.3)
	dex.hide_view()
	await _wait(dex.AD_REST + 0.3)
	_check(dex.page_open() and not dex.ad_band.visible and not ads.box.visible, "광고: 공원에서 인화지로 연 쪽에는 띠가 없다")
	await back.call()
	_check(not dex.is_open() and main.bag.is_closed(), "광고: 공원으로 돌아온다")
	main.sound.played.clear()


## 화면 안에 앉아 있는 새. 1초쯤 기다려도 없으면 하나 앉힌다.
func _perched_bird(centred := false) -> Bird:
	for tries in 60:
		for b in main.spawner.active_birds():
			if b.state == Bird.State.PERCHED and b.go_t < 0.0 and main.play_rect().encloses(b.drawn_rect()) and (not centred or _can_centre(b)):
				b.stay = 60.0
				await _frames(2)
				if is_instance_valid(b) and b.go_t < 0.0:   # 셋째로 막 내려앉은 새는 바로 떠난다 (BirdRules.MAX_BIRDS)
					return b
				break
		if tries >= 5:
			main.spawner.waiting = {}
			main.spawner._spawn(main.view_rect(), true)
		await _wait(0.2)
	return null


## 이 종을 화면 안에 앉힌다. 빈 자리를 마흔 번 안에 못 고를 때가 있어서 몇 번 해 본다.
func _seat(id: String) -> Bird:
	for i in 10:
		main.spawner.waiting = main.db.by_id[id]
		var b: Bird = main.spawner._spawn(main.view_rect(), true)
		if b != null:
			return b
	_check(false, "%s이(가) 앉을 자리가 있다" % id)
	return null


## 지금까지 찍힌 횟수. main.shutter_left로 보면, 화면이 느릴 때는 들여다보기 전에 벌써 0이 되어 있다.
func _shots() -> int:
	return int(App.buzzed.get("shot", 0))


## 땅에 앉은 새가 자리를 옮길 때: 어치는 커도 폴짝폴짝 뛰고 까치는 걷는다. 흙이 없는 곳에서는 어치 대신 작아도 걷는 새를 앉혀 본다: 갯벌에서는 민물도요, 바다의 모래밭에서는 알락할미새.
## 새가 오가는 것을 멈춰 둔 동안(_birds(false)) 부른다.
func _gaits() -> void:
	for id: String in [{"tidal_flat": "calidris_alpina", "sea": "motacilla_alba"}.get(main.place, "garrulus_glandarius"), "pica_serica"]:
		main.spawner.waiting = main.db.by_id[id]
		var b: Bird = main.spawner._spawn(main.view_rect(), true, Perches.LAND)
		if b == null:
			_check(false, "%s이(가) 앉을 땅이 있다" % id)
			continue
		b.set_process(false)
		b.mind.mood = BirdMind.Mood.CALM
		for i in 200:   # 가만히 있거나 돌아설 때도 있다
			b.idle_left = 0.0
			b._wander(0.0)
			if b.hop_t >= 0.0 or b.walk_to != INF:
				break
		var hopped: bool = b.hop_t >= 0.0
		_check(hopped == (id == "garrulus_glandarius") and hopped != (b.walk_to != INF), "땅에서 %s: %s" % [b.sp["ko"], "뛴다" if hopped else "걷는다"])
		b.queue_free()


## 이 장소에 흙이나 풀밭이 있는지. 갯벌에는 펄뿐이고 바다에는 모래밭뿐이다.
func _has_soil() -> bool:
	return main.spawner.perches.items.any(func(p: Dictionary) -> bool: return p["kind"] in ["ground", "grass"])


## 꿩: 땅을 헤칠 자리가 보이면 포장된 길에는 거의 내려앉지 않는다. 길에서는 흔한 행동을 못 한다. 갯벌과 바다에는 꿩이 앉을 땅이 없다.
func _off_the_road() -> void:
	if not _has_soil():
		return
	var sp: Dictionary = main.db.by_id["phasianus_colchicus"]
	var paved := 0
	var soil := 0
	for i in 40:
		var s: Dictionary = main.spawner.find_spot(sp, main.play_rect().grow(-main.spawner.MARGIN))
		if not s.is_empty():
			paved += int(s["perch"]["id"] in Perches.PAVED)
			soil += int(SpeciesDB.feels_home_on(sp, s["perch"]))
	_check(paved + soil > 0 and (soil == 0 or paved <= 4), "꿩: 흔한 행동을 할 수 있는 자리부터 내려앉는다 (흙과 풀밭 %d번, 포장된 길 %d번)" % [soil, paved])


## 새를 가만히 앉혀 둔다: 하던 것을 그치고, 시험하는 동안 다른 행동을 하거나 폴짝 뛰거나 돌아서지 않는다 (물에 뜬 새는 천천히 떠다닌다).
## 그냥 두면 겨눈 뒤 초점이 맞는 사이에 자리를 옮겨 괄호 가운데를 벗어날 수 있다.
func _keep_still(b: Bird) -> void:
	b.mind.alarm = 0.0
	b.mind.act = ""
	b.mind.rest = 60.0
	b._stop()
	b.idle_left = 60.0


## 방금 처음 알아본 새가 행동하는 중이어도 '새로 찾았다!'('한 쪽 완성!')는 읽을 동안 남는다. 그사이에 본 행동은 바로 적히고, 벌써 그쳤어도 그다음 줄에 나온다.
func _told_in_turn(b: Bird) -> void:
	var fresh := b.act_options().filter(func(a: Dictionary) -> bool: return not main.collection.has_watched(b.sp["id"], a["id"]))
	if fresh.is_empty():
		return
	var told: String = main.bino_line
	main.bino_ui.tag.t = 0.5   # 느린 기기에서도 아직 읽을 동안이게
	b.keep_doing(fresh[0]["id"])
	var line := Texts.fmt("new_act", Texts.slot_name(b.sp, b.act["slot"]))
	await _frames(3)
	_check(main.collection.has_watched(b.sp["id"], fresh[0]["id"]) and main.bino_line == told, "쌍안경: 행동하는 %s를 처음 알아봐도 '%s'가 남아 있고 행동은 적힌다 (지금 '%s')" % [b.sp["ko"], told, main.bino_line])
	_keep_still(b)
	await _until(func() -> bool: return not is_instance_valid(b) or main.bino_line != told, 4.0)
	_check(main.bino_line == line, "쌍안경: 그다음에 '%s' (지금 '%s')" % [line, main.bino_line])


## 방금 처음 알아본 새의 구별할 곳: '새로 찾았다!'가 구별 포인트로 바뀌면 화살표가 그곳을 짚고, 새가 돌아앉으면 따라가고, 행동하는 동안과 쌍안경을 내린 뒤에는 없다.
func _pointed_out(b: Bird) -> void:
	var arrows := func() -> Array: return main.bino_ui.arrows.filter(func(t: TextureRect) -> bool: return t.visible)
	_check(arrows.call().is_empty(), "쌍안경: '%s'가 떠 있는 동안에는 화살표가 없다" % main.bino_line)
	await _told_in_turn(b)
	await _until(func() -> bool: return not is_instance_valid(b) or main.bino_line == Texts.mark(b.sp), 4.0)
	for turn in 2:
		if not is_instance_valid(b) or b.state != Bird.State.PERCHED:
			return
		_keep_still(b)
		b.facing_left = not b.facing_left
		b._update()
		main.bino_aim = b.seen_rect().get_center()
		await _frames(3)
		var tex: Texture2D = b.sprite.texture
		var cells := SpeciesDB.points(b.sp, "swim" if tex == b.sp["tex"]["swim"] else "stand")
		var got: Array = arrows.call()
		_check(got.size() == cells.size() and not cells.is_empty(), "쌍안경: 처음 알아본 %s의 구별할 곳을 짚는다 (%d곳 가운데 %d곳)" % [b.sp["ko"], cells.size(), got.size()])
		for i in got.size():
			var side: float = b.bird_cell * main.camera.zoom.x   # 새 그림 한 칸 (화소)
			var x: float = cells[i][0] if b.facing_left else tex.get_width() - 1.0 - cells[i][0]
			var cell := Rect2(main.to_screen(b.drawn_rect().position) + Vector2(x, cells[i][1]) * side, Vector2(side, side))
			var tip: Vector2 = got[i].get_global_rect().get_center()
			_check(cell.grow(1.5 * main.ui_cell()).has_point(tip) and not cell.grow(-side * 0.3).has_point(tip), "쌍안경: 화살촉 %s이 짚는 칸 %s에 닿는다 (%s를 본다)" % [tip, cell, "왼쪽" if b.facing_left else "오른쪽"])
			_check(got[i].size == got[i].texture.get_size() * float(main.ui_cell()), "쌍안경: 배율과 상관없이 화살표는 제 크기다 %s" % got[i].size)
	var acts: Array = b.act_options()
	if not acts.is_empty():
		b.keep_doing(acts[0]["id"])
		await _frames(3)
		_check(arrows.call().is_empty(), "쌍안경: 행동(%s)하는 동안에는 화살표가 없다" % acts[0]["id"])
		_keep_still(b)


## 겨눈 새를 못 알아봤을 때 까닭을 찾을 실마리: 겨눈 점, 그 새와 고리 안의 새, 든 시간, 와 있는 새들의 자리와 상태.
func _aim_note(b: Bird) -> String:
	var here: Array = main.spawner.active_birds().map(func(o: Bird) -> String:
		return "%s%s %s 상태 %d 떠남 %.1f %s" % ["*" if o == b else "", o.sp["ko"], str(o.seen_rect()), o.state, o.go_t, "본 새" if o.has_meta("seen") else ""])
	return " (겨눈 점 %s, 고리 안 %s, 든 시간 %.2f, 와 있는 새 %s)" % [str(main.bino_aim), main.bino_target.sp["ko"] if is_instance_valid(main.bino_target) else "없음", main.bino_hold, ", ".join(here)]


## 지금 장소에서 늘 도는 환경음.
func _bed() -> AudioStreamPlayer:
	return main.sound.ambience.loops["amb_%s_bed" % main.place]


## 새를 모두 내보내고 새로 오지 않게 한다(false). 빈 곳을 누르는 시험에서 마침 그 자리에 온 새를 누르지 않게. true면 다시 온다.
func _birds(on: bool) -> void:
	main.spawner.set_process(on)
	if not on:
		for b in main.spawner.active_birds():
			b.queue_free()
		await _frames(2)


## 지금 렌즈로 새를 가운데에 맞출 수 있는지. 큰 화면의 맨 아래에 앉은 새는 긴 렌즈로 바꿔야 가운데에 온다.
func _can_centre(b: Bird) -> bool:
	var cu: Node = main.capture_ui
	var was: Vector2 = cu.finder.get_rect().get_center()
	_aim_finder(b)
	var ok: bool = Shot.grade(b.shot_rect(), cu.finder_world_rect(), true)["center"]
	cu.move_finder_to(was)
	return ok


func _aim_finder(b: Bird) -> void:
	main.capture_ui.move_finder_to((b.shot_rect().get_center() - main.view_rect().position) * main.bg_px)


## 그려진 그림의 발끝 줄에서 앉은 점의 양옆 두 칸 안에 발이 있는지 (좌우를 뒤집은 그림도). 줄기에 붙은 새는 줄기 반대쪽에만 있으면 된다.
## 헤엄치는 새는 발이 물속이라 보지 않는다.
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
	return (left or right) if b.perch.has("face") else (left and right)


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


## 그림이 제 크기로 보인다. 앞에 보인 그림이 더 크면 그 크기로 늘어난 채 남기 쉽다.
func _check_true_size(what: String, pics: Array) -> void:
	for t: TextureRect in pics:
		var want := t.texture.get_size() * float(main.ui_cell())
		_check(t.size == want, "%s: 그림이 늘어나지 않았다 %s (제 크기 %s)" % [what, t.size, want])


## 화면보다 크고 긴 빈 그림: 바로 앞에 큰 그림을 본 것처럼 만든다.
func _long_pic() -> Image:
	return Image.create_empty(int(main.view_px.x) / main.ui_cell() + 40, 900, false, Image.FORMAT_RGBA8)


func _check(cond: bool, what: String) -> void:
	if App.args.has("say"):
		print("%.1f초 %d프레임 %s: %s" % [Time.get_ticks_msec() / 1000.0, Engine.get_process_frames(), "맞음" if cond else "틀림", what])
	if not cond:
		_fail(what)


## 틀린 것을 바로 적는다. 뒤로 가기가 하나 더 들어가 앱이 중간에 끝나도 까닭이 남는다.
func _fail(what: String) -> void:
	failures.append(what)
	printerr("자체 시험 실패: " + what)


## 지금 화면의 그림. --nodraw로 그리지 않는 중이면 한 장만 그린다.
func _screen() -> Image:
	if RenderingServer.render_loop_enabled:
		await RenderingServer.frame_post_draw
	else:
		RenderingServer.force_draw()
	return main.get_viewport().get_texture().get_image()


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


func _press(pos: Vector2, pressed: bool, canceled := false) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.canceled = canceled
	e.position = pos
	e.global_position = pos
	Input.parse_input_event(e)


## 손가락 하나(터치 번호 index)를 대거나 뗀다. 첫 손가락은 폰에서처럼 Godot이 마우스 입력도 만들어 준다.
func _finger(index: int, pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = pos
	e.pressed = pressed
	Input.parse_input_event(e)


func _finger_drag(index: int, from: Vector2, by: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = from + by
	e.relative = by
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
	_lift(pos)
	await _frames(3)


## 짧게 누른 손가락을 뗀다. 맥의 시뮬레이터에서는 장면 하나가 0.5초 넘게 끊기기도 해서, 앱이 재는 시계를 손가락에 맞추고 바로 건넨다.
func _lift(pos: Vector2) -> void:
	main.touch_ms = Time.get_ticks_msec()
	_press(pos, false)
	Input.flush_buffered_events()


## 휙 밀기: sec초 동안 by만큼. 장면이 끊겨도 같은 빠르기가 되게 재는 쪽(who)의 시계를 손가락에 맞춘다.
func _swipe(from: Vector2, by: Vector2, sec := 0.12, who: Node = main) -> void:
	var down := Time.get_ticks_msec()
	_press(from, true)
	Input.flush_buffered_events()
	_check(who.touch_ms >= down, "손가락을 댄 때를 잰다")
	var steps := 7
	for i in range(1, steps + 1):
		await _frames(1)
		who.touch_ms = Time.get_ticks_msec() - roundi(sec * 1000.0 * i / steps)
		_move(from + by * i / steps, by / steps)
		Input.flush_buffered_events()
	_press(from + by, false)
	Input.flush_buffered_events()
	await _frames(3)


## 도감의 쪽이 제자리로 다 미끄러질 때까지 기다린다. 한 장면에 나아가는 만큼이 정해져 있어서(FLIP_STEP) PC가 바쁘면 더 걸린다.
func _slid() -> void:
	await _frames(2)   # 손을 뗀 것이 들어갈 때까지
	await _until(func() -> bool: return main.dex_ui.flip_t >= 1.0, 3.0)
	await _frames(1)


## hold: 떼기 전에 멈추는 프레임, canceled: 떼는 대신 폰이 손짓을 가져간다.
func _drag(from: Vector2, by: Vector2, hold := 0, canceled := false) -> void:
	_press(from, true)
	await _frames(2)
	var steps := 6
	for i in steps:
		_move(from + by * (i + 1) / steps, by / steps)
		await _frames(1)
	await _frames(hold)
	_press(from + by, false, canceled)
	await _frames(3)
