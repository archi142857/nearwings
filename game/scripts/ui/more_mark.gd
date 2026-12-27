class_name MoreMark
extends TextureRect
## 아래에 더 있다는 표시: 넘기는 틀의 맨 아래가 종이색으로 옅어지고 꺾쇠가 놓인다. 끝까지 내리면 사라진다. 손가락은 받지 않는다.

const FADE := [0.4, 0.75]   # 위에서부터 STEP칸씩 종이색이 진해진다. 그 아래는 종이 그대로다
const STEP := 4
const ROOM := 11            # 꺾쇠가 놓이는 종이 (칸). 홈 막대 자리는 여기에 더한다
const NEAR := 14            # 남은 것이 이만큼(칸)보다 적으면 다 내린 것으로 친다: 쪽 맨 아래는 이만큼 빈 종이다

var list: ScrollContainer
var u := 4


func _init(of: ScrollContainer) -> void:
	list = of
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	visible = false


## 화면 맨 아래에 놓는다. cell: UI 칸 (화소), view: 화면 (화소), low: 홈 막대 자리 (칸)
func lay(cell: int, view: Vector2, low: int) -> void:
	u = cell
	var W := ceili(view.x / u)
	var paper: Color = PixelArt.COL["paper"]
	var solid := FADE.size() * STEP
	var img := Image.create_empty(W, solid + ROOM + low, false, Image.FORMAT_RGBA8)
	img.fill(paper)
	for i in FADE.size():
		img.fill_rect(Rect2i(0, i * STEP, W, STEP), Color(paper, FADE[i]))
	for p in PixelArt.pages(int(view.x) / u):   # 쪽마다 가운데에 하나
		for i in 5:
			for x: int in [i, 9 - i]:
				img.fill_rect(Rect2i(p.x + p.y / 2 - 5 + x, solid + 1 + i, 2, 2), PixelArt.COL["ink_soft"])
	texture = PixelArt.texture(img)
	size = Vector2(img.get_size()) * u
	position = Vector2(0.0, view.y - size.y)


func _process(_delta: float) -> void:
	var bar := list.get_v_scroll_bar()
	visible = list.is_visible_in_tree() and bar.max_value - bar.page - list.scroll_vertical > NEAR * u
