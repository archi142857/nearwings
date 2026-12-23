extends Node2D
## 0단계 시험판: 로딩 화면, 배경, 새, 가방 메뉴, 뷰파인더와 셔터, 쌍안경, 도감, 소리, 시험용 설정.
## 배경은 서식지마다 세로형·정사각형·가로형 세 벌이고, 화면 비율에 가장 가까운 벌을 화면에 꽉 차게 그린다
## (결정 기록 2026-10-22). 화면은 고정이고 밀어서 둘러보지 않는다. 회전·접기·창 크기가 바뀌면 벌을 다시 고른다.
## 배경과 새 빛깔은 시간대(새벽·낮·저녁·밤)를 따른다. 게임 시간은 기기 시계다(결정 기록 2026-10-23).
## 기본 화면은 맨눈이다. 위로 밀어 가방을 열고 도구를 꺼낸다(결정 기록 2026-11-04 '가방 도구별 기능'):
## 카메라는 뷰파인더와 셔터로 찍어 '사진'을, 쌍안경은 장면을 2배로 키운 시야에서 새를 가운데에 1초쯤 두어 '동정'을 남긴다.
## 이름표·도장·쌍안경 시야·도감 쪽의 모양과 움직임은 디자인 세션 원본(1104 쌍안경·도장)을 따른다(0.1.8).
## 글은 기기 언어가 한국어면 한국어, 그 밖은 영어(Texts).
## 장면 좌표 단위는 배경 칸이고, 카메라 확대 배율이 곧 '배경 한 칸 = 몇 화소'다(쌍안경을 들면 그 2배).

const HABITAT := "res://assets/habitats/urban_river_park"
const CAPTURE_SHARE := 0.7                       # 새 그림의 70% 이상이 뷰파인더 안이면 찍힌 것
const LOOK_DARKEN := 0.16                        # 가방을 다 열었을 때 공원·바닥·새가 어두워지는 정도 (배치값 focus_pull)
const LOOK_DESAT := 0.18                         # 그때 채도를 빼는 정도
const BIRD_BLUR := 0.9                           # 그때 새를 흐리는 정도 (새 칸: 폰 3.6화소 ÷ 4화소)
const DRAG_DP := 10.0                            # 이만큼 움직여야 '밀기'로 본다
const EDGE_DP := 24.0                            # 맨 아래 가장자리: 안드로이드·iOS 홈 제스처 자리라 위로 밀기를 받지 않는다
const CAMERA := "camera"                         # 뷰파인더와 셔터: '사진'
const BINO := "binoculars"                       # 쌍안경 시야: '동정'
const HAND_TOOLS := [CAMERA, BINO]               # 들고 공원으로 돌아가는 도구 (도감은 가방 위에 연다)
const BAG_ZONE_DP := 24.0                        # 쌍안경을 들었을 때: 닫힌 가방 화살표에서 이만큼 위까지가 가방을 여는 자리
const LINE_SEC := 0.5                            # 어두워지거나 밝아질 때 공원 위 선의 색을 바꾸는 시간
const SPLASH := preload("res://scripts/ui/splash.gd")
const SKIP_JINGLE_SEC := 0.3                     # 로딩 화면을 눌러 넘기면 징글을 이만큼에 걸쳐 줄인다

enum Touch { NONE, PENDING, FINDER, OPEN_DRAG, CLOSE_DRAG, TOOL, PAN }

var background: Sprite2D
var birds_layer: Node2D
var camera: Camera2D
var sharp_mat: ShaderMaterial        # 화면 그림(가방·도감 등)이 함께 쓰는 '칸 경계 섞기' 재질
var bird_mat: ShaderMaterial         # 공원의 새: 같은 셰이더에 가방을 열 때 흐림·채도 빼기를 더한다
var db: SpeciesDB
var collection: Collection
var spawner: BirdSpawner
var capture_ui: CanvasLayer
var bino_ui: CanvasLayer
var bag: CanvasLayer
var dex_ui: CanvasLayer
var debug_ui: CanvasLayer
var splash: CanvasLayer = null      # 로딩 화면 (켤 때 한 번, 끝나면 스스로 사라진다)
var sound: Node                     # 음악·환경음·효과음 (시험용 설정에서 끌 수 있다)
var set_sizes := {}                 # 벌 이름 → 장면 크기(칸)
var set_perches := {}               # 벌 이름 → Perches
var scene_set := ""                 # 지금 쓰는 벌
var scene_cells := Vector2(240.0, 480.0)
var view_px := Vector2.ONE
var view_cells := Vector2(216.0, 480.0)
var bg_px := 5.0                    # 배경 한 칸 = 화면 몇 화소
var cam_base := Vector2.ZERO        # 공원을 볼 때의 화면 가운데 (가방을 들여다보면 카메라가 여기서 내려간다)
var tool := ""                      # 손에 든 도구: "", camera, binoculars
var touch := Touch.NONE
var touch_start := Vector2.ZERO
var touch_tool := ""
var capture_left := -1
var cap_time := 0.0                 # 화면 캡처: 시작하고 지난 게임 시간 (--at·--shoot_at·--aim_at은 이 시간으로 맞춘다)
var cap_done := {}
var bino_up := false                # 쌍안경을 들었다(들고 있다)
var bino_t := Binoculars.RAISE_SEC  # 들기·내리기를 시작하고 지난 시간 (Binoculars.raise_state)
var bino_state := {"scale": 1.6, "alpha": 0.0, "zoom": 1.0, "blur": 0.0}
var bino_amount := 0.0              # 시야 알파 = 테두리 알파 × 가방 화살표 알파 (가방을 밀면 걷힌다)
var bino_ring := 0.0                # 겨눈 곳 고리를 채운 정도 (0~1)
var bino_lost_t := -1.0             # 다 차기 전에 새가 벗어난 뒤 지난 시간 (그 안에 돌아오면 이어서 찬다)
var bino_lost: Bird = null
var bino_aim := Vector2(-1, -1)     # 쌍안경으로 겨눈 곳 (배경 칸). 처음 들 때 화면 가운데 (Binoculars)
var bino_target: Bird = null        # 겨눈 곳에 있는 새
var bino_hold := 0.0                # 그 새를 겨눈 곳에 둔 시간
var clock_hour := 12.0              # 게임 시각 (0~24시) = 기기 시계
var clock_frozen := false           # --hour: 그 시각에 멈춤 (화면 캡처·시험용)
var line_light := 0.0               # 공원 위 선(가방 화살표, 카메라 괄호, 쌍안경 고리)의 색: 0 = 먹색, 1 = 밝은 색 (TimeOfDay.is_dark)


func _ready() -> void:
	# 로딩 화면을 먼저 올리고 첫 장면을 바로 그린다(시스템 스플래시와 같은 그림). 게임은 그 뒤에서 만든다
	if SPLASH.wanted():
		splash = SPLASH.new()
		add_child(splash)
		splash.draw_now()
	sound = preload("res://scripts/audio/sound.gd").new()
	add_child(sound)
	sound.setup(self)
	if splash:
		splash.started.connect(func() -> void: sound.play("jingle_launch"))
		splash.leaving.connect(_on_splash_leaving)
	else:
		sound.open_park()

	sharp_mat = ShaderMaterial.new()
	sharp_mat.shader = preload("res://shaders/sharp_sprite.gdshader")
	bird_mat = sharp_mat.duplicate()
	background = preload("res://scripts/background.gd").new()
	add_child(background)
	background.setup(HABITAT)
	set_sizes = background.set_sizes()
	for s in set_sizes:
		var p := Perches.new()
		p.load_file("%s/%s/perches.json" % [HABITAT, s])
		set_perches[s] = p

	birds_layer = Node2D.new()
	birds_layer.y_sort_enabled = true
	add_child(birds_layer)

	camera = Camera2D.new()
	add_child(camera)
	camera.make_current()

	db = SpeciesDB.new()
	db.load_file("res://data/species.json")
	db.load_text("res://data/dex_ko.json", "ko")
	db.load_text("res://data/dex_en.json", "en")
	spawner = BirdSpawner.new()
	spawner.setup(self, birds_layer, db, bird_mat)
	add_child(spawner)

	collection = Collection.new()
	var save_path := String(App.args.get("save", Collection.DEFAULT_PATH))
	if App.args.has("fresh"):   # 화면 캡처용: 저장 파일을 읽지 않고 빈 도감으로 시작
		collection.path = save_path
	else:
		collection.load_file(save_path)
	if App.args.has("found"):   # 화면 캡처용: 찍은 것('사진')으로 쳐 둘 종 (저장하지 않는다)
		for id in String(App.args["found"]).split(","):
			collection.photo(id, Collection.today())
	if App.args.has("seen"):    # 화면 캡처용: 쌍안경으로 동정한 것으로 쳐 둘 종 (저장하지 않는다)
		for id in String(App.args["seen"]).split(","):
			collection.see(id, Collection.today())

	bag = preload("res://scripts/ui/bag_menu.gd").new()
	add_child(bag)
	bag.setup(self, sharp_mat)
	bag.chosen.connect(_on_tool_chosen)
	bag.closed.connect(_on_bag_closed)

	capture_ui = preload("res://scripts/ui/capture_ui.gd").new()
	add_child(capture_ui)
	capture_ui.setup(self)
	capture_ui.shutter_pressed.connect(_on_shutter)

	bino_ui = preload("res://scripts/ui/binocular_ui.gd").new()
	add_child(bino_ui)
	bino_ui.setup(self)

	dex_ui = preload("res://scripts/ui/dex_ui.gd").new()
	add_child(dex_ui)
	dex_ui.setup(self, db, collection, sharp_mat)

	debug_ui = preload("res://scripts/ui/debug_ui.gd").new()
	add_child(debug_ui)
	debug_ui.setup(self)

	# 시간: 기기 시계 (화면 캡처·시험은 --hour로 멈춘다)
	if App.args.has("hour"):
		clock_hour = float(App.args["hour"])
		clock_frozen = true
	else:
		clock_hour = TimeOfDay.real_hour()
	line_light = float(TimeOfDay.is_dark(clock_hour))

	get_tree().root.size_changed.connect(_on_resized)
	App.settings_changed.connect(_apply_settings)
	_on_resized()
	_apply_settings()

	if App.args.has("prewarm"):
		spawner.prewarm()
	if String(App.args.get("tool", "")) in HAND_TOOLS:   # 화면 캡처·시험용: 도구를 들고 시작
		_hold(String(App.args["tool"]))
		if tool == BINO:
			bino_t = Binoculars.RAISE_SEC
			bino_state = Binoculars.raise_state(bino_t, true)
	if App.args.has("dex"):
		_open_dex()
		if App.args.has("detail"):
			dex_ui.show_detail(db.by_id[String(App.args["detail"])])
			if App.args.has("plate"):   # 화면 캡처용: 수채 도판까지 붙인다
				dex_ui.show_plate()
	if App.args.has("capture"):
		capture_left = int(App.args.get("frames", "40"))
	if App.args.has("selftest"):
		var t: Node = preload("res://scripts/selftest.gd").new()
		add_child(t)
		t.run(self)


## 새 한 칸이 배경 몇 칸인지 (배경 칸이 1.25배면 0.8).
func bird_cell() -> float:
	return 1.0 / float(App.settings["bg_ratio"])


## 지금 배경 한 칸이 화면 몇 화소인지 (쌍안경을 들면 2배, 가방을 밀면 맨눈 쪽으로 돌아온다).
func zoom_px() -> float:
	return bg_px * lerpf(1.0, float(bino_state["zoom"]), bag.ui_alpha() if bag else 1.0)


## UI 칸(이름표·도장·고리·도감 쪽의 1칸)이 화면 몇 화소인지: 새 한 칸에 가장 가까운 정수(1080×2400 폰 4).
func ui_cell() -> int:
	return maxi(2, int(round(bg_px * 0.8)))


## 화면 한 화소가 배경 몇 칸인지.
func pixel_step() -> float:
	return 1.0 / zoom_px()


## 공원을 볼 때 화면에 보이는 장면 범위 (배경 칸). 가방을 들여다보는 동안에도 같다(새가 오가는 기준).
func view_rect() -> Rect2:
	return Rect2(cam_base - view_cells * 0.5, view_cells)


## 새가 내려앉을 수 있는 장면 범위: 보이는 범위에서 위·아래 화면 요소(셔터 줄 등)에 가린 곳을 뺀다.
## 그래야 앉은 새를 늘 뷰파인더로 찍을 수 있다. 뷰파인더와 셔터가 숨어 있어도 같은 범위다(기기마다 확률이 같게).
func play_rect() -> Rect2:
	var v := view_rect()
	var band: Vector2 = capture_ui.play_band_px() / bg_px
	return Rect2(v.position.x, v.position.y + band.x, v.size.x, maxf(1.0, band.y - band.x))


## 이 화면에 쓸 벌: 실행 인자 --set이 있으면 그것, 없으면 비율이 가장 가까운 것.
func pick_set(size_px: Vector2) -> String:
	var forced := String(App.args.get("set", ""))
	if set_sizes.has(forced):
		return forced
	return Layout.choose_set(size_px, set_sizes)


func _on_resized() -> void:
	view_px = get_viewport().get_visible_rect().size
	var chosen := pick_set(view_px)
	var changed := chosen != scene_set
	if changed:
		scene_set = chosen
		background.use_set(chosen)
		scene_cells = set_sizes[chosen]
		spawner.use_perches(set_perches[chosen])
		_apply_time()
	bg_px = Layout.cover_px(view_px, scene_cells)
	view_cells = Layout.window_cells(view_px, bg_px)
	_place_camera()
	bag.on_resized()
	capture_ui.on_resized()
	bino_ui.on_resized()
	dex_ui.on_resized()
	debug_ui.on_resized()
	if changed:
		spawner.reseat()   # 회전·접기로 벌이 바뀌면 앉아 있던 새를 새 장면에 다시 앉힌다


func _apply_settings() -> void:
	background.set_smooth(bool(App.settings["smooth_edges"]))
	sharp_mat.set_shader_parameter("smooth_edges", bool(App.settings["smooth_edges"]))
	bird_mat.set_shader_parameter("smooth_edges", bool(App.settings["smooth_edges"]))
	dex_ui.shadow_mat.set_shader_parameter("smooth_edges", bool(App.settings["smooth_edges"]))
	bag.shadow_mat.set_shader_parameter("smooth_edges", bool(App.settings["smooth_edges"]))
	sound.set_enabled(bool(App.settings["sound"]))
	_place_camera()


## 로딩 화면이 걷히기 시작한다: 공원 음악과 환경음이 커진다. 징글의 꼬리는 공원까지 이어진다.
func _on_splash_leaving(skipped: bool) -> void:
	if skipped:
		sound.fade_out("jingle_launch", SKIP_JINGLE_SEC)
	sound.open_park(not skipped)


## 시각을 기기 시계에 맞추고, 배경과 새 빛깔을 그 시각에 맞춘다.
func _tick_clock() -> void:
	if not clock_frozen:
		clock_hour = TimeOfDay.real_hour()
	_apply_time()


## 가방 메뉴를 여는 만큼(흐림 정도 a) 공원·바닥·새를 흐리고 채도를 빼고 어둡게 한다(배치값 focus_pull).
## 가방·도구·이름표는 밤에도 낮 색 그대로 둔다(결정 기록 2026-10-22).
func _apply_time() -> void:
	background.set_time(clock_hour)
	var a: float = bag.focus() if bag else 0.0
	var dark := 1.0 - LOOK_DARKEN * a
	var blur := maxf(a, float(bino_state["blur"]))   # 쌍안경을 들 때 초점이 맞는 것도 가방과 같은 흐림
	background.modulate = Color(dark, dark, dark)
	background.set_focus(blur, LOOK_DESAT * a)
	birds_layer.modulate = TimeOfDay.bird_tint(clock_hour) * Color(dark, dark, dark)
	bird_mat.set_shader_parameter("desat", LOOK_DESAT * a)
	bird_mat.set_shader_parameter("blur", BIRD_BLUR * blur)


## 카메라는 장면 가운데에 고정한다. 비율이 조금 달라 남는 만큼은 양쪽 가장자리를 똑같이 자른다.
## 가방을 들여다보는 만큼(bag.look) 화면 높이만큼 내려가 발밑 바닥을 본다.
## 쌍안경을 들면(bino_amount) 2배로 키우고 겨눈 곳(bino_aim)을 보되 맨눈 장면 밖은 보이지 않게 멈춘다.
func _place_camera() -> void:
	var snap := bool(App.settings["snap_motion"])
	var base_step := 1.0 if snap else 1.0 / bg_px
	cam_base = Layout.snapped_center(scene_cells * 0.5, view_cells, base_step)
	# 발밑 바닥은 보이는 공원 바로 아래 줄에서 시작한다. 다 내려가면 화면에 바닥만 보인다
	var ground_top := ceilf(cam_base.y + view_cells.y * 0.5 - 0.001)
	background.set_ground_top(ground_top)
	var drop := ground_top - (cam_base.y - view_cells.y * 0.5)   # 화면 높이 (+1칸 미만)
	var look: float = bag.look if bag else 0.0
	var z := zoom_px()
	var step := 1.0 if snap else 1.0 / z
	camera.zoom = Vector2(z, z)
	var c := cam_base
	if float(bino_state["zoom"]) > 1.0:
		bino_aim = Binoculars.clamp_aim(bino_aim, view_rect())
		c = cam_base.lerp(Binoculars.camera_center(bino_aim, view_rect()), bag.ui_alpha() if bag else 1.0)
		c = Vector2(snappedf(c.x, step), snappedf(c.y, step))
	camera.position = c + Vector2(0.0, snappedf(look * drop, step))


## 장면 점(배경 칸)의 화면 자리 (화면 화소). 카메라는 화면 가운데를 본다.
func to_screen(p: Vector2) -> Vector2:
	return (p - camera.position) * camera.zoom.x + view_px * 0.5


func _on_shutter() -> void:
	var frame: Rect2 = capture_ui.finder_world_rect()
	var rows := []
	var results := []
	for b in spawner.active_birds():
		var r := b.drawn_rect()
		if r.get_area() > 0.0 and r.intersection(frame).get_area() / r.get_area() >= CAPTURE_SHARE:
			var res := collection.photo(b.sp["id"], Collection.today())
			rows.append(_shot_row(b.sp, res, "photo"))
			results.append(res)
	sound.play("sfx_shutter")
	sound.play(SoundMix.shot_sound(results), capture_ui.TAG_START + TagView.IN_SEC)   # 이름표가 닿을 때
	capture_ui.flash_now()
	capture_ui.hide_hint()   # 셔터를 눌러 봤다: 첫 안내는 다시 띄우지 않는다
	if not rows.is_empty():
		collection.save()
	capture_ui.show_shot(rows)


## 이름표 한 장: 작은 줄과 보일 도장, 이번에 찍는 도장 (배치값 '이름표.상황').
##   도감에 처음: '새로 찾았다!' + 이번 도장 / 이번에 두 도장이 다 모임: '한 쪽 완성!' + 동정·사진(이번 것을 찍는다)
##   그 밖: 카메라는 'n번째 사진', 쌍안경은 작은 줄 없이 있는 도장만.
func _shot_row(sp: Dictionary, res: Dictionary, kind: String) -> Dictionary:
	var id: String = sp["id"]
	var have: Array[String] = []
	if collection.has_seen(id):
		have.append("seen")
	if collection.has_photo(id):
		have.append("photo")
	var stamps := []
	for k in have:
		stamps.append(PixelArt.stamp(k))
	var small := ""
	if res["new"]:
		small = Texts.get_text("new")
	elif res["complete"]:
		small = Texts.get_text("complete_line")
	elif kind == "photo":
		small = Texts.nth_photo(int(res["count"]))
	var new_i := have.find(kind) if res["stamp"] else -1
	return {"sp": sp, "small": small, "stamps": stamps, "new": new_i}


func _open_dex() -> void:
	dex_ui.open()


## 가방에서 도구를 골랐다. 도감은 가방 위에 열고, 카메라·쌍안경은 들고 공원으로 돌아간다.
func _on_tool_chosen(id: String) -> void:
	if id == "dogam":
		_open_dex()
	elif id in HAND_TOOLS:
		_hold(id)
		capture_ui.set_hidden(true)   # 가방이 다 닫히면 _on_bag_closed가 푼다
		bag.close()


func _on_bag_closed() -> void:
	capture_ui.set_active(tool == CAMERA)
	capture_ui.set_hidden(false)


## 도구를 든다. 카메라면 뷰파인더와 셔터가 나오고, 쌍안경이면 테두리가 닫히고 시야가 2배로 커진다. ""이면 넣는다.
func _hold(id: String) -> void:
	var was_bino := tool == BINO
	tool = id
	capture_ui.set_active(id == CAMERA)
	if id == BINO and not bino_up:
		bino_aim = cam_base   # 들 때는 화면 가운데를 겨눈다 (2배로 바뀔 때 가운데 그대로)
		bino_up = true
		bino_t = 0.0
	if id != BINO:
		if was_bino and bino_up:
			bino_up = false
			bino_t = 0.0
		_lose_target()
		bino_ring = 0.0
		bino_ui.hide_tag()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:   # 안드로이드 뒤로 가기: 열린 것부터 닫고, 든 도구를 넣고, 없으면 끝낸다
		if dex_ui.back() or debug_ui.back() or bag.back():
			return
		if tool != "":
			sound.play("sfx_ui_back")
			_hold("")
			return
		App.quit()


## 손가락 조작.
##   기본 화면: 위로 밀면 가방(맨 아래 가장자리에서 시작한 것은 받지 않는다).
##   카메라를 들었을 때: 뷰파인더를 잡고 끌거나, 빈 곳을 짧게 누르거나(그 자리로), 옆·아래로 끌어 뷰파인더를 옮긴다.
##   쌍안경을 들었을 때: 어디서든 끌면 그 방향으로 시야가 옮겨 간다(쌍안경을 돌리는 것처럼). 가방은 닫힌 가방
##   윗단·화살표 자리에서 위로 밀어야 열린다(시야를 위아래로 옮기는 것과 헷갈리지 않게).
##   열린 가방: 도구를 누르면 고른다. 아래로 밀거나 위쪽 흐린 바닥을 누르면 닫힌다.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_touch_down(event.position)
		else:
			_touch_up(event.position)
	elif event is InputEventMouseMotion and touch != Touch.NONE:
		_touch_move(event.position, event.relative)


func _touch_down(p: Vector2) -> void:
	touch_start = p
	touch_tool = ""
	if bag.is_open():
		touch_tool = bag.tool_at(p)
		if touch_tool != "":
			bag.press(touch_tool)
			touch = Touch.TOOL
			return
		touch = Touch.PENDING
	elif bag.is_closed():
		if tool == CAMERA and capture_ui.finder_hit(p):
			touch = Touch.FINDER
			capture_ui.hide_hint()
		else:
			touch = Touch.PENDING
	else:
		touch = Touch.NONE   # 가방이 움직이는 중


## 쌍안경을 들었을 때 가방을 여는 자리: 닫힌 가방 윗단·화살표 둘레 (화면 화소 y).
func bag_zone_top() -> float:
	return bag.hint_top_px() - UiStyle.dp(BAG_ZONE_DP, App.density())


func _touch_move(p: Vector2, rel: Vector2) -> void:
	var d := p - touch_start
	var far := d.length() > UiStyle.dp(DRAG_DP, App.density())
	match touch:
		Touch.FINDER:
			capture_ui.move_finder_by(rel)
		Touch.PAN:
			bino_aim = Binoculars.look(bino_aim, rel, bg_px * Binoculars.ZOOM, view_rect())
		Touch.OPEN_DRAG:
			bag.drag_to(-d.y / view_px.y)
		Touch.CLOSE_DRAG:
			bag.drag_to(1.0 - d.y / view_px.y)
		Touch.TOOL:
			if far:   # 도구에서 손가락이 벗어나면 누른 것을 무른다
				bag.release(false)
				touch = Touch.PENDING
				_touch_move(p, rel)
		Touch.PENDING:
			if not far:
				return
			var vertical := absf(d.y) > absf(d.x)
			if bag.is_closed():
				var from_edge := touch_start.y > view_px.y - UiStyle.insets().w - UiStyle.dp(EDGE_DP, App.density())
				var opens := vertical and d.y < 0.0 and not from_edge
				if tool == BINO:
					opens = opens and touch_start.y >= bag_zone_top()
				if opens:
					touch = Touch.OPEN_DRAG
					capture_ui.set_hidden(true)   # 뷰파인더와 셔터는 누를 수 없고, 밀기 첫 15% 동안 사라진다
					bag.begin_drag()
					bag.drag_to(-d.y / view_px.y)
				elif tool == BINO:
					touch = Touch.PAN
					bino_aim = Binoculars.look(bino_aim, d, bg_px * Binoculars.ZOOM, view_rect())
				elif tool == CAMERA:
					touch = Touch.FINDER   # 빈 곳에서 옆·아래로 끌면 뷰파인더가 그 자리로 와서 따라온다
					capture_ui.move_finder_to(p)
					capture_ui.hide_hint()
				else:
					touch = Touch.NONE
			elif bag.is_open():
				if vertical and d.y > 0.0:
					touch = Touch.CLOSE_DRAG
					bag.begin_drag()
					bag.drag_to(1.0 - d.y / view_px.y)
				else:
					touch = Touch.NONE


func _touch_up(p: Vector2) -> void:
	match touch:
		Touch.TOOL:
			bag.release(bag.tool_at(p) == touch_tool)
		Touch.OPEN_DRAG:
			bag.end_drag(true)
		Touch.CLOSE_DRAG:
			bag.end_drag(false)
		Touch.PENDING:   # 짧게 눌렀다
			if bag.is_open():
				if p.y < bag.top_px():
					bag.close()   # 위쪽 흐린 바닥을 누르면 닫힌다
			elif bag.is_closed() and tool == CAMERA:
				capture_ui.move_finder_to(p)
				capture_ui.hide_hint()
	touch = Touch.NONE


func _process(delta: float) -> void:
	_tick_clock()
	bino_t = minf(bino_t + delta, Binoculars.RAISE_SEC)
	var was_zoom := float(bino_state["zoom"])
	bino_state = Binoculars.raise_state(bino_t, bino_up)
	if was_zoom == 1.0 and float(bino_state["zoom"]) > 1.0:
		bino_aim = cam_base   # 2배로 바뀌는 순간: 가운데 그대로
	bino_amount = float(bino_state["alpha"]) * bag.ui_alpha()
	_place_camera()
	_apply_time()
	bino_ui.set_frame(float(bino_state["scale"]), bino_amount)
	bino_ui.set_shown(bino_ready(), bag.ui_alpha())
	line_light = move_toward(line_light, float(TimeOfDay.is_dark(clock_hour)), delta / LINE_SEC)
	bag.set_dark_band(maxf(bino_amount, line_light))
	capture_ui.set_line(line_light)
	_tick_binoculars(delta)
	bino_ui.place_ring(to_screen(bino_aim), bino_ring, line_light)
	if bag.is_busy() and not capture_ui.hidden:
		capture_ui.set_hidden(true)
	capture_ui.set_fade(bag.ui_alpha())
	if App.args.has("at"):   # 시간으로 맞추는 캡처(스토어 화면): 움직임이 다 끝난 뒤를 찍는다
		cap_time += delta
		if App.args.has("shoot_at") and cap_time >= float(App.args["shoot_at"]) and not cap_done.has("shoot"):
			cap_done["shoot"] = true
			_aim_and_shoot()
		if App.args.has("aim_at") and tool == BINO and bino_ready() and cap_time >= float(App.args["aim_at"]) and not cap_done.has("aim"):
			cap_done["aim"] = true
			_aim_binoculars()
		if cap_time >= float(App.args["at"]) and not cap_done.has("capture"):
			cap_done["capture"] = true
			_capture()
	elif capture_left > 0:
		capture_left -= 1
		if App.args.has("shoot") and capture_left == 8:   # 찍고 나서 알림이 떠 있는 동안 화면을 찍는다
			_aim_and_shoot()
		if App.args.has("aim") and tool == BINO and capture_left == 20:   # 쌍안경: 앉은 새를 시야 가운데에 둔다
			_aim_binoculars()
		if capture_left == 0:
			_capture()


## 쌍안경을 다 들어 2배 시야가 된 뒤인지 (고리·이름표를 보이고 새를 알아볼 수 있다).
func bino_ready() -> bool:
	return tool == BINO and bino_up and bino_t >= Binoculars.RAISE_SEC


## 쌍안경: 겨눈 곳(고리)에 새를 두면 고리가 12시부터 1초 동안 차고, 다 차면 알아본다(동정, 이름표).
## 다 차기 전에 새가 벗어나면 0.15초 동안 빠지고, 0.25초 안에 돌아오면 이어서 찬다(배치값 '고리').
## 알아본 새는 이번에 머무는 동안 다시 세지 않고, 고리 안에 있는 동안 고리를 다 찬 채로 두고 이름표를 띄운다.
func _tick_binoculars(delta: float) -> void:
	if not bino_ready() or not bag.is_closed():
		_lose_target()
		bino_ring = 0.0
		bino_ui.set_aimed(false)
		return
	var birds := spawner.active_birds()
	var rects := []
	for b in birds:
		rects.append(b.drawn_rect())
	var i := Binoculars.pick_centered(bino_aim, rects)
	var target: Bird = birds[i] if i >= 0 else null
	if target != bino_target:
		if bino_target != null and is_instance_valid(bino_target) and not bino_target.has_meta("seen"):
			bino_lost = bino_target
			bino_lost_t = 0.0
		bino_target = target
		bino_hold = 0.0
		if target != null and target == bino_lost and bino_lost_t >= 0.0 and bino_lost_t <= Binoculars.RING_RESUME_SEC:
			bino_hold = bino_ring * Binoculars.HOLD_SEC   # 바로 돌아왔다: 이어서 찬다
	if target == null:
		bino_ui.set_aimed(false)
		if bino_lost_t >= 0.0:
			bino_lost_t += delta
		bino_ring = maxf(0.0, bino_ring - delta / Binoculars.RING_DRAIN_SEC)
		return
	if target.has_meta("seen"):
		bino_ring = 1.0
		bino_ui.set_aimed(true)
		if not bino_ui.has_tag():
			bino_ui.show_tag(target.sp, "", _have_stamps(target.sp["id"]), -1)
	else:
		bino_hold += delta
		bino_ring = clampf(bino_hold / Binoculars.HOLD_SEC, 0.0, 1.0)
		if bino_hold >= Binoculars.HOLD_SEC:
			_identify(target)
	var r := target.drawn_rect()
	bino_ui.place_tag(to_screen(Vector2(r.get_center().x, r.position.y)))


func _have_stamps(id: String) -> Array:
	var out := []
	if collection.has_seen(id):
		out.append(PixelArt.stamp("seen"))
	if collection.has_photo(id):
		out.append(PixelArt.stamp("photo"))
	return out


func _identify(b: Bird) -> void:
	var res := collection.see(b.sp["id"], Collection.today())
	collection.save()
	b.set_meta("seen", true)
	bino_ring = 1.0
	if res["complete"]:
		sound.play("jingle_page", TagView.IN_SEC)   # 이름표가 닿을 때
	else:
		sound.play("sfx_binoculars_id")
	var row := _shot_row(b.sp, res, "seen")
	bino_ui.show_tag(b.sp, row["small"], row["stamps"], row["new"])
	bino_ui.hide_hint()


func _lose_target() -> void:
	bino_target = null
	bino_hold = 0.0


## 화면 캡처용(--aim): 앉아 있는 새 하나를 쌍안경으로 겨누고 바로 알아보게 한다.
func _aim_binoculars() -> void:
	for b in spawner.active_birds():
		if b.state == Bird.State.PERCHED:
			bino_aim = b.drawn_rect().get_center()
			bino_hold = Binoculars.HOLD_SEC
			bino_ring = 1.0
			bino_target = b
			break


## 화면 캡처용(--shoot): 앉아 있는 새 하나에 뷰파인더를 맞추고 셔터를 누른다.
func _aim_and_shoot() -> void:
	for b in spawner.active_birds():
		if b.state == Bird.State.PERCHED:
			var c := b.drawn_rect().get_center()
			capture_ui.move_finder_to((c - view_rect().position) * bg_px)
			break
	_on_shutter()


func _capture() -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(String(App.args["capture"]))
	App.quit()
