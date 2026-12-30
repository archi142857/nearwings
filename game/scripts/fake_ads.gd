class_name FakeAds
extends Ads
## 자체 시험과 화면 캡처에서 진짜 광고를 대신한다(--ads). 인터넷을 쓰지 않는다.
##   --ads=<높이 dp>    배너의 높이 (기본 60). 배너는 흰 네모이고, 진짜처럼 게임 화면 위에 따로 얹힌다
##   --ads_fail=<banner,reward,show>  그것은 못 받거나 못 띄우는 것으로 친다

const LOAD_SEC := 0.2
const WATCH_SEC := 0.4

var load_sec := LOAD_SEC     # 받는 데 걸리는 시간

var over: CanvasLayer        # 폰이 게임 위에 얹는 창 흉내
var box: ColorRect
var full: ColorRect
var fails: PackedStringArray
var calls: Array[String] = []   # 부른 차례 (시험용)
var skip := false            # 다음 광고는 끝까지 안 보고 닫는다
var quiet := 0.0             # 켤 때 손을 뗀 지 지난 시간 (시험용)
var hold := false            # 시험이 보는 동안 광고를 닫지 않는다 (컴퓨터가 바쁘면 장면 몇 개 사이에 광고가 끝나 버린다)


func _ready() -> void:
	fails = String(App.args.get("ads_fail", "")).split(",", false)
	over = CanvasLayer.new()
	over.layer = 100
	add_child(over)
	box = ColorRect.new()
	box.color = Color.WHITE
	box.visible = false
	over.add_child(box)
	full = ColorRect.new()
	full.color = Color("202020")
	full.set_anchors_preset(Control.PRESET_FULL_RECT)
	full.visible = false
	over.add_child(full)


func has_sdk() -> bool:
	return true


## 화면 캡처용: 기다리지 않고 둘 다 받은 것으로 한다.
func fill(view: Vector2) -> void:
	started = true
	live = true
	banner_view = view
	banner = LOADING
	reward = LOADING
	_on_banner(true, not "banner" in fails)
	_on_reward(true, not "reward" in fails)


func _later(sec: float, then: Callable) -> void:
	calls.append(then.get_method())
	await get_tree().create_timer(sec).timeout
	then.call()


func _sdk_start() -> void:
	quiet = App.untouched()
	calls.append("start")
	_later(load_sec, _on_live)


func _sdk_rules() -> void:
	calls.append("rules")


func _sdk_load_banner() -> void:
	calls.append("banner")
	_later(load_sec, _on_banner.bind(true, not "banner" in fails))


func _sdk_banner_size() -> Vector2:
	var dp := float(App.args.get("ads", "1"))
	return Vector2(minf(banner_view.x, WIDE_DP * App.density()), roundf((dp if dp > 1.0 else 60.0) * App.density()))


func _sdk_show_banner() -> void:
	box.visible = banner_shown


func _sdk_place_banner(dp: Vector2i) -> void:
	box.position = (Vector2(dp) * App.density()).floor()
	box.size = banner_px


func _sdk_drop_banner() -> void:
	calls.append("drop_banner")
	box.visible = false


func _sdk_load_reward() -> void:
	calls.append("reward")
	_later(load_sec, _on_reward.bind(true, not "reward" in fails))


func _sdk_show_reward() -> void:
	calls.append("show")
	if "show" in fails:
		_later(0.0, _on_over.bind(true, false))
		return
	full.visible = true
	await get_tree().create_timer(WATCH_SEC).timeout
	while hold:
		await get_tree().process_frame
	if not skip:
		_on_earned(true)
	await get_tree().create_timer(LOAD_SEC).timeout
	full.visible = false
	_on_over(true, true)


func _sdk_drop_reward() -> void:
	pass
