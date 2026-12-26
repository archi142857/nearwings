extends CanvasLayer
## 도감: 종 격자, 목표(탐조 빙고와 야장 스티커), 종마다 도감 쪽 (디자인 원본 1104 쌍안경·도장 '도감_쪽', 칸 그림 PixelArt·DexPages).
## 격자: 위 띠(돌아가기 '‹ 가방', 제목, 찾은 수·받은 별), 그 아래 '새 | 목표' 탭. 칸마다 새 그림·이름·작은 도장('동정'·'사진',
##   없는 것은 옅게)과 받은 별. 못 찾은 칸은 실루엣과 '???', 언제 볼 수 있는지이고 누르면 단서 쪽이 열린다.
##   열 수는 화면 폭에 따라 짝수(폴더블 접는 선에서 깔끔하게 나뉘게).
## 도감 쪽: 그림판(새), 국명, 영명·학명, 몸길이·상태, 설명(`05_도감 글.md`), 큰 도장 두 칸과 날짜·횟수, '한 쪽 완성'.
##   그동안 새로 받은 도장은 쪽을 펼친 뒤 0.35초·0.55초에 찍힌다(찍힘 0.10초, 도장 칸 2 → 1.5 → 1배).
##   그림판을 누르면 수채 도판('Aves (Korea) 조류 도감', 결정 기록 2026-11-06·07)이 그 자리에 붙고, 다시 누르거나 뒤로
##   가면 떨어진다. 쪽과 함께 넘어가서 설명을 읽으며 볼 수 있다(디자인 원본 1224).
## 사진 쪽('설명 | 사진' 탭): 앉은·나는·흔한 행동·대표 행동 네 칸에 내가 찍은 사진과 별이 남는다. 누르면 크게 보고 그 행동의 설명을 읽는다.
## 그림은 UI 칸(main.ui_cell(), 폰 4화소)으로 그리고 정수배로 키운다. 새 그림과 사진만 칸 경계 섞기 재질로 그린다.

const GAP := 6                   # 격자 칸 사이 (칸)
const CARD_MIN := 116            # 격자 칸 최소 폭 (칸)
const CARD_LINE := 76            # 격자 칸: 발끝 줄 (칸 위끝에서)
const STAMP_AT := [0.35, 0.55]   # 도감 쪽: 새 도장이 닿는 때
const STAMP_SEC := 0.10
const PLATE_DROP := 6            # 수채 도판은 이만큼(칸) 위에서 내려와 붙는다
const PLATE_DROP_SEC := 0.20
const PLATE_IN_SEC := 0.12       # 붙을 때와 뗄 때 알파
const PLATE_OUT_SEC := 0.25
const TABS_Y := 41               # 격자의 탭 (칸)
const LIST_Y := 66               # 격자와 목표가 시작하는 줄 (칸)
const FLIP_DP := 40.0             # 쪽을 이만큼 넘게 옆으로 밀면 앞뒤 새의 쪽으로 넘어간다
const FLIP_FAST := 300.0         # 그보다 짧아도 1초에 이만큼(dp)보다 빠르게 밀고 놓으면 넘어간다
const FLIP_END := 0.3            # 더 넘길 쪽이 없으면 손가락의 이만큼만 따라온다
const FLIP_SEC := 0.18
const FLIP_CELLS := 22.0         # 새 쪽이 들어오기 시작하는 자리 (칸)
const SURE_SEC := 2.5            # '다음 판으로'를 누른 뒤 한 번 더 누르기를 기다리는 시간
const VIEW_SEC := 0.16           # 사진을 크게 볼 때 떠오르는 시간
const VIEW_DIM := 0.55           # 그때 뒤를 어둡게 하는 정도
const VIEW_BUTTON_H := 34        # 저장·보내기 단추 (칸)

var main: Node
var db: SpeciesDB
var collection: Collection
var sharp_mat: ShaderMaterial
var shadow_mat: ShaderMaterial   # 못 찾은 새: 같은 셰이더로 모양만 한 색
var u := 4
var top := 0                     # 노치와 카메라 구멍을 피해 내리는 칸
var low := 0                     # 홈 막대를 피해 비우는 칸
var root: Control
var band: TextureRect
var band_back := Rect2()         # 격자 위 띠의 돌아가기 자리 (화면 화소)
var scroll: TouchScroll
var list: MarginContainer        # 격자와 목표를 담는다. 맨 아래에 홈 막대 자리를 비운다
var grid: GridContainer
var notch: ColorRect             # 노치 자리: 위 띠와 같은 색이고, 쪽을 내려 읽어도 그대로다
var page_scroll: TouchScroll
var page_box: Control
var page_paper: ColorRect        # 쪽 그림 아래에 까는 종이: 홈 막대 자리에 격자가 비치지 않게
var page_pic: TextureRect
var page := {}                   # PixelArt.dex_page 결과
var page_sp := {}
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
var tab := "birds"               # 격자의 탭: birds, goals
var tabs: TextureRect
var tabs_room: Control           # 탭을 누르는 자리: 보이는 탭보다 위아래로 넓다
var tab_rects: Array[Rect2i] = []
var goals_pic: TextureRect
var goals := {}                  # DexPages.goals_page 결과
var sure_left := 0.0             # '다음 판으로'를 한 번 눌렀다: 이 안에 한 번 더 누르면 바뀐다
var page_kind := "text"          # 쪽의 탭: text(설명), photos(사진), clue(못 찾은 새)
var page_pick := "text"          # 마지막에 고른 탭. 새 도장을 찍은 쪽이나 못 찾은 새를 지나도 다음 쪽은 이 탭으로 펼친다
var page_under: Control          # 쪽을 옆으로 넘기는 동안 뒤에 깔리는 빈 종이 (격자가 비치지 않게)
var flip_t := 1.0                # 쪽이 제자리로 미끄러지기 시작한 뒤 지난 정도 (0 → 1)
var flip_x := 0.0                # 그때의 자리 (화소)와 알파
var flip_a := 0.0
var pulled := false              # 쪽을 옆으로 끄는 중이다
var from_park := false           # 공원에서 인화지를 눌러 바로 펼친 쪽: 닫으면 격자 대신 공원으로 돌아간다
var page_tabs: TextureRect
var page_tab_rects: Array[Rect2i] = []
var photos := {}                 # 칸 → TextureRect (찍은 사진)
var viewer: Control              # 사진 크게 보기
var view_dim: ColorRect
var view_pic: TextureRect
var view_photo: TextureRect
var view_t := 0.0
var view_on := false
var view_slot := ""              # 크게 보고 있는 칸
var view_saved := false          # 크게 본 사진을 엽서로 남겼는지
var card_tex := {}               # 격자 칸 그림: 종 → [_card_key, Texture2D]
var plate_of := ""               # 지금 쪽의 수채 도판 파일
var plate_tex: Texture2D = null  # 다 읽은 그 도판
var plate_asked: Array[String] = []   # 다른 스레드에서 읽고 있는 도판들
var view_bar_y := 0.0            # 단추 줄의 위끝 (화면 화소)
var view_save: TextureButton     # '사진첩에 저장' (엽서 한 장으로, Share)
var view_send: TextureButton     # '보내기'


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

	scroll = TouchScroll.new()
	root.add_child(scroll)
	list = MarginContainer.new()
	scroll.add_child(list)
	grid = GridContainer.new()
	list.add_child(grid)
	goals_pic = _rect(list)
	goals_pic.mouse_filter = Control.MOUSE_FILTER_PASS
	goals_pic.gui_input.connect(_on_goals_input)
	goals_pic.visible = false
	tabs_room = Control.new()
	tabs_room.gui_input.connect(_on_tabs_input)
	root.add_child(tabs_room)
	tabs = _rect(tabs_room)
	band = _rect(root)
	band.mouse_filter = Control.MOUSE_FILTER_STOP
	band.gui_input.connect(_on_band_input)

	page_under = Control.new()
	page_under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page_under.visible = false
	root.add_child(page_under)
	for c: String in ["paper", "paper_lo", "crease"]:   # 종이, 위 띠, 띠 아래 선
		var r := ColorRect.new()
		r.color = PixelArt.COL[c]
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page_under.add_child(r)

	page_scroll = TouchScroll.new()
	page_scroll.visible = false
	root.add_child(page_scroll)
	page_box = Control.new()
	page_box.mouse_filter = Control.MOUSE_FILTER_PASS
	page_scroll.add_child(page_box)
	page_paper = ColorRect.new()
	page_paper.color = PixelArt.COL["paper"]
	page_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page_box.add_child(page_paper)
	page_pic = _rect(page_box)
	page_pic.mouse_filter = Control.MOUSE_FILTER_PASS
	page_pic.gui_input.connect(_on_page_input)
	for kind in ["seen", "photo"]:
		fly[kind] = _rect(page_box)
	for slot: String in Shot.SLOTS:
		photos[slot] = _rect(page_box)
		photos[slot].texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		photos[slot].material = sharp_mat
	page_tabs = _rect(page_box)

	plate = Control.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE   # 누르기와 넘기기는 아래의 쪽 그림이 받는다
	page_box.add_child(plate)
	plate_pic = _rect(plate)
	plate_pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	plate_card = _rect(plate)

	notch = ColorRect.new()
	notch.color = PixelArt.COL["paper_lo"]
	notch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(notch)

	viewer = Control.new()
	viewer.mouse_filter = Control.MOUSE_FILTER_STOP
	viewer.gui_input.connect(_on_view_input)
	root.add_child(viewer)
	view_dim = ColorRect.new()
	view_dim.color = Color(PixelArt.COL["dark"], VIEW_DIM)
	view_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	view_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewer.add_child(view_dim)
	view_photo = _rect(viewer)
	view_photo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	view_photo.material = sharp_mat
	view_pic = _rect(viewer)
	view_save = _text_button(save_postcard)
	view_send = _text_button(send_postcard)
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


func _text_button(pressed: Callable) -> TextureButton:
	var b := TextureButton.new()
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_SCALE
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.pressed.connect(pressed)
	viewer.add_child(b)
	return b


## 글이 든 단추 그림을 입힌다. on이 아니면 누를 수 없고 옅은 글자다.
func _label_button(b: TextureButton, s: String, on := true) -> void:
	var t := FieldArt.text_image("g9", s, PixelArt.COL["ink"] if on else PixelArt.COL["ink_soft"])
	var W := maxi(56, t.get_width() + 20)
	b.texture_normal = PixelArt.texture(FieldArt.button(t, W, VIEW_BUTTON_H))
	b.texture_pressed = PixelArt.texture(FieldArt.button(t, W, VIEW_BUTTON_H, true))
	b.texture_disabled = b.texture_normal
	b.disabled = not on
	b.size = Vector2(W, VIEW_BUTTON_H) * u


func _show(t: TextureRect, img: Image) -> void:
	t.texture = PixelArt.texture(img)
	t.custom_minimum_size = Vector2(img.get_size()) * u   # 크기보다 먼저 바꾼다. 앞 그림이 더 컸으면 그만큼 늘어난 채 남는다
	t.size = t.custom_minimum_size


func is_open() -> bool:
	return visible


## 도감 쪽이 열려 있는지 (자체 시험·화면 캡처용).
func page_open() -> bool:
	return visible and page_scroll.visible


func plate_open() -> bool:
	return page_open() and plate_on


func view_open() -> bool:
	return page_open() and view_on


func open() -> void:
	main.sound.play("sfx_dex_open")
	visible = true
	from_park = false
	page_scroll.visible = false
	tab = "birds"
	sure_left = 0.0
	scroll.scroll_vertical = 0
	_clear_plate()
	refresh()


## 공원에서 방금 나온 인화지를 눌렀다: 그 새의 사진 쪽을 펼치고 그 사진을 크게 띄운다(kept: 그 칸에 남은 사진일 때).
func open_photo(sp: Dictionary, slot: String, kept: bool) -> void:
	visible = true
	from_park = true
	page_kind = "photos"
	page_scroll.scroll_vertical = 0
	_clear_plate()
	_clear_view()
	_render_page(sp, false)
	if kept and photos[slot].visible:
		show_view(slot)
	else:
		main.sound.play("sfx_dex_open")


func close() -> void:
	main.sound.play("sfx_dex_close")
	main.bag.refresh_news()
	visible = false
	page_scroll.visible = false
	_clear_plate()
	_clear_view()
	page_t = -1.0


## 뒤로 가기: 크게 본 사진 → 수채 도판 → 도감 쪽 → 격자 차례로 닫는다(인화지로 연 쪽은 바로 공원으로). 닫은 것이 있으면 true.
func back() -> bool:
	if view_open():
		hide_view()
		return true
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
		_clear_view()
		_render_page(page_sp, false)
		if plate.visible:
			_lay_plate()


## 칸 크기와, 노치와 홈 막대를 피할 칸을 지금 화면에 맞춘다.
func _measure() -> void:
	u = main.ui_cell()
	var ins := UiStyle.insets()
	top = ceili(ins.y / u)
	low = ceili(ins.w / u)
	root.position = Vector2.ZERO
	root.size = main.view_px
	notch.size = Vector2(main.view_px.x, top * u)


## 도감이 쓰는 칸 수: 노치와 홈 막대 자리는 뺀다.
func _cells() -> Vector2i:
	var vs: Vector2 = main.view_px
	return Vector2i(int(vs.x) / u, ceili(vs.y / u) - top - low)


# ---- 격자 ----

func refresh() -> void:
	_measure()
	var vs: Vector2 = main.view_px
	var cells := _cells()
	# 위 띠: 돌아가기, 제목, 찾은 수 · 완성 수
	var W := cells.x
	var M := PixelArt.margin(W)
	var img := Image.create_empty(W, 35, false, Image.FORMAT_RGBA8)
	img.fill(PixelArt.COL["paper_lo"])
	img.fill_rect(Rect2i(0, 34, W, 1), PixelArt.COL["crease"])
	var back := PixelArt.back_tag(img, Vector2i(M, 8), Texts.get_text("back_bag"))
	var title := PixelArt.text("b11", String(Texts.get_text("dex")), PixelArt.COL["ink"])
	PixelArt.put_text(img, title, back.end.x + 8, 12)
	var x := W - M
	var stars := collection.total_stars()
	if stars > 0:   # 받은 별
		var st := PixelArt.text("g9", str(stars), PixelArt.COL["ink"])
		x -= int(st["w"])
		PixelArt.put_text(img, st, x, 13)
		x -= 14
		PixelArt.put(img, FieldArt.star(true), Vector2i(x, 12))
		x -= 10
	var ct := PixelArt.text("g9", "%d / %d" % [collection.found_count(), db.list.size()], PixelArt.COL["ink_soft"])
	PixelArt.put_text(img, ct, x - int(ct["w"]), 13)
	_show(band, img)
	band.position = Vector2(0, top) * u
	band_back = Rect2(Vector2(back.position + Vector2i(0, top)) * u, Vector2(back.size) * u)
	var inner := W - 2 * M
	if tab == "goals" and collection.goals_new:
		collection.goals_new = false
		collection.save()
	_lay_tabs(M, inner)
	scroll.position = Vector2(M, top + LIST_Y) * u
	scroll.size = Vector2(inner * u, vs.y - scroll.position.y)
	list.add_theme_constant_override("margin_bottom", low * u)
	grid.visible = tab == "birds"
	goals_pic.visible = tab == "goals"
	if tab == "goals":
		goals = DexPages.goals_page(collection, inner, cells.y - LIST_Y, sure_left > 0.0)
		_show(goals_pic, goals["img"])
		return
	# 칸
	for c in grid.get_children():
		c.queue_free()
	var card := _card_size()
	grid.columns = card.z
	grid.add_theme_constant_override("h_separation", GAP * u)
	grid.add_theme_constant_override("v_separation", GAP * u)
	for sp in db.list:
		grid.add_child(_card(sp, card.x, card.y))


## 격자 칸의 폭과 높이(칸), 한 줄에 놓을 수 (x, y, z).
func _card_size() -> Vector3i:
	var W := _cells().x
	var inner := W - 2 * PixelArt.margin(W)
	var cols := maxi(2, (inner + GAP) / (CARD_MIN + GAP))
	cols -= cols % 2
	cols = clampi(cols, 2, 8)
	var card_w := (inner - GAP * (cols - 1)) / cols
	return Vector3i(card_w, _card_height(card_w), cols)


## 가방이 열려 있는 동안 한 프레임에 한 칸씩 미리 그려 둔다. 도감을 펼칠 때 스물한 칸을 한꺼번에 그리면 멈칫한다.
func warm() -> void:
	if visible:
		return
	u = main.ui_cell()
	var card := _card_size()
	for sp in db.list:
		if _card_key(sp, card.x, card.y) != card_tex.get(sp["id"], [[]])[0]:
			_card_texture(sp, card.x, card.y)
			return


func _lay_tabs(M: int, inner: int) -> void:
	var t := DexPages.tabs([Texts.get_text("tab_birds"), Texts.get_text("tab_goals")], int(tab == "goals"), [1] if collection.goals_new else [], mini(inner, 160) / 2)
	tab_rects = t["rects"]
	_show(tabs, t["img"])
	var room := Vector2(0.0, maxf(0.0, UiStyle.dp(UiStyle.TOUCH_DP, App.density()) - tabs.size.y) * 0.5)
	tabs.position = room
	tabs_room.size = tabs.size + 2.0 * room
	tabs_room.position = Vector2(M + (inner - t["img"].get_width()) / 2, top + TABS_Y) * u - room


func _on_tabs_input(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed) or ev.canceled:
		return
	var i := UiStyle.touched(tab_rects, (ev.position - tabs.position) / u, u, App.density())
	if i >= 0:
		show_tab(["birds", "goals"][i])


## 격자의 탭을 바꾼다: birds(새), goals(목표).
func show_tab(id: String) -> void:
	if id == tab:
		return
	tab = id
	sure_left = 0.0
	main.sound.play("sfx_dex_card")
	scroll.scroll_vertical = 0
	refresh()


func _on_goals_input(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT):
		return
	if ev.pressed:
		press_at = ev.global_position
		return
	if ev.canceled or scroll.stopping or ev.global_position.distance_to(press_at) > UiStyle.dp(UiStyle.SLIP_DP, App.density()):
		return   # 폰이 가져간 손짓(뒤로 가기)이거나, 미끄러지던 것을 세웠거나, 끌어서 넘긴 것
	var p: Vector2 = ev.position / u
	if UiStyle.touched([goals["next"]], p, u, App.density()) == 0:
		if sure_left > 0.0 or not collection.bingo["done"].has(false):   # 아홉 칸을 다 채웠으면 잃을 것이 없다
			next_bingo()
		else:   # 새 판이 되면 채워 둔 칸이 사라지고 되돌릴 수 없다. 넘기다가 닿기도 쉬운 자리라 한 번 묻는다
			sure_left = SURE_SEC
			main.sound.play("sfx_dex_card")
			refresh()
		return
	for id: String in goals["covers"]:
		if Rect2(goals["covers"][id]).has_point(p):
			pick_cover(id)
			return


## 다음 빙고판으로 넘어간다.
func next_bingo() -> void:
	sure_left = 0.0
	collection.next_bingo()
	collection.save()
	main.sound.play("sfx_dex_detail")
	refresh()


## 야장 표지 색을 고른다. 아직 안 열린 색이면 그대로 둔다.
func pick_cover(id: String) -> void:
	if id == collection.cover or not collection.choose_cover(id):
		return
	collection.save()
	main.bag.refresh_cover(collection)
	main.sound.play("sfx_sticker")
	refresh()


func _name_lines(sp: Dictionary, card_w: int) -> PackedStringArray:
	if not collection.is_found(sp["id"]):
		return PackedStringArray([String(Texts.get_text("unknown"))])
	return PixelArt.wrap_lines("b11", Texts.name(sp), card_w - 8)


func _card_height(card_w: int) -> int:
	var lines := 1
	for sp in db.list:
		lines = maxi(lines, _name_lines(sp, card_w).size())
	return _name_top(card_w) + lines * 13 + 4 + 13 + 7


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


## 이 새의 쪽에 아직 안 본 새 사진이나 새 도장이 있는지.
func _has_news(id: String) -> bool:
	return collection.has_fresh(id) or not collection.unshown(id).is_empty()


## 칸 그림을 정하는 것들. 하나라도 바뀌면 다시 그린다.
func _card_key(sp: Dictionary, card_w: int, card_h: int) -> Array:
	var id: String = sp["id"]
	if collection.is_found(id):
		return [card_w, card_h, Texts.current(), collection.has_seen(id), collection.has_photo(id), collection.stars_of(id), _has_news(id)]
	return [card_w, card_h, Texts.status(sp, main.month, main.sky_hour), main.month]


func _card_texture(sp: Dictionary, card_w: int, card_h: int) -> Texture2D:
	var key := _card_key(sp, card_w, card_h)
	var had: Array = card_tex.get(sp["id"], [[]])
	if had[0] != key:
		card_tex[sp["id"]] = [key, PixelArt.texture(_card_image(sp, card_w, card_h))]
	return card_tex[sp["id"]][1]


func _card_image(sp: Dictionary, card_w: int, card_h: int) -> Image:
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
		var stars := collection.stars_of(id)
		if stars > 0:   # 오른쪽 위: 받은 별
			var st := PixelArt.text("g7", str(stars), PixelArt.COL["ink"])
			PixelArt.put_text(img, st, card_w - 5 - int(st["w"]), 5)
			PixelArt.put(img, FieldArt.star(true, true), Vector2i(card_w - 14 - int(st["w"]), 5))
		if _has_news(id):   # 왼쪽 위
			img.fill_rect(Rect2i(5, 5, 4, 4), PixelArt.COL["seal"])
	else:
		var months: Array = sp.get("months", [])
		var here: bool = months.size() < 12 or int(months[main.month - 1]) > 0
		var s := Texts.status(sp, main.month, main.sky_hour)
		var t := PixelArt.text("g9" if PixelArt.ink_width("g9", s) <= card_w - 6 else "g7", s, PixelArt.COL["seal"] if here else PixelArt.COL["ink_soft"])
		PixelArt.put_text(img, t, (card_w - int(t["w"])) / 2, y + 5)
	return img


func _card(sp: Dictionary, card_w: int, card_h: int) -> TextureButton:
	var btn := TextureButton.new()
	btn.texture_normal = _card_texture(sp, card_w, card_h)
	btn.ignore_texture_size = true
	btn.stretch_mode = TextureButton.STRETCH_SCALE
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.custom_minimum_size = Vector2(card_w, card_h) * u
	btn.mouse_filter = Control.MOUSE_FILTER_PASS   # 칸 위에서 끌기 시작해도 목록이 넘어간다
	# 새 그림: 발끝 줄에 맞춘다 (꼬리는 줄 아래로 내려간다)
	var pic := TextureRect.new()
	pic.texture = sp["tex"]["stand"]
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pic.material = sharp_mat if collection.is_found(sp["id"]) else shadow_mat
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var k := _card_scale(sp, card_w) * u
	var tex_size := Vector2(pic.texture.get_size())
	pic.size = (tex_size * k).round()
	pic.position = Vector2(round((card_w * u - pic.size.x) * 0.5), round(CARD_LINE * u - (SpeciesDB.feet_row(sp) + 1) * k))
	btn.add_child(pic)
	btn.pressed.connect(func() -> void:   # 끌어서 넘기려고 짚은 것일 수 있어, 소리는 뗄 때 낸다
		if scroll.stopping:   # 미끄러지던 목록을 세운 것이다
			return
		main.sound.play("sfx_dex_card")
		main.sound.play("sfx_dex_detail")
		show_detail(sp))
	return btn


func _on_band_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed and not ev.canceled:
		if UiStyle.touched([band_back], ev.global_position, 1.0, App.density()) == 0:
			close()


# ---- 도감 쪽 ----

## 종의 도감 쪽을 펼친다. 옆으로 밀면 앞뒤 새로 넘어간다(flip). animate면 그동안 새로 받은 도장을 찍는 움직임을 보인다.
func show_detail(sp: Dictionary, animate := true) -> void:
	_clear_plate()
	_clear_view()
	page_scroll.scroll_vertical = 0
	if not collection.is_found(sp["id"]):
		page_kind = "clue"
	else:   # 새 도장을 찍는 움직임은 설명 쪽에 있다
		page_kind = page_pick if collection.unshown(sp["id"]).is_empty() else "text"
	_render_page(sp, animate)


## 쪽의 탭을 바꾼다: text(설명), photos(사진).
func show_page(kind: String) -> void:
	if kind == page_kind or page_kind == "clue":
		return
	if page_t >= 0.0:   # 도장을 찍는 중이면 마저 찍은 것으로 한다
		_stamps_done()
	page_kind = kind
	page_pick = kind
	_clear_plate()
	page_scroll.scroll_vertical = 0
	main.sound.play("sfx_dex_card")
	_render_page(page_sp, false)


## 도감 쪽 그림을 (다시) 그린다. 수채 도판·넘긴 자리는 그대로 둔다.
func _render_page(sp: Dictionary, animate: bool) -> void:
	_measure()   # 인화지로 바로 펼치면 refresh를 거치지 않는다
	page_sp = sp
	var cells := _cells()
	var number := db.list.find(sp) + 1
	var e := collection.entry(sp["id"])
	var back_to := "back_park" if from_park else "back_dex"
	pending.clear()
	if animate:
		pending = collection.unshown(sp["id"])
	match page_kind:
		"clue":
			page = DexPages.clue_page(sp, number, db.list.size(), cells.x, cells.y, main.month, main.sky_hour, back_to)
		"photos":
			page = DexPages.photo_page(sp, collection, number, db.list.size(), cells.x, cells.y, main.month, main.sky_hour, back_to)
		_:
			page = PixelArt.dex_page(sp, e, number, db.list.size(), cells.x, cells.y, pending, back_to)
			_read_plate_ahead(sp["plate"])
	_show(page_pic, page["img"])
	_lay_photos()
	_lay_page_tabs(cells.x, number)
	page_pic.position = Vector2.ZERO
	page_box.custom_minimum_size = page_pic.size + Vector2(0, low * u)
	page_paper.size = page_box.custom_minimum_size
	page_scroll.position = Vector2(0, top) * u
	page_scroll.modulate.a = 1.0
	page_scroll.size = main.view_px - page_scroll.position
	page_scroll.visible = true
	flip_t = 1.0
	pulled = false
	page_under.visible = false
	for kind in fly:
		fly[kind].visible = false
		if kind in pending:
			var big := PixelArt.scaled(PixelArt.stamp(kind), 2)
			fly[kind].texture = PixelArt.texture(big)
	page_t = 0.0 if not pending.is_empty() else -1.0


## 찍은 사진을 사진 쪽의 빈자리에 얹는다.
func _lay_photos() -> void:
	for slot: String in photos:
		var t: TextureRect = photos[slot]
		var at: Dictionary = page.get("slots", {}).get(slot, {})
		t.visible = not at.is_empty() and at["has"]
		if not t.visible:
			continue
		var img := PhotoStore.load_photo(collection.path, page_sp["id"], slot)
		t.visible = img != null
		if img != null:
			t.texture = PixelArt.texture(img)
		t.position = Vector2(at["photo"].position) * u
		t.size = Vector2(at["photo"].size) * u
	if page_kind == "photos" and collection.see_photos(page_sp["id"]):
		collection.save()


## '설명 | 사진' 탭: 위 띠의 돌아가기 이름표와 번호 사이. 못 찾은 새에는 없다.
func _lay_page_tabs(W: int, number: int) -> void:
	page_tabs.visible = page_kind != "clue"
	if not page_tabs.visible:
		return
	var mark := [1] if collection.has_fresh(page_sp["id"]) else []
	var t := DexPages.tabs([Texts.get_text("tab_text"), Texts.get_text("tab_photos")], int(page_kind == "photos"), mark, 42)
	page_tab_rects = t["rects"]
	_show(page_tabs, t["img"])
	var left: int = page["back"].end.x
	var right := W - PixelArt.margin(W) - PixelArt.ink_width("g9", "%d / %d" % [number, db.list.size()])
	page_tabs.position = Vector2((left + right - t["img"].get_width()) / 2, 8) * u


func close_page() -> void:
	if from_park:
		close()
		return
	main.sound.play("sfx_ui_back")
	page_scroll.visible = false
	_clear_plate()
	_clear_view()
	page_t = -1.0
	refresh()


func _process(delta: float) -> void:
	_collect_plates()
	if sure_left > 0.0:
		sure_left -= delta
		if sure_left <= 0.0 and visible and tab == "goals":
			refresh()
	if not page_open():
		return
	_move_plate(delta)
	_move_view(delta)
	_move_flip(delta)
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
				App.buzz("stamp")
		t.visible = true
		var sz := Vector2(r.size) * u * k
		t.size = sz.round()
		t.position = ((Vector2(r.position) + Vector2(r.size) * 0.5) * u - sz * 0.5).round()
	if landed == pending.size():
		_stamps_done()
		_render_page(page_sp, false)   # 다 찍었다: 도장을 그림에 넣고 '한 쪽 완성'까지 다시 그린다


func _stamps_done() -> void:
	for kind in pending:
		collection.mark_shown(page_sp["id"], kind)
	collection.save()
	pending = []
	page_t = -1.0


func _on_page_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and page_scroll.held:
		_pull_page(ev.global_position - press_at)
		return
	if not (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT):
		return
	if ev.pressed:
		press_at = ev.global_position   # 쪽이 손가락을 따라 밀리면 ev.position은 그대로라 화면 자리로 잰다
		return
	var d: Vector2 = ev.global_position - press_at
	if pulled:
		_drop_page(d, ev.canceled)
		return
	if ev.canceled:   # 폰이 손짓을 가져갔다(화면 옆을 민 뒤로 가기): 누른 것으로 치면 도판이 붙고, 뒤로 가기는 그 도판만 뗀다
		return
	if d.length() > UiStyle.dp(UiStyle.SLIP_DP, App.density()):   # 읽어 내려간 것
		return
	if page_scroll.stopping:   # 미끄러지던 쪽을 세운 것이다
		return
	var p: Vector2 = ev.position / u
	var spots: Array[Rect2i] = [page["back"]]
	if page_tabs.visible:
		for r in page_tab_rects:
			spots.append(Rect2i(r.position + Vector2i(page_tabs.position / u), r.size))
	var hit := UiStyle.touched(spots, p, u, App.density())
	if hit == 0:
		close_page()
		return
	if hit > 0:
		show_page(["text", "photos"][hit - 1])
		return
	for slot: String in page.get("slots", {}):
		if photos[slot].visible and Rect2(page["slots"][slot]["card"]).has_point(p):
			show_view(slot)
			return
	if not page.has("board"):
		return
	if Rect2(page["board"]).grow(4.0).has_point(p):   # 붙은 도판 종이의 폭과 같다 (폰)
		if plate_on:
			hide_plate()
		else:
			show_plate()


## d만큼 끈 것이 옆으로 넘기는 손짓인지. 화면 옆 끝에서 시작한 것은 뒤로 가기다.
func _is_flip(d: Vector2) -> bool:
	return absf(d.x) > UiStyle.dp(FLIP_DP, App.density()) and absf(d.x) > absf(d.y) * 1.5 \
			and not UiStyle.at_side(press_at.x, main.view_px.x, App.density())


## 옆으로 끄는 동안 쪽이 손가락을 따라온다. 먼저 간 쪽이 옆이면 옆으로 넘기는 것이고, 그 뒤로 위아래로는 넘어가지 않는다.
func _pull_page(d: Vector2) -> void:
	var slip := UiStyle.dp(UiStyle.SLIP_DP, App.density())
	if not pulled:
		if page_scroll.moving or d.length() <= slip or absf(d.x) <= absf(d.y) or UiStyle.at_side(press_at.x, main.view_px.x, App.density()):
			return
		pulled = true
		page_scroll.sideways = true
		flip_t = 1.0
		page_scroll.modulate.a = 1.0
		_lay_under()
	var x := d.x - clampf(d.x, -slip, slip)   # 끌기로 치기까지 간 만큼은 빼서 튀지 않게
	page_scroll.position.x = roundf(x if _neighbour(-1 if d.x > 0.0 else 1) >= 0 else x * FLIP_END)


## 끌던 쪽을 놓았다: 넉넉히 끌었거나 휙 밀었으면 넘기고, 아니면 제자리로 돌아간다.
func _drop_page(d: Vector2, canceled: bool) -> void:
	pulled = false
	var step := -1 if d.x > 0.0 else 1
	var v: float = Glide.speed(page_scroll.trail, Time.get_ticks_msec() - page_scroll.touch_ms, get_process_delta_time()).x / App.density()
	var fast := absf(v) > FLIP_FAST and signf(v) == signf(d.x)
	if not canceled and (fast or absf(d.x) > UiStyle.dp(FLIP_DP, App.density())) and _neighbour(step) >= 0:
		flip(step)
	else:
		_slide_page(page_scroll.position.x, 1.0)


## 지금 쪽에서 step만큼 옆의 새가 몇째인지. 없으면 -1.
func _neighbour(step: int) -> int:
	var i: int = db.list.find(page_sp) + step
	return i if i < db.list.size() else -1


## 앞뒤 새의 쪽으로 넘긴다 (step: 1 다음, -1 앞). 못 찾은 새는 단서 쪽이 나온다. 맨 앞과 맨 뒤에서는 그대로다.
func flip(step: int) -> void:
	var i := _neighbour(step)
	if i < 0:
		return
	if page_t >= 0.0:   # 도장을 찍는 중이면 마저 찍은 것으로 한다
		_stamps_done()
	main.sound.play("sfx_dex_card")
	show_detail(db.list[i])
	_lay_under()
	_slide_page(step * FLIP_CELLS * u, 0.0)   # 다음 새는 오른쪽에서, 앞 새는 왼쪽에서


## 쪽 뒤에 빈 종이를 깐다: 위 띠와 선은 지금 쪽이 넘어간 만큼 올라가 있다.
func _lay_under() -> void:
	var line := maxf(top * u, (top + DexPages.BAND) * u - page_scroll.scroll_vertical)
	var tops := [0.0, 0.0, line]
	var heights := [main.view_px.y, line, u]
	for k in page_under.get_child_count():
		var r: ColorRect = page_under.get_child(k)
		r.position = Vector2(0.0, tops[k])
		r.size = Vector2(main.view_px.x, heights[k])
	page_under.visible = true


## 쪽이 옆으로 x화소 떨어진 곳에서 제자리로 미끄러져 들어온다. a: 그때의 알파.
func _slide_page(x: float, a: float) -> void:
	flip_t = 0.0
	flip_x = x
	flip_a = a
	_move_flip(0.0)


func _move_flip(delta: float) -> void:
	if flip_t >= 1.0:
		return
	flip_t = minf(1.0, flip_t + delta / FLIP_SEC)
	var k := Binoculars.ease_out_cubic(flip_t)
	page_scroll.position.x = roundf(flip_x * (1.0 - k) / u) * u
	page_scroll.modulate.a = lerpf(flip_a, 1.0, k)
	page_under.visible = flip_t < 1.0


# ---- 수채 도판 ----

## 지금 펼친 쪽의 그림판 자리에 수채 도판을 붙인다. 도판이 없는 종은 그대로 둔다.
func show_plate() -> void:
	if page_sp["plate"] == "":
		return
	plate_pic.texture = _plate_texture()
	_lay_plate()
	plate_on = true
	plate_t = 0.0
	plate.visible = true
	main.sound.play("sfx_plate_on")


## 도판은 커서(1000×667) 읽는 데 0.1초가 넘게 걸린다. 쪽을 펼칠 때 다른 스레드에서 읽기 시작한다.
func _read_plate_ahead(path: String) -> void:
	if path == plate_of:
		return
	plate_of = path
	plate_tex = null
	if path != "" and not path in plate_asked:
		plate_asked.append(path)
		ResourceLoader.load_threaded_request(path)


## 다 읽은 도판을 받는다. 그 사이 다른 쪽으로 넘어갔으면 버린다 (받지 않으면 메모리에 남는다).
func _collect_plates() -> void:
	for p: String in plate_asked.duplicate():
		if ResourceLoader.load_threaded_get_status(p) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var tex: Texture2D = ResourceLoader.load_threaded_get(p)
			plate_asked.erase(p)
			if p == plate_of:
				plate_tex = tex


func _plate_texture() -> Texture2D:
	_read_plate_ahead(page_sp["plate"])
	if plate_tex == null and plate_of in plate_asked:   # 아직이면 기다린다
		plate_tex = ResourceLoader.load_threaded_get(plate_of)
		plate_asked.erase(plate_of)
	return plate_tex


## 도판을 뗀다. 0.25초 동안 사라진다.
func hide_plate() -> void:
	plate_on = false
	main.sound.play("sfx_plate_off")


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


# ---- 사진 크게 보기 ----

## 사진 쪽의 한 칸을 크게 본다. 그 행동의 설명과 언제 찍었는지가 같이 나온다.
func show_view(slot: String) -> void:
	var id: String = page_sp["id"]
	var buttons: Array[TextureButton] = []
	view_save.visible = Share.can_save()
	view_send.visible = Share.can_send()
	for b: Array in [[view_save, "save_photo"], [view_send, "send_photo"]]:
		if b[0].visible:
			_label_button(b[0], Texts.get_text(b[1]))
			buttons.append(b[0])
	var bar := VIEW_BUTTON_H + 4 if not buttons.is_empty() else 0   # 종이 아래의 단추 줄
	var card := DexPages.photo_view(page_sp, slot, collection.slot(id, slot), _cells().x, _cells().y - bar - 12)
	view_slot = slot
	view_saved = false
	_show(view_pic, card["img"])
	view_photo.texture = photos[slot].texture
	var r: Rect2i = card["photo"]
	var spare: Vector2 = main.view_px / u - Vector2(card["size"] + Vector2i(0, top + low + bar))
	var at := ((spare * 0.5).round() + Vector2(0, top)) * u
	view_pic.position = at
	view_bar_y = at.y + (card["size"].y + 4) * u
	_lay_view_buttons()
	view_photo.position = at + Vector2(r.position) * u
	view_photo.size = Vector2(r.size) * u
	viewer.position = Vector2.ZERO
	viewer.size = main.view_px
	viewer.visible = true
	viewer.modulate.a = 0.0
	view_on = true
	view_t = 0.0
	main.sound.play("sfx_plate_on")


## 앞뒤 모습의 사진을 크게 본다 (step: 1 다음, -1 앞). 더 없으면 그대로다.
func next_view(step: int) -> void:
	var have := Shot.SLOTS.filter(func(slot: String) -> bool: return photos[slot].visible)
	var i := have.find(view_slot) + step
	if i >= 0 and i < have.size():
		show_view(have[i])
		viewer.modulate.a = 1.0   # 사진만 바뀐다


## 단추를 종이 아래 가운데에 나란히 놓는다.
func _lay_view_buttons() -> void:
	var shown := [view_save, view_send].filter(func(b: TextureButton) -> bool: return b.visible)
	var w := 0.0
	for b: TextureButton in shown:
		w += b.size.x
	var x: float = (main.view_px.x - w - 6 * u * (shown.size() - 1)) * 0.5
	for b: TextureButton in shown:
		b.position = Vector2(x, view_bar_y).round()
		x += b.size.x + 6 * u


## 크게 보고 있는 사진을 엽서 한 장으로 만든다. 결과: [그림, 파일 이름]
func _postcard() -> Array:
	var rec := collection.slot(page_sp["id"], view_slot)
	var photo := PhotoStore.load_photo(collection.path, page_sp["id"], view_slot)
	if photo == null:
		return []
	var app := "새바라기" if Texts.ko() else "NearWings"
	return [DexPages.postcard(page_sp, view_slot, rec, photo), "%s %s %s" % [app, Texts.name(page_sp), DexPages.slot_label(page_sp, view_slot, rec)]]


func save_postcard() -> void:
	var card := _postcard()
	view_saved = not card.is_empty() and Share.save(card[0], card[1]) != ""
	main.sound.play("sfx_plate_on" if view_saved else "sfx_photo_empty")
	_label_button(view_save, Texts.get_text("saved" if view_saved else "save_failed"), not view_saved)   # 못 했으면 다시 눌러 볼 수 있다
	_lay_view_buttons()


func send_postcard() -> void:
	var card := _postcard()
	main.sound.play("sfx_dex_card")
	if card.is_empty() or not Share.send(card[0], card[1], Texts.get_text("send_photo")):
		_label_button(view_send, Texts.get_text("send_failed"))
		_lay_view_buttons()


func hide_view() -> void:
	view_on = false
	main.sound.play("sfx_plate_off")


func _clear_view() -> void:
	view_on = false
	viewer.visible = false


func _on_view_input(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and view_on) or ev.canceled:
		return
	if ev.pressed:
		press_at = ev.global_position
		return
	var d: Vector2 = ev.global_position - press_at
	if d.length() <= UiStyle.dp(UiStyle.SLIP_DP, App.density()):
		hide_view()
	elif _is_flip(d):
		next_view(1 if d.x < 0.0 else -1)


func _move_view(delta: float) -> void:
	if viewer.visible:
		viewer.modulate.a = move_toward(viewer.modulate.a, float(view_on), delta / VIEW_SEC)
		viewer.visible = view_on or viewer.modulate.a > 0.0
