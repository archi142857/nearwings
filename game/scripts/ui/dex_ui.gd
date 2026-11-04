extends CanvasLayer
## 도감: 0단계 10칸 격자. 찾은 새는 그림과 이름, 못 찾은 칸은 실루엣과 '???'.
## 종마다 '봄'(쌍안경)과 '사진'(카메라) 도장이 있고, 하나만 있어도 도감에 오르며 둘 다 모이면 그 종 페이지가 완성된다
## (결정 기록 2026-11-04). 찾은 새를 누르면 자세히 본다: 도장, 처음 본 날, 본·찍은 횟수, 국명·영명·학명, 몸길이·상태,
## 짧은 설명(`05_도감 글.md`, data/dex_ko.json). 열 수는 화면 너비에 따라 짝수로 정한다(폴더블 접는 선에서 깔끔하게 나뉘게).

var main: Node
var dens := 1.0
var db: SpeciesDB
var collection: Collection
var sharp_mat: ShaderMaterial
var shadow_mat: ShaderMaterial   # 못 찾은 새: 같은 셰이더로 모양만 한 색
var root: Panel
var title: Label
var close_btn: Button
var scroll: ScrollContainer
var grid: GridContainer
var detail: PanelContainer
var detail_box: VBoxContainer


func dp(v: float) -> int:
	return UiStyle.dp(v, dens)


func setup(main_node: Node, species_db: SpeciesDB, coll: Collection, mat: ShaderMaterial) -> void:
	main = main_node
	db = species_db
	collection = coll
	sharp_mat = mat
	shadow_mat = mat.duplicate()
	shadow_mat.set_shader_parameter("silhouette", 1.0)
	layer = 20
	dens = App.density()

	root = Panel.new()
	root.theme = UiStyle.theme(dens)
	root.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.PAPER, 0, 0))
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	title = UiStyle.label("", dp(20))
	root.add_child(title)
	close_btn = Button.new()
	close_btn.text = "닫기"
	close_btn.custom_minimum_size = Vector2(dp(72), dp(48))
	close_btn.pressed.connect(close)
	root.add_child(close_btn)

	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	grid = GridContainer.new()
	grid.add_theme_constant_override("h_separation", dp(10))
	grid.add_theme_constant_override("v_separation", dp(10))
	scroll.add_child(grid)

	detail = PanelContainer.new()
	var sb := UiStyle.box(UiStyle.PAPER, dp(16), dp(18))
	sb.border_color = UiStyle.LINE
	sb.set_border_width_all(maxi(1, dp(1)))
	detail.add_theme_stylebox_override("panel", sb)
	detail_box = VBoxContainer.new()
	detail_box.add_theme_constant_override("separation", dp(8))
	detail.add_child(detail_box)
	detail.visible = false
	root.add_child(detail)

	visible = false


func is_open() -> bool:
	return visible


func open() -> void:
	visible = true
	detail.visible = false
	refresh()


func close() -> void:
	visible = false
	detail.visible = false


## 뒤로 가기: 자세히 보기가 열려 있으면 그것만 닫는다. 닫은 것이 있으면 true.
func back() -> bool:
	if detail.visible:
		detail.visible = false
		return true
	if visible:
		close()
		return true
	return false


func on_resized() -> void:
	if not visible:
		return
	_layout()


func refresh() -> void:
	title.text = "도감 %d/%d" % [collection.found_count(), db.list.size()]
	var done := collection.complete_count()
	if done > 0:
		title.text += " · 완성 %d" % done
	for c in grid.get_children():
		c.queue_free()
	var cols := _columns()
	grid.columns = cols
	var card_w := _card_width(cols)
	for sp in db.list:
		grid.add_child(_card(sp, card_w))
	_layout()


func _columns() -> int:
	var w_dp: float = main.view_px.x / dens
	var n := int(w_dp / 150.0)
	n -= n % 2
	return clampi(n, 2, 8)


func _card_width(cols: int) -> float:
	var inner: float = main.view_px.x - _insets_h() - dp(16) * 2
	return floorf((inner - dp(10) * (cols - 1)) / cols)


func _insets_h() -> float:
	var ins := UiStyle.insets()
	return ins.x + ins.z


func _layout() -> void:
	var vs: Vector2 = main.view_px
	var ins := UiStyle.insets()
	root.position = Vector2.ZERO
	root.size = vs
	var m := float(dp(16))
	title.size = title.get_combined_minimum_size()
	close_btn.size = close_btn.get_combined_minimum_size()
	var top := ins.y + m
	close_btn.position = Vector2(vs.x - ins.z - m - close_btn.size.x, top)
	title.position = Vector2(ins.x + m, top + (close_btn.size.y - title.size.y) * 0.5)
	var grid_top := top + close_btn.size.y + m
	scroll.position = Vector2(ins.x + m, grid_top)
	scroll.size = Vector2(vs.x - ins.x - ins.z - m * 2, vs.y - grid_top - ins.w - m)
	if detail.visible:
		_place_detail()


## 새마다 칸에 맞게 키우되, 가장 큰 새의 배율의 2배를 넘지 않게 한다.
## 그래서 작은 새도 잘 보이면서 큰 새·작은 새의 크기 차이가 어느 정도 남는다.
func _card_scale(tex_size: Vector2, card_w: float, pic_h: float) -> float:
	var biggest := Vector2.ZERO
	for sp in db.list:
		biggest = biggest.max(SpeciesDB.sprite_size(sp, "stand"))
	var area := Vector2(card_w - dp(16), pic_h)
	var shared := minf(area.x / biggest.x, area.y / biggest.y)
	var fit := minf(area.x / tex_size.x, area.y / tex_size.y)
	return minf(fit, shared * 2.0)


func _card(sp: Dictionary, card_w: float) -> Button:
	var found := collection.is_found(sp["id"])
	var label_h := float(dp(30) + dp(30))   # 이름과 도장 줄
	var card_h := card_w * 0.82 + dp(30)
	var pic_h := card_h - dp(16) - label_h
	var b := Button.new()
	b.custom_minimum_size = Vector2(card_w, card_h)
	b.disabled = not found
	var pic := TextureRect.new()
	pic.texture = sp["tex"]["stand"]
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pic.material = sharp_mat if found else shadow_mat
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex_size := Vector2(pic.texture.get_size())
	pic.size = (tex_size * _card_scale(tex_size, card_w, pic_h)).round()
	pic.position = Vector2(round((card_w - pic.size.x) * 0.5), round(dp(8) + pic_h - pic.size.y))   # 발을 같은 줄에 맞춘다
	b.add_child(pic)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.position = Vector2(dp(8), dp(12) + pic_h)
	box.size = Vector2(card_w - dp(16), label_h)
	b.add_child(box)
	var nl := UiStyle.label(sp["ko"] if found else "???", dp(14))
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(nl)
	if found:
		box.add_child(_stamps(sp["id"], dp(10), false))
	b.pressed.connect(func() -> void: show_detail(sp))
	return b


## '봄'·'사진' 도장 줄. big이면 자세히 화면 크기이고, 페이지가 완성되면 '완성'을 붙인다.
func _stamps(id: String, size_px: int, big: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_BEGIN if big else BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", dp(10) if big else dp(5))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for st in [["봄", UiStyle.STAMP_SEEN, collection.has_seen(id)], ["사진", UiStyle.STAMP_PHOTO, collection.has_photo(id)]]:
		var l := UiStyle.stamp(st[0], st[1], st[2], size_px, dens)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not big:
			var sb: StyleBoxFlat = l.get_theme_stylebox("normal")
			sb.set_content_margin_all(dp(2))
			sb.content_margin_left = dp(6)
			sb.content_margin_right = dp(6)
			sb.set_border_width_all(maxi(1, dp(1)))
		row.add_child(l)
	if big and collection.is_complete(id):
		var done := UiStyle.label("도감 페이지 완성", size_px, UiStyle.INK)
		done.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(done)
	return row


func show_detail(sp: Dictionary) -> void:
	for c in detail_box.get_children():
		c.queue_free()
	var e := collection.entry(sp["id"])
	var w: float = minf(main.view_px.x * 0.7, dp(360))
	# 그림 자리: 칸과 같은 규칙으로 키워(가장 큰 새 배율의 2배까지) 작은 새가 너무 크게 깨지지 않게, 발은 바닥에 맞춘다
	var area := Control.new()
	area.custom_minimum_size = Vector2(w, roundf(w * 0.62))
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pic := TextureRect.new()
	pic.texture = sp["tex"]["stand"]
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pic.material = sharp_mat
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex_size := Vector2(pic.texture.get_size())
	pic.size = (tex_size * _card_scale(tex_size, w + dp(16), area.custom_minimum_size.y)).round()
	pic.position = Vector2(round((w - pic.size.x) * 0.5), area.custom_minimum_size.y - pic.size.y)
	area.add_child(pic)
	detail_box.add_child(area)
	detail_box.add_child(UiStyle.label(sp["ko"], dp(22)))
	# 학명은 한 줄에 두고, 가운뎃점은 앞 말에 붙인다 (줄바꿈 없는 빈칸 U+00A0).
	var sci := String(sp["sci"]).replace(" ", "\u00a0")
	detail_box.add_child(UiStyle.label(UiStyle.wrap_words("%s\u00a0· %s" % [sp["en"], sci], dp(12), w), dp(12), UiStyle.BEIGE[6]))
	var text: Dictionary = sp.get("text", {})
	var facts: Array[String] = []
	if String(text.get("length", "")) != "":
		facts.append("몸길이 %s" % text["length"])
	if String(text.get("status", "")) != "":
		facts.append(String(text["status"]))
	var body := dp(13)
	if not facts.is_empty():
		detail_box.add_child(UiStyle.label(UiStyle.wrap_words("\u00a0· ".join(facts), body, w), body, UiStyle.BEIGE[6]))
	if String(text.get("desc", "")) != "":
		detail_box.add_child(UiStyle.label(UiStyle.wrap_words(text["desc"], body, w), body))
	detail_box.add_child(_stamps(sp["id"], dp(14), true))
	if not e.is_empty():
		var rec := ["처음 본 날 %s" % e["first"], "본 %d번" % int(e["seen"]), "찍은 %d번" % int(e["photo"])]
		var parts: Array[String] = []
		for r in rec:
			parts.append(String(r).replace(" ", "\u00a0"))
		detail_box.add_child(UiStyle.label(UiStyle.wrap_words("\u00a0· ".join(parts), dp(12), w), dp(12), UiStyle.BEIGE[6]))
	var close := Button.new()
	close.text = "닫기"
	close.custom_minimum_size.y = dp(48)
	close.pressed.connect(func() -> void: detail.visible = false)
	detail_box.add_child(close)
	detail.visible = true
	await get_tree().process_frame
	_place_detail()


func _place_detail() -> void:
	var vs: Vector2 = main.view_px
	detail.size = detail.get_combined_minimum_size()
	detail.position = ((vs - detail.size) * 0.5).round()
