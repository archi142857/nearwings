class_name DexPages
extends RefCounted
## 도감에 0.2.0에서 더한 쪽: 사진 쪽(모습 네 칸), 단서 쪽(아직 못 찾은 새), 목표 쪽(탐조 빙고와 야장 스티커).
## PixelArt처럼 UI 칸(1칸 = 1화소) Image로 그리고, 찍은 사진은 도감 화면(dex_ui.gd)이 그 자리에 따로 얹는다.
## 색과 글자, 이름표 틀, 도감 쪽의 여백(PixelArt.margin)과 위 띠(34칸)는 PixelArt.dex_page와 같다.

const BAND := 34
const GAP := 8
const EDGE := 4                 # 사진 둘레의 흰 테두리
const PHOTO_MAX := 124          # 사진 한 변의 최대 (칸)
const BAR_H := 25               # 열두 달 막대의 높이 (정도 5)
const LINE := 14
const CELL_H := 58              # 빙고 한 칸의 높이
const PHASES := ["dawn", "day", "evening", "night"]


static func _c(name: String) -> Color:
	return PixelArt.COL[name]


static func _write(img: Image, key: String, s: String, color: Color, x: int, y: int, scale := 1) -> int:
	var t := PixelArt.text(key, s, color)
	PixelArt.put_text(img, t, x, y, scale)
	return int(t["w"]) * scale


static func _write_mid(img: Image, key: String, s: String, color: Color, cx: int, y: int, scale := 1) -> void:
	var t := PixelArt.text(key, s, color)
	PixelArt.put_text(img, t, cx - int(t["w"]) * scale / 2, y, scale)


static func _box(img: Image, r: Rect2i, fill: Color, edge: Color) -> void:
	img.fill_rect(r, edge)
	img.fill_rect(r.grow(-1), fill)


static func _dots(img: Image, x: int, y: int, w: int) -> void:
	for i in range(0, w, 4):
		img.fill_rect(Rect2i(x + i, y, mini(2, w - i), 1), _c("rule"))


## 나란한 탭 단추. 결과: img, rects([각 단추 자리, img 안]). mark: 점을 찍을 단추 번호들.
static func tabs(labels: Array, chosen: int, mark: Array = [], min_w := 0) -> Dictionary:
	var ts := []
	var w := 0
	for i in labels.size():
		var t := PixelArt.text("g9", String(labels[i]), _c("ink") if i == chosen else _c("ink_soft"))
		ts.append(t)
		w = maxi(w, int(t["w"]) + 14)
	w = maxi(w, min_w)
	var img := Image.create_empty(w * labels.size() + 1, 18, false, Image.FORMAT_RGBA8)
	var rects: Array[Rect2i] = []
	for i in labels.size():
		var r := Rect2i(w * i, 0, w + 1, 18)
		_box(img, r, _c("tag") if i == chosen else _c("paper_lo"), _c("crease"))
		if i == chosen:
			img.fill_rect(Rect2i(r.position.x + 1, 15, w - 1, 2), _c("seal"))
		PixelArt.put_text(img, ts[i], r.position.x + (w + 1 - int(ts[i]["w"])) / 2, 4)
		if i in mark:
			_dot(img, Vector2i(r.end.x - 6, 3))
		rects.append(r)
	return {"img": img, "rects": rects}


## 아직 안 본 새 사진이 있다는 작은 점.
static func _dot(img: Image, at: Vector2i) -> void:
	img.fill_rect(Rect2i(at.x, at.y, 3, 3), _c("seal"))


## 쪽의 위 띠: 돌아가기 이름표와 번호. 결과: 돌아가기 자리.
static func band(img: Image, number: int, total: int, back_to := "back_dex") -> Rect2i:
	var W := img.get_width()
	var M := PixelArt.margin(W)
	img.fill_rect(Rect2i(0, 0, W, BAND), _c("paper_lo"))
	img.fill_rect(Rect2i(0, BAND, W, 1), _c("crease"))
	var bt := PixelArt.text("g9", String(Texts.get_text(back_to)), _c("ink"))
	var back := Rect2i(M, 8, 1 + PixelArt.BACK_PAD_L + int(bt["w"]) + PixelArt.BACK_PAD_R + 1, 18)
	PixelArt.tag_frame(img, back)
	PixelArt.put_text(img, bt, back.position.x + 1 + PixelArt.BACK_PAD_L, back.position.y + 4)
	var num := PixelArt.text("g9", "%d / %d" % [number, total], _c("ink_soft"))
	PixelArt.put_text(img, num, W - M - int(num["w"]), 13)
	return back


# ---- 사진 쪽 ----

## 모습 네 칸. c: 도감 기록. 결과: img, back, slots({칸: {"card", "photo"(사진 자리), "has"}}).
static func photo_page(sp: Dictionary, c: Collection, number: int, total: int, W: int, min_h: int, month: int, hour: float, back_to := "back_dex") -> Dictionary:
	var img := Image.create_empty(W, 1200, false, Image.FORMAT_RGBA8)
	img.fill(_c("paper"))
	var back := band(img, number, total, back_to)
	var M := PixelArt.margin(W)
	var id: String = sp["id"]
	var y := 47
	# 이름과 받은 별
	var count := "%d / %d" % [c.stars_of(id), Shot.SLOTS.size() * Shot.STARS.size()]
	var ct := PixelArt.text("b11", count, _c("ink"))
	var cx := W - M - int(ct["w"])
	PixelArt.put_text(img, ct, cx, y)
	PixelArt.put(img, FieldArt.star(true), Vector2i(cx - 15, y))
	for l: Array in FieldArt.fit_lines(Texts.name(sp), cx - 22 - M):
		_write(img, l[0], l[1], _c("ink"), M, y)
		y += 13
	y += 2
	_write(img, "g9", String(Texts.get_text("photos_done" if c.is_full(id) else "photos_sub")), _c("ink_soft"), M, y)
	y += 16
	# 네 칸: 폰은 두 줄. 한 줄에 다 들어가는 화면(태블릿 가로)은 글보다 넓게 한 줄로 놓아, 내려 보지 않아도 다 보인다
	var inner := W - 2 * M
	var cols := 4 if W - 24 >= 4 * (PHOTO_MAX + 2 * EDGE) + 3 * GAP else 2
	if cols == 4:
		inner = W - 24
	var card_w := mini((inner - GAP * (cols - 1)) / cols, PHOTO_MAX + 2 * EDGE)
	var x0 := (W - card_w * cols - GAP * (cols - 1)) / 2
	var slots := {}
	var card_h := EDGE + (card_w - 2 * EDGE) + 5 + 11 + 11 + 3
	for i in Shot.SLOTS.size():
		var slot: String = Shot.SLOTS[i]
		var r := Rect2i(x0 + (i % cols) * (card_w + GAP), y + (i / cols) * (card_h + GAP), card_w, card_h)
		slots[slot] = _slot_card(img, sp, c, slot, r)
	y += (card_h + GAP) * ((Shot.SLOTS.size() + cols - 1) / cols) + 4
	_dots(img, M, y, W - 2 * M)
	y = _when(img, sp, month, hour, y + 9)
	return {"img": img.get_region(Rect2i(0, 0, W, maxi(min_h, y + 14))), "back": back, "slots": slots}


## 모습 한 칸. 찍은 칸은 사진 자리를 비워 두고, 빈칸은 그 모습의 그림자나 '?'와 어디서 볼 수 있는지를 적는다.
static func _slot_card(img: Image, sp: Dictionary, c: Collection, slot: String, r: Rect2i) -> Dictionary:
	var id: String = sp["id"]
	var side := r.size.x - 2 * EDGE
	var photo := Rect2i(r.position + Vector2i(EDGE, EDGE), Vector2i(side, side))
	var rec := c.slot(id, slot)
	var cx := r.position.x + r.size.x / 2
	var y := photo.end.y + 5
	if not rec.is_empty():
		img.fill_rect(Rect2i(r.position + Vector2i(1, 2), r.size), _c("tag_lo"))
		_box(img, r, Color("fffdf6"), _c("crease"))
		img.fill_rect(photo, _c("slot"))
		_fit_mid(img, slot_label(sp, slot, rec), _c("ink"), cx, y, side + 4)
		var stars := FieldArt.star_row(int(rec["stars"]))
		var d := PixelArt.text("g7", Texts.date(rec["date"]), _c("ink_soft"))
		var w := stars.get_width() + 6 + int(d["w"])
		PixelArt.put(img, stars, Vector2i(cx - w / 2, y + 11))
		PixelArt.put_text(img, d, cx - w / 2 + stars.get_width() + 6, y + 11)
		return {"card": r, "photo": photo, "has": true}
	_box(img, r, _c("paper_lo"), _c("rule"))
	var info: Dictionary = sp.get("act_info", {}).get(slot, {})
	var known: bool = slot in ["perch", "fly"] or c.has_watched(id, String(info.get("id", "")))
	if known:
		_shadow(img, _slot_texture(sp, slot, info), photo)
	else:
		_write_mid(img, "b11", "?", _c("slot"), cx, photo.get_center().y - 16, 3)
	_fit_mid(img, Texts.slot_name(sp, slot) if known else String(Texts.get_text("unknown")), _c("ink_soft"), cx, y, side + 4)
	var how := String(Texts.get_text("slot_watch"))
	if known:
		how = String(Texts.get_text("slot_shoot")) if info.is_empty() else act_where(info, side + 4)
	_fit_mid(img, how, _c("ink_soft"), cx, y + 11, side + 4, "g7")
	return {"card": r, "photo": photo, "has": false}


## 폭에 맞춰 가운데에 적는다. 안 들어가면 작은 글자로.
static func _fit_mid(img: Image, s: String, color: Color, cx: int, y: int, width: int, key := "g9") -> void:
	if key == "g9" and PixelArt.ink_width(key, s) > width:
		key = "g7"
	_write_mid(img, key, s, color, cx, y)


static func slot_label(sp: Dictionary, slot: String, rec: Dictionary) -> String:
	return String(Texts.get_text("slot_swim")) if slot == "perch" and rec.get("swim", false) else Texts.slot_name(sp, slot)


## 행동을 볼 수 있는 자리 한 줄. width(칸)를 넘으면 첫 곳만 적는다.
static func act_where(info: Dictionary, width := 1000) -> String:
	if info.get("air", false):
		return String(Texts.get_text("slot_air"))
	var on: Array = info.get("on", [])
	if on.is_empty():
		return String(Texts.get_text("slot_anywhere"))
	var key := "slot_where_in" if on[0] == "shallow" else "slot_where"
	var s := Texts.fmt(key, Texts.places(on))
	return s if PixelArt.ink_width("g7", s) <= width else Texts.fmt(key, Texts.places([on[0]]))


static func _slot_texture(sp: Dictionary, slot: String, info: Dictionary) -> Texture2D:
	if slot == "fly":
		return sp["tex"]["fly"][0]
	if info.has("tex"):
		return info["tex"][_main_picture(info)]
	return sp["tex"]["stand"]


## 행동을 가장 잘 보여 주는 그림(0, 1): 한 바퀴에서 더 오래 나오는 쪽.
static func _main_picture(info: Dictionary) -> int:
	var ms := [0.0, 0.0]
	for s: Array in info["seq"]:
		if int(s[0]) > 0:
			ms[int(s[0]) - 1] += float(s[1])
	return 0 if ms[0] >= ms[1] else 1


## 사각형 가운데에 새 그림자를 정수배로 놓는다.
static func _shadow(img: Image, tex: Texture2D, r: Rect2i) -> void:
	var used := SpeciesDB.used_rect(tex)
	var k := clampi(int(minf((r.size.x - 20) / used.size.x, (r.size.y - 20) / used.size.y)), 1, 4)
	PixelArt.put_bird(img, tex, Vector2i(Vector2(r.get_center()) - used.get_center() * k), k, _c("slot"))


# ---- 언제 볼 수 있나 ----

## 열두 달 막대와 시간대. 다 그린 다음 줄의 y를 돌려준다.
static func _when(img: Image, sp: Dictionary, month: int, hour: float, y: int) -> int:
	var W := img.get_width()
	var x0 := PixelArt.margin(W)
	var inner := W - 2 * x0
	_write(img, "g9", String(Texts.get_text("when_title")), _c("ink"), x0, y)
	var st := Texts.status(sp, month, hour)
	var s := PixelArt.text("g9", st, _c("seal"))
	PixelArt.put_text(img, s, x0 + inner - int(s["w"]), y)
	y += 15
	var step := inner / 12
	x0 += (inner - step * 12) / 2
	var months: Array = sp.get("months", [])
	for m in 12:
		var v := int(months[m]) if m < months.size() else 0
		var x := x0 + m * step
		var now := m + 1 == month
		img.fill_rect(Rect2i(x + 2, y + BAR_H, step - 4, 1), _c("crease"))
		if v > 0:
			var h := roundi(BAR_H * v / 5.0)
			img.fill_rect(Rect2i(x + 4, y + BAR_H - h, step - 8, h), _c("seal") if now else _c("crease"))
		_write_mid(img, "g7", str(m + 1), _c("seal") if now else _c("ink_soft"), x + step / 2, y + BAR_H + 4)
	y += BAR_H + 4 + 7 + 8
	# 시간대: 이름과 점 셋
	var phase := TimeOfDay.phase(hour)
	var active: Dictionary = sp.get("active", {})
	var cw := inner / 4
	for i in 4:
		var p: String = PHASES[i]
		var on := p == phase
		var label := PixelArt.text("g9", Texts.phase(p), _c("seal") if on else _c("ink"))
		var w := int(label["w"]) + 4 + 14
		var x := x0 + cw * i + (cw - w) / 2
		PixelArt.put_text(img, label, x, y)
		for k in 3:
			img.fill_rect(Rect2i(x + int(label["w"]) + 4 + k * 5, y + 3, 4, 4), (_c("seal") if on else _c("ink_soft")) if k < int(active.get(p, 0)) else _c("rule"))
	return y + 9


# ---- 단서 쪽 ----

## 아직 못 찾은 새: 그림자, 단서, 볼 수 있는 달과 시간대, 앉는 곳.
static func clue_page(sp: Dictionary, number: int, total: int, W: int, min_h: int, month: int, hour: float, back_to := "back_dex") -> Dictionary:
	var img := Image.create_empty(W, 1200, false, Image.FORMAT_RGBA8)
	img.fill(_c("paper"))
	var back := band(img, number, total, back_to)
	var M := PixelArt.margin(W)
	var board := Rect2i(M, 46, W - 2 * M, 190)
	_box(img, board, _c("paper_lo"), _c("crease"))
	var tex: Texture2D = sp["tex"]["stand"]
	var above := SpeciesDB.feet_row(sp) + 1
	var stand := PixelArt.board_stand(sp, board)
	var k := stand.x
	var line_y := stand.y
	var half := tex.get_width() * k / 2 + 14
	img.fill_rect(Rect2i(W / 2 - half, line_y, half * 2, 1), _c("crease"))
	PixelArt.put_bird(img, tex, Vector2i(W / 2 - tex.get_width() * k / 2, line_y - above * k), k, _c("crease"))
	var tw := W - 2 * M
	var y := 248
	_write(img, "b11", String(Texts.get_text("unknown")), _c("ink"), M, y, 2)
	y += 30
	for l in PixelArt.wrap_lines("g9", Texts.of(sp, "hint"), tw):
		_write(img, "g9", l, _c("ink"), M, y)
		y += LINE
	y += 4
	for l in PixelArt.wrap_lines("g9", Texts.fmt("perches", Texts.places(sp["perches"])), tw):
		_write(img, "g9", l, _c("ink_soft"), M, y)
		y += LINE
	y += 4
	_dots(img, M, y, tw)
	y = _when(img, sp, month, hour, y + 10)
	return {"img": img.get_region(Rect2i(0, 0, W, maxi(min_h, y + 24))), "back": back}


# ---- 크게 보기 ----

## 찍은 사진 한 장을 크게 보는 종이. 높이는 max_h칸을 넘지 않게 사진을 줄인다.
## 결과: img(그림자 포함), photo(사진 자리), size(그림자 뺀 크기).
static func photo_view(sp: Dictionary, slot: String, rec: Dictionary, W: int, max_h := 9999) -> Dictionary:
	var w := mini(W - 20, 250)
	var side := w - 2 * 6
	var info: Dictionary = sp.get("act_info", {}).get(slot, {})
	var desc: Variant = info.get("desc", {})
	var words := String(desc.get(Texts.current(), "")) if desc is Dictionary else ""
	if slot == "fly":
		words = String(Texts.get_text("flight_" + String(sp["flight"])))
	elif slot == "perch":
		words = Texts.of(sp, "mark")
	var lines := PixelArt.wrap_lines("g9", words, side - 4) if words != "" else PackedStringArray()
	var under := 8 + 13 + 13 + (6 + LINE * lines.size() if not lines.is_empty() else 0) + 8 + 9 + 7
	side = clampi(max_h - 6 - under, 120, side)
	var h := 6 + side + under
	var img := Image.create_empty(w + 2, h + 3, false, Image.FORMAT_RGBA8)
	img.fill_rect(Rect2i(2, 3, w, h), Color(_c("ink"), 0.35))
	_box(img, Rect2i(0, 0, w, h), Color("fffdf6"), _c("crease"))
	var photo := Rect2i((w - side) / 2, 6, side, side)
	img.fill_rect(photo.grow(1), _c("crease"))
	img.fill_rect(photo, Color(0, 0, 0, 0))
	var y := photo.end.y + 8
	_write(img, "b11", slot_label(sp, slot, rec), _c("ink"), 8, y)
	_put_stars(img, int(rec["stars"]), w - 8, y)
	y += 14
	_write(img, "g9", Texts.name(sp), _c("ink_soft"), 8, y)
	y += 12
	if not lines.is_empty():
		y += 6
		for l in lines:
			_write(img, "g9", l, _c("ink"), 8, y)
			y += LINE
	y += 6
	_write(img, "g9", " · ".join(_when_taken(rec) + [Shot.LENS_LABELS[int(rec["lens"])]]), _c("ink_soft"), 8, y)
	return {"img": img, "photo": photo, "size": Vector2i(w, h)}


## 별 셋을 오른쪽 끝 x에 맞춰 놓는다.
static func _put_stars(img: Image, n: int, right: int, y: int) -> void:
	for i in 3:
		PixelArt.put(img, FieldArt.star(i < n), Vector2i(right - 35 + i * 12, y))


## 언제 찍었는지: 날짜, 계절, 시간대.
static func _when_taken(rec: Dictionary) -> Array:
	var out := [Texts.date(rec["date"])]
	if rec.get("season", "") != "":
		out.append(Texts.season(rec["season"]))
	if rec.get("phase", "") != "":
		out.append(Texts.phase(rec["phase"]))
	return out


const CARD_W := 270       # 엽서 폭 (칸)
const CARD_H := 338       # 세로로 긴 4:5
const CARD_PX := 4        # 한 칸 = 몇 화소 (1080×1352)
const CARD_EDGE := 15

## 남에게 보내는 엽서: 찍은 사진, 새 이름, 모습과 별, 찍은 때, 앱 이름. 사진 한 장을 온전한 그림 한 장으로 만든다.
static func postcard(sp: Dictionary, slot: String, rec: Dictionary, photo: Image) -> Image:
	var img := postcard_paper(sp, slot, rec)
	img.resize(CARD_W * CARD_PX, img.get_height() * CARD_PX, Image.INTERPOLATE_NEAREST)
	var big := photo.duplicate() as Image
	big.convert(Image.FORMAT_RGBA8)
	var side := (CARD_W - 2 * CARD_EDGE) * CARD_PX
	var k := ceili(float(side) / big.get_width())   # 정수배로 키운 뒤 조금 줄여서 칸이 또렷하게
	big.resize(big.get_width() * k, big.get_height() * k, Image.INTERPOLATE_NEAREST)
	if big.get_width() != side:
		big.resize(side, side, Image.INTERPOLATE_BILINEAR)
	img.blit_rect(big, Rect2i(0, 0, side, side), Vector2i(CARD_EDGE, CARD_EDGE) * CARD_PX)
	img.convert(Image.FORMAT_RGB8)
	return img


## 엽서에서 사진을 뺀 종이 (한 칸 = 1화소).
static func postcard_paper(sp: Dictionary, slot: String, rec: Dictionary) -> Image:
	var inner := CARD_W - 2 * CARD_EDGE
	var img := Image.create_empty(CARD_W, CARD_H + 100, false, Image.FORMAT_RGBA8)
	img.fill(Color("fffdf6"))
	var frame := Rect2i(CARD_EDGE, CARD_EDGE, inner, inner)
	img.fill_rect(frame.grow(1), _c("crease"))
	var y := frame.end.y + 10
	for l in PixelArt.wrap_lines("b11", Texts.name(sp), inner / 2):   # 이름은 두 배 크기로
		_write(img, "b11", l, _c("ink"), CARD_EDGE, y, 2)
		y += 26
	y += 3
	var x := CARD_EDGE + _write(img, "g9", slot_label(sp, slot, rec), _c("ink"), CARD_EDGE, y) + 6
	_put_stars(img, int(rec["stars"]), x + 35, y - 2)
	y += 14
	_write(img, "g9", " · ".join(_when_taken(rec)), _c("ink_soft"), CARD_EDGE, y)
	var logo := (load("res://assets/splash/name_%s.png" % Texts.current()) as Texture2D).get_image()
	logo.convert(Image.FORMAT_RGBA8)
	PixelArt.put(img, logo, Vector2i(frame.end.x - logo.get_width(), y + 9 - logo.get_height()))
	return img.get_region(Rect2i(0, 0, CARD_W, maxi(CARD_H, y + 9 + CARD_EDGE)))


# ---- 목표 쪽 ----

## 탐조 빙고판, 표지 색, 야장 스티커. 결과: img, next(다음 판 단추 자리, 못 누르면 빈 사각형), cells([아홉 칸 자리]),
##   covers({표지: 누를 자리}), stickers([스티커 줄 자리])
static func goals_page(c: Collection, W: int, min_h: int) -> Dictionary:
	var img := Image.create_empty(W, 1200, false, Image.FORMAT_RGBA8)
	img.fill(_c("paper"))
	var inner := mini(W, 300)
	var x0 := (W - inner) / 2
	var n := int(c.bingo["card"])
	var done: Array = c.bingo["done"]
	var y := 4
	_write(img, "b11", Texts.fmt("bingo_title", n + 1), _c("ink"), x0, y)
	var st := PixelArt.text("g9", Texts.fmt("bingo_stats", int(c.bingo["lines"])), _c("ink_soft"))
	PixelArt.put_text(img, st, x0 + inner - int(st["w"]), y + 1)
	y += 15
	for l in PixelArt.wrap_lines("g9", String(Texts.get_text("bingo_sub")), inner):
		_write(img, "g9", l, _c("ink_soft"), x0, y)
		y += 12
	y += 4
	var gap := 5
	var cw := (inner - 2 * gap) / 3
	var tasks := Bingo.card(n)
	var cells: Array[Rect2i] = []
	for i in 9:
		var r := Rect2i(x0 + (i % 3) * (cw + gap), y + (i / 3) * (CELL_H + gap), cw, CELL_H)
		cells.append(r)
		_box(img, r, _c("tag") if done[i] else _c("paper_lo"), _c("crease") if done[i] else _c("rule"))
		var lines := PixelArt.even_lines("g9", Texts.bingo(tasks[i]), cw - 8)
		var ty := r.get_center().y - (lines.size() * 12 - 3) / 2
		for l in lines:
			_write_mid(img, "g9", l, _c("ink"), r.get_center().x, ty)
			ty += 12
	for i in 9:
		if done[i]:
			_ring(img, cells[i].get_center(), cw / 2 - 5, CELL_H / 2 - 5, i + n * 9)
	for l: Array in Bingo.LINES:   # 채운 줄에는 줄을 긋는다
		if l.all(func(i: int) -> bool: return done[i]):
			_stroke(img, cells[l[0]].get_center(), cells[l[2]].get_center())
	y += 3 * (CELL_H + gap) + 3
	var next := Rect2i()
	if Bingo.line_count(done) > 0:
		var t := PixelArt.text("g9", String(Texts.get_text("bingo_next")), _c("ink"))
		var w := int(t["w"]) + 24
		next = Rect2i(W / 2 - w / 2, y, w, 20)
		PixelArt.tag_frame(img, next)
		PixelArt.put_text(img, t, next.position.x + 12, next.position.y + 5)
		y += 28
	else:
		for l in PixelArt.wrap_lines("g9", String(Texts.get_text("bingo_need")), inner):
			_write_mid(img, "g9", l, _c("ink_soft"), W / 2, y)
			y += 12
		y += 8
	_dots(img, x0, y, inner)
	y += 11
	# 표지 색: 열린 것은 이름, 아직인 것은 채워야 하는 줄. 고른 것은 붉은 밑줄
	var head := _write(img, "b11", String(Texts.get_text("covers_title")), _c("ink"), x0, y)
	var sub := PixelArt.text("g9", String(Texts.get_text("covers_sub")), _c("ink_soft"))
	if head + 10 + int(sub["w"]) <= inner:
		PixelArt.put_text(img, sub, x0 + inner - int(sub["w"]), y + 1)
	else:   # 폴더블 바깥 화면의 영어: 다음 줄에
		y += LINE
		PixelArt.put_text(img, sub, x0, y)
	y += 18
	var covers := {}
	var step := inner / Covers.LIST.size()
	var needs := Covers.LIST.map(func(l: Array) -> String: return Texts.fmt("lines", Covers.need(l[0])))
	if not _all_fit("g7", needs, step - 5):   # 줄 수가 서로 붙으면 숫자만
		needs = Covers.LIST.map(func(l: Array) -> String: return str(Covers.need(l[0])))
	var need_key := "g9" if _all_fit("g9", needs, step - 6) else "g7"
	for i in Covers.LIST.size():
		var id: String = Covers.LIST[i][0]
		var open := c.cover_open(id)
		var cx := x0 + step * i + step / 2
		PixelArt.put(img, FieldArt.cover(id, not open), Vector2i(cx - FieldArt.COVER_SIZE.x / 2, y))
		var label := Texts.pick(Texts.COVERS[id]) if open else String(needs[i])
		var key := ("g9" if PixelArt.ink_width("g9", label) <= step - 6 else "g7") if open else need_key
		_write_mid(img, key, label, _c("ink") if open else _c("ink_soft"), cx, y + FieldArt.COVER_SIZE.y + 4)
		if id == c.cover:
			img.fill_rect(Rect2i(cx - 10, y + FieldArt.COVER_SIZE.y + 15, 20, 2), _c("seal"))
		covers[id] = Rect2i(x0 + step * i, y - 3, step, FieldArt.COVER_SIZE.y + 22)
	y += FieldArt.COVER_SIZE.y + 24
	_dots(img, x0, y, inner)
	y += 11
	# 스티커: 붙인 것은 그림, 아직인 것은 옅은 자리와 얼마나 왔는지
	_write(img, "b11", Texts.fmt("stickers_title", "%d / %d" % [c.stickers.size(), Stickers.LIST.size()]), _c("ink"), x0, y)
	y += 18
	var labels := Stickers.LIST.map(func(s: Array) -> String:
		var label := Texts.pick(Texts.STICKERS[s[0]])
		return label if c.stickers.has(s[0]) else label + "  %d/%d" % [mini(Stickers.count(c, s[1]), int(s[2])), int(s[2])])
	var half := (inner - gap) / 2
	var cols := 2 if _all_fit("g7", labels, half - 20) else 1   # 작은 글자로도 두 줄에 안 들어가면 한 줄로
	var key := "g9" if cols == 1 or _all_fit("g9", labels, half - 20) else "g7"   # 한 목록은 한 크기로
	var rows: Array[Rect2i] = []
	for i in labels.size():
		var r := Rect2i(x0 + (i % cols) * (half + gap), y + (i / cols) * 20, half if cols == 2 else inner, 18)
		var had := c.stickers.has(Stickers.LIST[i][0])
		var pic := FieldArt.sticker(Stickers.LIST[i][0], had)
		PixelArt.put(img, pic, r.position + Vector2i(8, 8) - pic.get_size() / 2)
		_write(img, key, labels[i], _c("ink") if had else _c("ink_soft"), r.position.x + 20, r.position.y + (4 if key == "g9" else 5))
		rows.append(r)
	y += 20 * ((labels.size() + cols - 1) / cols)
	return {"img": img.get_region(Rect2i(0, 0, W, maxi(min_h, y + 14))), "next": next, "cells": cells, "covers": covers, "stickers": rows}


static func _all_fit(key: String, labels: Array, width: int) -> bool:
	return labels.all(func(l: String) -> bool: return PixelArt.ink_width(key, l) <= width)


## 색연필로 친 동그라미: 두께 2칸, 칸마다 조금씩 다르게 어긋난 타원.
static func _ring(img: Image, c: Vector2i, rx: int, ry: int, seed_n: int) -> void:
	var tilt := (float((seed_n * 37) % 11) - 5.0) * 0.03
	var col := Color(_c("seal"), 0.85)
	var steps := 180
	for i in steps + 14:   # 끝이 조금 겹치게
		var a := TAU * i / steps + seed_n
		var grow := 1.0 + 0.05 * float(i) / steps
		var p := Vector2(cos(a) * rx * grow, sin(a) * ry * grow).rotated(tilt) + Vector2(c)
		img.fill_rect(Rect2i(Vector2i(p.round()), Vector2i(2, 2)), col)


static func _stroke(img: Image, a: Vector2i, b: Vector2i) -> void:
	var d := Vector2(b - a)
	var n := int(maxf(absf(d.x), absf(d.y)))
	var ext := d.normalized() * 20.0
	var from := Vector2(a) - ext
	var to := Vector2(b) + ext
	for i in n + 40:
		var p := from.lerp(to, float(i) / (n + 39))
		var at := Vector2i(p.round())
		if Rect2i(Vector2i.ZERO, img.get_size() - Vector2i(2, 2)).has_point(at):
			img.fill_rect(Rect2i(at, Vector2i(2, 2)), Color(_c("seal"), 0.85))

