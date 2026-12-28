extends CanvasLayer
## 설정 화면: 음악·환경음·효과음 크기(열 칸), 진동, 언어, 하는 법, 출처와 라이선스, 개인정보 처리방침·이용약관·문의(웹 페이지), 버전.
## 가방을 열면 오른쪽 위에 톱니 이름표가 뜨고, 누르면 도감과 같은 종이 쪽이 열린다. 값은 App.pref()·App.set_pref()에 있다.
## 버전을 일곱 번 누르면 시험용 표시(debug_ui: fps, 시험용 설정)를 켜고 끈다.
## 처리방침 링크는 앱 안에도 있어야 한다(Play 사용자 데이터 정책, 데이터를 받지 않는 앱도).
## 그림은 UI 칸(main.ui_cell(), 폰 4화소)으로 그리고 정수배로 키운다(PixelArt). 긴 라이선스 글만 Label로 쓴다.

const SITE := "https://archi142857.github.io/nearwings/"
const LEVELS := ["music", "ambience", "sfx"]
const PAGES := ["howto", "credits"]              # 앱 안에서 펼치는 글 쪽: 하는 법, 출처와 라이선스
const LINKS := ["privacy", "terms", "support"]   # Texts의 이름이면서 SITE 아래 폴더 이름
const REPORT := "report_ad"                      # 맞지 않는 광고를 알린다: 문의 쪽을 연다. 광고가 나오는 사람에게만 보인다
const BAND := 35           # 위 띠 (칸)
const ROW_DP := 48.0       # 줄 높이: 손가락으로 누를 수 있게
const GROUP := 9           # 줄 묶음 사이 (칸), 가운데에 점선
const BAR_STEP := 10       # 소리 크기 막대의 간격 (칸). 막대 폭은 그 10분의 6
const NARROW := 180        # 글 폭이 이보다 좁으면(창 나누기) 막대를 반 폭으로 그린다. 바깥 화면은 202칸
const BAR_H := 5           # 첫 막대의 높이 (칸). 오른쪽으로 갈수록 한 칸씩 높아진다
const VALUE_W := 24        # 오른쪽 값 자리 (칸): 0~10, 켬·끔. 막대와 스위치를 화면 옆 '뒤로' 쓸기 자리(30~40dp)에서 떼어 놓기도 한다
const GEAR_IN_SEC := 0.2   # 톱니가 뜨고 사라지는 시간
const GEAR_OUT_SEC := 0.12
const TAPS := 7
const FONTS := {"head": "b11", "body": "g9", "title": "g9", "fine": "g7"}   # Credits.sections()의 모양 → 글꼴
const LINE_GAP := 3        # 라이선스 글의 줄 사이, 덩이 사이 (칸)
const PART_GAP := 6
const EXTRA_GAP := {"head": 8, "title": 2, "fine": 3}   # 앞에 더 띄우는 칸. fine은 이어지는 덩이가 문단 사이와 같아지는 값
const AHEAD := 3.0         # 글은 보이는 자리 아래로 화면 이만큼까지만 만든다. 광고 SDK의 알림까지 다 만들어 두면 메모리를 120MB 쓴다

var main: Node
var u := 4
var gear: TextureButton
var root: Control
var band: TextureRect
var back_rect := Rect2()       # 띠의 돌아가기 이름표 (화면 화소)
var scroll: TouchScroll
var pic: TextureRect
var rows := {}                 # 줄 이름 → Rect2i (칸, 그림 안)
var languages: Array[Rect2i] = []   # 언어 줄에서 고를 자리들 (칸, 그림 안. Texts.LANGUAGES 차례)
var bar_x := 0                 # 소리 크기 막대의 왼쪽과 간격 (칸)
var bar_step := BAR_STEP
var drag := ""                 # 지금 끌고 있는 소리 크기
var drag_was := 0.0             # 끌기 전 크기
var press_at := Vector2.ZERO
var taps := 0
var reading := ""              # 펼친 글 쪽 (PAGES, 없으면 "")
var text_scroll: TouchScroll
var text_box: VBoxContainer
var more: Array[MoreMark] = []  # 아래에 더 있다는 표시: 설정, 글 쪽
var waiting := []              # 아직 만들지 않은 글 (Credits.sections, Texts.how_to)
var last_part := ""            # 마지막에 붙인 글의 모양
var last_link := ""            # 마지막으로 연 웹 주소 (자체 시험용)


func setup(main_node: Node) -> void:
	main = main_node
	layer = 20
	var under := CanvasLayer.new()   # 톱니는 가방 위, 도감과 이 쪽 아래에 있다
	under.layer = 4
	add_child(under)
	gear = TextureButton.new()
	gear.stretch_mode = TextureButton.STRETCH_KEEP_CENTERED
	gear.ignore_texture_size = true
	gear.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	gear.modulate.a = 0.0
	gear.pressed.connect(open)
	under.add_child(gear)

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
	pic = _rect(scroll)
	pic.mouse_filter = Control.MOUSE_FILTER_PASS
	pic.gui_input.connect(_on_pic_input)
	text_scroll = TouchScroll.new()
	root.add_child(text_scroll)
	text_box = VBoxContainer.new()
	text_box.mouse_filter = Control.MOUSE_FILTER_PASS
	text_scroll.add_child(text_box)
	for s: ScrollContainer in [scroll, text_scroll]:
		more.append(MoreMark.new(s))
		root.add_child(more[-1])
	band = _rect(root)
	band.mouse_filter = Control.MOUSE_FILTER_STOP
	band.gui_input.connect(_on_band_input)
	text_scroll.visible = false
	visible = false
	App.pref_changed.connect(_on_pref)


func _rect(parent: Node) -> TextureRect:
	var t := TextureRect.new()
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	parent.add_child(t)
	return t


func _show(t: TextureRect, img: Image) -> void:
	t.texture = PixelArt.texture(img)
	t.custom_minimum_size = Vector2(img.get_size()) * u   # 크기보다 먼저 바꾼다. 앞 그림이 더 컸으면 그만큼 늘어난 채 남는다
	t.size = t.custom_minimum_size


func is_open() -> bool:
	return visible


func open() -> void:
	main.sound.play("sfx_dex_card")
	visible = true
	taps = 0
	drag = ""
	scroll.scroll_vertical = 0
	_refresh()


func close() -> void:
	main.sound.play("sfx_ui_back")
	visible = false


## 글 쪽을 펼친다 (PAGES).
func open_text(id: String) -> void:
	main.sound.play("sfx_dex_card")
	reading = id
	text_scroll.visible = true
	text_scroll.scroll_vertical = 0
	_refresh()


func close_text() -> void:
	main.sound.play("sfx_ui_back")
	reading = ""
	text_scroll.visible = false
	_clear_text()
	_refresh()


## 뒤로 가기: 펼친 글 → 설정 차례로 닫는다. 닫은 것이 있으면 true.
func back() -> bool:
	if visible and reading != "":
		close_text()
		return true
	if visible:
		close()
		return true
	return false


func on_resized() -> void:
	u = main.ui_cell()
	_place_gear()
	if visible:
		_refresh()


func _on_pref(key: String) -> void:
	if key == "debug":
		_place_gear()
	if visible and reading == "":
		_draw_page()


func _process(delta: float) -> void:
	var on: bool = main.bag.is_open()
	gear.modulate.a = move_toward(gear.modulate.a, float(on), delta / (GEAR_IN_SEC if on else GEAR_OUT_SEC))
	gear.visible = gear.modulate.a > 0.0
	gear.disabled = not on
	if not waiting.is_empty() and text_box.size.y - text_scroll.scroll_vertical < (1.0 + AHEAD) * text_scroll.size.y:
		_add_text(waiting.pop_front())


## 톱니 이름표: 오른쪽 위, 위 띠의 돌아가기 이름표와 같은 높이. 시험용 설정 버튼이 나와 있으면 그 아래.
func _place_gear() -> void:
	var icon := PixelArt.image("gear")
	var img := Image.create_empty(icon.get_width() + 6, icon.get_height() + 7, false, Image.FORMAT_RGBA8)
	PixelArt.tag_frame(img, Rect2i(Vector2i.ZERO, img.get_size()))
	PixelArt.put(img, icon, Vector2i(3, 3))
	gear.texture_normal = PixelArt.texture(PixelArt.scaled(img, u))
	var tag := Vector2(img.get_size()) * u
	gear.size = tag.max(Vector2.ONE * UiStyle.dp(ROW_DP, App.density()))
	var ins := UiStyle.insets()
	var top := ins.y + 8.0 * u
	if App.pref("debug"):
		top = main.debug_ui.gear.get_rect().end.y + 4.0 * u
	var centre := Vector2(main.view_px.x - ins.z - 12.0 * u - tag.x * 0.5, top + tag.y * 0.5)
	gear.position = (centre - gear.size * 0.5).round()


## 보이는 톱니 이름표의 자리 (화면 화소). 누르는 자리(gear)는 이보다 넓다.
func gear_tag() -> Rect2:
	var size := gear.texture_normal.get_size() if gear.texture_normal != null else Vector2.ZERO
	return Rect2(gear_center() - size * 0.5, size)


## 자체 시험용: 톱니의 화면 가운데.
func gear_center() -> Vector2:
	return gear.get_rect().get_center()


# ---- 쪽 ----

func _refresh() -> void:
	u = main.ui_cell()
	var vs: Vector2 = main.view_px
	root.size = vs
	scroll.visible = reading == ""
	var top := _draw_band(Texts.get_text("settings" if reading == "" else reading), Texts.get_text("back_bag" if reading == "" else "back_settings"))
	scroll.position = Vector2(0.0, top)
	scroll.size = Vector2(vs.x, vs.y - top)
	text_scroll.position = Vector2(_margin() * u, top)
	text_scroll.size = Vector2(_inner() * u, vs.y - top)
	for m in more:
		m.lay(u, vs, ceili(UiStyle.insets().w / u))
	if reading == "":
		_draw_page()
	else:
		_clear_text()
		waiting = Texts.how_to() if reading == "howto" else Credits.sections()


func _width() -> int:
	return int(main.view_px.x) / u


func _margin() -> int:
	return PixelArt.margin(_width())


func _inner() -> int:
	return _width() - 2 * _margin()


## 위 띠: 돌아가기 이름표와 제목 (도감 격자의 띠와 같다). 노치가 있으면 그만큼 내린다. 결과: 띠의 높이 (화소).
func _draw_band(title: String, back_text: String) -> float:
	var top := ceili(UiStyle.insets().y / u)
	var img := Image.create_empty(_width() + 1, top + BAND, false, Image.FORMAT_RGBA8)
	img.fill(PixelArt.COL["paper_lo"])
	img.fill_rect(Rect2i(0, top + BAND - 1, img.get_width(), 1), PixelArt.COL["crease"])
	var back := PixelArt.back_tag(img, Vector2i(_margin(), top + 8), back_text)
	PixelArt.put_text(img, PixelArt.text("b11", title, PixelArt.COL["ink"]), back.end.x + 8, top + 12)
	_show(band, img)
	back_rect = Rect2(Vector2(back.position) * u, Vector2(back.size) * u)
	return img.get_height() * u


## 설정 쪽 그림. 줄마다 자리(rows)를 적어 둔다.
func _draw_page() -> void:
	var M := _margin()
	var right := M + _inner()
	var row_h := maxi(24, ceili(UiStyle.dp(ROW_DP, App.density()) / float(u)))
	var ads: bool = main.ads.wanted(main.collection.found_count())
	var groups := [LEVELS, ["haptics", "language"], PAGES + LINKS + ([REPORT] if ads else []), ["version"]]
	var h := GROUP + ceili(UiStyle.insets().w / u)
	for g: Array in groups:
		h += g.size() * row_h + GROUP
	var img := Image.create_empty(_width() + 1, h, false, Image.FORMAT_RGBA8)
	img.fill(PixelArt.COL["paper"])
	rows.clear()
	bar_step = BAR_STEP if _inner() >= NARROW else BAR_STEP / 2
	bar_x = right - VALUE_W - Prefs.STEPS * bar_step + bar_step * 4 / 10
	var y := GROUP
	for g: Array in groups:
		if y > GROUP:   # 묶음 사이 점선 (도감 쪽의 점선과 같다)
			for x in range(M, right, 4):
				img.fill_rect(Rect2i(x, y - GROUP / 2 - 1, mini(2, right - x), 1), PixelArt.COL["rule"])
		for id: String in g:
			rows[id] = Rect2i(M, y, right - M, row_h)
			_draw_row(img, id, rows[id])
			y += row_h
		y += GROUP
	_show(pic, img)


func _draw_row(img: Image, id: String, r: Rect2i) -> void:
	var mid := r.position.y + r.size.y / 2
	if id == "version":
		var s := Texts.fmt("version", ProjectSettings.get_setting("application/config/version"))
		if App.pref("debug"):
			s += " · " + Texts.get_text("debug_on")
		var t := PixelArt.text("g9", s, PixelArt.COL["ink_soft"])
		PixelArt.put_text(img, t, r.position.x + (r.size.x - int(t["w"])) / 2, mid - 5)
		return
	var label := PixelArt.text("g11", Texts.get_text(id), PixelArt.COL["ink"])
	if id == "language":   # 셋을 나란히 두고 고른 것을 표시한다. 언어 이름은 그 언어로 적어서, 모르는 언어로 바뀌어도 제 언어를 찾는다
		var ids := Texts.LANGUAGES.keys()
		var t := DexPages.tabs(ids.map(func(l: String) -> String: return Texts.get_text("device_language") if l == "" else Texts.LANGUAGES[l]), ids.find(App.pref(id)))
		var at := Vector2i(r.end.x - t["img"].get_width(), mid - 9)
		PixelArt.put(img, t["img"], at)
		languages.clear()
		for box: Rect2i in t["rects"]:
			languages.append(Rect2i(at.x + box.position.x, r.position.y, box.size.x, r.size.y))
		if r.position.x + int(label["w"]) > at.x:   # 창을 나눈 좁은 화면: 고를 것만 둔다
			return
	PixelArt.put_text(img, label, r.position.x, mid - 6)
	if id in LEVELS:
		var level := roundi(App.pref(id) * Prefs.STEPS)
		for i in Prefs.STEPS:
			var bh := BAR_H + i
			img.fill_rect(Rect2i(bar_x + i * bar_step, mid + 7 - bh, bar_step * 6 / 10, bh), PixelArt.COL["ink" if i < level else "slot"])
		_put_right(img, str(level) if level > 0 else Texts.get_text("off"), r.end.x, mid)
	elif id == "haptics":
		var on: bool = App.pref(id)
		_draw_switch(img, Vector2i(r.end.x - VALUE_W - SWITCH.x, mid - SWITCH.y / 2), on)
		_put_right(img, Texts.get_text("on" if on else "off"), r.end.x, mid)
	elif id in PAGES + LINKS + [REPORT]:
		_put_right(img, "›" if id in PAGES else "↗", r.end.x - 1, mid)

const SWITCH := Vector2i(26, 14)


## 오른끝이 right인 작은 글.
func _put_right(img: Image, s: String, right: int, mid: int) -> void:
	var t := PixelArt.text("g9", s, PixelArt.COL["ink_soft"])
	PixelArt.put_text(img, t, right - int(t["w"]), mid - 5)


## 켜고 끄는 손잡이: 켜면 속이 먹색이고 손잡이가 오른쪽.
func _draw_switch(img: Image, at: Vector2i, on: bool) -> void:
	var r := Rect2i(at, SWITCH)
	var line: Color = PixelArt.COL["ink" if on else "crease"]
	img.fill_rect(r.grow_individual(-1, 0, -1, 0), line)
	img.fill_rect(r.grow_individual(0, -1, 0, -1), line)
	if not on:
		img.fill_rect(r.grow(-1), PixelArt.COL["slot"])
	var knob := Rect2i(at + Vector2i(r.size.x - 13 if on else 1, 1), Vector2i(12, 12))
	img.fill_rect(knob, PixelArt.COL["tag"])
	img.fill_rect(Rect2i(knob.position.x, knob.end.y - 1, knob.size.x, 1), PixelArt.COL["tag_lo"])


func _on_band_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed and not ev.canceled \
			and UiStyle.touched([back_rect], ev.position, 1.0, App.density()) == 0:
		back()


## 소리 크기는 누르거나 끌면 바로 바뀌고(쪽이 넘어가지 않게 이 입력을 삼킨다), 나머지 줄은 손을 뗄 때 고른다.
## 스위치는 손잡이를 옆으로 끌어도 된다. 화면 옆 끝에서 민 것과 폰이 가져간 손짓은 뒤로 가기라 아무것도 바꾸지 않는다.
func _on_pic_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and drag != "":
		_set_level(ev.position.x)
		pic.accept_event()
	if not (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT):
		return
	var id := _row_at(ev.position / u)
	if ev.pressed:
		press_at = ev.global_position
		if id in LEVELS and ev.position.x / u >= bar_x - 2 * bar_step and not _from_side():
			drag = id
			drag_was = App.pref(id)
			_set_level(ev.position.x)
			pic.accept_event()
	elif drag != "":
		if ev.canceled:
			App.set_pref(drag, drag_was)
		drag = ""
		pic.accept_event()
	elif id != "" and not id in LEVELS and not ev.canceled:
		var slip: Vector2 = ev.global_position - press_at
		if id == "haptics" and not _from_side():
			slip.x = 0.0
		if slip.length() <= UiStyle.dp(UiStyle.SLIP_DP, App.density()) and not scroll.stopping:   # 넘기려고 끈 것이 아니다
			if id == "language":
				_choose_language(ev.position / u)
			else:
				_choose(id)


## 손짓이 화면 옆 끝에서 시작했는지 (뒤로 가기).
func _from_side() -> bool:
	return UiStyle.at_side(press_at.x, main.view_px.x, App.density())


## 이 칸에 있는 줄. 옆의 여백을 눌러도 그 줄로 친다. 없으면 "".
func _row_at(p: Vector2) -> String:
	for id: String in rows:
		if Rect2(rows[id]).grow_individual(12.0, 0.0, 12.0, 0.0).has_point(p):
			return id
	return ""


## 끌고 있는 소리의 크기를 이 자리(그림 안 화소)로. 첫 막대보다 왼쪽이면 0.
func _set_level(x: float) -> void:
	var before: float = App.pref(drag)
	App.set_pref(drag, ceilf((x / u - bar_x) / bar_step) / Prefs.STEPS)
	if drag == "music":
		main.sound.wake_music()
	if drag == "sfx" and App.pref(drag) != before:
		main.sound.play("sfx_tool_press")   # 바꾼 크기로 한 번 들려준다. 음악과 환경음은 이 쪽에서도 계속 들린다


## 언어를 고른다. 화면의 글과 그림은 main이 바로 바꾼다.
func _choose_language(p: Vector2) -> void:
	for i in languages.size():
		if Rect2(languages[i]).has_point(p):
			main.sound.play("sfx_tool_press")
			App.set_pref("language", Texts.LANGUAGES.keys()[i])
			return


func _choose(id: String) -> void:
	match id:
		"haptics":
			App.set_pref(id, not App.pref(id))
			main.sound.play("sfx_tool_press")
			App.buzz("stamp")   # 켰으면 어떤 느낌인지 바로 안다
		"howto", "credits":
			open_text(id)
		"version":
			taps += 1
			if taps == TAPS:
				taps = 0
				App.set_pref("debug", not App.pref("debug"))
		_:
			main.sound.play("sfx_dex_card")
			last_link = SITE + ("" if Texts.ko() else "en/") + ("support" if id == REPORT else id) + "/"
			if not App.args.has("selftest"):
				OS.shell_open(last_link)


# ---- 글 쪽 (하는 법, 출처와 라이선스) ----

func _clear_text() -> void:
	waiting = []
	for c in text_box.get_children():
		text_box.remove_child(c)
		c.queue_free()


## 글 한 덩이를 붙인다. 라이선스 글이 8만 자(광고를 넣은 판은 47만 자)가 넘어 한꺼번에 만들면 멈칫하므로 프레임마다 하나씩 부른다.
func _add_text(part: Array) -> void:
	var font: String = FONTS[part[0]]
	var l := Label.new()
	l.text = part[1]
	l.add_theme_font_override("font", PixelArt.font(font))
	l.add_theme_font_size_override("font_size", int(PixelArt.FONTS[font][1]) * u)
	l.add_theme_color_override("font_color", PixelArt.COL["ink"])
	l.add_theme_constant_override("line_spacing", LINE_GAP * u)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = _inner() * u
	l.size.x = l.custom_minimum_size.x
	if part[0] in ["head", "title"] or (part[0] == "fine" and last_part == "fine"):
		var gap := Control.new()
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE   # 빈틈에서 끌어도 넘어가게
		gap.custom_minimum_size.y = EXTRA_GAP[part[0]] * u
		text_box.add_child(gap)
	last_part = part[0]
	text_box.add_theme_constant_override("separation", PART_GAP * u)
	text_box.add_child(l)
