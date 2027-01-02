extends Node2D
## 0단계 시험판: 로딩 화면, 배경, 새, 가방 메뉴, 뷰파인더와 셔터, 쌍안경, 도감, 소리, 시험용 설정.
## 배경은 서식지마다 세로형·정사각형·가로형 세 벌이고, 화면 비율에 가장 가까운 벌을 화면에 꽉 차게 그린다
## (결정 기록 2026-10-22). 화면은 고정이고 밀어서 둘러보지 않는다. 회전·접기·창 크기가 바뀌면 벌을 다시 고른다.
## 배경과 새 빛깔은 시간대(새벽·낮·저녁·밤)를 따른다. 게임 시간은 기기 시계다(결정 기록 2026-10-23).
## 기본 화면은 맨눈이다. 위로 밀어 가방을 열고 도구를 꺼낸다(결정 기록 2026-11-04 '가방 도구별 기능'):
## 카메라는 뷰파인더와 셔터로 찍어 '사진'을, 쌍안경은 장면을 2배로 키운 시야에서 새를 가운데에 1초쯤 두어 '관찰'을 남긴다.
## 찍은 사진은 모습(앉음·낢·흔한 행동·대표 행동)마다 별과 함께 도감에 남는다(Shot, PhotoStore). 뷰파인더를 휙 움직이거나
## 셔터를 이어 누르면 새가 경계하고, 더 하면 날아간다(BirdMind). 계절과 흩날리는 것은 기기 달력을 따른다(Seasons).
## 이름표·도장·쌍안경 시야·도감 쪽의 모양과 움직임은 디자인 세션 원본(1104 쌍안경·도장)을 따른다(0.1.8).
## 글은 기기 언어가 한국어면 한국어, 그 밖은 영어(Texts).
## 장면 좌표 단위는 배경 칸이고, 카메라 확대 배율이 곧 '배경 한 칸 = 몇 화소'다(쌍안경을 들면 그 2배).

const SHUTTER_SEC := 0.28                        # 셔터를 다시 누를 수 있을 때까지
const LOOK_DARKEN := 0.16                        # 가방을 다 열었을 때 공원·바닥·새가 어두워지는 정도 (배치값 focus_pull)
const LOOK_DESAT := 0.18                         # 그때 채도를 빼는 정도
const BIRD_BLUR := 0.9                           # 그때 새를 흐리는 정도 (새 칸: 폰 3.6화소 ÷ 4화소)
const DRAG_DP := 10.0                            # 이만큼 움직여야 '밀기'로 본다
const FLICK_DP := 450.0                          # 손을 뗄 때 1초에 이만큼(dp)보다 빠르면 '휙' 민 것이다: 짧게 밀었어도 가방이 그쪽으로 넘어간다
const CAMERA := "camera"                         # 뷰파인더와 셔터: '사진'
const BINO := "binoculars"                       # 쌍안경 시야: '관찰'
const HAND_TOOLS := [CAMERA, BINO]               # 들고 공원으로 돌아가는 도구 (도감은 가방 위에 연다)
const BAG_ZONE_DP := 24.0                        # 쌍안경을 들었을 때: 닫힌 가방 화살표에서 이만큼 위까지가 가방을 여는 자리
const NEAR_SHUTTER_DP := 14.0                    # 셔터를 이만큼 비껴 눌러도 셔터로 친다
const NEAR_BIRD_DP := 18.0                       # 카메라: 새를 이만큼 비껴 눌러도 그 새를 누른 것이다
const TAP_DP := 7.0                              # 카메라: 이만큼도 안 움직이고
const TAP_MS := 400                              # 이 안에 떼면 '짧게 누름'이다. 엄지를 대고 기다리다가 떼는 것과 가른다
const SHUTTER_PULL_DP := 20.0                    # 셔터에서 위로 이만큼 밀어야 가방을 연다. 그보다 짧으면 누르다가 엄지가 구른 것이다
const BINO_TURN := 9.0                           # 쌍안경: 누른 곳으로 시야가 돌아가는 빠르기 (1초에 남은 거리의 몇 배)
const BAG_TIP_SEC := 3.0                         # 가방 여는 법을 처음 알려 줄 때까지 (로딩 화면이 걷힌 뒤)
const BAG_TIP_AGAIN := 25.0                      # 그래도 안 열면 다시
const BACK_SEC := 2.5                            # 기본 화면에서 이 안에 뒤로 가기를 한 번 더 하면 앱을 끝낸다
const TELL_AT := 1.4                             # 찍고 나서 알림이 뜰 때까지 (인화지를 본 뒤에)
const TIP_STAY := 3.4                            # 찍은 뒤의 첫 안내가 떠 있는 시간
const UNSAVED_STAY := 5.0                        # 저장하지 못했다는 알림이 떠 있는 시간
const READ_SEC := 2.2                            # 쌍안경 이름표의 새 소식은 이름표가 뜬 뒤 이만큼 지나야 다른 글로 바뀐다
const CELL_DP := 1.2                             # UI 칸의 최소 크기
const CELLS_MIN := 226                           # 화면의 짧은 변에 들어가야 하는 UI 칸 (폴더블 바깥 화면이 226칸이다)
const CELLS_LEAST := 200                         # 화면 폭이 이만큼(칸)이 안 되는 좁은 창에서는 UI 칸을 줄인다 (가장 좁은 폰 화면이 208칸이다)
const CALM_FPS := 30                             # 손을 안 대고 아무것도 안 움직이는 동안에는 이만큼만 그린다 (_tick_fps)
const CALM_AFTER := 3.0                          # 마지막 손짓에서 이만큼 지나면 (초). 넘기던 목록과 도장은 그 안에 멈춘다
const STILL_AFTER := 0.5                         # 움직이던 것이 멈춘 뒤로는 이만큼 지나면 (초)
const ADS_AFTER := 5.0                           # 공원이 열리고 이만큼 지나면 도감에 띄울 배너를 받아 둔다 (초)
const LINE_SEC := 0.5                            # 어두워지거나 밝아질 때 공원 위 선의 색을 바꾸는 시간
const GROUND_SEC := 0.3                          # 다른 장소로 갈 때 발밑 땅이 그곳의 땅으로 바뀌는 시간
const SPLASH := preload("res://scripts/ui/splash.gd")
const SKIP_JINGLE_SEC := 0.3                     # 로딩 화면을 눌러 넘기면 징글을 이만큼에 걸쳐 줄인다

enum Touch { NONE, PENDING, FINDER, OPEN_DRAG, CLOSE_DRAG, TOOL, HERE, PAGE, PAN, PINCH, PRINT, WAIT }

var background: Sprite2D
var birds_layer: Node2D
var camera: Camera2D
var sharp_mat: ShaderMaterial        # 화면 그림(가방·도감 등)이 함께 쓰는 '칸 경계 섞기' 재질
var bird_mat: ShaderMaterial         # 공원의 새: 같은 셰이더에 가방을 열 때 흐림·채도 빼기를 더한다
var db: SpeciesDB
var collection: Collection
var ads: Ads                        # 도감의 광고 (띠는 dex_ui가 보인다)
var spawner: BirdSpawner
var capture_ui: CanvasLayer
var bino_ui: CanvasLayer
var bag: CanvasLayer
var dex_ui: CanvasLayer
var settings_ui: CanvasLayer
var debug_ui: CanvasLayer
var splash: CanvasLayer = null      # 로딩 화면 (켤 때 한 번, 끝나면 스스로 사라진다)
var splash_up := false              # 첫 프레임을 그렸다
var behind: Array[Node] = []        # 첫 프레임에 숨겨 둔 공원과 화면들
var sound: Node                     # 음악·환경음·효과음 (시험용 설정에서 끌 수 있다)
var place := ""                     # 지금 있는 장소 (Places.ORDER)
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
var touch_here := []                # 가방 위의 '지금 오는 새'에서 누른 것 (HereList.spot_at)
var touch_reach := 0.0              # 누른 뒤 가장 멀리 움직인 거리 (화소)
var touch_ms := 0                   # 누른 때
var touch_frame := 0                # 손가락이 마지막으로 움직인 장면
var touch_bird: Bird = null         # 손가락이 닿을 때 그 자리에 있던 새
var touch_trail: Array[Vector3] = []   # 끄는 동안의 (누른 뒤 지난 밀리초, 화면 x, y): 손을 뗄 때의 빠르기를 잰다 (Glide)
var touch_at := Vector2.ZERO        # 지금 손가락이 있는 자리
var touch_late := false             # 가방이 움직이는 동안 닿은 손가락이다
var late_tap := Vector2.INF         # 가방이 움직이는 동안 짧게 누른 자리: 다 움직이면 누른 것으로 친다 (INF면 없다)
var on_shutter := false             # 셔터에서 시작한 손짓이다
var edges_ours := false             # 화면 양옆에서 시작한 손짓도 받는 중이다 (App.claim_edges)
var first_finger := -1              # Godot이 마우스 입력으로 바꿔 주는 손가락 (아무것도 안 닿았으면 -1)
var second_finger := -1             # 셔터에 손가락을 댄 채 뷰파인더를 끄는 둘째 손가락
var second_start := Vector2.ZERO
var second_ms := 0
var second_reach := 0.0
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
var bino_slide := Vector2.ZERO      # 끌던 손가락을 뗀 뒤 시야가 미끄러지는 빠르기 (배경 칸/초)
var bino_goal := Vector2.INF        # 누른 곳: 시야가 이리로 돌아가는 중이다 (INF면 아니다)
var bino_target: Bird = null        # 겨눈 곳에 있는 새
var bino_named: Bird = null         # 이름표가 가리키는 새. 고리가 벗어나도 이름표가 떠 있는 동안은 그 새다
var bino_hold := 0.0                # 그 새를 겨눈 곳에 둔 시간
var sky_hour := 12.0                # 색표의 시각 (0~24시): 기기 시계를 오늘의 해에 맞춘 것 (TimeOfDay.sky_hour). 배경, 소리, 오는 새가 따른다
var sun := Vector2(6.0, 18.0)       # 오늘 해 뜨는 때와 지는 때 (TimeOfDay.sun_times)
var clock_frozen := false           # --hour: 그 시각에 멈춤 (화면 캡처·시험용)
var month := 1                      # 달 (1~12) = 기기 달력. 오는 새와 계절을 정한다
var season := ""                    # 지금 그리는 계절 (Seasons.ORDER)
var day_left := 0.0                 # 날짜를 다시 볼 때까지 (초)
var drift: Drift
var notice: Notice
var here_label: HereLabel
var focus_bird: Bird = null         # 카메라: 초점을 맞추는 새
var focus_t := 0.0                  # 그 새를 괄호 안에 둔 시간
var focus_lost := 0.0
var focused := false
var finder_was := Vector2.INF       # 지난 프레임의 뷰파인더 가운데 (배경 칸). 휙 움직였는지 본다
var finder_jumped := false          # 이번 프레임에 뷰파인더를 한 번에 옮겼다
var shutter_left := 0.0
var bino_from := Vector2.INF        # 카메라에서 바꿔 들었을 때 처음 겨눌 곳 (INF면 화면 가운데)
var bino_zoom := Binoculars.ZOOM   # 지금 쌍안경 배율 (손가락을 벌리는 동안은 사이 값)
var bino_step := Binoculars.ZOOM   # 가서 설 배율 (Binoculars.ZOOMS)
var zoom_p := Vector2.ZERO         # 배율을 바꾸는 동안 제자리에 머물 화면 점
var zoom_at := Vector2.ZERO        # 벌리기 시작했을 때 그 점에 있던 장면 자리
var fingers := {}                  # 지금 닿은 손가락: 번호 → 화면 자리
var pinch := {}                    # 벌리는 중: 두 손가락의 번호, 처음 사이와 배율, 가운데 새를 붙들었는지
var pinch_ms := -10000             # 벌리기를 마친 때
var left_finger := -1              # 벌린 뒤 첫 손가락을 먼저 뗐을 때 남은 손가락
var bino_line := ""                 # 쌍안경 이름표의 작은 줄 (바뀔 때만 다시 그린다)
var bino_news := false              # 그 줄이 새 소식이다: '새로 찾았다!', '한 쪽 완성!', '새로운 행동: …'
var print_of := {}                  # 지금 나온 인화지: 종, 모습 칸, 도감에 남은 사진인지, 기록과 그림 (dex_ui.open_photo)
var full_fps := Engine.max_fps      # 제 빠르기 (project.godot)
var calm_left := STILL_AFTER        # 덜 그리기 시작할 때까지
var back_left := 0.0                # 한 번 더 뒤로 가면 끝나는 동안
var leave: Callable = App.quit      # 앱을 끝낸다 (자체 시험은 바꿔 끼운다)
var ads_left := ADS_AFTER
var told_unsaved := false           # 저장하지 못했다고 알렸다 (다시 저장되면 풀린다)
var bag_tip_left := BAG_TIP_SEC     # 가방을 한 번도 안 열었으면 이만큼 뒤에 여는 법을 알려 준다
var knew := []                      # 앱을 켜거나 돌아올 때 벌써 본 안내들 (_tick_bag_tip)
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
	background.setup()

	birds_layer = Node2D.new()
	birds_layer.y_sort_enabled = true
	add_child(birds_layer)

	drift = Drift.new()
	add_child(drift)

	camera = Camera2D.new()
	add_child(camera)
	camera.make_current()

	db = SpeciesDB.new()
	db.load_file("res://data/species.json")
	db.load_text("res://data/dex_ko.json", "ko")
	db.load_text("res://data/dex_en.json", "en")
	db.load_life("res://data/life.json")
	spawner = BirdSpawner.new()
	spawner.setup(self, birds_layer, db, bird_mat)
	add_child(spawner)

	collection = Collection.new()
	var save_path := String(App.args.get("save", Collection.DEFAULT_PATH))
	if App.args.has("fresh"):   # 화면 캡처용: 저장 파일을 읽지 않고 빈 도감으로 시작
		collection.path = save_path
	else:
		collection.load_file(save_path)
	if App.args.has("found"):   # 화면 캡처용: 오늘 낮에 찍은 것('사진')으로 쳐 둘 종 (저장하지 않는다)
		for id in String(App.args["found"]).split(","):
			collection.photo(id, Collection.today(), "day")
	if App.args.has("seen"):    # 화면 캡처용: 오늘 낮에 쌍안경으로 관찰한 것으로 쳐 둘 종 (저장하지 않는다)
		for id in String(App.args["seen"]).split(","):
			collection.see(id, Collection.today(), "day")
	knew = collection.tips.duplicate()
	_use_place(App.args["place"] if App.args.get("place") in Places.open() else collection.place)   # --place: 화면 캡처·시험용

	ads = FakeAds.new() if App.args.has("ads") else Ads.new()
	add_child(ads)

	bag = preload("res://scripts/ui/bag_menu.gd").new()
	add_child(bag)
	bag.setup(self, sharp_mat)
	bag.chosen.connect(_on_tool_chosen)
	bag.closed.connect(_on_bag_closed)

	capture_ui = preload("res://scripts/ui/capture_ui.gd").new()
	add_child(capture_ui)
	capture_ui.setup(self)
	capture_ui.shutter_pressed.connect(_on_shutter)
	capture_ui.lens_changed.connect(_on_lens_changed)
	capture_ui.swap_pressed.connect(_on_swap)
	capture_ui.put_pressed.connect(_put_away)
	capture_ui.zoom_pressed.connect(_on_zoom)
	notice = Notice.new()
	add_child(notice)
	notice.setup(self)
	here_label = HereLabel.new()
	add_child(here_label)

	bino_ui = preload("res://scripts/ui/binocular_ui.gd").new()
	add_child(bino_ui)
	bino_ui.setup(self)

	dex_ui = preload("res://scripts/ui/dex_ui.gd").new()
	add_child(dex_ui)
	dex_ui.setup(self, db, collection, sharp_mat)

	debug_ui = preload("res://scripts/ui/debug_ui.gd").new()   # 설정의 톱니가 이것의 버튼 아래에 놓여서 먼저 만든다
	add_child(debug_ui)
	debug_ui.setup(self)
	settings_ui = preload("res://scripts/ui/settings_ui.gd").new()
	add_child(settings_ui)
	settings_ui.setup(self)
	for id: String in collection.species:   # 이미 해 본 사람에게는 첫 안내를 다시 띄우지 않는다
		if collection.has_photo(id):
			capture_ui.hide_hint()
		if collection.has_seen(id):
			bino_ui.hide_hint()

	# 시간: 기기 시계와 오늘의 해 (화면 캡처·시험은 --hour로 멈춘다)
	if App.args.has("hour"):
		sky_hour = float(App.args["hour"])
		clock_frozen = true
	_read_calendar()
	line_light = float(TimeOfDay.is_dark(sky_hour))
	here_label.setup(self)

	get_tree().root.size_changed.connect(_on_resized)
	App.settings_changed.connect(_apply_settings)
	App.pref_changed.connect(_on_pref)
	_on_resized()
	_apply_settings()

	if App.args.has("lens"):
		capture_ui.set_lens(int(App.args["lens"]), true)
	if App.args.has("prewarm"):
		spawner.prewarm()
	else:
		spawner.open_scene()
	if String(App.args.get("tool", "")) in HAND_TOOLS:   # 화면 캡처·시험용: 도구를 들고 시작
		_hold(String(App.args["tool"]))
		if tool == BINO:
			bino_t = Binoculars.RAISE_SEC
			bino_state = Binoculars.raise_state(bino_t, true)
			if App.args.has("look"):
				var look := String(App.args["look"]).split_floats(",")
				bino_aim = view_rect().position + view_cells * Vector2(look[0], look[1])
	if App.args.has("dex"):
		if ads is FakeAds:
			ads.fill(view_px)
		for id in String(App.args.get("peeked", "")).split(",", false):   # 화면 캡처용: 광고를 보고 색을 미리 본 종
			collection.peek(id)
		_open_dex()
		if String(App.args["dex"]) == "goals":
			dex_ui.show_tab("goals")
			for i in int(App.args.get("past", 0)):   # 화면 캡처용: 이만큼 앞의 빙고판
				dex_ui.turn_board(-1)
		if String(App.args["dex"]) == "diary":
			dex_ui.show_tab("diary")
			for i in int(App.args.get("past", 0)):   # 화면 캡처용: 이만큼 앞의 달
				dex_ui.turn_month(-1)
		if App.args.has("detail"):
			dex_ui.show_detail(db.by_id[String(App.args["detail"])])
			if App.args.has("photos"):   # 화면 캡처용: 사진 쪽, --photos=<칸>이면 그 사진을 크게
				dex_ui.show_page("photos")
				if dex_ui.photos.has(App.args["photos"]):
					dex_ui.show_view(App.args["photos"])
			if App.args.has("plate"):   # 화면 캡처용: 수채 도판까지 붙인다
				dex_ui.show_plate()
	if App.args.has("settings"):
		settings_ui.open()
		if App.args["settings"] in settings_ui.PAGES:
			settings_ui.open_text(App.args["settings"])
	if App.args.has("capture"):
		capture_left = int(App.args.get("frames", "40"))
	if App.args.has("selftest"):
		var t: Node = preload("res://scripts/selftest.gd").new()
		add_child(t)
		t.run(self)
	if splash:
		_hide_behind()


## 첫 프레임에는 로딩 그림만 그린다. 공원까지 그리는 첫 프레임은 셰이더를 만드느라 느린데, 안드로이드는 첫 프레임을 다 그리기 전에
## 시스템 스플래시를 걷어서 그동안 빈 종이가 보인다. 로딩 그림이 먼저 올라온 뒤에 공원을 켠다(_process).
func _hide_behind() -> void:
	for c in get_children():
		if (c is CanvasItem or c is CanvasLayer) and c != splash and c.visible:
			c.visible = false
			behind.append(c)


## 그 장소의 그림과 횃대를 쓴다. 이어서 _on_resized가 화면에 맞는 벌을 고른다.
func _use_place(id: String) -> void:
	place = id
	scene_set = ""
	background.use_habitat(Places.dir(id))
	set_sizes = background.set_sizes()
	set_perches = {}
	for s in set_sizes:
		var p := Perches.new()
		p.load_file("%s/%s/perches.json" % [Places.dir(id), s])
		set_perches[s] = p


## 다른 장소로 간다 ('지금 오는 새'의 '산과 숲으로 가기'): 가방을 내려다보는 채로 땅이 그곳의 땅으로 바뀌고, 가방이 닫히며 고개를 들면
## 새 장소다. 도구는 가방에 넣고 간다.
func go_to(id: String) -> void:
	if id == place:
		return
	background.fade_ground(GROUND_SEC)
	sound.play("sfx_walk_" + id)
	spawner.leave_place()
	_hold("")
	_use_place(id)
	_read_calendar()   # 흩날리는 것이 장소마다 다르다
	_on_resized()
	collection.place = id
	collection.later = true
	bag.close()


## 새 한 칸이 배경 몇 칸인지 (배경 칸이 1.25배면 0.8).
func bird_cell() -> float:
	return 1.0 / float(App.settings["bg_ratio"])


## 지금 배경 한 칸이 화면 몇 화소인지 (쌍안경을 들면 2배, 가방을 밀면 맨눈 쪽으로 돌아온다).
func zoom_px() -> float:
	return bg_px * lerpf(1.0, float(bino_state["zoom"]), bag.ui_alpha() if bag else 1.0)


## UI 칸(이름표·도장·고리·도감 쪽의 1칸)이 화면 몇 화소인지: 새 한 칸에 가장 가까운 정수(1080×2400 폰 4).
## 화면을 나눠 창이 작아져도 글과 단추가 CELL_DP보다 작아지지 않게 하되, 짧은 변에 CELLS_MIN칸은 들어가게 둔다.
func ui_cell() -> int:
	var least := mini(ceili(CELL_DP * App.density()), int(minf(view_px.x, view_px.y)) / CELLS_MIN)
	return clampi(maxi(roundi(bg_px * 0.8), least), 2, maxi(2, int(view_px.x) / CELLS_LEAST))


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


## 흩날리는 것이 내리는 범위: 쌍안경으로 보이는 데까지다. 옆은 배경 그림이 있는 데, 아래는 겨눌 수 있는 끝에서 화면 반.
func sky_rect() -> Rect2:
	var v := view_rect()
	return Rect2(0.0, v.position.y, scene_cells.x, v.size.y * (1.0 + 0.5 / Binoculars.ZOOM))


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
	notice.on_resized()
	drift.set_kind(drift.wanted, sky_rect())
	bino_ui.on_resized()
	dex_ui.on_resized()
	debug_ui.on_resized()
	settings_ui.on_resized()
	if edges_ours:
		App.claim_edges(capture_ui.play_band_px())
	spawner.reseat(changed)


func _apply_settings() -> void:
	background.set_smooth(bool(App.settings["smooth_edges"]))
	sharp_mat.set_shader_parameter("smooth_edges", bool(App.settings["smooth_edges"]))
	bird_mat.set_shader_parameter("smooth_edges", bool(App.settings["smooth_edges"]))
	dex_ui.shadow_mat.set_shader_parameter("smooth_edges", bool(App.settings["smooth_edges"]))
	bag.shadow_mat.set_shader_parameter("smooth_edges", bool(App.settings["smooth_edges"]))
	sound.set_enabled(bool(App.settings["sound"]))
	_place_camera()


## 설정에서 언어를 바꿨다: 글과 글자가 든 그림을 그 자리에서 모두 바꾼다.
func _on_pref(key: String) -> void:
	if key != "language":
		return
	notice.clear()
	bino_ui.hide_tag()
	bag.dress()
	_on_resized()


## 로딩 화면이 걷히기 시작한다: 공원 음악과 환경음이 커진다. 징글의 꼬리는 공원까지 이어진다.
func _on_splash_leaving(skipped: bool) -> void:
	if skipped:
		sound.fade_out("jingle_launch", SKIP_JINGLE_SEC)
	sound.open_park(not skipped)


## 달력을 본다: 해 뜨고 지는 때, 달, 계절, 흩날리는 것. 실행 인자 --month·--day·--drift가 있으면 그 날로 친다.
func _read_calendar() -> void:
	var d := Time.get_date_dict_from_system()
	month = clampi(int(App.args.get("month", d["month"])), 1, 12)
	db.dress(month)
	var day := int(App.args.get("day", d["day"]))
	sun = TimeOfDay.sun_times(month, day)
	_read_clock()
	var now := Seasons.of_month(month)
	if now != season:
		season = now
		background.set_season(season)
	var k := String(App.args.get("drift", Seasons.drift(int(d["year"]), month, day, sky_hour, place)))
	drift.set_kind("" if k == "none" else k, sky_rect())
	day_left = 30.0


func _read_clock() -> void:
	if not clock_frozen:
		sky_hour = TimeOfDay.sky_hour(TimeOfDay.real_hour(), sun)


## 시각을 기기 시계에 맞추고, 배경과 새 빛깔을 그 시각에 맞춘다.
func _tick_clock() -> void:
	_read_clock()
	_apply_time()


## 가방 메뉴를 여는 만큼(흐림 정도 a) 공원·바닥·새를 흐리고 채도를 빼고 어둡게 한다(배치값 focus_pull).
## 가방·도구·이름표는 밤에도 낮 색 그대로 둔다(결정 기록 2026-10-22).
func _apply_time() -> void:
	background.set_time(sky_hour)
	var a: float = bag.focus() if bag else 0.0
	var dark := 1.0 - LOOK_DARKEN * a
	var blur := maxf(a, float(bino_state["blur"]))   # 쌍안경을 들 때 초점이 맞는 것도 가방과 같은 흐림
	background.modulate = Color(dark, dark, dark)
	background.set_focus(blur, LOOK_DESAT * a)
	birds_layer.modulate = TimeOfDay.bird_tint(sky_hour) * Color(dark, dark, dark)
	drift.modulate = birds_layer.modulate
	drift.modulate.a = 1.0 - a
	bird_mat.set_shader_parameter("desat", LOOK_DESAT * a)
	bird_mat.set_shader_parameter("blur", BIRD_BLUR * blur)


## 카메라는 장면 가운데에 고정한다. 비율이 조금 달라 남는 만큼은 양쪽 가장자리를 똑같이 자른다.
## 가방을 들여다보는 만큼(bag.look) 화면 높이만큼 내려가 발밑 바닥을 본다.
## 쌍안경을 들면(bino_amount) 2배로 키우고 겨눈 곳(bino_aim)을 가운데에 둔다.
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
		c = cam_base.lerp(bino_aim, bag.ui_alpha() if bag else 1.0)
		c = Vector2(snappedf(c.x, step), snappedf(c.y, step))
	camera.position = c + Vector2(0.0, snappedf(look * drop, step))


## 장면 점(배경 칸)의 화면 자리 (화면 화소). 카메라는 화면 가운데를 본다.
func to_screen(p: Vector2) -> Vector2:
	return (p - camera.position) * camera.zoom.x + view_px * 0.5


## 그 반대: 화면 점이 가리키는 장면 자리 (배경 칸).
func to_scene(p: Vector2) -> Vector2:
	return (p - view_px * 0.5) / camera.zoom.x + camera.position


# ---- 카메라 ----

## 초점과 새의 경계심. 뷰파인더 안에 새를 두면 초점이 맞고, 새 곁에서 휙 움직이면 새가 신경 쓴다.
func _tick_camera(delta: float) -> void:
	shutter_left = maxf(0.0, shutter_left - delta)
	if tool != CAMERA or not bag.is_closed() or dex_ui.is_open():
		focus_bird = null
		focus_t = 0.0
		focused = false
		finder_was = Vector2.INF
		capture_ui.finder.set_state(0.0, [])
		return
	var frame: Rect2 = capture_ui.finder_world_rect()
	var birds := spawner.active_birds()
	_scare_by_moving(frame, birds, delta)
	var shots := _grade_all(birds, frame)
	var i: int = shots["main"]
	var b: Bird = birds[i] if i >= 0 else null
	if b == null:
		focus_lost += delta
		if focus_lost > Shot.FOCUS_LOSE_SEC or not is_instance_valid(focus_bird):
			focus_bird = null
			focus_t = 0.0
	elif b != focus_bird:
		focus_bird = b
		focus_t = 0.0
		focus_lost = 0.0
	else:
		focus_t += delta
		focus_lost = 0.0
	var need := Shot.focus_sec(is_instance_valid(focus_bird) and focus_bird.is_flying())
	var was := focused
	focused = focus_bird != null and focus_t >= need
	if focused and not was:
		sound.play("sfx_focus")
		App.buzz("focus")
	if b == null:
		capture_ui.finder.set_state(clampf(focus_t / need, 0.0, 1.0) if focus_bird != null else 0.0, [])
	else:
		var g: Dictionary = shots["grades"][i]
		capture_ui.finder.set_state(clampf(focus_t / need, 0.0, 1.0), [focused, g["big"], g["center"]])


## 새들을 지금 괄호로 찍으면 어떻게 되는지: {"rects", "grades"(Shot.grade), "main"(주인공 번호)}.
func _grade_all(birds: Array[Bird], frame: Rect2) -> Dictionary:
	var rects := []
	var grades := []
	for b in birds:
		rects.append(b.shot_rect())
		grades.append(Shot.grade(rects[-1], frame, focused and b == focus_bird, b.state != Bird.State.DIVING))
	return {"rects": rects, "grades": grades, "main": Shot.main_subject(grades, rects, frame)}


func _scare_by_moving(frame: Rect2, birds: Array[Bird], delta: float) -> void:
	var c := frame.get_center()
	var speed := c.distance_to(finder_was) / maxf(delta, 0.001) if finder_was != Vector2.INF else 0.0
	for b in birds:
		if b.state != Bird.State.PERCHED or not frame.grow(BirdMind.NEAR).intersects(b.seen_rect()):
			continue
		if finder_jumped and finder_was != Vector2.INF and c.distance_to(finder_was) > BirdMind.NEAR:
			b.mind.see_jump()
		elif not finder_jumped:
			b.mind.see_move(speed, delta)
	finder_jumped = false
	finder_was = c


func _on_lens_changed(_i: int) -> void:
	sound.play("sfx_lens")
	focus_t = 0.0


## 쌍안경 배율 단추: 2 → 3 → 4 → 2배. 가운데를 두고 커진다.
func _on_zoom() -> void:
	zoom_p = view_px * 0.5
	_set_step(Binoculars.next_zoom(bino_step))
	if is_instance_valid(bino_target) and bino_step > bino_zoom:   # 고리 안의 새를 한가운데에 두고 커진다
		bino_goal = Binoculars.clamp_aim(bino_target.seen_rect().get_center(), view_rect())


func _set_step(z: float) -> void:
	if z == bino_step:
		return
	bino_step = z
	capture_ui.set_zoom(z)
	sound.play("sfx_lens")


## 두 손가락이 닿았다. 고리 안에 새가 있으면 그 새(가운데)를 두고 커지고, 없으면 두 손가락 가운데 있던 곳이 손가락을 따라온다.
func _begin_pinch(a: int, b: int) -> void:
	touch = Touch.PINCH
	left_finger = -1
	bino_goal = Vector2.INF
	bino_slide = Vector2.ZERO
	pinch = {"a": a, "b": b, "gap": _pinch_gap(a, b), "from": bino_zoom, "hold": is_instance_valid(bino_target)}
	zoom_p = view_px * 0.5 if pinch["hold"] else (fingers[a] + fingers[b]) * 0.5
	zoom_at = bino_aim if pinch["hold"] else to_scene(zoom_p)


## 두 손가락 사이 (화소). 아주 가까이서 벌리기 시작하면 조금만 움직여도 배율이 튀어서 바닥을 둔다.
func _pinch_gap(a: int, b: int) -> float:
	return maxf((fingers[a] as Vector2).distance_to(fingers[b]), UiStyle.dp(64.0, App.density()))


func _move_pinch() -> void:
	var a: int = pinch["a"]
	var b: int = pinch["b"]
	if not pinch["hold"]:
		zoom_p = (fingers[a] + fingers[b]) * 0.5
	bino_zoom = clampf(pinch["from"] * _pinch_gap(a, b) / pinch["gap"], Binoculars.ZOOMS[0], Binoculars.ZOOMS[-1])
	bino_aim = Binoculars.aim_for(zoom_at, zoom_p, view_px, bg_px * bino_zoom, view_rect())
	if pinch["hold"] and is_instance_valid(bino_target) and bino_target.state == Bird.State.PERCHED and bino_zoom > pinch["from"]:   # 벌리는 만큼 그 새 한가운데로
		bino_aim = Binoculars.clamp_aim(zoom_at.lerp(bino_target.seen_rect().get_center(), minf(1.0, bino_zoom / pinch["from"] * 2.0 - 2.0)), view_rect())
	_set_step(Binoculars.settle(bino_zoom, pinch["from"]))


## 한 손가락을 뗐다: 가까운 배율로 가서 서고, 남은 손가락은 이어서 풍경을 끈다.
func _end_pinch(gone: int) -> void:
	var rest: int = pinch["b"] if gone == pinch["a"] else pinch["a"]
	pinch = {}
	pinch_ms = Time.get_ticks_msec()
	touch_trail.clear()
	if rest == first_finger:
		touch = Touch.PAN
	else:
		left_finger = rest


## 카메라 ↔ 쌍안경. 보고 있던 곳을 그대로 이어 보고, 끌던 손가락으로도 이어서 끈다.
func _on_swap() -> void:
	if touch in [Touch.FINDER, Touch.PAN]:
		touch = Touch.PAN if tool == CAMERA else Touch.FINDER
	if tool == CAMERA:
		var frame: Rect2 = capture_ui.finder_world_rect()
		sound.play("sfx_take_binoculars")
		_hold(BINO)
		bino_from = frame.get_center()
	elif tool == BINO:
		var at := bino_aim
		sound.play("sfx_take_camera")
		_hold(CAMERA)
		capture_ui.move_finder_to((at - view_rect().position) * bg_px)
		finder_was = Vector2.INF


func _on_shutter() -> void:
	if shutter_left > 0.0:
		return
	shutter_left = SHUTTER_SEC
	var frame: Rect2 = capture_ui.finder_world_rect()
	var birds := spawner.active_birds()
	for b in birds:
		if frame.intersects(b.shot_rect()):
			b.show_act()
	var shots := _grade_all(birds, frame)
	var main_i: int = shots["main"]
	var present := birds.filter(func(b: Bird) -> bool: return not b.is_leaving()).size()
	sound.play("sfx_shutter")
	App.buzz("shot")
	capture_ui.flash_now()
	capture_ui.hide_hint()   # 셔터를 눌러 봤다: 첫 안내는 다시 띄우지 않는다
	if main_i < 0:
		sound.play("sfx_photo_empty", capture_ui.TAG_START + TagView.IN_SEC)
		var why := Shot.why_missed(birds.map(func(b: Bird) -> Rect2: return b.seen_rect()), frame)
		capture_ui.show_empty(Texts.get_text(why), TIP_STAY if why == "bird_big" else capture_ui.TAG_STAY)   # 두 문장은 더 오래
	else:
		var photo := _develop(frame, birds, shots["grades"][main_i]["sharp"])
		var order := [main_i]
		for i in birds.size():   # 함께 찍힌 다른 새도 도감에 적는다
			if i != main_i and shots["grades"][i]["hit"]:
				order.append(i)
		for i: int in order:
			_record(birds[i], shots["grades"][i], photo, present, i == main_i)
		_check_stickers()
		if notice.queue.is_empty():   # 빙고나 스티커 소식이 있으면 찍는 법 안내는 다음 사진 때 한다. 알림이 길게 이어지면 아무것도 안 읽는다
			_tip_after_shot(shots["grades"][main_i])
		collection.save()
	for b in birds:   # 셔터 소리에 가까이 있는 새가 신경 쓴다
		if b.state == Bird.State.PERCHED and frame.grow(BirdMind.NEAR).intersects(b.seen_rect()):
			b.mind.hear_shutter()


## 뷰파인더 안의 장면을 사진으로 그린다 (PhotoStore.compose).
func _develop(frame: Rect2, birds: Array[Bird], sharp: bool) -> Image:
	var b := TimeOfDay.blend(sky_hour)
	var items := []
	var sorted := birds.duplicate()
	sorted.sort_custom(func(x: Bird, y: Bird) -> bool: return x.position.y < y.position.y)
	for bird: Bird in sorted:
		if bird.sprite.texture != null and frame.intersects(bird.drawn_rect()):
			items.append({"img": SpeciesDB.picture(bird.sprite.texture), "at": bird.drawn_rect().position, "flip": bird.sprite.flip_h, "cell": bird.bird_cell})
	var tint := TimeOfDay.bird_tint(sky_hour)
	return PhotoStore.compose(background.scene_image(b[0]), background.scene_image(b[1]), b[2], frame, items, tint, drift.specks(frame, tint), sharp)


## 빙고가 보는 사진 한 장의 값 (Bingo.matches).
func _bingo_shot(b: Bird, stars: int, present: int, new_slot: bool, seen: bool) -> Dictionary:
	return {"id": b.sp["id"], "date": Collection.today(), "length_cm": b.sp["length_cm"], "slot": b.slot(), "flying": b.is_flying(), "act": b.act.get("id", ""),
			"stars": stars, "lens": capture_ui.lens, "perch": b.kind, "phase": TimeOfDay.phase(sky_hour),
			"present": present, "new_slot": new_slot, "seen": seen, "calm": b.visit_shots}


## 찍힌 새 하나를 도감, 사진 칸, 빙고에 적는다. 주인공이면 인화지를 보인다.
func _record(b: Bird, grade: Dictionary, photo: Image, present: int, show: bool) -> void:
	var id: String = b.sp["id"]
	var slot := b.slot()
	var swims: bool = slot == "perch" and b.kind == "water"
	var seen_before := collection.has_seen(id)
	var res := collection.photo(id, Collection.today(), TimeOfDay.phase(sky_hour))
	var got := collection.add_shot(id, slot, int(grade["stars"]), {"date": Collection.today(), "lens": capture_ui.lens,
			"phase": TimeOfDay.phase(sky_hour), "season": season, "swim": swims})
	if got["keep"]:
		PhotoStore.save(collection.path, id, slot, photo)
	if not b.mind.spooked:
		b.visit_shots += 1
	var bingo := collection.mark_bingo(_bingo_shot(b, int(grade["stars"]), present, got["new"] or collection.full_count() >= db.list.size(), seen_before))   # 다 모은 사람은 새 모습이 더 없다
	for i: int in bingo["cells"]:   # 채운 칸에 이 사진을 붙여 둔다
		PhotoStore.save(collection.path, PhotoStore.bingo_id(int(collection.bingo["card"])), str(i), photo)
	if show:
		var small := ""
		if res["new"]:
			small = Texts.get_text("new")
		elif got["full"]:
			small = Texts.get_text("four_slots")
		elif res["complete"]:
			small = Texts.get_text("complete_line")
		elif got["new"]:
			small = Texts.get_text("new_slot")
		elif got["gain"] > 0:
			small = Texts.get_text("better")
		else:
			small = Texts.nth_photo(int(res["count"]))
		var stars := []
		for k in Shot.STARS:
			stars.append(grade[k])
		print_of = {"sp": b.sp, "slot": slot, "kept": got["keep"], "rec": got["rec"], "photo": photo}
		capture_ui.show_print({"photo": photo, "small": small, "name": Texts.name(b.sp), "stars": stars,
				"slot": Texts.get_text("slot_swim") if swims else Texts.slot_name(b.sp, slot),
				"stamp": PixelArt.stamp("photo") if res["stamp"] else null})
		var tune := SoundMix.shot_sound([res])   # 별이 붙는 사진은 별 소리가 '이미 찾은 새' 소리를 대신한다
		if tune != "sfx_photo_again" or int(grade["stars"]) == 0:
			sound.play(tune, capture_ui.TAG_START + TagView.IN_SEC)
		if got["full"]:   # 네 모습을 다 모았다: 마지막 별 다음 자리에서
			sound.play("jingle_slots", capture_ui.print_card.last_star() + PrintCard.STAR_GAP)
	_tell_bingo(bingo)


## 나온 인화지를 눌렀다: 그 사진을 도감에서 크게 본다. 닫으면 카메라를 든 채 공원으로 돌아온다.
func _open_print() -> void:
	if not capture_ui.print_card.can_tap():
		return
	collection.take_tip("print")
	capture_ui.print_card.dismiss()
	dex_ui.open_photo(print_of)
	print_of = {}


## 빙고 칸을 채웠으면 알린다. 인화지를 본 뒤에 나온다.
func _tell_bingo(r: Dictionary) -> void:
	if r["cells"].is_empty():
		return
	var names := []
	for i: int in r["cells"]:
		names.append(Texts.bingo(collection.bingo["tasks"][i]))
	notice.wait(TELL_AT)
	var first := not "bingo" in collection.tips and not notice.has_tip("bingo")   # 처음에는 빙고판이 어디 있는지도 알려 준다
	notice.say(Texts.fmt("bingo_first" if first else "bingo_cell", ", ".join(names)), null, "sfx_bingo_mark", Notice.STAY, "bingo" if first else "")
	if r["full"]:
		notice.say(Texts.get_text("bingo_full"), null, "jingle_bingo")
	elif r["lines"] > 0:
		notice.say(Texts.get_text("bingo_line"), null, "sfx_bingo_line")
	for id: String in r["covers"]:
		notice.say(Texts.fmt("cover_new", Texts.pick(Texts.COVERS[id])), FieldArt.cover(id), "sfx_sticker")


## 저장 공간이 꽉 차서 기록이나 사진을 적지 못했으면 한 번 알린다. 앞의 기록은 그대로 있고, 찍은 것은 앱이 켜져 있는 동안 들고 있다가
## 다음에 저장할 때나 공간을 비우고 돌아왔을 때(_save_again) 적는다.
func _tell_unsaved() -> void:
	var bad := collection.unsaved or PhotoStore.has_unsaved()
	if bad and not told_unsaved:
		notice.wait(TELL_AT)
		notice.say_next(Texts.get_text("not_saved"), UNSAVED_STAY)
	told_unsaved = bad


## 앱을 떠날 때와 돌아왔을 때: 적지 못한 것과 미뤄 둔 것을 적는다.
func _save_again() -> void:
	if collection != null and (collection.unsaved or collection.later):
		collection.save()
	PhotoStore.retry()


## 조건이 찬 스티커를 야장 표지에 붙인다.
func _check_stickers() -> void:
	for id in Stickers.earned(collection):
		collection.add_sticker(id, Collection.today())
		notice.wait(TELL_AT)
		notice.say(Texts.fmt("sticker", Texts.pick(Texts.STICKERS[id])), FieldArt.sticker(id), "sfx_sticker")
		bag.refresh_cover(collection)


## 찍은 결과에 맞는 안내를 한 번에 하나씩, 처음 한 번만. 물속으로 들어가던 새는 줌을 당겨도 '크게'가 아니라서 줌 안내를 하지 않는다.
func _tip_after_shot(grade: Dictionary) -> void:
	for tip: Array in [["focus", not grade["sharp"]], ["lens", grade["whole"] and not grade["big"]], ["print", true], ["moment", collection.found_count() >= 2]]:
		if tip[1] and not tip[0] in collection.tips and not notice.has_tip(tip[0]):
			notice.wait(TELL_AT)
			notice.tip(tip[0], TIP_STAY)
			if tip[0] == "print":
				capture_ui.print_card.stay_until(TELL_AT + TIP_STAY)
			return


## 이름표 한 장(쌍안경): 작은 줄과 보일 도장, 이번에 찍는 도장 (배치값 '이름표.상황').
##   도감에 처음: '새로 찾았다!' + 이번 도장 / 이번에 두 도장이 다 모임: '한 쪽 완성!' + 관찰·사진(이번 것을 찍는다)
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
	capture_ui.set_tool(tool)
	capture_ui.set_hidden(false)


## 도구를 든다. 카메라면 뷰파인더와 셔터가 나오고, 쌍안경이면 테두리가 닫히고 시야가 2배로 커진다. ""이면 넣는다.
func _hold(id: String) -> void:
	var was := tool
	var was_bino := tool == BINO
	tool = id
	capture_ui.set_tool(id)
	bino_from = Vector2.INF
	if id == CAMERA:
		_warm_camera()
	pinch = {}
	left_finger = -1
	if id == BINO and not bino_up:
		if was != CAMERA:   # 가방에서 새로 들면 넓게 보며 찾는다. 카메라와 바꿔 들 때는 보던 배율 그대로다
			bino_zoom = Binoculars.ZOOM
			bino_step = Binoculars.ZOOM
			capture_ui.set_zoom(bino_step)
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


## 든 도구를 넣는다 ('‹ 도구 넣기', 뒤로 가기).
func _put_away() -> void:
	sound.play("sfx_ui_back")
	_hold("")


## 첫 셔터가 멈칫하지 않게, 사진을 만들 때 쓰는 것(배경 그림, 글꼴, 별)을 카메라를 드는 동안 미리 읽어 둔다.
func _warm_camera() -> void:
	var b := TimeOfDay.blend(sky_hour)
	background.scene_image(b[0])
	background.scene_image(b[1])
	FieldArt.print_card("가", "가", "가")
	PixelArt.stamp("photo")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:   # 손가락을 떼는 것을 못 볼 수 있다
		first_finger = -1
		second_finger = -1
		left_finger = -1
		fingers.clear()
		pinch = {}
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_RESUMED:
		_save_again()
	if what == NOTIFICATION_APPLICATION_RESUMED and splash_up:   # 밤에 돌아왔는데 낮의 새가 앉아 있지 않게
		_read_calendar()
		spawner.come_back()
		here_label.come_back()
		knew = collection.tips.duplicate()
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:   # 단추를 누르고 있어서 되풀이된 것은 앱 클래스가 버린다 (tools/android_source.py)
		_go_back()


## 안드로이드 뒤로 가기: 열린 것부터 닫고, 든 도구를 넣고, 없으면 한 번 묻고 끝낸다.
func _go_back() -> void:
	if dex_ui.back() or settings_ui.back() or debug_ui.back() or bag.back():
		return
	if tool != "":
		_put_away()
		return
	if back_left > 0.0 or is_instance_valid(splash):
		_save_again()
		leave.call()
		return
	back_left = BACK_SEC   # 화면 양옆을 민 것도 뒤로 가기로 온다. 둘러보려던 사람이 앱 밖으로 나가지 않게
	notice.say_now(Texts.get_text("back_again"), BACK_SEC)


## 손가락 조작.
##   기본 화면: 어디서든 위로 밀면 가방. 맨 아래에 보이는 가방 윗단을 잡고 당겨도 된다(폰의 홈 손짓 자리지만 전체 화면에서는
##   첫 번째 밀기가 앱에 온다. 받지 않으면 다시 당기다가 앱 밖으로 나가 버린다). 폰이 손짓을 가져가면 도로 닫는다.
##   카메라를 들었을 때: 새를 누르면 뷰파인더가 바로 그 새에 맞고, 빈 곳을 짧게 누르면 그 자리로 온다. 어디를 잡고 끌든
##   뷰파인더는 손가락이 움직인 만큼만 움직인다. 손가락을 새에서 떨어뜨려 두고 겨눌 수 있어야 새와 초점이 가려지지 않는다.
##   나온 인화지를 누르면 그 사진이 크게 펼쳐진다.
##   가방은 셔터가 있는 단추 줄부터 그 아래에서 위로 밀어야 열린다(위쪽 가지의 새를 쫓다가 가방이 열리지 않게). 셔터에서 시작해도 된다.
##   쌍안경을 들었을 때: 어디서든 끌면 풍경이 손가락을 따라오고, 새를 누르면 시야가 그쪽으로 돌아간다. 가방은 닫힌 가방 윗단·화살표
##   자리에서 위로 밀어야 열린다(시야를 위아래로 옮기는 것과 헷갈리지 않게).
##   도구를 들었을 때: 왼쪽 위 '‹ 도구 넣기'를 누르거나 뒤로 가면 도구를 넣는다. 새가 있는 띠에서는 화면 옆 끝을 밀어도 뒤로 가지 않는다.
##   열린 가방: 도구를 누르면 고른다. 그 위의 '지금 오는 새'에서 새를 누르면 그 새의 쪽이, 시간대 단추를 누르면 그때의 목록이 나온다. 여러 쪽이면 옆으로 밀어 새 칸을 넘긴다.
##   아래로 밀거나 위쪽 흐린 바닥을 누르면 닫힌다. 목록 위에서 밀어도 닫히고, 목록의 빈 자리는 눌러도 그대로다.
##   가방이 움직이는 동안(0.5초쯤) 닿은 손가락은 다 움직인 뒤에 닿은 것으로 친다.
## 두 손가락: 한 손가락으로 새를 쫓으면서 다른 손가락으로 셔터나 렌즈를 누른다. 셔터에 손가락을 댄 채 뷰파인더를 끌어도 된다.
## 첫 손가락은 Godot이 마우스로 바꿔 주어(emulate_mouse_from_touch) _unhandled_input이 받고, 단추는 몇째 손가락이든 스스로 받는다.
## 여기서는 단추 밖에 닿은 둘째 손가락과, 셔터에서 시작한 손짓을 본다(단추가 먹어서 _unhandled_input에는 오지 않는다).
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			fingers[event.index] = event.position
		else:
			fingers.erase(event.index)
			if not pinch.is_empty() and event.index in [pinch["a"], pinch["b"]]:
				_end_pinch(event.index)
			elif event.index == left_finger:
				left_finger = -1
		if not event.pressed:
			if event.index == first_finger:
				first_finger = -1
			elif event.index == second_finger:
				second_finger = -1
				if not event.canceled and _was_tap(second_ms, second_reach):
					_point_at(event.position)
		elif first_finger < 0 or event.index == first_finger:
			first_finger = event.index
			if left_finger >= 0 and touch == Touch.PENDING:   # 뗀 손가락이 다시 닿았다: 이어서 벌린다
				_begin_pinch(first_finger, left_finger)
		elif tool == BINO and bino_ready() and bag.is_closed() and not dex_ui.is_open() and pinch.is_empty() \
				and touch in [Touch.PENDING, Touch.PAN] and not capture_ui.on_button(event.position):
			_begin_pinch(first_finger, event.index)
		elif tool == CAMERA and bag.is_closed():
			_second_down(event.index, event.position)
	elif event is InputEventScreenDrag and not pinch.is_empty():
		if fingers.has(event.index):
			fingers[event.index] = event.position
			_move_pinch()
	elif event is InputEventScreenDrag and event.index == left_finger:
		fingers[event.index] = event.position
		bino_aim = Binoculars.look(bino_aim, event.relative, bg_px * bino_zoom, view_rect())
	elif event is InputEventScreenDrag and event.index == second_finger:
		second_reach = maxf(second_reach, event.position.distance_to(second_start))
		capture_ui.move_finder_by(event.relative)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			on_shutter = tool == CAMERA and bag.is_closed() and not dex_ui.is_open() and capture_ui.shutter.get_rect().has_point(event.position)
			if on_shutter:
				_touch_down(event.position)
		elif on_shutter:   # 뗀 것은 단추도 받아야 해서 먹지 않는다
			_touch_up(event.position, event.canceled)
			on_shutter = false
	elif event is InputEventMouseMotion and on_shutter:
		_touch_move(event.position, event.relative)
		get_viewport().set_input_as_handled()


func _second_down(index: int, p: Vector2) -> void:
	if dex_ui.is_open():
		return
	if _near_shutter(p):
		_on_shutter()
	elif touch != Touch.FINDER and p.y < bag_zone_top():
		second_finger = index
		second_start = p
		second_ms = Time.get_ticks_msec()
		second_reach = 0.0
		_grab_finder(p)


## 셔터를 살짝 비껴 눌렀는지 (셔터 위는 단추가 받는다).
func _near_shutter(p: Vector2) -> bool:
	var r: Rect2 = capture_ui.shutter.get_rect()
	return r.grow(UiStyle.dp(NEAR_SHUTTER_DP, App.density())).has_point(p) and not r.has_point(p)


## 손가락이 닿았다: 뷰파인더 밖의 새를 눌렀으면 닿는 순간 그 새에 맞춘다. 끌면 움직인 만큼 따라온다.
func _grab_finder(p: Vector2) -> void:
	capture_ui.hide_hint()
	touch_bird = _bird_at(p)
	if touch_bird != null and not capture_ui.finder_hit(p):
		_point_at(p)


## 뷰파인더를 누른 곳으로 옮긴다. 새를 눌렀으면 그 새의 가운데에 맞춘다(손가락 끝은 별 '가운데'의 여유보다 굵다).
func _point_at(p: Vector2) -> void:
	var b := _tapped_bird(p)
	capture_ui.move_finder_to(p if b == null else to_screen(b.shot_rect().get_center()))
	finder_jumped = true


## 누른 새: 손가락이 닿을 때 거기 있던 새. 날아가는 새는 뗄 때 벌써 손가락을 벗어나 있어서, 다시 찾으면 누른 빈 곳으로 돌아가 버린다.
func _tapped_bird(p: Vector2) -> Bird:
	return touch_bird if is_instance_valid(touch_bird) else _bird_at(p)


## 화면의 그 자리에 있는 새. 조금 비껴 눌러도 된다. 없으면 null.
func _bird_at(p: Vector2) -> Bird:
	var best: Bird = null
	var best_d := UiStyle.dp(NEAR_BIRD_DP, App.density())
	for b in spawner.active_birds():
		var r := b.seen_rect()
		var at := Rect2(to_screen(r.position), r.size * camera.zoom.x)
		var d := p.distance_to(p.clamp(at.position, at.end))
		if d < best_d:
			best = b
			best_d = d
	return best


## 짧게 눌렀다 뗀 것인지. ms: 닿은 때, reach: 그동안 가장 멀리 움직인 거리 (화소).
func _was_tap(ms: int, reach: float) -> bool:
	return Time.get_ticks_msec() - ms <= TAP_MS and reach < UiStyle.dp(TAP_DP, App.density())


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_touch_down(event.position)
		else:
			_touch_up(event.position, event.canceled)
	elif event is InputEventMouseMotion and touch != Touch.NONE:
		_touch_move(event.position, event.relative)


func _touch_down(p: Vector2, late := false) -> void:
	touch_start = p
	touch_at = p
	touch_late = late
	late_tap = Vector2.INF
	touch_tool = ""
	touch_here = []
	touch_reach = 0.0
	touch_ms = Time.get_ticks_msec()
	touch_frame = Engine.get_process_frames()
	touch_bird = null
	touch_trail.assign([Vector3(0.0, p.x, p.y)])
	bino_slide = Vector2.ZERO
	if bag.is_open():
		touch_tool = bag.tool_at(p)
		if touch_tool != "":
			bag.press(touch_tool)
			touch = Touch.TOOL
			return
		touch = Touch.PENDING
		touch_here = bag.here.spot_at(p)
		if touch_here.size() > 1 and not late:   # 가방이 움직이는 동안 닿은 손가락은 목록의 무엇을 겨눈 것이 아니다
			bag.here.press(touch_here)
			touch = Touch.HERE
	elif bag.is_closed():
		if tool == CAMERA and capture_ui.print_hit(p):
			touch = Touch.PRINT
		elif tool == CAMERA and (p.y < bag_zone_top() or capture_ui.finder_hit(p)):
			touch = Touch.FINDER
			_grab_finder(p)
		else:
			touch = Touch.PENDING
			if tool == BINO:
				touch_bird = _bird_at(p)
	else:
		touch = Touch.WAIT


## 가방이 움직이는 동안 닿은 손가락을 받는다: 다 움직였으면 그때 닿은 것으로 친다.
func _catch_up() -> void:
	if not (bag.is_open() or bag.is_closed()):
		return
	if touch == Touch.WAIT:
		_touch_down(touch_at, true)
	elif late_tap != Vector2.INF:
		var p := late_tap
		_touch_down(p, true)
		_touch_up(p)


## 도구를 든 동안은 새가 있는 띠의 화면 양옆도 앱이 받는다. 그러지 않으면 가장자리의 새를 쫓다가 폰의 '뒤로'가 되어 도구가 들어간다.
func _claim_edges() -> void:
	var want: bool = tool != "" and bag.is_closed() and not dex_ui.is_open()
	if want != edges_ours:
		edges_ours = want
		App.claim_edges(capture_ui.play_band_px() if want else Vector2.ZERO)


## 도구를 들었을 때 가방을 여는 자리의 위끝 (화면 화소 y): 카메라는 단추 줄부터, 쌍안경은 닫힌 가방 윗단·화살표 둘레부터.
func bag_zone_top() -> float:
	if tool == CAMERA:
		return capture_ui.play_band_px().y
	return bag.hint_top_px() - UiStyle.dp(BAG_ZONE_DP, App.density())


func _touch_move(p: Vector2, rel: Vector2) -> void:
	var d := p - touch_start
	var far := d.length() > UiStyle.dp(DRAG_DP, App.density())
	touch_at = p
	touch_reach = maxf(touch_reach, d.length())
	touch_frame = Engine.get_process_frames()
	touch_trail.append(Vector3(Time.get_ticks_msec() - touch_ms, p.x, p.y))
	if touch_trail.size() > 32:
		touch_trail.pop_front()
	match touch:
		Touch.FINDER:
			capture_ui.move_finder_by(rel)
		Touch.PAN:
			bino_goal = Vector2.INF
			bino_aim = Binoculars.look(bino_aim, rel, bg_px * bino_zoom, view_rect())
		Touch.OPEN_DRAG:
			bag.drag_to(-d.y / view_px.y)
		Touch.CLOSE_DRAG:
			bag.drag_to(1.0 - d.y / view_px.y)
		Touch.PRINT:
			if far:   # 누른 것이 아니라 끈 것: 인화지 뒤의 장면을 겨눈다
				touch = Touch.FINDER
				_grab_finder(p)
		Touch.TOOL:
			if far:   # 도구에서 손가락이 벗어나면 누른 것을 무른다
				bag.release(false)
				touch = Touch.PENDING
				_touch_move(p, rel)
		Touch.PAGE:
			bag.here.pull(d.x)
		Touch.HERE:
			if far:
				bag.here.release()
				touch = Touch.PENDING
				_touch_move(p, rel)
		Touch.PENDING:
			if not far:
				return
			var vertical := absf(d.y) > absf(d.x)
			if on_shutter and (not vertical or d.y > -UiStyle.dp(SHUTTER_PULL_DP, App.density()) or second_finger >= 0):
				return
			if bag.is_closed():
				if vertical and d.y < 0.0 and (tool == "" or touch_start.y >= bag_zone_top()):
					touch = Touch.OPEN_DRAG
					collection.take_tip("bag")
					capture_ui.set_hidden(true)   # 뷰파인더와 셔터는 누를 수 없고, 밀기 첫 15% 동안 사라진다
					bag.begin_drag()
					bag.drag_to(-d.y / view_px.y)
				elif tool == BINO:
					touch = Touch.PAN
					bino_aim = Binoculars.look(bino_aim, d, bg_px * bino_zoom, view_rect())
				elif tool == CAMERA:
					touch = Touch.FINDER   # 단추 줄에서 옆으로 끌어도 뷰파인더가 손가락을 따라온다
					_grab_finder(p)
				else:
					touch = Touch.NONE
			elif bag.is_open():
				if vertical and d.y > 0.0:
					touch = Touch.CLOSE_DRAG
					bag.begin_drag()
					bag.drag_to(1.0 - d.y / view_px.y)
				elif not vertical and not touch_here.is_empty() and bag.here.has_pages() and not UiStyle.at_side(touch_start.x, view_px.x, App.density()):
					touch = Touch.PAGE   # 여러 쪽인 '지금 오는 새'를 옆으로 넘긴다
					bag.here.pull(d.x)
				else:
					touch = Touch.NONE


## 손을 뗄 때의 빠르기 (dp/초). 멈췄다가 떼면 0이다.
func _flick() -> Vector2:
	return Glide.speed(touch_trail, Time.get_ticks_msec() - touch_ms, get_process_delta_time(), Engine.get_process_frames() - touch_frame) / App.density()


## canceled: 폰이 손짓을 가져갔다(홈으로 가기 등). 가방은 밀기 전으로 돌아간다.
func _touch_up(p: Vector2, canceled := false) -> void:
	if (canceled or on_shutter) and touch in [Touch.FINDER, Touch.PRINT, Touch.PENDING]:   # 셔터는 누를 때 벌써 찍었다
		touch = Touch.NONE
	match touch:
		Touch.TOOL:
			bag.release(not canceled and bag.tool_at(p) == touch_tool)
		Touch.HERE:
			bag.here.release()
			if not canceled and bag.is_open():
				bag.here.choose(touch_here)
		Touch.PAGE:
			bag.here.let_go(p.x - touch_start.x, _flick().x, canceled or not bag.is_open())   # 끄는 중에 뒤로 가기로 가방이 닫혔으면 넘기지 않는다
		Touch.OPEN_DRAG:
			bag.end_drag(true, -INF if canceled else -_flick().y)
		Touch.CLOSE_DRAG:
			bag.end_drag(false, INF if canceled else -_flick().y)
		Touch.PAN:
			if not canceled and _flick().length() > Binoculars.GO_DP and Time.get_ticks_msec() - pinch_ms > 250:   # 휙 밀고 놓았다: 풍경이 그쪽으로 조금 더 간다
				bino_slide = -_flick() * App.density() / (bg_px * bino_zoom)
		Touch.FINDER:
			if _was_tap(touch_ms, touch_reach):
				_point_at(p)
		Touch.PRINT:
			_open_print()
		Touch.WAIT:
			if not canceled and _was_tap(touch_ms, touch_reach):
				late_tap = p
		Touch.PENDING:   # 짧게 눌렀다
			if bag.is_open():
				if p.y < bag.top_px() and touch_here.is_empty() and not touch_late:   # 여는 손짓을 되풀이한 것으로는 닫지 않는다
					bag.close()   # 위쪽 흐린 바닥을 누르면 닫힌다
			elif bag.is_closed() and tool == CAMERA:
				# 단추 줄: 셔터를 살짝 비껴 눌러도 찍고, 다른 빈 곳을 눌러도 겨눈 것이 흐트러지지 않는다
				if _near_shutter(p):
					_on_shutter()
			elif bag.is_closed() and tool == BINO:
				if bino_ready() and p.y < bag_zone_top() and _was_tap(touch_ms, touch_reach):   # 누른 새(빈 곳이면 그 자리)로 시야를 돌린다
					var b := _tapped_bird(p)
					bino_goal = Binoculars.clamp_aim(to_scene(p) if b == null else b.seen_rect().get_center(), view_rect())
			elif bag.is_closed() and tool == "" and bag_tip_left < BAG_TIP_AGAIN - 5.0:
				bag_tip_left = 0.0   # 아직 가방을 모르는 사람이 화면을 눌러 본다: 여는 법을 바로 알려 준다
				if not "bag" in collection.tips:
					here_label.leave()
	touch = Touch.NONE


func _process(delta: float) -> void:
	if not behind.is_empty() and splash_up:   # 첫 프레임이 지났다
		for c in behind:
			c.visible = true
		behind.clear()
	splash_up = true
	_catch_up()
	_claim_edges()
	_tick_clock()
	_tick_fps(delta)
	back_left = maxf(0.0, back_left - delta)
	day_left -= delta
	if day_left <= 0.0:
		_read_calendar()
	bino_t = minf(bino_t + delta, Binoculars.RAISE_SEC)
	var was_zoom := float(bino_state["zoom"])
	if pinch.is_empty() and bino_zoom != bino_step:   # 벌리기를 마쳤거나 단추를 눌렀다: 그 배율까지 매끄럽게
		var at := bino_aim + (zoom_p - view_px * 0.5) / (bg_px * bino_zoom)
		bino_zoom = move_toward(bino_zoom, bino_step, Binoculars.ZOOM_RATE * delta)
		bino_aim = Binoculars.aim_for(at, zoom_p, view_px, bg_px * bino_zoom, view_rect())
	bino_state = Binoculars.raise_state(bino_t, bino_up, bino_zoom)
	if was_zoom == 1.0 and float(bino_state["zoom"]) > 1.0:
		bino_aim = cam_base if bino_from == Vector2.INF else bino_from   # 2배로 바뀌는 순간: 가운데 그대로 (카메라로 보던 곳이 있으면 거기)
	bino_amount = float(bino_state["alpha"]) * bag.ui_alpha()
	if bino_goal != Vector2.INF:
		bino_aim = bino_goal if bino_aim.distance_to(bino_goal) < 0.2 else bino_aim.lerp(bino_goal, 1.0 - exp(-BINO_TURN * delta))
		if bino_aim == bino_goal or not bino_ready():
			bino_goal = Vector2.INF
	if bino_slide != Vector2.ZERO:
		var way := bino_slide.normalized()
		var v := bino_slide.length()
		bino_aim = Binoculars.clamp_aim(bino_aim + way * Glide.travel(v, delta, Binoculars.SLOW), view_rect())
		v = Glide.slowed(v, delta, Binoculars.SLOW)
		bino_slide = way * v if v > Binoculars.REST and bino_ready() else Vector2.ZERO
	_place_camera()
	_apply_time()
	bino_ui.set_frame(float(bino_state["scale"]), bino_amount)
	bino_ui.set_shown(bino_ready(), bag.ui_alpha())
	line_light = move_toward(line_light, float(TimeOfDay.is_dark(sky_hour)), delta / LINE_SEC)
	bag.set_dark_band(maxf(bino_amount, line_light))
	capture_ui.set_line(line_light)
	if bag.is_open() and not bag.is_settling():
		dex_ui.warm()
		_want_ads()
	if ads_left > 0.0 and not is_instance_valid(splash):
		ads_left -= delta
		if ads_left <= 0.0:
			_want_ads()
	_tick_camera(delta)
	_tick_binoculars(delta)
	_point_out()
	_tick_bag_tip(delta)
	_tell_month()
	_mark_birds()
	_tell_unsaved()
	bino_ui.place_ring(view_px * 0.5, bino_ring, line_light)
	bino_ui.place_world(to_screen(Vector2.ZERO), to_screen(Vector2(scene_cells.x, 0.0)).x)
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
		if App.args.has("dex_y") and capture_left == 20:   # 도감 목록의 아래쪽
			dex_ui.scroll.scroll_vertical = int(App.args["dex_y"]) * dex_ui.u
		if capture_left == 0:
			_capture()


## 켜 두고 새를 기다리는 게임이라, 새가 가만히 앉아 있거나 아무도 없고 손도 안 대는 동안에는 덜 그려서 배터리를 아낀다.
## 무엇이 움직이거나 손을 대면 그 프레임에 바로 제 빠르기로 돌아온다. 여기에 빠뜨린 움직임이 있어도 조금 덜 매끄러울 뿐이다.
func _tick_fps(delta: float) -> void:
	var moving: bool = App.untouched() < CALM_AFTER or is_instance_valid(splash) or notice.busy or here_label.busy or (bag.is_busy() and not bag.is_open()) \
			or is_instance_valid(dex_ui.unveil)
	if tool != "":   # 겨눈 새가 있거나, 인화지나 이름표가 떠 있다
		moving = moving or is_instance_valid(focus_bird) or is_instance_valid(bino_target) \
				or not capture_ui.print_card.info.is_empty() or not bino_ui.tag.info.is_empty()
	if not dex_ui.is_open() and not settings_ui.is_open():   # 도감과 설정은 공원을 다 가린다
		moving = moving or drift.is_processing() or spawner.active_birds().any(func(b: Bird) -> bool: return b.is_moving())
	calm_left = STILL_AFTER if moving else calm_left - delta
	Engine.max_fps = full_fps if calm_left > 0.0 else CALM_FPS


## 도감에 띄울 배너를 받아 둔다: 공원이 열리고 조금 뒤와, 가방을 열어 둔 동안. 받아 두지 않으면 도감을 펼칠 때 띠가 없다(dex_ui.ad_on).
func _want_ads() -> void:
	if ads.wanted(collection.found_count()) and view_px.y >= AdBand.ROOM_DP * App.density():
		ads.want_banner(view_px)


## 손에 든 것 없이 공원을 그대로 보는 중인지.
func plain_view() -> bool:
	return tool == "" and splash_up and not is_instance_valid(splash) and bag.is_closed() and not dex_ui.is_open() and not settings_ui.is_open()


## 가방을 한 번도 안 연 사람에게 여는 법을 알려 준다. 가방을 열면 다시 나오지 않는다. 가방을 벌써 아는 사람에게는
## 가방 위에 '지금 오는 새'가 생겼다고 한 번 알리고, 그것도 아는 사람에게는 다음에 켤 때부터 한 번에 하나씩 다른 장소에도 갈 수 있다고 알린다(Places.TIPS).
## 모두 공원 이름표가 걷힌 뒤에 나온다.
func _tick_bag_tip(delta: float) -> void:
	if not plain_view():
		return
	if "bag" in collection.tips:
		if here_label.done() and bag.here.has_room():
			notice.tip("here")
			var before := "here"
			for p: String in Places.TIPS:
				if before in knew and p in Places.open():
					notice.tip(Places.TIPS[p])
				before = Places.TIPS[p]
		return
	bag_tip_left -= delta
	if bag_tip_left <= 0.0 and here_label.done():
		bag_tip_left = BAG_TIP_AGAIN
		notice.tip("bag", 5.0)


## 달이 바뀐 뒤 처음 공원을 본다: 새로 오거나, 자주 보이거나, 드물어진 새를 한 줄로 알린다. 화면 캡처에는 나오지 않는다.
func _tell_month() -> void:
	if collection.month == month or not plain_view() or not here_label.done():
		return
	var s := Texts.month_change(Here.change(db.list, collection.month, month), month, collection) if collection.month > 0 and not App.args.has("capture") else ""
	collection.month = month
	collection.later = true
	if s != "":
		notice.say(s)


## 새 머리 위 표시: 도감에 없는 모습이면 반짝임(카메라를 들었을 때만). 처음 놀랐을 때는 안내도 띄운다.
func _mark_birds() -> void:
	var c := PixelArt.line_color(line_light)
	var alert := false
	var fled := ""
	for b in spawner.active_birds():
		b.mark_color = c
		b.glint = tool == CAMERA and not collection.has_slot(b.sp["id"], b.slot())
		alert = alert or b.is_alert()
		if b.fled:
			fled = "dive" if b.state == Bird.State.DIVING else "flush"
	if tool != CAMERA:
		return
	if fled != "":
		notice.drop_tip("alert")   # 가만히 있으라기에는 늦었다
		notice.tip(fled, Notice.STAY, true)
	elif alert:
		notice.tip("alert", Notice.STAY, true)


## 쌍안경을 다 들어 2배 시야가 된 뒤인지 (고리·이름표를 보이고 새를 알아볼 수 있다).
func bino_ready() -> bool:
	return tool == BINO and bino_up and bino_t >= Binoculars.RAISE_SEC


## 쌍안경: 겨눈 곳(고리)에 새를 두면 고리가 12시부터 1초 동안 차고, 다 차면 알아본다(관찰, 이름표).
## 다 차기 전에 새가 벗어나면 0.15초 동안 빠지고, 0.25초 안에 돌아오면 이어서 찬다(배치값 '고리').
## 알아본 새는 이번에 머무는 동안 다시 세지 않고, 고리 안에 있는 동안 고리를 다 찬 채로 두고 이름표를 띄운다.
## 고리 안의 새는 겨눈 점을 덮고 있는 동안 그대로다(물에 뜬 새는 가운데에서 조금씩 벗어난다). 알아본 뒤에는 나란히 앉은 새 가운데 가까운 쪽으로 바뀐다.
func _tick_binoculars(delta: float) -> void:
	if not bino_ready() or not bag.is_closed():
		_lose_target()
		bino_ring = 0.0
		bino_ui.set_aimed(false)
		return
	var birds := spawner.active_birds()
	var rects := []
	for b in birds:
		rects.append(b.seen_rect())
	var i := Binoculars.pick_centered(bino_aim, rects)
	var now := birds.find(bino_target) if is_instance_valid(bino_target) else -1
	if now >= 0 and i != now and Binoculars.covers(bino_aim, rects[now]):
		var both_sit := not birds[now].is_flying() and not birds[i].is_flying()
		if not both_sit or not birds[now].has_meta("seen"):   # 겨눈 새 앞을 다른 새가 지나가도 고리와 이름표는 그 새의 것이다
			i = now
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
		_watch(target)
	else:
		bino_ui.set_aimed(false)
		bino_hold += delta
		bino_ring = clampf(bino_hold / Binoculars.HOLD_SEC, 0.0, 1.0)
		if bino_hold >= Binoculars.HOLD_SEC:
			_identify(target)


## 이름표는 고리가 벗어나도 사라질 때까지 그 이름의 새 위에 있다. 벗어난 새가 날아가면 쫓아가지 않고 그 자리에 둔다.
## 처음 알아본 새의 구별할 곳은 화살표로 짚는다. 이름표의 작은 줄에 구별 포인트가 떠 있고 새가 앉거나 헤엄치는 그림인 동안만이다.
func _point_out() -> void:
	var b := bino_named if is_instance_valid(bino_named) else null
	if b != null and (b == bino_target or not b.is_flying()):
		var r := b.seen_rect()
		bino_ui.place_tag(to_screen(Vector2(r.get_center().x, r.position.y)))
	var on: bool = b != null and b.has_meta("first_seen") and bino_ui.has_tag() and bino_line == Texts.mark(b.sp)
	bino_ui.place_arrows(b.points().map(func(p: Array) -> Array: return [to_screen(p[0]), p[1]]) if on else [])


## 알아본 새를 계속 지켜본다: 이름표의 작은 줄에 하는 행동이나 구별 포인트를 적고, 처음 본 행동은 도감에 이름을 남긴다.
## 새 소식은 새가 행동하는 중이어도 읽을 동안 그대로 둔다. 그사이에 처음 본 행동은 바로 남기고, 글과 소리는 그 뒤에 낸다(벌써 그쳤어도).
func _watch(b: Bird) -> void:
	var id: String = b.sp["id"]
	var line := Texts.mark(b.sp)
	if not b.act.is_empty():
		line = Texts.slot_name(b.sp, b.act["slot"])
		if collection.watch(id, b.act["id"], Collection.today(), TimeOfDay.phase(sky_hour)):
			collection.save()
			b.set_meta("fresh_act", b.act["id"])
			b.set_meta("untold", b.act["slot"])
		if b.get_meta("fresh_act", "") == b.act["id"]:
			line = Texts.fmt("new_act", line)
	if bino_ui.has_tag() and bino_ui.tag_age() < READ_SEC and (b.act.is_empty() or b == bino_named and bino_news):
		return
	var news := b.has_meta("untold")
	if news:
		line = Texts.fmt("new_act", Texts.slot_name(b.sp, b.get_meta("untold")))
		b.remove_meta("untold")
		sound.play("sfx_binoculars_id")
	if not bino_ui.has_tag() or b != bino_named:
		bino_named = b
		bino_line = line
		bino_news = news
		bino_ui.show_tag(b.sp, line, _have_stamps(id), -1)
	elif line != bino_line:
		bino_line = line
		bino_news = news
		bino_ui.swap_tag(b.sp, line, _have_stamps(id))


func _have_stamps(id: String) -> Array:
	var out := []
	if collection.has_seen(id):
		out.append(PixelArt.stamp("seen"))
	if collection.has_photo(id):
		out.append(PixelArt.stamp("photo"))
	return out


func _identify(b: Bird) -> void:
	var res := collection.see(b.sp["id"], Collection.today(), TimeOfDay.phase(sky_hour))
	collection.save()
	b.set_meta("seen", true)
	if res["stamp"]:
		b.set_meta("first_seen", true)
	bino_named = b
	bino_ring = 1.0
	if res["complete"]:
		sound.play("jingle_page", TagView.IN_SEC)   # 이름표가 닿을 때
	else:
		sound.play("sfx_binoculars_id")
	_check_stickers()
	var row := _shot_row(b.sp, res, "seen")
	bino_news = row["small"] != ""
	if not bino_news:   # 이미 아는 새: 지금 이 새가 많이 보이는 까닭
		var now := TimeOfDay.phase(sky_hour)
		row["small"] = Texts.here_mark(Here.mark(b.sp, month, now, place), month, now)
	bino_line = row["small"]
	bino_ui.show_tag(b.sp, row["small"], row["stamps"], row["new"])
	bino_ui.hide_hint()


func _lose_target() -> void:
	bino_target = null
	bino_hold = 0.0


## 화면 캡처용(--aim): 앉아 있는 새 하나를 쌍안경으로 겨누고 바로 알아보게 한다.
func _aim_binoculars() -> void:
	for b in spawner.active_birds():
		if b.state == Bird.State.PERCHED:
			bino_aim = b.seen_rect().get_center()
			bino_hold = Binoculars.HOLD_SEC
			bino_ring = 1.0
			bino_target = b
			break


## 화면 캡처용(--shoot): 앉아 있는 새 하나에 뷰파인더를 맞추고 셔터를 누른다.
func _aim_and_shoot() -> void:
	var birds := spawner.active_birds()
	birds.sort_custom(func(a: Bird, b: Bird) -> bool: return int(a.is_flying()) < int(b.is_flying()))   # 앉은 새부터
	if not birds.is_empty():
		capture_ui.move_finder_to((birds[0].seen_rect().get_center() - view_rect().position) * bg_px)
		focus_bird = birds[0]
		focused = true
	_on_shutter()


func _capture() -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(String(App.args["capture"]))
	App.quit()
