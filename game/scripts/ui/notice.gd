class_name Notice
extends CanvasLayer
## 화면 아래쪽의 한 줄 알림: 첫 안내, 빙고 칸을 채웠을 때, 스티커가 붙었을 때. 차례로 하나씩 보인다.
## 자리는 도구 줄(셔터) 바로 위이고, 아무 도구도 안 들었으면 닫힌 가방의 화살표 위다.

const GAP := 5
const STAY := 2.4
const LOOK_SEC := 1.0      # 알림이 뜬 것을 알아채는 시간. 여기에 글자를 읽는 시간을 더한다
const READ := {"ko": 11.0, "en": 17.0}   # 1초에 읽는 글자 수

var main: Node
var u := 4
var root: Control
var queue: Array = []        # [{"text", "icon": Image 또는 null, "stay": 초, "sound": 소리 id, "tip": 첫 안내의 이름 또는 ""}]
var tag: TagView
var busy := false
var now := {}                # 지금 떠 있는 알림
var hold := 0.0              # 이만큼 기다렸다가 보인다 (인화지를 본 뒤에)


func setup(main_node: Node) -> void:
	main = main_node
	layer = 6
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	tag = TagView.new()
	tag.visible = false
	root.add_child(tag)
	tag.finished.connect(_on_finished)


## 알림을 차례에 넣는다. text가 길면 화면 폭에 맞춰 줄을 나누고, 다 읽을 만큼 띄워 둔다. tip: 한 번만 하는 안내면 그 이름.
func say(text: String, icon: Image = null, sound := "", stay := STAY, tip := "") -> void:
	queue.append(_item(text, icon, sound, maxf(stay, read_sec(text)), tip))


## 차례를 기다리던 알림보다 먼저 보인다. 지금 떠 있는 것은 그대로 둔다.
func say_next(text: String, stay := STAY) -> void:
	queue.push_front(_item(text, null, "", stay, ""))


## 지금 떠 있는 것을 밀어내고 바로 보인다. 차례를 기다리던 알림은 그 뒤에 이어진다. 밀려난 것도 아직 반도 못 봤으면 다시 보인다.
func say_now(text: String, stay := STAY) -> void:
	if busy and tag.t < tag.land_time() + float(now["stay"]) * 0.5:
		queue.push_front(now)
	say_next(text, stay)
	hold = 0.0
	_take_down()


## 처음 한 번만 하는 안내. 다 보인 뒤에야 본 것으로 적는다. 이미 봤거나 차례를 기다리는 중이면 아무것도 하지 않는다.
## soon: 기다리던 다른 알림보다 먼저. 지금 하는 일과 이어진 안내다.
func tip(id: String, stay := STAY, soon := false) -> void:
	if id in main.collection.tips or has_tip(id):
		return
	say(Texts.get_text("tip_" + id), null, "", stay, id)
	if soon:
		queue.push_front(queue.pop_back())


func has_tip(id: String) -> bool:
	return (busy and now["tip"] == id) or queue.any(func(n: Dictionary) -> bool: return n["tip"] == id)


## 이제 맞지 않는 안내를 거둔다. 본 것으로 치지 않는다.
func drop_tip(id: String) -> void:
	queue = queue.filter(func(n: Dictionary) -> bool: return n["tip"] != id)
	if busy and now["tip"] == id:
		_take_down()


## 이 글을 알아채고 다 읽는 데 걸리는 시간.
static func read_sec(text: String) -> float:
	return LOOK_SEC + text.length() / float(READ[Texts.current()])


func _item(text: String, icon: Image, sound: String, stay: float, tip_id: String) -> Dictionary:
	return {"text": text, "icon": icon, "sound": sound, "stay": stay, "tip": tip_id}


func _on_finished() -> void:
	busy = false
	if not now["tip"] in ["", "bag"]:   # 가방 여는 법은 가방을 열 때까지 되풀이한다 (main._tick_bag_tip)
		main.collection.take_tip(now["tip"])


func _take_down() -> void:
	busy = false
	tag.info = {}
	tag.visible = false


## 다음 알림을 적어도 sec초 뒤에 보인다.
func wait(sec: float) -> void:
	hold = maxf(hold, sec)


func clear() -> void:
	queue.clear()
	_take_down()


func on_resized() -> void:
	u = main.ui_cell()
	root.size = main.view_px


func _process(delta: float) -> void:
	hold = maxf(0.0, hold - delta)
	tag.alpha_mul = main.bag.ui_alpha()
	tag.paused = not main.bag.is_closed() or main.dex_ui.is_open()   # 가방이나 도감에 가린 동안에는 시간이 가지 않는다
	if busy and now["tip"] in main.collection.tips and tag.paused and (tag.alpha_mul <= 0.0 or main.dex_ui.is_open()):
		_take_down()   # 가린 사이에 벌써 해 봤다 (가방 열기, 인화지 누르기)
	if busy:
		_place()
		return
	if queue.is_empty() or hold > 0.0 or tag.paused:
		return
	now = queue.pop_front()
	if now["tip"] in main.collection.tips:
		return
	busy = true
	tag.visible = true
	tag.start_card(PixelArt.note(PixelArt.note_lines(now["text"], int(main.view_px.x) / u - (18 if now["icon"] != null else 0))), now["icon"], u, 0.0, now["stay"])
	if now["sound"] != "":
		main.sound.play(now["sound"])
	_place()


func _place() -> void:
	if tag.info.is_empty():
		return
	tag.anchor = Vector2(main.view_px.x * 0.5, main.capture_ui.notice_bottom() - GAP * u)
