class_name TagView
extends Control
## 이름표 하나(PixelArt.tag)와 그 움직임 (디자인 원본 1104 '움직임_s'):
##   t0부터 0.20초 동안 위 6칸에서 내려오고(ease-out cubic, 알파는 0.12초), 새 도장이 있으면 t0+0.30~0.40에
##   도장 칸이 2 → 1.5 → 1배로 줄며 내려와 닿고, 닿을 때 이름표가 1칸 눌렸다(0.04초) 돌아온다.
##   붙잡혀 있는 동안(held, 쌍안경으로 겨누는 중)은 머물고, 놓이면 도장이 닿고 stay초 뒤 0.25초 동안 사라진다.
## 쌍안경은 t0 = 0, stay 1.5초. 카메라는 t0 = 0.10(번쩍인 뒤), stay 2.0초.
## 자리(anchor)는 틀 아래 가운데가 아니라 '그림 가운데 x, 틀 아래끝 y'다(화면 화소).

signal stamped    # 새 도장이 닿았다
signal finished

const DROP := 6
const IN_SEC := 0.2
const FADE_IN := 0.12
const STAMP_FROM := 0.3
const STAMP_LAND := 0.4
const PRESS_SEC := 0.04
const FADE_OUT := 0.25

var u := 4
var info := {}                 # PixelArt.tag 결과 (새 도장까지 들어 있는 그림)
var name_text := ""            # 이름 (자체 시험용)
var new_index := -1
var t0 := 0.0
var stay := 1.5
var held := false
var paused := false            # 가려진 동안: 시간이 가지 않는다
var t := 0.0
var out := -1.0
var alpha_mul := 1.0
var anchor := Vector2.ZERO
var clamp_rect := Rect2()      # 그림이 들어가야 할 곳 (화면 화소, 비어 있으면 안 막는다)
var max_w := 0                 # 이보다 넓으면(칸) 이름을 여러 줄로 나눈다. fit_width로 정한다
var pic: TextureRect
var fly: TextureRect


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic = _rect()
	fly = _rect()


func _rect() -> TextureRect:
	var r := TextureRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(r)
	return r


## 이름표가 화면 양옆에서 4칸은 떨어지게 한다. view_w: 화면 폭(화소), cell: UI 칸. start보다 먼저 부른다.
func fit_width(view_w: float, cell: int) -> void:
	max_w = int(view_w) / cell - 8


## name: 이름(굵게), small: 작은 줄, stamps: 보일 도장 그림들, new_i: 이번에 찍는 도장 번호(-1 = 없음).
func start(name: String, small: String, stamps: Array, new_i: int, cell: int, start_at: float, stay_sec: float) -> void:
	u = cell
	t0 = start_at
	stay = stay_sec
	new_index = new_i
	name_text = name
	info = PixelArt.tag(name, small, stamps, max_w)
	var shown: Image = info["img"]
	if new_i >= 0:   # 새 도장은 따로 찍는다: 이름표 그림에서는 그 자리를 비운다
		var bare: Array = stamps.duplicate()
		var st: Image = stamps[new_i]
		bare[new_i] = Image.create_empty(st.get_width(), st.get_height(), false, Image.FORMAT_RGBA8)
		shown = PixelArt.tag(name, small, bare, max_w)["img"]
		fly.texture = PixelArt.texture(st)
	pic.texture = PixelArt.texture(shown)
	pic.size = Vector2(shown.get_size()) * u
	t = 0.0
	out = -1.0
	held = false
	_layout()


## 이름표를 바꿔 보인다. 내려오는 움직임 없이 그 자리에서 글만 바뀐다 (쌍안경으로 보는 새가 행동을 시작했을 때).
func swap(name: String, small: String, stamps: Array, cell: int) -> void:
	start(name, small, stamps, -1, cell, 0.0, stay)
	t = IN_SEC + FADE_IN
	held = true
	_layout()


## 글만 있는 안내 이름표(가운데 맞춤 9). 도장 없음.
func start_note(lines: Array, cell: int, start_at: float, stay_sec: float) -> void:
	start_card(PixelArt.note(lines), null, cell, start_at, stay_sec)


## 이미 그린 안내 이름표를 띄운다. icon이 있으면 왼쪽 테두리에 걸쳐 붙인다(스티커).
func start_card(card: Image, icon: Image, cell: int, start_at: float, stay_sec: float) -> void:
	u = cell
	t0 = start_at
	stay = stay_sec
	new_index = -1
	var img := card
	if icon != null:
		var iw := icon.get_width() - 4
		var h := maxi(card.get_height(), icon.get_height())
		img = Image.create_empty(card.get_width() + iw, h, false, Image.FORMAT_RGBA8)
		PixelArt.put(img, card, Vector2i(iw, (h - card.get_height()) / 2))
		PixelArt.put(img, icon, Vector2i(0, (h - icon.get_height()) / 2))
	info = {"img": img, "frame": Rect2i(Vector2i.ZERO, img.get_size()), "stamps": []}
	pic.texture = PixelArt.texture(img)
	pic.size = Vector2(img.get_size()) * u
	t = 0.0
	out = -1.0
	held = false
	_layout()


func land_time() -> float:
	return t0 + (STAMP_LAND if new_index >= 0 else IN_SEC)


func image_size() -> Vector2:
	return pic.size


## 틀 아래끝에서 그림 위끝까지 (화면 화소).
func frame_bottom_offset() -> float:
	var f: Rect2i = info["frame"]
	return (f.position.y + f.size.y) * u


func _process(delta: float) -> void:
	if info.is_empty():
		return
	if paused:
		delta = 0.0
	var before := t - t0
	t += delta
	if new_index >= 0 and before < STAMP_LAND and t - t0 >= STAMP_LAND:
		stamped.emit()
	if out < 0.0 and not held and t >= land_time() + stay:
		out = 0.0
	var a := clampf((t - t0) / FADE_IN, 0.0, 1.0)
	if out >= 0.0:
		out += delta / FADE_OUT
		a *= clampf(1.0 - out, 0.0, 1.0)
		if out >= 1.0:
			info = {}
			visible = false
			finished.emit()
			return
	modulate.a = a * alpha_mul
	_layout()


func _layout() -> void:
	if info.is_empty():
		return
	var lt := t - t0
	var drop := 0.0
	if lt < IN_SEC:
		drop = (1.0 - Binoculars.ease_out_cubic(lt / IN_SEC)) * DROP
	var press := 1.0 if new_index >= 0 and lt >= STAMP_LAND and lt < STAMP_LAND + PRESS_SEC else 0.0
	var x := anchor.x - pic.size.x * 0.5
	var y := anchor.y - frame_bottom_offset()
	if clamp_rect.size.x > 0.0:
		var right := clamp_rect.end.x - pic.size.x
		x = clampf(x, clamp_rect.position.x, right) if right >= clamp_rect.position.x \
				else (clamp_rect.position.x + right) * 0.5   # 들어갈 곳보다 넓으면 가운데
		y = maxf(y, clamp_rect.position.y)
	pic.position = Vector2(round(x / u) * u, round(y / u) * u + (press - drop) * u)
	pic.visible = lt >= 0.0
	fly.visible = new_index >= 0 and lt >= STAMP_FROM
	if new_index >= 0:
		var r: Rect2i = info["stamps"][new_index]
		var k := 1.0
		if lt < STAMP_FROM + 0.05:
			k = 2.0
		elif lt < STAMP_LAND:
			k = 1.5
		var cell := roundf(u * k)
		fly.size = Vector2(r.size) * cell
		var centre := pic.position + (Vector2(r.position) + Vector2(r.size) * 0.5) * u
		fly.position = (centre - fly.size * 0.5).round()
