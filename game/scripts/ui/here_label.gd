class_name HereLabel
extends CanvasLayer
## 공원 이름표: 여기가 어디이고 지금이 언제인지('하천 공원 / 12월 해 질 녘') 위쪽 가운데에 잠깐 뜬다.
## 앱을 켜서 공원이 보일 때와 시간대가 바뀌었을 때, 다른 장소로 갔을 때, 날이 바뀐 뒤에 앱으로 돌아왔을 때다.
## 공원을 그대로 볼 때만(main.plain_view) 띄우고, 도구를 쓰거나 가방과 도감을 보는 사이에 바뀐 것은 돌아온 뒤에 알린다.

const STAY := 3.0
const TOP := 24            # 화면 위끝에서 (칸)
const UNDER_NOTCH := 10    # 노치가 있으면 그 아래로 (칸)

var main: Node
var tag: TagView
var told := []             # 마지막으로 알린 곳과 때: [장소, 달, 시간대]
var day := ""              # 그날
var busy := false


func setup(main_node: Node) -> void:
	main = main_node
	layer = 6
	tag = TagView.new()
	tag.visible = false
	add_child(tag)
	tag.finished.connect(func() -> void: busy = false)
	if App.args.has("capture") and not App.args.has("label"):   # 화면 캡처에는 --label을 줄 때만 나온다
		_note()


func _now() -> Array:
	return [main.place, main.month, TimeOfDay.phase(main.sky_hour)]


func _note() -> void:
	told = _now()
	day = Collection.today()


## 지금을 다 알렸고 이름표도 걷혔다: 다른 안내가 나와도 된다.
func done() -> bool:
	return not busy and told == _now()


## 앱으로 돌아왔다: 날이 바뀌었으면 시간대가 같아도 다시 알린다.
func come_back() -> void:
	if day != Collection.today():
		told = []


## 일찍 걷는다.
func leave() -> void:
	if busy and tag.out < 0.0:
		tag.out = 0.0


func _process(_delta: float) -> void:
	if busy and main.bag.ui_alpha() <= 0.0:   # 다 보기 전에 가방을 열었다
		busy = false
		tag.info = {}
		tag.visible = false
	tag.alpha_mul = main.bag.ui_alpha()
	if main.plain_view() and told != _now():
		_note()
		busy = true
		tag.visible = true
		tag.start_card(HereSheet.label(told[0], told[1], told[2]), null, main.ui_cell(), 0.0, STAY)
	if busy:
		var u: int = main.ui_cell()
		var y := maxf(TOP * u, UiStyle.insets().y + UNDER_NOTCH * u)
		tag.anchor = Vector2(main.view_px.x * 0.5, y + tag.frame_bottom_offset())
