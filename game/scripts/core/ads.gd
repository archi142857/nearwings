class_name Ads
extends Node
## 도감의 광고 둘: 맨 아래 띠의 배너와, 단서 쪽 단추로 보는 보상형 광고. 구글 AdMob을 Poing Studios의 플러그인으로 부른다(tools/setup_gradle.sh).
## 플러그인이 없는 곳(PC, tools/build_apk.sh의 판)이나 인터넷이 없을 때는 광고가 없고, 도감은 광고가 없던 때와 같다.
## 새를 다섯 종 찾은 뒤에야 켠다(FOUND_MIN). 그 전에는 구글로 나가는 것이 없다.
## 맞춤 광고(npa)와 first-party ID(앱에서 모은 것을 광고에 쓰는 기능)를 끄고, 모두 볼 수 있는 등급(G)만 받는다.
## 배너를 언제 보일지는 도감(ui/dex_ui.gd)이, 띠의 모양은 ui/ad_band.gd가 정한다. 시험과 화면 캡처는 FakeAds를 쓴다(--ads).

signal reward_changed      # 보상형 광고를 볼 수 있게 되었거나 아니게 되었다
signal reward_earned       # 끝까지 봤다. 광고는 아직 떠 있다
signal reward_closed       # 보상형 광고를 닫았다 (끝까지 안 봤어도)
signal reward_failed       # 보여 달라고 했는데 띄우지 못했다

enum { NONE, LOADING, READY, SHOWING }

const FOUND_MIN := 5
const RETRY_SEC := 30.0    # 못 받았으면 이만큼 지난 뒤에야 다시 부른다
const KEEP_SEC := 3300.0   # 받아 둔 보상형 광고는 한 시간이 지나면 못 쓴다
const LATE_SEC := 0.3
const QUIET_SEC := 2.0     # 켜는 동안 1초쯤 덜 매끄러울 수 있어서, 손을 뗀 지 이만큼 지난 뒤에 켠다
const WIDE_DP := 1200      # 이보다 넓은 배너는 SDK가 부르지도 않고 거절한다. 더 넓은 화면(가로로 든 큰 태블릿)에서는 이 폭으로 받아 가운데에 놓는다
const TEST_UNITS := {      # 구글이 시험하라고 내어 준 번호 (developers.google.com/admob/android/test-ads, 아이폰은 ios). 눌러도 되고 돈이 오가지 않는다
	"Android": {"banner": "ca-app-pub-3940256099942544/9214589741", "reward": "ca-app-pub-3940256099942544/5224354917"},
	"iOS": {"banner": "ca-app-pub-3940256099942544/2435281174", "reward": "ca-app-pub-3940256099942544/1712485313"},
}
const AGENT := "Godot-PoingStudios-v5.1.0"   # 플러그인이 제 스크립트에서 보내는 이름 그대로

var started := false       # 켜 달라고 했다
var live := false          # 다 켜졌다
var banner := NONE
var banner_px := Vector2.ZERO   # 받은 배너의 크기 (화소)
var banner_view := Vector2.ZERO # 어느 화면에 맞춘 배너인지
var banner_shown := false
var banner_tried := -INF   # 마지막으로 부른 때
var reward := NONE
var reward_wished := false      # 다 켜지기 전에 받아 달라고 했다
var reward_tried := -INF
var reward_got := 0.0      # 받은 때
var earned := false        # 떠 있는 광고를 끝까지 봤다
var away := false          # 광고가 떠서 게임 화면이 멈췄다 (안드로이드)

var core: Object           # 플러그인의 부분들
var sizes: Object
var views: Object
var rewards: Object
var view_id := -1
var reward_id := -1


func _ready() -> void:
	core = _part("PoingGodotAdMob")
	sizes = _part("PoingGodotAdMobAdSize")
	views = _part("PoingGodotAdMobAdView")
	rewards = _part("PoingGodotAdMobRewardedAd")
	if not has_sdk():
		return
	core.connect("on_initialization_complete", func(_status: Dictionary) -> void: _on_live(), CONNECT_DEFERRED)
	views.connect("on_ad_loaded", func(id: int) -> void: _on_banner(id == view_id, true), CONNECT_DEFERRED)
	views.connect("on_ad_failed_to_load", func(id: int, error: Dictionary) -> void: _note("배너", error); _on_banner(id == view_id, false), CONNECT_DEFERRED)
	rewards.connect("on_rewarded_ad_loaded", func(id: int) -> void: _on_reward(id == reward_id, true), CONNECT_DEFERRED)
	rewards.connect("on_rewarded_ad_failed_to_load", func(id: int, error: Dictionary) -> void: _note("보상형", error); _on_reward(id == reward_id, false), CONNECT_DEFERRED)
	rewards.connect("on_rewarded_ad_user_earned_reward", func(id: int, _item: Dictionary) -> void: _on_earned(id == reward_id), CONNECT_DEFERRED)
	rewards.connect("on_rewarded_ad_dismissed_full_screen_content", func(id: int) -> void: _on_over(id == reward_id, true), CONNECT_DEFERRED)
	rewards.connect("on_rewarded_ad_failed_to_show_full_screen_content", func(id: int, error: Dictionary) -> void: _note("띄우기", error); _on_over(id == reward_id, false), CONNECT_DEFERRED)


static func _part(name: String) -> Object:
	return Engine.get_singleton(name) if Engine.has_singleton(name) else null


## 못 받은 까닭을 기기의 기록(logcat)에만 남긴다.
static func _note(what: String, error: Dictionary) -> void:
	print("광고 %s: %s %s" % [what, error.get("code", ""), error.get("message", error)])


## 이 판에 광고가 들어 있는지.
func has_sdk() -> bool:
	return core != null and sizes != null and views != null and rewards != null


## 이만큼 찾은 사람에게 광고를 보이는지.
func wanted(found: int) -> bool:
	return has_sdk() and found >= FOUND_MIN


# ---- 배너 ----

## 이 화면 폭에 맞는 배너를 받아 둔다. 이미 있거나 부르는 중이거나, 방금 못 받았으면 그대로 둔다.
func want_banner(view: Vector2) -> void:
	if banner_view == view and (banner != NONE or not _due(banner_tried)):
		return
	_drop_banner()
	banner_view = view
	if _start():
		_load_banner()


## 이 화면에 놓을 배너가 와 있는지.
func has_banner(view: Vector2) -> bool:
	return banner == READY and banner_view == view


## 받아 둔 배너를 보이거나 숨긴다.
func show_banner(on: bool) -> void:
	on = on and banner == READY
	if on == banner_shown:
		return
	banner_shown = on
	_sdk_show_banner()


## 배너의 왼쪽 위를 이 자리(화소)에 놓는다. 폰에는 dp로 넘겨서 끝수는 버린다. 결과: 놓이는 자리.
func place_banner(at: Vector2) -> Vector2:
	var dp := (at / App.density()).floor()
	_sdk_place_banner(Vector2i(dp))
	return (dp * App.density()).floor()


func _load_banner() -> void:
	banner = LOADING
	banner_tried = _now()
	_sdk_load_banner()


func _drop_banner() -> void:
	show_banner(false)
	if banner != NONE:
		_sdk_drop_banner()
	banner = NONE


## 배너는 떠 있는 동안 폰이 가끔 새것으로 바꾼다. 그때 못 받으면 있던 것이 그대로 남는다.
func _on_banner(mine: bool, ok: bool) -> void:
	if not mine or (banner == READY and not ok):
		return
	if ok:
		banner = READY
		banner_px = _sdk_banner_size()
	else:
		_drop_banner()


# ---- 보상형 광고 ----

## 보상형 광고를 받아 둔다. 이미 있거나 부르는 중이거나, 방금 못 받았으면 그대로 둔다.
func want_reward() -> void:
	if reward == READY and not has_reward():
		_drop_reward()
	if reward != NONE or not _due(reward_tried):
		return
	reward_wished = not _start()
	if live:
		reward = LOADING
		reward_tried = _now()
		_sdk_load_reward()


func has_reward() -> bool:
	return reward == READY and _now() - reward_got < KEEP_SEC


## 받아 둔 보상형 광고를 띄운다. 띄울 것이 없으면 false. 광고가 떠 있는 동안 게임 소리를 끈다.
func show_reward() -> bool:
	if not has_reward():
		return false
	reward = SHOWING
	earned = false
	AudioServer.set_bus_mute(0, true)
	_sdk_show_reward()
	return true


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and reward == SHOWING:
		away = true


## 보상형 광고를 닫고 게임으로 막 돌아왔는지 (돌아올 때마다 한 번 묻는다). 이때 나는 소리는 광고의 것일 수 있다(audio/sound.gd).
func back_from_ad() -> bool:
	var was := away
	away = false
	return was


func _drop_reward() -> void:
	if reward != NONE:
		_sdk_drop_reward()
	reward = NONE


func _on_reward(mine: bool, ok: bool) -> void:
	if not mine or reward != LOADING:
		return
	if ok:
		reward = READY
		reward_got = _now()
		reward_changed.emit()
	else:
		_drop_reward()


func _on_earned(mine: bool) -> void:
	if mine and reward == SHOWING and not earned:
		earned = true
		reward_earned.emit()


func _on_over(mine: bool, shown: bool) -> void:
	if not mine or reward != SHOWING:
		return
	AudioServer.set_bus_mute(0, false)
	if shown and not earned:   # 끝까지 봤다는 소식이 닫혔다는 소식보다 조금 늦을 수 있다
		await get_tree().create_timer(LATE_SEC).timeout
	_drop_reward()
	if shown:
		reward_tried = -INF   # 다음 것은 바로 받아도 된다
		reward_closed.emit()
	else:
		reward_failed.emit()


# ---- 켜기 ----

## 광고를 켠다. 다 켜졌으면 true이고, 아니면 다 켜진 뒤에 기다리던 것을 부른다.
func _start() -> bool:
	if not started and has_sdk():
		started = true
		_start_when_quiet()
	return live


func _start_when_quiet() -> void:
	while App.untouched() < QUIET_SEC:
		await get_tree().process_frame
	_sdk_start()


func _on_live() -> void:
	live = true
	_sdk_rules()
	if banner == NONE and banner_view != Vector2.ZERO:
		_load_banner()
	if reward_wished:
		want_reward()


func _due(tried: float) -> bool:
	return _now() - tried > RETRY_SEC


func _now() -> float:
	return Time.get_unix_time_from_system()


# ---- 플러그인 부르기 ----

func _unit(kind: String) -> String:
	return TEST_UNITS.get(OS.get_name(), TEST_UNITS["Android"])[kind]


func _request() -> Dictionary:
	return {"mediation_extras": {}, "extras": {"npa": "1"}, "google_request_agent": AGENT}


func _sdk_start() -> void:
	core.initialize()


## 광고의 등급(G)과 first-party ID 끄기. SDK는 켜질 때 이 설정을 기본값으로 덮어써서, 다 켜진 뒤 첫 광고를 부르기 전에 넣는다.
func _sdk_rules() -> void:
	core.set_request_configuration({"max_ad_content_rating": "G", "tag_for_child_directed_treatment": -1, "tag_for_under_age_of_consent": -1}, PackedStringArray())
	core.set_publisher_first_party_id_enabled(false)


## 표준 적응형 배너: 폭은 화면 전체(WIDE_DP까지), 높이는 50dp부터 화면 높이의 15%까지.
func _sdk_load_banner() -> void:
	var w := mini(int(banner_view.x / App.density()), WIDE_DP)
	var size: Dictionary = sizes.getLandscapeAnchoredAdaptiveBannerAdSize(w) if banner_view.x > banner_view.y else sizes.getPortraitAnchoredAdaptiveBannerAdSize(w)
	view_id = views.create({"ad_unit_id": _unit("banner"), "ad_position": -1, "custom_position": {"x": 0, "y": 0}, "ad_size": size})
	views.hide(view_id)
	views.load_ad(view_id, _request(), PackedStringArray())


func _sdk_banner_size() -> Vector2:
	return Vector2(views.get_width_in_pixels(view_id), views.get_height_in_pixels(view_id))


func _sdk_show_banner() -> void:
	if banner_shown:
		views.show(view_id)
	else:
		views.hide(view_id)


func _sdk_place_banner(dp: Vector2i) -> void:
	views.update_custom_position(view_id, dp.x, dp.y)


func _sdk_drop_banner() -> void:
	views.destroy(view_id)
	view_id = -1


func _sdk_load_reward() -> void:
	reward_id = rewards.create()
	rewards.load(_unit("reward"), _request(), PackedStringArray(), reward_id)


func _sdk_show_reward() -> void:
	rewards.show(reward_id)


func _sdk_drop_reward() -> void:
	rewards.destroy(reward_id)
	reward_id = -1
