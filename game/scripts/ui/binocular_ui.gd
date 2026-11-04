extends CanvasLayer
## 쌍안경 화면: 시야 테두리(두 원), 겨눈 곳 고리(새를 두는 자리, 1초 동안 차오른다), 알아본 새의 이름표,
## 처음 들었을 때의 안내 (Binoculars).
## 장면을 2배로 키우는 것은 main의 카메라가 한다. 이 층은 장면 위, 가방(층 3) 아래에 그린다.
## 그래서 닫힌 가방 윗단과 화살표는 쌍안경을 들고 있어도 보이고, 거기서 위로 밀면 가방이 열린다.

var main: Node
var dens := 1.0
var root: Control
var shade: ColorRect
var mat: ShaderMaterial
var ring: AimRing
var tag: PanelContainer
var tag_name: Label
var tag_stamp: Label
var tag_alpha := 0.0
var tag_show := false
var hint: Label
var hint_done := false
var amount := 0.0       # 0 = 맨눈, 1 = 쌍안경 시야


func dp(v: float) -> int:
	return UiStyle.dp(v, dens)


func setup(main_node: Node) -> void:
	main = main_node
	layer = 2
	dens = App.density()
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiStyle.theme(dens)
	add_child(root)

	shade = ColorRect.new()
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat = ShaderMaterial.new()
	mat.shader = preload("res://shaders/binoculars.gdshader")
	shade.material = mat
	root.add_child(shade)

	ring = AimRing.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.width = maxf(2.0, dp(1.5))
	root.add_child(ring)

	tag = PanelContainer.new()
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UiStyle.box(Color(UiStyle.PAPER, 0.96), dp(6), dp(8))
	sb.content_margin_left = dp(12)
	sb.content_margin_right = dp(12)
	sb.border_color = UiStyle.LINE
	sb.set_border_width_all(maxi(1, dp(1)))
	tag.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", dp(8))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_child(row)
	tag_name = UiStyle.label("", dp(17))
	tag_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tag_name)
	tag_stamp = UiStyle.stamp("봄", UiStyle.STAMP_SEEN, true, dp(13), dens)
	tag_stamp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tag_stamp)
	tag.visible = false
	root.add_child(tag)

	hint = UiStyle.label("새를 가운데 고리에 잠깐 두면 이름이 떠요\n끌어서 둘러보기")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_stylebox_override("normal", UiStyle.box(Color(UiStyle.PAPER, 0.9), dp(16), dp(10)))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hint)
	set_amount(0.0)


func on_resized() -> void:
	var vs: Vector2 = main.view_px
	root.position = Vector2.ZERO
	root.size = vs
	shade.position = Vector2.ZERO
	shade.size = vs
	var cc := Binoculars.circles(vs)
	mat.set_shader_parameter("view_size", vs)
	mat.set_shader_parameter("c1", cc["left"])
	mat.set_shader_parameter("c2", cc["right"])
	mat.set_shader_parameter("radius", cc["radius"])
	mat.set_shader_parameter("edge", maxf(2.0, dp(3)))
	hint.size = hint.get_combined_minimum_size()
	var bottom := minf(main.bag.hint_top_px() - dp(14), vs.y - UiStyle.insets().w - dp(20))
	hint.position = Vector2(round((vs.x - hint.size.x) * 0.5), round(bottom - hint.size.y))


## 쌍안경을 든 정도 (0 = 맨눈, 1 = 쌍안경 시야). 테두리·이름표·안내가 함께 나타나고 사라진다.
func set_amount(a: float) -> void:
	amount = a
	mat.set_shader_parameter("amount", a)
	shade.visible = a > 0.0
	hint.visible = a > 0.0 and not hint_done
	hint.modulate.a = a
	ring.visible = a > 0.0
	ring.modulate.a = a
	tag.modulate.a = a * tag_alpha


## 이름표를 띄운다. first면 '봄' 도장도 붙인다(처음 본 새). 자리는 place_tag로 새를 따라 옮긴다.
func show_tag(sp: Dictionary, first: bool) -> void:
	tag_name.text = sp["ko"]
	tag_stamp.visible = first
	tag.size = Vector2.ZERO
	tag_show = true
	tag.visible = true


func hide_tag() -> void:
	tag_show = false


func tag_visible() -> bool:
	return tag.visible and tag_alpha > 0.5


## 이름표 아래 가운데를 화면 점 above(새 머리 위)에 맞추되 화면 밖으로 나가지 않게 한다.
func place_tag(above: Vector2) -> void:
	var vs: Vector2 = main.view_px
	var s := tag.get_combined_minimum_size()
	tag.size = s
	var p := Vector2(above.x - s.x * 0.5, above.y - dp(10) - s.y)
	var ins := UiStyle.insets()
	p.x = clampf(p.x, ins.x + dp(8), vs.x - ins.z - dp(8) - s.x)
	p.y = clampf(p.y, ins.y + dp(72), vs.y - s.y - dp(8))
	tag.position = p.round()


## 겨눈 곳 고리: 가운데 화면 점과 반지름(화면 화소).
func place_ring(at: Vector2, radius: float) -> void:
	ring.radius = radius
	var side := ceilf(radius * 2.0 + ring.width * 4.0)
	ring.size = Vector2(side, side)
	ring.position = (at - ring.size * 0.5).round()
	ring.queue_redraw()


## 겨눈 곳에 새를 둔 시간 (0~1, 1이면 알아봤다).
func set_progress(p: float) -> void:
	if not is_equal_approx(p, ring.progress):
		ring.progress = p
		ring.queue_redraw()


func hide_hint() -> void:
	hint_done = true
	hint.visible = false


func _process(delta: float) -> void:
	tag_alpha = move_toward(tag_alpha, 1.0 if tag_show else 0.0, delta / (0.15 if tag_show else 0.4))
	if tag_alpha <= 0.0 and not tag_show:
		tag.visible = false
	tag.modulate.a = amount * tag_alpha


## 겨눈 곳 고리: 옅은 원 하나. 새를 두면 위에서부터 시계 방향으로 진하게 차오른다.
class AimRing extends Control:
	var radius := 70.0
	var width := 2.0
	var progress := 0.0
	var color := Color("6f6250")

	func _draw() -> void:
		var c := size * 0.5
		draw_arc(c, radius, 0.0, TAU, 72, Color(color, 0.45), width, true)
		if progress > 0.0:
			var a0 := -PI * 0.5
			draw_arc(c, radius, a0, a0 + TAU * clampf(progress, 0.0, 1.0), 72, Color(color, 0.95), width * 2.0, true)
