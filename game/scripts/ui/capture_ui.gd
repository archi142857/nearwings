extends CanvasLayer
## 포착 화면: 뷰파인더, 셔터, 찍을 때 번쩍임, 찍은 새의 이름표('사진' 도장), 첫 안내.
## 기본 화면에는 뷰파인더와 셔터가 없다(결정 기록 2026-10-22). 가방에서 카메라를 꺼내면 나온다(set_active).
## 이름표·번쩍임·안내는 디자인 원본(1104 쌍안경·도장)의 카메라 알림을 따른다: 위쪽 가운데(폰에서 틀 위끝 188화소),
## 셔터 0초, 번쩍 0~0.12초, 이름표 0.10초에 출발해 0.30초에 닿고, 새 사진 도장은 0.50초에 닿는다. 닿고 2초 머문다.
## 뷰파인더는 화면에 붙어 있다. 새나 빈 곳을 누르면 그 자리로 오고, 끌면 손가락이 움직인 만큼만 움직인다(main.gd 손가락 조작).
## 뷰파인더 크기는 렌즈(Shot.LENSES)의 배경 칸 수라 기기가 달라도 새와의 크기 비가 같다. 좁은 렌즈일수록 새가 크게 찍힌다.
## 폰에서는 배경이 화면 옆으로 더 이어진다. 거기까지는 뷰파인더도 조금 걸쳐서, 화면 끝에 앉은 새도 가운데에 담는다.
## 셔터는 화면 아래 가방 윗단·화살표 위에 두고, 왼쪽에 렌즈 단추, 오른쪽에 도구를 바꾸는 단추(카메라 ↔ 쌍안경)를 둔다.
## 도감은 가방 속에 있다. 찍은 사진은 인화지(PrintCard)로 나온다.

signal shutter_pressed
signal lens_changed(i: int)
signal swap_pressed
signal put_pressed
signal zoom_pressed

const SHUTTER_CELLS := 22.0
const LENS_SEC := 0.14       # 렌즈를 바꿀 때 괄호가 줄고 느는 시간
const OVER := 0.25           # 뷰파인더가 화면 옆으로 나갈 수 있는 정도 (한 변의 비율). 배경이 이어지는 데까지만
const BUTTON_W := 40         # 그 단추들의 폭 (UI 칸). 가장 긴 렌즈 이름의 이름표까지 들어간다
const BUTTON_OFF := 0.29     # 셔터 양옆 단추가 화면 가운데에서 떨어진 정도 (화면 폭 비율, 넓은 화면은 150dp까지)

var main: Node
var dens := 1.0
var root: Control
var finder: Control
var finder_frac := Vector2(0.5, 0.45)   # 뷰파인더 가운데 (화면 비율)
var shutter: TextureButton
var flash: ColorRect
var flash_tween: Tween
var hint: TextureRect
var tags: Array[TagView] = []
const TAG_TOP := 47          # 이름표 틀 위끝 (UI 칸, 폰 188화소)
const TAG_GAP := 2           # 두 마리 이상 찍으면 아래로 이어 놓는다
const TAG_STAY := 2.0
const TAG_START := 0.10
var active := false     # 카메라를 들고 있다
var tool := ""          # 손에 든 도구: 쌍안경을 들었을 때도 도구 바꾸기 단추와 도구 넣기 이름표는 보인다
var lens := 0           # Shot.LENSES의 번호
var side_cells := 64.0  # 지금 그리는 괄호 한 변 (렌즈를 바꾸는 동안 움직인다)
var lens_btn: TextureButton
var swap_btn: TextureButton
var put_btn: TextureButton   # 왼쪽 위 '‹ 도구 넣기'
var zoom_btn: TextureButton  # 쌍안경 배율: 카메라의 렌즈 단추와 같은 자리
var zoom := Binoculars.ZOOM
var print_card: PrintCard
var hidden := false     # 가방이 움직이거나 열려 있다: 누를 수 없다
var fade := 1.0         # 가방을 미는 만큼 사라진다 (밀기 첫 15%, BagMenu.ui_alpha)
var hint_done := false   # 첫 안내를 보고 뷰파인더를 만졌다


func dp(v: float) -> int:
	return UiStyle.dp(v, dens)


func setup(main_node: Node) -> void:
	main = main_node
	layer = 5
	dens = App.density()
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiStyle.theme(dens)
	add_child(root)

	finder = preload("res://scripts/ui/viewfinder.gd").new()
	finder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(finder)

	flash = ColorRect.new()
	flash.color = Color(PixelArt.COL["flash"], 0.0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(flash)

	shutter = TextureButton.new()
	shutter.texture_normal = UiStyle.shutter_texture(false)
	shutter.texture_pressed = UiStyle.shutter_texture(true)
	shutter.ignore_texture_size = true
	shutter.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	shutter.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shutter.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS   # 손가락이 닿는 순간 찍는다 (떼기를 기다리면 0.1초쯤 늦다)
	shutter.pressed.connect(func() -> void: shutter_pressed.emit())
	root.add_child(shutter)
	lens_btn = _button(func() -> void: set_lens((lens + 1) % Shot.LENSES.size()))
	swap_btn = _button(func() -> void: swap_pressed.emit())
	put_btn = _button(func() -> void: put_pressed.emit())
	zoom_btn = _button(func() -> void: zoom_pressed.emit())
	put_btn.stretch_mode = TextureButton.STRETCH_KEEP_CENTERED   # 누르는 자리가 그림보다 넓다
	print_card = PrintCard.new()
	print_card.visible = false
	root.add_child(print_card)
	print_card.star_landed.connect(func(n: int) -> void:
		main.sound.play("sfx_star_%d" % n)
		App.buzz("star"))
	print_card.stamped.connect(func() -> void:
		main.sound.play("sfx_stamp")
		App.buzz("stamp"))

	hint = TextureRect.new()
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hint.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hint.stretch_mode = TextureRect.STRETCH_SCALE
	root.add_child(hint)

	if App.args.has("vf"):
		var p: PackedStringArray = String(App.args["vf"]).split(",")
		finder_frac = Vector2(float(p[0]), float(p[1]))
	hint.visible = false
	_refresh()


func _button(pressed: Callable) -> TextureButton:
	var b := TextureButton.new()
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_SCALE
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.pressed.connect(pressed)
	root.add_child(b)
	return b


## 도구를 들었다(id) / 넣었다(""). 카메라면 뷰파인더를 처음 만질 때까지 안내를 띄운다.
func set_tool(id: String) -> void:
	tool = id
	active = id == "camera"
	if swap_btn:
		_draw_buttons()
	_refresh()


## 렌즈를 바꾼다: 괄호가 그 자리에서 줄거나 늘어난다.
func set_lens(i: int, quiet := false) -> void:
	lens = clampi(i, 0, Shot.LENSES.size() - 1)
	_draw_buttons()
	if quiet:
		side_cells = Shot.LENSES[lens]
		_size_finder()
	else:
		lens_changed.emit(lens)


func set_zoom(z: float) -> void:
	zoom = z
	_draw_buttons()


## 이 화면 점이 단추 위인지.
func on_button(p: Vector2) -> bool:
	return [shutter, lens_btn, swap_btn, put_btn, zoom_btn].any(func(b: TextureButton) -> bool: return b.visible and b.get_rect().has_point(p))


func _draw_buttons() -> void:
	var power := FieldArt.text_image("b11", "%d×" % roundi(zoom), PixelArt.COL["ink"])
	var label := FieldArt.text_image("b11", Shot.LENS_LABELS[lens], PixelArt.COL["ink"])
	var other := FieldArt.icon("binoculars" if tool == "camera" else "camera")
	for p: Array in [[lens_btn, label], [swap_btn, other], [zoom_btn, power]]:
		var b: TextureButton = p[0]
		b.texture_normal = PixelArt.texture(FieldArt.button(p[1], BUTTON_W))
		b.texture_pressed = PixelArt.texture(FieldArt.button(p[1], BUTTON_W, 34, true))
		b.size = Vector2(b.texture_normal.get_size()) * main.ui_cell()


func _process(delta: float) -> void:
	var want: float = Shot.LENSES[lens]
	if side_cells != want:
		side_cells = move_toward(side_cells, want, 36.0 * delta / LENS_SEC)
		_size_finder()


## 괄호 크기를 지금 렌즈에 맞춘다. 가운데는 그대로 둔다.
func _size_finder() -> void:
	var vs: Vector2 = main.view_px
	var side := minf(side_cells * float(main.bg_px), 0.8 * minf(vs.x, vs.y))
	finder.size = Vector2(side, side).round()
	_place_finder()


## 가방이 움직이거나 열려 있는 동안 누를 수 없게 한다. 보이는 정도는 set_fade.
func set_hidden(h: bool) -> void:
	hidden = h
	_refresh()


## 가방을 미는 만큼 뷰파인더·셔터·안내가 사라진다 (1 = 다 보임).
func set_fade(a: float) -> void:
	if is_equal_approx(a, fade):
		return
	fade = a
	_refresh()


## 뷰파인더 괄호의 색 (0 = 먹색, 1 = 밝은 색. main.line_light).
func set_line(light: float) -> void:
	var c := PixelArt.line_color(light)
	if not c.is_equal_approx(finder.color):
		finder.color = c
		finder.light = light
		finder.queue_redraw()


func _refresh() -> void:
	var show := active and fade > 0.0
	for n in [finder, shutter, hint, lens_btn, swap_btn, put_btn, zoom_btn]:
		n.modulate.a = fade
	finder.visible = show
	shutter.visible = show
	shutter.disabled = not (active and not hidden)
	lens_btn.visible = show
	lens_btn.disabled = shutter.disabled
	for b: TextureButton in [swap_btn, put_btn]:   # 카메라와 쌍안경 둘 다
		b.visible = tool != "" and fade > 0.0
		b.disabled = tool == "" or hidden
	zoom_btn.visible = tool == "binoculars" and fade > 0.0
	zoom_btn.disabled = hidden
	hint.visible = show and not hint_done


func on_resized() -> void:
	var vs: Vector2 = main.view_px
	root.position = Vector2.ZERO
	root.size = vs
	flash.position = Vector2.ZERO
	flash.size = vs
	var ins := UiStyle.insets()
	var cell: float = main.bg_px
	finder.cell_px = cell
	finder.ui_px = main.ui_cell()
	# 셔터는 칸 느낌이 나게 정수 배로 키우되 손가락 크기(64dp)보다 작아지지 않게.
	# 자리는 닫힌 가방의 화살표 위 (시스템 제스처 영역보다도 위)
	var k := maxf(round(cell), ceilf(dp(64) / SHUTTER_CELLS))
	shutter.size = Vector2.ONE * SHUTTER_CELLS * k
	var bottom := minf(main.bag.hint_top_px() - dp(14), vs.y - ins.w - dp(20))
	shutter.position = Vector2(round((vs.x - shutter.size.x) * 0.5), round(bottom - shutter.size.y))
	var u: int = main.ui_cell()
	_draw_buttons()
	var off := minf(vs.x * BUTTON_OFF, dp(150))
	var mid := shutter.position.y + shutter.size.y * 0.5
	lens_btn.position = Vector2(vs.x * 0.5 - off - lens_btn.size.x * 0.5, mid - lens_btn.size.y * 0.5).round()
	zoom_btn.position = lens_btn.position
	swap_btn.position = Vector2(vs.x * 0.5 + off - swap_btn.size.x * 0.5, mid - swap_btn.size.y * 0.5).round()
	_draw_put(u, ins)
	var hint_img := PixelArt.note(PixelArt.note_lines(String(Texts.get_text("camera_hint")), int(vs.x) / u))
	hint.texture = PixelArt.texture(hint_img)
	hint.size = Vector2(hint_img.get_size()) * u
	hint.position = Vector2(round((vs.x - hint.size.x) * 0.5), shutter.position.y - dp(12) - hint.size.y)
	_size_finder()
	_place_tags()


## 왼쪽 위의 '‹ 도구 넣기': 도감의 '‹ 가방'과 같은 틀과 자리다. 넓은 화면에서도 화면 왼쪽 끝에 둔다.
func _draw_put(u: int, ins: Vector4) -> void:
	var img := Image.create_empty(int(main.view_px.x) / u, 18, false, Image.FORMAT_RGBA8)
	img = img.get_region(PixelArt.back_tag(img, Vector2i.ZERO, Texts.get_text("put_away")))
	put_btn.texture_normal = PixelArt.texture(PixelArt.scaled(img, u))
	var size := Vector2(img.get_size()) * u
	var room := Vector2.ONE * maxf(dp(8), (dp(UiStyle.TOUCH_DP) - size.y) * 0.5)
	put_btn.size = size + 2.0 * room
	put_btn.position = Vector2(ins.x + 12 * u, ins.y + 8 * u) - room


## 알림(Notice)의 아래끝이 놓일 화면 y: 도구 줄 위, 안내가 떠 있으면 그 위.
func notice_bottom() -> float:
	if hint.visible:
		return hint.position.y
	if main.bino_ui.hint.visible:
		return main.bino_ui.hint.position.y
	if tool != "":
		return minf(shutter.position.y, swap_btn.position.y)
	return main.bag.hint_top_px() - dp(6)


## 새를 찍을 수 있는 화면 띠 (위·아래 화면 요소를 뺀 곳, 화면 화소): x = 위, y = 아래.
func play_band_px() -> Vector2:
	return Vector2(UiStyle.insets().y + dp(64), shutter.position.y - dp(8))


func _place_finder() -> void:
	var vs: Vector2 = main.view_px
	var band := play_band_px()
	var top := band.x
	var bottom := band.y
	var half := finder.size * 0.5
	var c := finder_frac * vs
	var beyond := minf(main.view_rect().position.x * main.bg_px, finder.size.x * OVER)   # 화면 왼쪽 밖의 배경 (오른쪽도 같다)
	var side: float = half.x + (dp(4) if beyond < dp(4) else -beyond)
	c.x = clampf(c.x, side, vs.x - side)
	c.y = clampf(c.y, top + half.y, maxf(top + half.y, bottom - half.y))
	finder.position = (c - half).round()
	# 풀밭 아래쪽의 새를 담으면 괄호 아래의 별이 셔터에 가린다. 네 칸 여유가 생겨야 도로 내려온다(손가락 떨림에 오르내리지 않게)
	var need: float = (16.0 if finder.above else 12.0) * finder.ui_px
	finder.above = finder.position.y + finder.size.y + need > shutter.position.y
	finder.queue_redraw()


## 이름표 자리: 위쪽 가운데부터 아래로 이어 놓는다 (anchor = 그림 가운데 x, 틀 아래끝 y).
func _place_tags() -> void:
	var vs: Vector2 = main.view_px
	var u: int = main.ui_cell()
	var top := UiStyle.insets().y + TAG_TOP * u
	for tv in tags:
		var f: Rect2i = tv.info.get("frame", Rect2i())
		tv.anchor = Vector2(vs.x * 0.5, top + (f.size.y) * u)
		top += tv.image_size().y + TAG_GAP * u


## 이 화면 점이 뷰파인더를 잡은 것인지 (손가락이라 조금 넉넉하게).
func finder_hit(p: Vector2) -> bool:
	return finder.get_rect().grow(dp(12)).has_point(p)


func move_finder_by(delta_px: Vector2) -> void:
	finder_frac += delta_px / main.view_px
	_place_finder()
	_clamp_frac()


func move_finder_to(p: Vector2) -> void:
	finder_frac = p / main.view_px
	_place_finder()
	_clamp_frac()


func _clamp_frac() -> void:
	finder_frac = (finder.position + finder.size * 0.5) / main.view_px


## 뷰파인더가 덮는 월드 범위 (배경 칸).
func finder_world_rect() -> Rect2:
	var cam_top_left: Vector2 = main.view_rect().position
	return Rect2(cam_top_left + finder.position / main.bg_px, finder.size / main.bg_px)


func hide_hint() -> void:
	hint_done = true
	hint.visible = false


## 셔터: 0~0.12초 번쩍 (flash 색 알파 0.8 → 0, ease-out).
func flash_now() -> void:
	if flash_tween:
		flash_tween.kill()
	flash.color = Color(PixelArt.COL["flash"], 0.8)
	flash_tween = create_tween()
	flash_tween.tween_property(flash, "color:a", 0.0, 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


## 찍은 사진을 인화지로 보인다 (main._on_shutter가 만든 것). 괄호에서 먼 쪽에 나온다.
func show_print(shot: Dictionary) -> void:
	_clear_tags()
	var left: bool = finder.position.x + finder.size.x * 0.5 > main.view_px.x * 0.5
	print_card.start(shot, main.ui_cell(), main.view_px, left, UiStyle.insets().y, main.sharp_mat, TAG_START)
	main.sound.play("sfx_print", TAG_START)


## 나온 인화지를 누른 것인지. 들어오는 동안에는 다 들어왔을 자리로 본다.
func print_hit(p: Vector2) -> bool:
	return print_card.can_tap() and Rect2(print_card.home, print_card.pic.size).has_point(p)


## 빈 사진: '괄호 안에 새가 없어요' 같은 까닭 한 줄 (Shot.why_missed).
func show_empty(line: String, sec := TAG_STAY) -> void:
	_clear_tags()
	var tv := _new_tag()
	tv.start_note([line], main.ui_cell(), TAG_START, sec)
	_place_tags()


func _clear_tags() -> void:
	for tv in tags:
		tv.queue_free()
	tags.clear()


func _new_tag() -> TagView:
	var tv := TagView.new()
	tv.fit_width(main.view_px.x, main.ui_cell())
	root.add_child(tv)
	tags.append(tv)
	tv.stamped.connect(func() -> void:
		main.sound.play("sfx_stamp")
		App.buzz("stamp"))
	tv.finished.connect(func() -> void:
		tags.erase(tv)
		tv.queue_free())
	return tv


func tags_showing() -> int:
	return tags.size()
