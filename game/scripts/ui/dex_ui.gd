extends CanvasLayer
## 도감: 0단계 10칸 격자와 종마다 도감 쪽 (디자인 원본 1104 쌍안경·도장 '도감_쪽', 칸 그림 PixelArt).
## 격자: 위 띠(돌아가기 '‹ 가방', 제목, 찾은 수·완성 수), 칸마다 새 그림·이름·작은 도장('동정'·'사진', 없는 것은 옅게).
##   못 찾은 칸은 실루엣과 '???'. 열 수는 화면 폭에 따라 짝수(폴더블 접는 선에서 깔끔하게 나뉘게).
## 도감 쪽: 그림판(새), 국명, 영명·학명, 몸길이·상태, 설명(`05_도감 글.md`), 큰 도장 두 칸과 날짜·횟수, '한 쪽 완성'.
##   그동안 새로 받은 도장은 쪽을 펼친 뒤 0.35초·0.55초에 찍힌다(찍힘 0.10초, 도장 칸 2 → 1.5 → 1배).
##   그림판을 누르면 수채 도판('Aves (Korea) 조류 도감', 결정 기록 2026-11-06·07)이 그 자리에 붙고, 다시 누르거나 뒤로
##   가면 떨어진다. 쪽과 함께 넘어가서 설명을 읽으며 볼 수 있다(디자인 원본 1224).
## 그림은 UI 칸(main.ui_cell(), 폰 4화소)으로 그리고 정수배로 키운다. 새 그림만 칸 경계 섞기 재질로 그린다.

const PAGE_MAX := 300            # 쪽의 글·그림 폭 (칸). 넓은 화면은 가운데에 둔다
const GAP := 6                   # 격자 칸 사이 (칸)
const CARD_MIN := 116            # 격자 칸 최소 폭 (칸)
const CARD_LINE := 76            # 격자 칸: 발끝 줄 (칸 위끝에서)
const STAMP_AT := [0.35, 0.55]   # 도감 쪽: 새 도장이 닿는 때
const STAMP_SEC := 0.10
const PLATE_DROP := 6            # 수채 도판은 이만큼(칸) 위에서 내려와 붙는다
const PLATE_DROP_SEC := 0.20
const PLATE_IN_SEC := 0.12       # 붙을 때와 뗄 때 알파
const PLATE_OUT_SEC := 0.25

var main: Node
var db: SpeciesDB
var collection: Collection
var sharp_mat: ShaderMaterial
var shadow_mat: ShaderMaterial   # 못 찾은 새: 같은 셰이더로 모양만 한 색
var u := 4
var root: Control
var band: TextureRect
var band_back := Rect2()         # 격자 위 띠의 돌아가기 자리 (화면 화소)
var scroll: ScrollContainer
var grid: GridContainer
var page_scroll: ScrollContainer
var page_box: Control
var page_pic: TextureRect
var page := {}                   # PixelArt.dex_page 결과
var page_sp := {}
var page_x := 0.0                # 쪽 그림의 화면 왼쪽 (화소)
var page_t := -1.0               # 쪽을 펼친 뒤 지난 시간 (도장 찍는 움직임)
var pending: Array[String] = []  # 이번에 찍는 도장
var fly := {}                    # 도장 종류 → TextureRect
var plate: Control               # 수채 도판. 쪽 그림 위에 있어서 쪽을 넘기면 같이 움직인다
var plate_pic: TextureRect
var plate_card: TextureRect      # 도판 자리만 뚫린 종이 (도판 위, PixelArt.plate_card)
var plate_on := false            # 붙어 있다 (떼면 바로 false이고, 그림은 잠깐 남아 사라진다)
var plate_t := 0.0               # 붙이고 지난 시간
var plate_at := Vector2.ZERO     # 붙은 자리 (쪽 안, 화소)
var press_at := Vector2.ZERO


func setup(main_node: Node, species_db: SpeciesDB, coll: Collection, mat: ShaderMaterial) -> void:
	main = main_node
	db = species_db
	collection = coll
	sharp_mat = mat
	shadow_mat = mat.duplicate()
	shadow_mat.set_shader_parameter("silhouette", 1.0)
	shadow_mat.set_shader_parameter("silhouette_color", PixelArt.COL["crease"])
	layer = 20

	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var bg := ColorRect.new()
	bg.color = PixelArt.COL["paper"]
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)

	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER   # 끌어서 넘기고 막대는 그리지 않는다(칸 자리를 먹지 않게)
	root.add_child(scroll)
	grid = GridContainer.new()
	scroll.add_child(grid)
	band = _rect(root)
	band.mouse_filter = Control.MOUSE_FILTER_STOP
	band.gui_input.connect(_on_band_input)

	page_scroll = ScrollContainer.new()
	page_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	page_scroll.visible = false
	root.add_child(page_scroll)
	page_box = Control.new()
	page_box.mouse_filter = Control.MOUSE_FILTER_PASS
	page_scroll.add_child(page_box)
	page_pic = _rect(page_box)
	page_pic.mouse_filter = Control.MOUSE_FILTER_PASS
	page_pic.gui_input.connect(_on_page_input)
	for kind in ["seen", "photo"]:
		fly[kind] = _rect(page_box)

	plate = Control.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE   # 누르기와 넘기기는 아래의 쪽 그림이 받는다
	page_box.add_child(plate)
	plate_pic = _rect(plate)
	plate_pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	plate_card = _rect(plate)
	_clear_plate()
	visible = false


func _rect(parent: Node) -> TextureRect:
	var t := TextureRect.new()
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	parent.add_child(t)
	return t


func _show(t: TextureRect, img: Image) -> void:
	t.texture = PixelArt.texture(img)
	t.size = Vector2(img.get_size()) * u
	t.custom_minimum_size = t.size


func is_open() -> bool:
	return visible


## 도감 쪽이 열려 있는지 (자체 시험·화면 캡처용).
func page_open() -> bool:
	return visible and page_scroll.visible


func plate_open() -> bool:
	return page_open() and plate_on


func open() -> void:
	main.sound.play("sfx_dex_open")
	visible = true
	page_scroll.visible = false
	_clear_plate()
	refresh()


func close() -> void:
	main.sound.play("sfx_dex_close")
	visible = false
	page_scroll.visible = false
	_clear_plate()
	page_t = -1.0


## 뒤로 가기: 수채 도판 → 도감 쪽 → 격자 차례로 닫는다. 닫은 것이 있으면 true.
func back() -> bool:
	if plate_open():
		hide_plate()
		return true
	if page_scroll.visible:
		close_page()
		return true
	if visible:
		close()
		return true
	return false


func on_resized() -> void:
	if not visible:
		return
	refresh()
	if page_scroll.visible and not page_sp.is_empty():
		_render_page(page_sp, false)
		if plate.visible:
			_lay_plate()


func _cells() -> Vector2i:
	var vs: Vector2 = main.view_px
	return Vector2i(int(vs.x) / u, int(ceil(vs.y / u)))


# ---- 격자 ----

func refresh() -> void:
	u = main.ui_cell()
	var vs: Vector2 = main.view_px
	var cells := _cells()
	root.position = Vector2.ZERO
	root.size = vs
	# 위 띠: 돌아가기, 제목, 찾은 수 · 완성 수
	var W := cells.x
	var M := 12 + maxi(0, (W - PAGE_MAX) / 2)
	var img := Image.create_empty(W, 35, false, Image.FORMAT_RGBA8)
	img.fill(PixelArt.COL["paper_lo"])
	img.fill_rect(Rect2i(0, 34, W, 1), PixelArt.COL["crease"])
	var bt := PixelArt.text("g9", String(Texts.get_text("back_bag")), PixelArt.COL["ink"])
	var back := Rect2i(M, 8, 1 + PixelArt.BACK_PAD_L + int(bt["w"]) + PixelArt.BACK_PAD_R + 1, 18)
	PixelArt.tag_frame(img, back)
	PixelArt.put_text(img, bt, back.position.x + 1 + PixelArt.BACK_PAD_L, back.position.y + 4)
	var title := PixelArt.text("b11", String(Texts.get_text("dex")), PixelArt.COL["ink"])
	PixelArt.put_text(img, title, back.end.x + 8, 12)
	var count := "%d / %d" % [collection.found_count(), db.list.size()]
	var done := collection.complete_count()
	if done > 0:
		count += " · " + Texts.fmt("done_count", done)
	var ct := PixelArt.text("g9", count, PixelArt.COL["ink_soft"])
	PixelArt.put_text(img, ct, W - M - int(ct["w"]), 13)
	_show(band, img)
	band.position = Vector2.ZERO
	band_back = Rect2(Vector2(back.position) * u, Vector2(back.size) * u).grow(UiStyle.dp(8, App.density()))
	# 칸
	for c in grid.get_children():
		c.queue_free()
	var inner := W - 2 * M
	var cols := maxi(2, (inner + GAP) / (CARD_MIN + GAP))
	cols -= cols % 2
	cols = clampi(cols, 2, 8)
	var card_w := (inner - GAP * (cols - 1)) / cols
	grid.columns = cols
	grid.add_theme_constant_override("h_separation", GAP * u)
	grid.add_theme_constant_override("v_separation", GAP * u)
	var card_h := _card_height(card_w)
	for sp in db.list:
		grid.add_child(_card(sp, card_w, card_h))
	scroll.position = Vector2(M * u, 41 * u)
	scroll.size = Vector2(inner * u, vs.y - 41 * u)


func _name_lines(sp: Dictionary, card_w: int) -> PackedStringArray:
	if not collection.is_found(sp["id"]):
		return PackedStringArray([String(Texts.get_text("unknown"))])
	return PixelArt.wrap_lines("b11", Texts.name(sp), card_w - 8)


func _card_height(card_w: int) -> int:
	var lines := 1
	for sp in db.list:
		lines = maxi(lines, _name_lines(sp, card_w).size())
	return _name_top(card_w) + lines * 13 + 4 + 13 + 8


## 이름 줄 위끝: 발끝 줄 아래로 내려가는 꼬리(가장 긴 것)보다 아래.
func _name_top(card_w: int) -> int:
	var tail := 0.0
	for sp in db.list:
		tail = maxf(tail, SpeciesDB.below_feet(sp) * _card_scale(sp, card_w))
	return CARD_LINE + int(ceil(tail)) + 6


## 새마다 칸에 맞게 키우되, 가장 큰 새의 배율의 2배를 넘지 않게 한다(칸, 새 그림 1칸 = 몇 UI 칸).
## 그래서 작은 새도 잘 보이면서 큰 새·작은 새의 크기 차이가 어느 정도 남는다.
func _card_scale(sp: Dictionary, card_w: int) -> float:
	var area := Vector2(card_w - 12, CARD_LINE - 8)
	var biggest := Vector2.ZERO
	for s in db.list:
		biggest = biggest.max(Vector2(SpeciesDB.sprite_size(s, "stand").x, SpeciesDB.feet_row(s) + 1))
	var shared := minf(area.x / biggest.x, area.y / biggest.y)
	var size := Vector2(SpeciesDB.sprite_size(sp, "stand").x, SpeciesDB.feet_row(sp) + 1)
	return minf(minf(area.x / size.x, area.y / size.y), shared * 2.0)


func _card(sp: Dictionary, card_w: int, card_h: int) -> TextureButton:
	var id: String = sp["id"]
	var found := collection.is_found(id)
	var img := Image.create_empty(card_w, card_h, false, Image.FORMAT_RGBA8)
	img.fill(PixelArt.COL["crease"])
	img.fill_rect(Rect2i(1, 1, card_w - 2, card_h - 2), PixelArt.COL["paper_lo"])
	var y := _name_top(card_w)
	for line in _name_lines(sp, card_w):
		var t := PixelArt.text("b11", line, PixelArt.COL["ink"] if found else PixelArt.COL["ink_soft"])
		PixelArt.put_text(img, t, (card_w - int(t["w"])) / 2, y)
		y += 13
	if found:
		var a := PixelArt.stamp("seen", "mini" if collection.has_seen(id) else "mini_off")
		var b := PixelArt.stamp("photo", "mini" if collection.has_photo(id) else "mini_off")
		var x := (card_w - a.get_width() - 2 - b.get_width()) / 2
		PixelArt.put(img, a, Vector2i(x, y + 4))
		PixelArt.put(img, b, Vector2i(x + a.get_width() + 2, y + 4 + (a.get_height() - b.get_height()) / 2))
	var btn := TextureButton.new()
	btn.texture_normal = PixelArt.texture(img)
	btn.ignore_texture_size = true
	btn.stretch_mode = TextureButton.STRETCH_SCALE
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.custom_minimum_size = Vector2(card_w, card_h) * u
	btn.disabled = not found
	# 새 그림: 발끝 줄에 맞춘다 (꼬리는 줄 아래로 내려간다)
	var pic := TextureRect.new()
	pic.texture = sp["tex"]["stand"]
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pic.material = sharp_mat if found else shadow_mat
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var k := _card_scale(sp, card_w) * u
	var tex_size := Vector2(pic.texture.get_size())
	pic.size = (tex_size * k).round()
	pic.position = Vector2(round((card_w * u - pic.size.x) * 0.5), round(CARD_LINE * u - (SpeciesDB.feet_row(sp) + 1) * k))
	btn.add_child(pic)
	btn.pressed.connect(func() -> void:   # 끌어서 넘기려고 짚은 것일 수 있어, 소리는 뗄 때 낸다
		main.sound.play("sfx_dex_card")
		main.sound.play("sfx_dex_detail")
		show_detail(sp))
	return btn


func _on_band_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
		if band_back.has_point(ev.position):
			close()


# ---- 도감 쪽 ----

## 종의 도감 쪽을 펼친다. animate면 그동안 새로 받은 도장을 찍는 움직임을 보인다.
func show_detail(sp: Dictionary, animate := true) -> void:
	_clear_plate()
	page_scroll.scroll_vertical = 0
	_render_page(sp, animate)


## 도감 쪽 그림을 (다시) 그린다. 수채 도판·넘긴 자리는 그대로 둔다.
func _render_page(sp: Dictionary, animate: bool) -> void:
	u = main.ui_cell()
	page_sp = sp
	var cells := _cells()
	var number := db.list.find(sp) + 1
	var e := collection.entry(sp["id"])
	pending.clear()
	if animate:
		pending = collection.unshown(sp["id"])
	page = PixelArt.dex_page(sp, e, number, db.list.size(), cells.x, cells.y, pending)
	_show(page_pic, page["img"])
	page_pic.position = Vector2.ZERO
	page_box.custom_minimum_size = page_pic.size
	page_scroll.position = Vector2.ZERO
	page_scroll.size = main.view_px
	page_scroll.visible = true
	for kind in fly:
		fly[kind].visible = false
		if kind in pending:
			var big := PixelArt.scaled(PixelArt.stamp(kind), 2)
			fly[kind].texture = PixelArt.texture(big)
	page_t = 0.0 if not pending.is_empty() else -1.0


func close_page() -> void:
	main.sound.play("sfx_ui_back")
	page_scroll.visible = false
	_clear_plate()
	page_t = -1.0
	refresh()


func _process(delta: float) -> void:
	if not page_open():
		return
	_move_plate(delta)
	if page_t >= 0.0:
		_move_stamps(delta)


func _move_stamps(delta: float) -> void:
	var before := page_t
	page_t += delta
	var landed := 0
	for i in pending.size():
		var kind := pending[i]
		var at: float = STAMP_AT[i]
		var r: Rect2i = page["stamps"][kind]
		var t: TextureRect = fly[kind]
		var k := 1.0
		if page_t < at - STAMP_SEC:
			t.visible = false
			continue
		elif page_t < at - STAMP_SEC * 0.5:
			k = 2.0
		elif page_t < at:
			k = 1.5
		else:
			landed += 1
			if before < at:
				main.sound.play("sfx_stamp")
		t.visible = true
		var sz := Vector2(r.size) * u * k
		t.size = sz.round()
		t.position = ((Vector2(r.position) + Vector2(r.size) * 0.5) * u - sz * 0.5).round()
	if landed == pending.size():
		for kind in pending:
			collection.mark_shown(page_sp["id"], kind)
		collection.save()
		pending = []
		page_t = -1.0
		# 다 찍었다: 도장을 그림에 넣고 '한 쪽 완성'까지 다시 그린다
		_render_page(page_sp, false)


func _on_page_input(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT):
		return
	if ev.pressed:
		press_at = ev.position
		return
	if ev.position.distance_to(press_at) > UiStyle.dp(12, App.density()):
		return   # 끌어서 넘긴 것
	var p: Vector2 = ev.position / u
	if Rect2(page["back"]).grow(2.0).has_point(p):
		close_page()
	elif Rect2(page["board"]).grow(4.0).has_point(p):   # 붙은 도판 종이의 폭과 같다 (폰)
		if plate_on:
			hide_plate()
		else:
			show_plate()


# ---- 수채 도판 ----

## 지금 펼친 쪽의 그림판 자리에 수채 도판을 붙인다. 도판이 없는 종은 그대로 둔다.
func show_plate() -> void:
	if page_sp["plate"] == "":
		return
	plate_pic.texture = load(page_sp["plate"])
	_lay_plate()
	plate_on = true
	plate_t = 0.0
	plate.visible = true
	main.sound.play("sfx_dex_detail")


## 도판을 뗀다. 0.25초 동안 사라진다.
func hide_plate() -> void:
	plate_on = false
	main.sound.play("sfx_ui_back")


## 움직임 없이 바로 치운다 (쪽을 닫거나 다른 쪽을 펼 때).
func _clear_plate() -> void:
	plate_on = false
	plate.visible = false
	plate.modulate.a = 0.0


## 종이와 도판을 지금 화면 폭에 맞춰 놓는다.
func _lay_plate() -> void:
	var card := PixelArt.plate_card(_cells().x, plate_pic.texture.get_size())
	var pic: Rect2i = card["pic"]
	_show(plate_card, card["img"])
	plate_pic.position = Vector2(pic.position) * u
	plate_pic.size = Vector2(pic.size) * u
	plate_at = Vector2(card["pos"]) * u
	plate.position = plate_at


func _move_plate(delta: float) -> void:
	if not plate.visible:
		return
	plate_t += delta
	plate.modulate.a = move_toward(plate.modulate.a, 1.0 if plate_on else 0.0, delta / (PLATE_IN_SEC if plate_on else PLATE_OUT_SEC))
	plate.visible = plate_on or plate.modulate.a > 0.0
	if plate_on:
		var drop := (1.0 - Binoculars.ease_out_cubic(minf(plate_t / PLATE_DROP_SEC, 1.0))) * PLATE_DROP
		plate.position = plate_at - Vector2(0.0, round(drop * u))
