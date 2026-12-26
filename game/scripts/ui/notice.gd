class_name Notice
extends CanvasLayer
## 화면 아래쪽의 한 줄 알림: 첫 안내, 빙고 칸을 채웠을 때, 스티커가 붙었을 때. 차례로 하나씩 보인다.
## 자리는 도구 줄(셔터) 바로 위이고, 아무 도구도 안 들었으면 닫힌 가방의 화살표 위다.

const GAP := 5
const STAY := 2.4

var main: Node
var u := 4
var root: Control
var queue: Array = []        # [{"lines": [...], "icon": Image 또는 null, "stay": 초, "sound": 소리 id}]
var tag: TagView
var busy := false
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
	tag.finished.connect(func() -> void: busy = false)


## 알림을 차례에 넣는다. text가 길면 화면 폭에 맞춰 줄을 나눈다.
func say(text: String, icon: Image = null, sound := "", stay := STAY) -> void:
	queue.append({"text": text, "icon": icon, "sound": sound, "stay": stay})


## 차례를 기다리던 알림보다 먼저 보인다. 지금 떠 있는 것은 그대로 둔다.
func say_next(text: String, stay := STAY) -> void:
	queue.push_front({"text": text, "icon": null, "sound": "", "stay": stay})


## 지금 떠 있는 것을 밀어내고 바로 보인다. 차례를 기다리던 알림은 그 뒤에 이어진다.
func say_now(text: String, stay := STAY) -> void:
	say_next(text, stay)
	busy = false
	hold = 0.0
	tag.info = {}
	tag.visible = false


## 다음 알림을 적어도 sec초 뒤에 보인다.
func wait(sec: float) -> void:
	hold = maxf(hold, sec)


func clear() -> void:
	queue.clear()
	busy = false
	tag.info = {}
	tag.visible = false


func on_resized() -> void:
	u = main.ui_cell()
	root.size = main.view_px


func _process(delta: float) -> void:
	hold = maxf(0.0, hold - delta)
	tag.alpha_mul = main.bag.ui_alpha()
	if busy:
		_place()
		return
	if queue.is_empty() or hold > 0.0 or not main.bag.is_closed() or main.dex_ui.is_open():
		return
	var n: Dictionary = queue.pop_front()
	busy = true
	tag.visible = true
	tag.start_card(PixelArt.note(PixelArt.note_lines(n["text"], int(main.view_px.x) / u - (18 if n["icon"] != null else 0))), n["icon"], u, 0.0, n["stay"])
	if n["sound"] != "":
		main.sound.play(n["sound"])
	_place()


func _place() -> void:
	if tag.info.is_empty():
		return
	tag.anchor = Vector2(main.view_px.x * 0.5, main.capture_ui.notice_bottom() - GAP * u)
