extends Node
## 앱 전체 상태 (자동 로드 'App'): 실행 인자, 기기 정보, 사용자 설정(pref)과 진동(buzz), 시험용 설정, 방향 고정.
##
## 실행 인자는 `--` 뒤에 붙인다. 예: godot --path game -- --density=2.625 --capture=shot.png
##   --capture=<png>  화면을 찍고 끝낸다 (--frames=<n> 프레임 뒤, 기본 40)
##   --density=<x>    1dp가 몇 화소인지 (데스크톱에서 폰 흉내)
##   --safe=<위>,<아래>  노치와 홈 막대 자리 (dp, 데스크톱에서 폰 흉내. 아이폰 16은 59,34)
##   --seed=<n>       새 움직임을 매번 같게
##   --prewarm        새를 처음부터 앉혀 둔다
##   --set=<portrait|square|landscape>  배경 벌을 정해 쓴다 (기본은 화면 비율에 가장 가까운 벌)
##   --place=<urban_river_park|mountain_forest|farmland|tidal_flat|sea>  그 장소에서 시작한다 (기본은 마지막에 간 곳)
##   --month=<1~12>   그 달로 친다 (계절, 오는 새, 해 뜨고 지는 때). --day=<1~31>, --drift=<petal|fluff|leaf|snow|none>은 흩날리는 것
##   --lens=<0~2>     카메라 렌즈를 정해 시작한다
##   --act=<행동>     --prewarm으로 앉혀 둔 새가 그 행동을 하게 한다 (화면 캡처용)
##   --hour=<0~24>    색표의 그 시각에 멈춘다 (화면 캡처·시험용. 5.75가 해 뜰 때, 18.5가 해 질 때다. 게임 시간은 기기 시계다)
##   --tool=<camera|binoculars>  도구를 들고 시작한다 (뷰파인더·셔터가 나온 화면)
##   --look=<x>,<y>   쌍안경을 들고 시작할 때 겨눌 곳 (겨눌 수 있는 범위의 0~1, 화면 캡처용. 0,0이 왼쪽 위)
##   --bag=<0~1>      가방 메뉴를 그만큼 연 채로 멈춘다 (화면 캡처용, 1 = 다 열림)
##   --sound=<0|1>    소리(음악, 환경음, 효과음)를 켜고 끈다 (기본 켬)
##   --lang=<ko|en>   기기 언어를 이것으로 친다. 설정에서 고른 언어가 있으면 그것을 쓴다
##   --birds=<종,…> --pass=<종,…>  --prewarm에서 이 종들만 앉혀 두고, 지나가게 한다 (화면 캡처용)
##   --at=<초>        --capture를 프레임 대신 게임 시간으로 찍는다. --shoot_at=<초>(셔터), --aim_at=<초>(쌍안경 겨누기)도 이 시간
##   --dex --detail=<종> --plate  도감, 그 종의 도감 쪽, 그 쪽에 붙인 수채 도판을 연 채로 시작한다
##   --settings       설정 화면을 연 채로 시작한다 (--settings=credits면 출처와 라이선스, howto면 하는 법)
##   --ads=<높이>     가짜 광고를 띄운다 (배너 높이 dp, 안 적으면 60). --ads_fail=<banner,reward,show>는 못 받거나 못 띄우는 것 (fake_ads.gd)
##   --peeked=<종,…>  광고를 보고 색을 미리 본 것으로 쳐 둔다 (화면 캡처용)
##   --prefs=<이름:값,…>  사용자 설정을 이 값으로 시작한다. 예: --prefs=music:0.5,haptics:false,language:en (저장하지 않는다)
##   --bg_ratio=<r> --smooth=<0|1> --snap=<0|1> --ui=<0|1>(1이면 fps와 시험용 설정 버튼을 보인다. 기본은 숨김)

signal settings_changed
signal pref_changed(key: String)

var args := {}
var rng := RandomNumberGenerator.new()
var settings := {
	"bg_ratio": 1.25,       # 배경 칸이 새 칸의 몇 배인지 (결정 기록: 1.25)
	"smooth_edges": true,   # 정수가 아닌 배율에서 칸 경계만 1화소 안에서 섞기
	"snap_motion": false,   # 새와 화면을 칸 단위로 끊어 움직이기 (비교용)
	"sound": true,          # 음악, 환경음, 효과음 (M6부터 소리를 넣는다, 결정 기록 2026-10-23)
}
var prefs := Prefs.new()   # 사용자가 설정 화면에서 고른 값
var buzzed := {}           # 진동 종류 → 부른 횟수 (자체 시험용)

## 진동마다 켜는 시간(밀리초). 여럿이면 사이를 BUZZ_GAP초 띄운다.
const BUZZ := {"focus": [10], "star": [14], "shot": [20], "stamp": [32], "flush": [24, 24]}
const BUZZ_GAP := 0.09
const REST_SEC := 600.0    # 이만큼 손을 안 대면 폰이 화면을 끄게 둔다

var rest_left := REST_SEC


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("seed"):
		rng.seed = int(args["seed"])
	else:
		rng.randomize()
	if args.has("safe"):
		var edge := String(args["safe"]).split_floats(",")
		UiStyle.desk_insets = Vector4(0.0, edge[0], 0.0, edge[1]) * density()
	if args.has("bg_ratio"):
		settings["bg_ratio"] = float(args["bg_ratio"])
	if args.has("smooth"):
		settings["smooth_edges"] = args["smooth"] != "0"
	if args.has("snap"):
		settings["snap_motion"] = args["snap"] != "0"
	if args.has("sound"):
		settings["sound"] = args["sound"] != "0"
	if args.has("save"):   # 시험: 설정도 그 도감 기록 옆에 둔다
		prefs.path = String(args["save"]).get_basename() + "_prefs.json"
	if not (args.has("fresh") or args.has("capture")):   # 시험과 화면 캡처는 처음 값으로 시작한다
		prefs.load_file()
	for kv in String(args.get("prefs", "")).split(",", false):
		var key := kv.get_slice(":", 0)
		prefs.put(key, kv.get_slice(":", 1) if Prefs.DEFAULTS[key] is String else str_to_var(kv.get_slice(":", 1)))
	Texts.choose(pref("language"))
	if args.has("ui") or args.has("panel"):
		prefs.put("debug", args.get("ui", "1") != "0")
	get_tree().root.size_changed.connect(_fit_window)
	_fit_window()
	if not OS.has_feature("mobile"):
		get_tree().auto_accept_quit = false   # 데스크톱 창 닫기도 quit()으로 (소리를 먼저 멈춘다)


## 화면을 켜 두는 것(project.godot의 keep_screen_on)은 보고 있는 동안만이다. 켜 둔 채 자리를 뜨면 배터리가 닳는다.
func _process(delta: float) -> void:
	if rest_left > 0.0:
		rest_left -= delta
		if rest_left <= 0.0:
			DisplayServer.screen_set_keep_on(false)


func _input(_event: InputEvent) -> void:
	stay_awake()


func stay_awake() -> void:
	if rest_left <= 0.0:
		DisplayServer.screen_set_keep_on(true)
	rest_left = REST_SEC


## 마지막으로 손을 댄 뒤로 지난 시간 (초, REST_SEC까지 센다).
func untouched() -> float:
	return REST_SEC - maxf(rest_left, 0.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED:
		stay_awake()
		make_room_for_bars()
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not OS.has_feature("mobile"):
		quit()
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		PhotoStore.finish()   # 뒤로 물러난 앱은 언제든 꺼질 수 있다
	elif what == NOTIFICATION_APPLICATION_RESUMED and pref("language") == "":   # 그사이 폰 언어를 바꿨을 수 있다
		var was := Texts.current()
		Texts.choose("")
		if Texts.current() != was:
			pref_changed.emit("language")


func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	settings_changed.emit()


## 사용자 설정(Prefs.DEFAULTS의 이름): music·ambience·sfx(0~1), haptics, debug.
func pref(key: String) -> Variant:
	return prefs.values[key]


func set_pref(key: String, value: Variant) -> void:
	if prefs.put(key, value):
		prefs.save()
		if key == "language":
			Texts.choose(value)
		pref_changed.emit(key)


## 짧은 진동: focus(초점), star(별), shot(셔터), stamp(도장), flush(새가 놀라 날아감). 설정에서 껐거나 폰이 아니면 하지 않는다.
func buzz(kind: String) -> void:
	if not pref("haptics"):
		return
	buzzed[kind] = int(buzzed.get(kind, 0)) + 1
	var pulses: Array = BUZZ[kind]
	if not OS.has_feature("mobile"):
		return
	for i in pulses.size():
		if i > 0:
			await get_tree().create_timer(BUZZ_GAP).timeout
		Input.vibrate_handheld(pulses[i])


## 화면 양옆에서 시작한 손짓도 앱이 받게 한다: band는 그 띠의 위와 아래 (화면 화소), ZERO면 다시 폰의 '뒤로' 손짓이다. (안드로이드 10 이상)
func claim_edges(band: Vector2) -> void:
	if not Engine.has_singleton("AndroidRuntime") or JavaClassWrapper.wrap("android.os.Build$VERSION").SDK_INT < 29:
		return
	var runtime = Engine.get_singleton("AndroidRuntime")
	var activity = runtime.getActivity()
	var view = activity.getWindow().getDecorView()
	var rects = JavaClassWrapper.wrap("java.util.ArrayList").ArrayList()
	if band != Vector2.ZERO:
		rects.add(JavaClassWrapper.wrap("android.graphics.Rect").Rect(0, int(band.x), int(get_tree().root.size.x), int(band.y)))
	activity.runOnUiThread(runtime.createRunnableFromGodotCallable(func() -> void: view.setSystemGestureExclusionRects(rects)))


## 앱을 끝낸다. 소리를 먼저 멈추고 오디오 서버가 재생을 치울 틈(0.1초)을 준 뒤 끝낸다.
## 그냥 끝내면 오디오 서버가 아직 잡고 있는 재생 때문에 '자원이 남았다(resources still in use)' 알림이 뜬다.
func quit(code := 0) -> void:
	PhotoStore.finish()
	get_tree().call_group("sound_players", "stop_now")
	await get_tree().create_timer(0.1).timeout
	get_tree().quit(code)


## 1dp가 몇 화소인지.
func density() -> float:
	if args.has("density"):
		return float(args["density"])
	if OS.has_feature("android"):
		var dpi := DisplayServer.screen_get_dpi()   # 안드로이드는 densityDpi (160 = 1dp당 1화소)
		if dpi > 0:
			return clampf(dpi / 160.0, 1.0, 6.0)
	if OS.has_feature("mobile"):
		var s := DisplayServer.screen_get_scale()
		if s > 1.0:
			return s
		return maxf(1.0, DisplayServer.screen_get_dpi() / 160.0)
	return 1.0


func _fit_window() -> void:
	apply_orientation_policy()
	make_room_for_bars()


## 화면을 나눠 쓰는 동안에는 폰이 시계 줄과 뒤로 단추 줄을 늘 꺼내 둔다. 전체 화면인 채로는 그 줄이 우리 화면에 겹치므로 그동안만
## 전체 화면을 푼다. 그러면 엔진이 그 줄을 비켜 그리고, 비운 자리는 도감과 설정의 위 띠와 같은 색이다. (안드로이드)
func make_room_for_bars() -> void:
	if not Engine.has_singleton("AndroidRuntime"):
		return
	var runtime = Engine.get_singleton("AndroidRuntime")
	var activity = runtime.getActivity()
	var split: bool = activity.isInMultiWindowMode()
	if split != (DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN):
		return
	DisplayServer.window_set_color(PixelArt.COL["paper_lo"])
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED if split else DisplayServer.WINDOW_MODE_FULLSCREEN)
	# 엔진은 폰이 여백을 알려 줄 때만 자리를 비우는데, 이미 나뉜 창에는 다시 알려 주지 않을 때가 있어서 알려 달라고 한다
	var view = activity.getWindow().getDecorView()
	activity.runOnUiThread(runtime.createRunnableFromGodotCallable(func() -> void: view.requestApplyInsets()))


## 폰 크기 화면은 세로로 고정하고, 큰 화면(폴더블 펼침, 태블릿)은 모든 방향을 허용한다.
## 매니페스트로 고정하면 게임으로 분류한 앱은 펼친 폴더블에서도 세로로 묶이므로 실행 중에 정한다.
func apply_orientation_policy() -> void:
	if not OS.has_feature("mobile"):
		return
	var screen := Vector2(DisplayServer.screen_get_size())
	var want := DisplayServer.SCREEN_PORTRAIT if Layout.is_phone_sized(screen, density()) else DisplayServer.SCREEN_SENSOR
	if DisplayServer.screen_get_orientation() != want:
		DisplayServer.screen_set_orientation(want)


func is_phone_now() -> bool:
	var size := Vector2(DisplayServer.screen_get_size()) if OS.has_feature("mobile") else Vector2(get_tree().root.size)
	return Layout.is_phone_sized(size, density())
