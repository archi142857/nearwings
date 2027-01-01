extends CanvasLayer
## 쌍안경 화면: 시야 테두리, 겨눈 곳 고리, 알아본 새의 이름표('관찰' 도장), 처음 알아본 새의 구별할 곳을 짚는 화살표, 처음 들었을 때의 안내 (Binoculars).
## 모양과 움직임은 디자인 세션 원본(art/binoculars/, 1104 쌍안경·도장)을 따른다. 그림은 UI 칸(main.ui_cell(),
## 폰 4화소)으로 그린 칸 그림(PixelArt)을 정수배로 키운다.
## 장면을 2배로 키우는 것은 main의 카메라가 한다. 이 층은 장면 위, 가방(층 3) 아래에 그린다.
## 그래서 닫힌 가방 윗단과 화살표는 쌍안경을 들고 있어도 보이고, 거기서 위로 밀면 가방이 열린다.

const ABOVE_BIRD := 3          # 이름표 틀 아래끝 = 새 그림 위끝에서 3칸 위
const SIDE := 8                # 화면 양옆 8칸 안으로
const STAY := 1.5              # 겨누지 않게 된 뒤 도장이 닿고 나서 적어도 이만큼 머문다
const ARROW_MID := PixelArt.ARROW_LEN + 3   # 화살표 그림의 한가운데 칸. 화살촉의 끝이 여기 온다

var main: Node
var u := 4                     # UI 칸 (화면 화소)
var root: Control
var shade: ColorRect
var mat: ShaderMaterial
var ring: TextureRect
var ring_shown := Vector2(-1.0, 0.0)   # 지금 그려 둔 고리: 채운 정도, 선의 밝기
var arrows: Array[TextureRect] = []    # 구별할 곳을 짚는 화살표 (이름표와 함께 옅어진다)
var arrow_tex := {}            # 오는 쪽 → 그림
var tag: TagView
var hint: TextureRect
var hint_done := false
var amount := 0.0              # 테두리 어둠 알파 (0 = 맨눈)
var shown := false             # 고리·이름표를 보이는지 (2배 시야일 때)
var view_alpha := 1.0          # 가방을 미는 만큼 걷힌다


func setup(main_node: Node) -> void:
	main = main_node
	layer = 2
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	shade = ColorRect.new()
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat = ShaderMaterial.new()
	mat.shader = preload("res://shaders/binoculars.gdshader")
	shade.material = mat
	root.add_child(shade)
	for i in 3:
		arrows.append(_rect())
	ring = _rect()
	hint = _rect()
	tag = TagView.new()
	tag.visible = false
	tag.stamped.connect(func() -> void:
		main.sound.play("sfx_stamp")
		App.buzz("stamp"))
	root.add_child(tag)
	set_frame(1.0, 0.0)


func _rect() -> TextureRect:
	var t := TextureRect.new()
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.visible = false
	root.add_child(t)
	return t


func _set_image(t: TextureRect, img: Image) -> void:
	t.texture = PixelArt.texture(img)
	t.size = Vector2(img.get_size()) * u


func on_resized() -> void:
	var vs: Vector2 = main.view_px
	u = main.ui_cell()
	root.position = Vector2.ZERO
	root.size = vs
	shade.position = Vector2.ZERO
	shade.size = vs
	var cc := Binoculars.circles(vs)
	var r: float = cc["radius"]
	var g: float = (cc["right"].x - cc["left"].x) * 0.5
	mat.set_shader_parameter("view_size", vs)
	mat.set_shader_parameter("radius", r)
	mat.set_shader_parameter("gap", g)
	mat.set_shader_parameter("cell", float(u))
	_set_image(hint, PixelArt.note(Texts.get_text("bino_hint")))
	# 안내: 시야 아래 오목한 곳(두 원이 만나는 곳)에서 75화소(폰) 아래. 도구 바꾸기 단추와 겹치지 않게 그 줄보다는 위
	var cusp: float = vs.y * 0.5 + sqrt(maxf(0.0, r * r - g * g))
	var cy := minf(cusp + 75.0 * u / 4.0, main.capture_ui.swap_btn.position.y - 6.0 * u - hint.size.y * 0.5)
	hint.position = Vector2(round((vs.x - hint.size.x) * 0.5), round(cy - hint.size.y * 0.5))
	ring_shown = Vector2(-1.0, 0.0)
	tag.clamp_rect = Rect2(SIDE * u, UiStyle.insets().y + SIDE * u, vs.x - 2 * SIDE * u, vs.y)
	tag.fit_width(vs.x, u)


## 테두리: 원 크기 배율과 어둠 알파 (들고 내릴 때 Binoculars.raise_state, 가방을 밀면 함께 걷힌다).
func set_frame(scale: float, alpha: float) -> void:
	amount = alpha
	mat.set_shader_parameter("scale", scale)
	mat.set_shader_parameter("amount", alpha)
	shade.visible = alpha > 0.0


## 배경 그림이 있는 데: 왼쪽 위 화면 점과 오른쪽 끝 x. 그 밖은 어둡다. 아래는 발밑 바닥이 이어지니 끝이 없다.
func place_world(top_left: Vector2, right: float) -> void:
	mat.set_shader_parameter("world", Vector4(top_left.x, top_left.y, right, 1e6))


## 2배 시야일 때만 고리·이름표·안내를 보인다. a: 가방을 미는 만큼 걷히는 알파.
func set_shown(on: bool, a: float) -> void:
	shown = on
	view_alpha = a
	ring.visible = on and a > 0.0
	ring.modulate.a = a
	hint.visible = on and a > 0.0 and not hint_done
	hint.modulate.a = a
	tag.alpha_mul = a if on else 0.0


## 겨눈 곳 고리: 가운데 화면 점, 채운 정도(0~1), 선의 밝기(main.line_light).
func place_ring(at: Vector2, progress: float, light: float) -> void:
	var want := Vector2(clampf(progress, 0.0, 1.0), light)
	if not want.is_equal_approx(ring_shown):
		ring_shown = want
		_set_image(ring, PixelArt.ring(want.x, want.y))
	ring.position = (at - ring.size * 0.5).round()


## 구별할 곳을 짚는 화살표들. spots: [[화살촉의 끝이 닿을 화면 점, 오는 쪽], …] (Bird.points). 배율이 바뀌어도 크기는 같다.
func place_arrows(spots: Array) -> void:
	for i in arrows.size():
		var t := arrows[i]
		t.visible = shown and i < spots.size()
		if not t.visible:
			continue
		var from: Vector2i = spots[i][1]
		if not arrow_tex.has(from):
			var img := Image.create_empty(2 * ARROW_MID + 1, 2 * ARROW_MID + 1, false, Image.FORMAT_RGBA8)
			PixelArt.arrow(img, Vector2i(ARROW_MID, ARROW_MID), from, Rect2i(Vector2i.ZERO, img.get_size()))
			arrow_tex[from] = PixelArt.texture(img)
		t.texture = arrow_tex[from]
		t.size = t.texture.get_size() * u
		t.position = (spots[i][0] + Vector2(from) * u * 0.5 - t.size * 0.5).round()
		t.modulate.a = tag.modulate.a


## 이름표를 띄운다. small: 작은 줄('새로 찾았다!' 등, 없으면 ""), stamps: 보일 도장들, new_index: 이번에 찍는 도장.
func show_tag(sp: Dictionary, small: String, stamps: Array, new_index: int) -> void:
	tag.start(Texts.name(sp), small, stamps, new_index, u, 0.0, STAY)
	tag.held = true
	tag.visible = true


## 떠 있는 이름표의 글만 바꾼다.
func swap_tag(sp: Dictionary, small: String, stamps: Array) -> void:
	tag.swap(Texts.name(sp), small, stamps, u)


## 이름표가 뜬 뒤 지난 시간.
func tag_age() -> float:
	return tag.t


## 새를 계속 겨누고 있는지. 겨누지 않으면 도장이 닿고 1.5초 뒤에 사라진다.
func set_aimed(on: bool) -> void:
	tag.held = on


func has_tag() -> bool:
	return tag.visible and not tag.info.is_empty()


func tag_visible() -> bool:
	return has_tag() and tag.modulate.a > 0.5


## 새 그림 위끝 가운데(화면 화소)에 이름표를 맞춘다. 이름표는 새를 따라간다.
func place_tag(head: Vector2) -> void:
	tag.anchor = head - Vector2(0.0, ABOVE_BIRD * u)


## 이름표를 바로 치운다 (쌍안경을 내렸다).
func hide_tag() -> void:
	tag.info = {}
	tag.visible = false


func hide_hint() -> void:
	hint_done = true
	hint.visible = false
