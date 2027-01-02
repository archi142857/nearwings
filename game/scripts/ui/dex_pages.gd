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
const CARD_MIN := 116           # 목록의 칸: 최소 폭과 칸 사이 (칸)
const CARD_GAP := 6
const MARK := 44                # 빙고 칸을 채운 사진 한 변
const PRINT := Vector2i(MARK + 6, MARK + 13)   # 그 사진의 흰 테두리까지: 옆과 위는 3칸, 찍은 날을 적는 아래는 10칸
const PRINT_WHITE := Color("fffdf6")
const CELL_H := 86              # 빙고 한 칸의 높이: 사진과 글 두 줄
const LINE_OUT := 4             # 채운 줄의 끝이 판 밖으로 나가는 칸
const RING_H := 24              # 사진이 남지 않은 채운 칸에 치는 동그라미의 세로 반지름
const ARROW := Vector2i(19, 18) # 빙고판을 넘기는 화살표 단추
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


## 나란한 탭 단추. 고른 것은 한 칸 내려앉아 붉은 밑줄이 있고, 고를 수 있는 것은 아래에 그림자 줄이 있다.
## 결과: img, rects([각 단추 자리, img 안]). mark: 점을 찍을 단추 번호들.
static func tabs(labels: Array, chosen: int, mark: Array = [], min_w := 0) -> Dictionary:
	var ts := []
	var w := 0
	for i in labels.size():
		var t := PixelArt.text("g9", String(labels[i]), _c("ink"))
		ts.append(t)
		w = maxi(w, int(t["w"]) + 14)
	w = maxi(w, min_w)
	var img := Image.create_empty(w * labels.size() + 1, 19, false, Image.FORMAT_RGBA8)
	var rects: Array[Rect2i] = []
	for i in labels.size():
		var r := Rect2i(w * i, 0, w + 1, 18)
		var on := i == chosen
		if on:
			_box(img, Rect2i(r.position + Vector2i(0, 1), r.size), _c("paper_lo"), _c("crease"))
			img.fill_rect(Rect2i(r.position.x + 1, 16, w - 1, 2), _c("seal"))
		else:
			_box(img, r, _c("tag"), _c("crease"))
			img.fill_rect(Rect2i(r.position.x + 1, 16, w - 1, 1), _c("tag_lo"))
			PixelArt.lip(img, r)
		PixelArt.put_text(img, ts[i], r.position.x + (w + 1 - int(ts[i]["w"])) / 2, 4 + int(on))
		if i in mark:
			_dot(img, Vector2i(r.end.x - 6, 3 + int(on)))
		rects.append(r)
	return {"img": img, "rects": rects}


## 아직 안 본 새 사진이 있다는 작은 점.
static func _dot(img: Image, at: Vector2i) -> void:
	img.fill_rect(Rect2i(at.x, at.y, 3, 3), _c("seal"))


## 도감 목록의 위 띠: 돌아가기 이름표, 제목, 찾은 수, 받은 별. 결과: img(폭 W + 1칸), back(돌아가기 자리).
## 좁은 화면의 영어판에서는 큰 제목이 새 수에 닿는다. 그때는 수의 빈칸을 빼고(105/105), 그래도 닿으면 제목을 작은 글씨로 적는다.
static func list_band(W: int, found: int, total: int, stars: int) -> Dictionary:
	var ps := PixelArt.pages(W)
	var img := Image.create_empty(W + 1, BAND + 1, false, Image.FORMAT_RGBA8)   # 한 칸 더: 폭이 칸으로 나누어떨어지지 않아도 화면 끝까지 이어진다
	img.fill(_c("paper_lo"))
	img.fill_rect(Rect2i(0, BAND, W + 1, 1), _c("crease"))
	var back := PixelArt.back_tag(img, Vector2i(ps[0].x, 8), Texts.get_text("back_bag"))
	var x := ps[-1].x + ps[-1].y
	if stars > 0:
		var st := PixelArt.text("g9", str(stars), _c("ink"))
		x -= int(st["w"])
		PixelArt.put_text(img, st, x, 13)
		x -= 14
		PixelArt.put(img, FieldArt.star(true), Vector2i(x, 12))
		x -= 10
	var title := String(Texts.get_text("dex"))
	var left := back.end.x + 8
	var num := ""
	var font := ""
	for way: Array in [["%d / %d", "b11"], ["%d/%d", "b11"], ["%d / %d", "g9"], ["%d/%d", "g9"]]:
		num = way[0] % [found, total]
		font = way[1]
		if left + PixelArt.ink_width(font, title) + 6 <= x - PixelArt.ink_width("g9", num):
			break
	x = maxi(x - PixelArt.ink_width("g9", num), left + PixelArt.ink_width(font, title) + 5)   # 백 종 넘게 찾은 가장 좁은 화면에서만 별 쪽으로 조금 다가간다
	PixelArt.put_text(img, PixelArt.text("g9", num, _c("ink_soft")), x, 13)
	PixelArt.put_text(img, PixelArt.text(font, title, _c("ink")), left, 12 if font == "b11" else 13)
	return {"img": img, "back": back}


## 쪽의 위 띠: 돌아가기 이름표와 번호. 결과: 돌아가기 자리.
static func band(img: Image, number: int, total: int, back_to := "back_dex", ps: Array[Vector2i] = []) -> Rect2i:
	var W := img.get_width()
	if ps.is_empty():
		ps = [PixelArt.page(W)]
	img.fill_rect(Rect2i(0, 0, W, BAND), _c("paper_lo"))
	img.fill_rect(Rect2i(0, BAND, W, 1), _c("crease"))
	var back := PixelArt.back_tag(img, Vector2i(ps[0].x, 8), Texts.get_text(back_to))
	var num := PixelArt.text("g9", "%d / %d" % [number, total], _c("ink_soft"))
	PixelArt.put_text(img, num, ps[-1].x + ps[-1].y - int(num["w"]), 13)
	return back


# ---- 사진 쪽 ----

## 모습 네 칸. c: 도감 기록. place: 지금 있는 장소. 결과: img, back, slots({칸: {"card", "photo"(사진 자리), "has"}}).
static func photo_page(sp: Dictionary, c: Collection, number: int, total: int, W: int, min_h: int, month: int, hour: float, back_to := "back_dex", title := "", place := "") -> Dictionary:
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
	for l: Array in FieldArt.fit_lines(title if title != "" else Texts.name(sp), cx - 22 - M):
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
		slots[slot] = _slot_card(img, sp, c, slot, r, month, TimeOfDay.phase(hour), place)
	y += (card_h + GAP) * ((Shot.SLOTS.size() + cols - 1) / cols) + 4
	_dots(img, M, y, W - 2 * M)
	y = _when(img, sp, month, hour, place, y + 9)
	return {"img": img.get_region(Rect2i(0, 0, W, maxi(min_h, y + 14))), "back": back, "slots": slots}


## 모습 한 칸. 찍은 칸은 사진 자리를 비워 두고, 빈칸은 그 모습의 그림자나 '?'와 어디서 볼 수 있는지를 적는다.
## 아직 못 본 행동을 지금은 안 하면 하는 때를 적는다. 지켜보라고 하면 아무리 봐도 안 나온다.
static func _slot_card(img: Image, sp: Dictionary, c: Collection, slot: String, r: Rect2i, month: int, phase: String, place: String) -> Dictionary:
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
	_dashed(img, r)
	var info: Dictionary = sp.get("act_info", {}).get(slot, {})
	var known: bool = slot in ["perch", "fly"] or c.has_watched(id, String(info.get("id", "")))
	if known:
		_shadow(img, _slot_texture(sp, slot, info), photo)
	else:
		_write_mid(img, "b11", "?", _c("slot"), cx, photo.get_center().y - 16, 3)
	_fit_mid(img, Texts.slot_name(sp, slot) if known else String(Texts.get_text("unknown")), _c("ink"), cx, y, side + 4)
	var how := Texts.act_when(info, month, phase, place)
	if known:
		how = String(Texts.get_text("slot_shoot")) if info.is_empty() else act_where(info, side + 4)
	elif how == "":
		how = String(Texts.get_text("slot_watch"))
	_fit_mid(img, how, _c("ink"), cx, y + 11, side + 4, "g7")
	return {"card": r, "photo": photo, "has": false}


## 아직 비어 있는 자리: 종이 그대로에 점선 테두리만. 누를 수 없다.
static func _dashed(img: Image, r: Rect2i) -> void:
	var c := _c("crease")
	for x in range(0, r.size.x, 6):
		for y: int in [r.position.y, r.end.y - 1]:
			img.fill_rect(Rect2i(r.position.x + x, y, mini(3, r.size.x - x), 1), c)
	for y in range(0, r.size.y, 6):
		for x: int in [r.position.x, r.end.x - 1]:
			img.fill_rect(Rect2i(x, r.position.y + y, 1, mini(3, r.size.y - y)), c)


## 목록의 한 쪽(폭 inner칸)에 놓는 칸의 폭과 한 줄에 놓을 수.
static func cards(inner: int) -> Vector2i:
	var cols := clampi((inner + CARD_GAP) / (CARD_MIN + CARD_GAP), 2, 4)
	return Vector2i((inner - CARD_GAP * (cols - 1)) / cols, cols)


## 도감 칸에 적는 이름의 줄들: [[글꼴, 글], …]. 칸보다 넓은 낱말은 붙임표 뒤에서 나누고, 그래도 넓은 줄은 작은 글자로 적는다.
## 세 줄을 넘는 이름은 처음부터 작은 글자로 나눈다.
static func card_name(s: String, card_w: int) -> Array:
	var key := "b11"
	var lines := PixelArt.wrap_lines(key, s, card_w - 8, card_w - 4)
	if lines.size() > 3:
		key = "g9"
		lines = PixelArt.wrap_lines(key, s, card_w - 8, card_w - 4)
	return Array(lines).map(func(line: String) -> Array: return [key if PixelArt.ink_width(key, line) <= card_w - 4 else "g9", line])


## 아직 못 찾은 새의 칸에 적는 한마디의 줄들: [[글꼴, 글], …]. 한 줄에 안 들어가면 작은 글자로, 그래도 넓으면 두 줄로 나눈다.
static func card_says(s: String, card_w: int) -> Array:
	var key := "g9" if PixelArt.ink_width("g9", s) <= card_w - 6 else "g7"
	return Array(PixelArt.even_lines(key, s, card_w - 6)).map(func(line: String) -> Array: return [key, line])


## 폭에 맞춰 가운데에 적는다. 안 들어가면 작은 글자로.
static func _fit_mid(img: Image, s: String, color: Color, cx: int, y: int, width: int, key := "g9") -> void:
	if key == "g9" and PixelArt.ink_width(key, s) > width:
		key = "g7"
	_write_mid(img, key, s, color, cx, y)


static func slot_label(sp: Dictionary, slot: String, rec: Dictionary) -> String:
	return String(Texts.get_text("slot_swim")) if slot == "perch" and rec.get("swim", false) else Texts.slot_name(sp, slot)


## 행동을 볼 수 있는 자리 한 줄. 하는 달이 정해져 있으면 달도 적는다. width(칸)를 넘으면 첫 곳만, 그래도 넘으면 달만 적는다.
static func act_where(info: Dictionary, width := 1000) -> String:
	var on: Array = info.get("on", [])
	if not info.get("places", []).is_empty() and not info.get("soil", false):   # 다른 장소에도 있는 횃대는 적지 않는다: 그곳에서는 아무리 봐도 안 나온다
		on = on.slice(0, 1)
	var says := []   # 자세한 것부터
	if info.get("air", false):
		says = [Texts.get_text("slot_air")]
	elif on.is_empty():
		says = [Texts.get_text("slot_anywhere")]
	else:
		var key := "slot_where_in" if on[0] in ["shallow", "bush", "paddy"] else "slot_where"
		says = [Texts.fmt(key, Texts.places(on)), Texts.fmt(key, Texts.places([on[0]]))]
	var months: Array = info.get("months", [])
	if not months.is_empty():
		says = says.map(func(s: String) -> String: return Texts.in_months(months, s)) + [Texts.in_months(months)]
	for s: String in says:
		if PixelArt.ink_width("g7", s) <= width:
			return s
	return says[-1]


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

## 열두 달 막대와 시간대, 만나는 곳. 다 그린 다음 줄의 y를 돌려준다.
static func _when(img: Image, sp: Dictionary, month: int, hour: float, place: String, y: int, at := Vector2i.ZERO) -> int:
	if at == Vector2i.ZERO:
		at = PixelArt.page(img.get_width())
	var x0 := at.x
	var inner := at.y
	var title := String(Texts.get_text("when_title"))
	_write(img, "g9", title, _c("ink"), x0, y)
	var st := Texts.status(sp, month, hour, place)
	var fits := PixelArt.ink_width("g9", title) + 6 + PixelArt.ink_width("g9", st["text"]) <= inner   # 좁은 화면의 '하천 공원에서 볼 수 있어요'는 제목에 닿는다
	var s := PixelArt.text("g9" if fits else "g7", st["text"], _c("ink_soft") if st["soft"] else _c("seal"))
	PixelArt.put_text(img, s, x0 + inner - int(s["w"]), y if fits else y + 1)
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
	y += 9
	var where := name_lines("g9", Texts.found_in(sp), inner)
	for i in where.size():
		_write(img, "g9", where[i], _c("ink_soft"), at.x, y + 9 + i * LINE)
	return y + (18 + (where.size() - 1) * LINE if not where.is_empty() else 0)


## 쉼표로 이은 이름들을 width칸에 맞춰 나눈다. 이름의 가운데에서는 나누지 않는다. 빈 글이면 [].
static func name_lines(key: String, s: String, width: int) -> PackedStringArray:
	var out := PackedStringArray()
	for part in s.split(", ", false):
		if not out.is_empty() and PixelArt.ink_width(key, out[-1] + ", " + part + ",") <= width:
			out[-1] += ", " + part
		else:
			if not out.is_empty():
				out[-1] += ","
			out.append(part)
	return out


# ---- 단서 쪽 ----

## 아직 못 찾은 새: 그림자, 단서, 볼 수 있는 달과 시간대, 앉는 곳. ps: 글을 놓을 쪽들 (PixelArt.pages)
## watch: '???' 줄의 오른쪽 끝에 둘 것. "ready"면 광고 단추, "failed"면 광고를 못 띄운 단추, "after"면 광고를 본 뒤의 한 줄, ""이면 없음.
## peeked: 광고를 보고 색을 미리 봤다. 그림자 대신 제 색으로 그린다. place: 지금 있는 장소
## 결과: img, back, bird(새 그림의 왼쪽 위와 배율), watch("ready"이고 자리가 있을 때만: 단추를 누르는 자리)
static func clue_page(sp: Dictionary, number: int, total: int, W: int, min_h: int, month: int, hour: float, back_to := "back_dex", ps: Array[Vector2i] = [], watch := "", peeked := false, place := "") -> Dictionary:
	var img := Image.create_empty(W, 1200, false, Image.FORMAT_RGBA8)
	img.fill(_c("paper"))
	if ps.is_empty():
		ps = [PixelArt.page(W)]
	var back := band(img, number, total, back_to, ps)
	var x0 := ps[0].x
	var tw := ps[0].y
	var cx := x0 + tw / 2
	var board := Rect2i(x0, 46, tw, 190)
	_box(img, board, _c("paper_lo"), _c("rule"))
	var tex: Texture2D = sp["tex"]["stand"]
	var above := SpeciesDB.feet_row(sp) + 1
	var stand := PixelArt.board_stand(sp, board)
	var k := stand.x
	var line_y := stand.y
	img.fill_rect(PixelArt.board_line(sp, stand, board), _c("crease"))
	var out := {"back": back, "bird": Vector3i(cx - tex.get_width() * k / 2, line_y - above * k, k)}
	PixelArt.put_bird(img, tex, Vector2i(out["bird"].x, out["bird"].y), k, Color.TRANSPARENT if peeked else _c("crease"))
	var y := 248
	var name_w := _write(img, "b11", String(Texts.get_text("unknown")), _c("ink"), x0, y, 2)
	if watch == "after":
		var t := PixelArt.text("g9", Texts.get_text("ad_after"), _c("ink_soft"))
		PixelArt.put_text(img, t, x0 + tw - int(t["w"]), y + 7)
	elif watch != "":
		var b := AdBand.button(tw - name_w - 12, watch == "failed")
		if b != null:
			var r := Rect2i(x0 + tw - b.get_width(), y + 11 - b.get_height() / 2, b.get_width(), b.get_height() - 1)
			img.blend_rect(b, Rect2i(Vector2i.ZERO, b.get_size()), r.position)
			if watch == "ready":
				out["watch"] = r
	y += 30
	for l in PixelArt.wrap_lines("g9", Texts.hint(sp), tw):
		_write(img, "g9", l, _c("ink"), x0, y)
		y += LINE
	y += 4
	for l in PixelArt.wrap_lines("g9", Texts.fmt("perches", Texts.places(sp["perches"])), tw):
		_write(img, "g9", l, _c("ink_soft"), x0, y)
		y += LINE
	y += 4
	if ps.size() > 1:   # 펼치면 오른쪽 쪽에 볼 수 있는 때
		y = maxi(y, _when(img, sp, month, hour, place, 47, ps[1]))
	else:
		_dots(img, x0, y, tw)
		y = _when(img, sp, month, hour, place, y + 10)
	out["img"] = img.get_region(Rect2i(0, 0, W, maxi(min_h, y + 14)))
	return out


# ---- 두 쪽 펼치기 ----

## 두 쪽(PixelArt.dex_page와 photo_page, 폭 p칸씩)을 나란히 놓은 그림. 위 띠는 하나로 잇는다. 자리들은 새 그림에 맞춰 옮긴다.
static func spread(l: Dictionary, r: Dictionary, W: int, p: int, number: int, total: int, back_to: String) -> Dictionary:
	var h := maxi(l["img"].get_height(), r["img"].get_height())
	var img := Image.create_empty(W, h, false, Image.FORMAT_RGBA8)
	img.fill(_c("paper"))
	var off := Vector2i(W / 2 - p, 0)
	img.blit_rect(l["img"], Rect2i(Vector2i.ZERO, l["img"].get_size()), off)
	img.blit_rect(r["img"], Rect2i(Vector2i.ZERO, r["img"].get_size()), Vector2i(W / 2, 0))
	var out := {"img": img, "back": band(img, number, total, back_to, PixelArt.pages(W)), "board": Rect2i(l["board"].position + off, l["board"].size), "stamps": {}, "slots": {}}
	out["done"] = Rect2i(l["done"].position + off, l["done"].size)
	for k: String in l["stamps"]:
		out["stamps"][k] = Rect2i(l["stamps"][k].position + off, l["stamps"][k].size)
	for k: String in r["slots"]:
		var s: Dictionary = r["slots"][k].duplicate()
		for part: String in ["card", "photo"]:
			s[part] = Rect2i(s[part].position + Vector2i(W / 2, 0), s[part].size)
		out["slots"][k] = s
	return out


# ---- 크게 보기 ----

const SWAP_H := 34 - 3        # '이 사진으로 바꾸기' 단추의 자리 (단추 34칸의 위아래 빈 줄은 글과 겹쳐도 된다)

## 찍은 사진 한 장을 크게 보는 종이. 높이는 max_h칸을 넘지 않게 사진을 줄인다.
## 결과: img(그림자 포함), photo(사진 자리), size(그림자 뺀 크기).
## note: 도감 사진이 왜 그대로인지 한 줄 (없으면 ""). swap이면 그 아래에 '이 사진으로 바꾸기' 단추 자리를 비운다(결과의 swap: 단추 위끝 가운데).
## done: 바꾼 뒤다. 종이 크기는 그대로 두고 글만 그 자리 가운데에 놓는다.
static func photo_view(sp: Dictionary, slot: String, rec: Dictionary, W: int, max_h := 9999, note := "", swap := false, done := false) -> Dictionary:
	var w := mini(W - 20, 250)
	var side := w - 2 * 6
	var info: Dictionary = sp.get("act_info", {}).get(slot, {})
	var desc: Variant = info.get("desc", {})
	var words := String(desc.get(Texts.current(), "")) if desc is Dictionary else ""
	if slot == "fly":
		words = String(Texts.get_text("flight_" + String(sp["flight"])))
	elif slot == "perch":
		words = Texts.mark(sp, int(String(rec["date"]).get_slice("-", 1)))   # 찍은 달의 모습
	var lines := PixelArt.wrap_lines("g9", words, side - 4) if words != "" else PackedStringArray()
	var under := 8 + 13 + 13 + (6 + LINE * lines.size() if not lines.is_empty() else 0) + 8 + 9 + 7
	var notes := PixelArt.wrap_lines("g9", note, side - 4) if note != "" else PackedStringArray()
	var ask := 0
	var rows := notes.size()
	if done:   # 좁은 창에서는 바꾸기 전의 글이 한 줄 더 길다
		rows = maxi(rows, PixelArt.wrap_lines("g9", String(Texts.get_text("kept_same")), side - 4).size())
	if note != "":
		ask = 10 + LINE * rows + (SWAP_H if swap else 0)
		if max_h - 6 - under - ask < 120 and not lines.is_empty():   # 낮은 화면(창 나누기, 작은 폰)에서는 설명을 뺀다. 사진 쪽에서 다시 읽을 수 있다
			under -= 6 + LINE * lines.size()
			lines.clear()
	side = clampi(max_h - 6 - under - ask, mini(80, side), side)
	var h := 6 + side + under + ask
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
	var about := _when_taken(rec) + [Shot.lens_name(int(rec["lens"]))]
	while about.size() > 2 and PixelArt.ink_width("g9", " · ".join(about)) > w - 16:   # 좁은 창에서는 시간대, 계절 차례로 뺀다
		about.remove_at(about.size() - 2)
	_write(img, "g9", " · ".join(about), _c("ink_soft"), 8, y)
	if note != "":
		y += 9 + 7
		_dots(img, 8, y, w - 16)
		y += 9 + ((SWAP_H + LINE * (rows - notes.size())) / 2 if done else 0)
		for l in notes:
			_write_mid(img, "g9", l, _c("ink"), w / 2, y)
			y += LINE
	return {"img": img, "photo": photo, "size": Vector2i(w, h), "swap": Vector2i(w / 2, y - 3)}


## 별 셋을 오른쪽 끝 x에 맞춰 놓는다.
static func _put_stars(img: Image, n: int, right: int, y: int) -> void:
	for i in 3:
		PixelArt.put(img, FieldArt.star(i < n), Vector2i(right - 35 + i * 12, y))


## 언제 찍었는지: 날짜(full이면 해까지), 계절, 시간대.
static func _when_taken(rec: Dictionary, full := false) -> Array:
	var out := [Texts.date(rec["date"], full)]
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
## 종이(postcard_paper)를 CARD_PX배로 키우고 사진을 얹는다. 글꼴과 그림 파일은 건드리지 않아서 다른 스레드에서 해도 된다.
static func postcard(paper: Image, photo: Image) -> Image:
	var img := paper.duplicate() as Image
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
	_write(img, "g9", " · ".join(_when_taken(rec, true)), _c("ink_soft"), CARD_EDGE, y)
	var logo := (load("res://assets/splash/name_%s.png" % Texts.current()) as Texture2D).get_image()
	logo.convert(Image.FORMAT_RGBA8)
	PixelArt.put(img, logo, Vector2i(frame.end.x - logo.get_width(), y + 9 - logo.get_height()))
	return img.get_region(Rect2i(0, 0, CARD_W, maxi(CARD_H, y + 9 + CARD_EDGE)))


# ---- 목표 쪽 ----

## 탐조 빙고판, 표지 색, 야장 스티커. 결과: img, next(다음 판 단추 자리, 못 누르면 빈 사각형), prev·later(지난 판과 다음 판으로 넘기는 화살표.
##   지난 판이 없으면 빈 사각형), cells([아홉 칸 자리]), marks({사진이 있는 칸: 사진 자리}), prints({그 칸: 흰 테두리까지의 자리}), covers({표지: 누를 자리}), stickers([스티커 줄 자리])
## sure: 다음 판 단추를 한 번 눌러서, 정말 바꿀지 묻는 중이다. sun: 오늘 해 뜨고 지는 때(TimeOfDay.sun_times). 주면 못 채운 시간 칸이 몇 시인지 적는다.
## ps: 글을 놓는 자리들(PixelArt.pages). 둘이면 왼쪽에 빙고, 오른쪽에 표지 색과 스티커를 놓는다.
## look: 어느 판을 볼지. {"board": Collection.board나 past_boards의 하나, "at": 몇째 판(0부터), "of": 판 수, "photos": [그때 찍은 사진이 있는 칸들],
##   "hint": 지난 판을 다시 보는 법을 적는다}. 안 주면 지금 하는 판만 있는 것으로 그린다.
static func goals_page(c: Collection, W: int, min_h: int, sure := false, sun := Vector2.ZERO, ps: Array[Vector2i] = [], look := {}) -> Dictionary:
	var img := Image.create_empty(W, 1200, false, Image.FORMAT_RGBA8)
	img.fill(_c("paper"))
	if ps.is_empty():
		ps = [Vector2i((W - mini(W, 300)) / 2, mini(W, 300))]
	var inner := ps[0].y
	var x0 := ps[0].x
	var board: Dictionary = look.get("board", c.board())
	var n := int(board["card"])
	var done: Array = board["done"]
	var tasks: Array = board["tasks"]
	var at := int(look.get("at", 0))
	var of := int(look.get("of", 1))
	var past := at < of - 1
	var y := 4
	_write(img, "b11", Texts.fmt("bingo_title", n + 1), _c("ink"), x0, y)
	var later := Rect2i()
	var prev := Rect2i()
	if of > 1:   # 지난 판이 있으면 몇째 판인지와 그 양옆에 넘기는 화살표
		var ct := PixelArt.text("g9", "%d / %d" % [at + 1, of], _c("ink_soft"))
		later = Rect2i(Vector2i(x0 + inner - ARROW.x, y - 3), ARROW)
		prev = Rect2i(later.position - Vector2i(ARROW.x + int(ct["w"]) + 12, 0), ARROW)
		_arrow(img, prev, -1, at > 0)
		_arrow(img, later, 1, past)
		PixelArt.put_text(img, ct, prev.end.x + 6, y + 1)
		y += 2   # 단추가 아래 줄에 닿지 않게
	y += 15
	var subs := PixelArt.wrap_lines("g9", String(Texts.get_text("bingo_sub")), inner)
	if past:   # 지난 판에는 그 판을 채운 날
		subs = PixelArt.wrap_lines("g9", Texts.days(range(9).filter(func(i: int) -> bool: return done[i]).map(func(i: int) -> String: return board["marks"][i].get("date", ""))), inner)
	elif look.get("hint", false):
		subs = PixelArt.wrap_lines("g9", String(Texts.get_text("bingo_past")), inner)
	if sun != Vector2.ZERO and not past:
		for i in 9:
			if tasks[i] in Bingo.TIMES and not done[i]:
				var span := TimeOfDay.phase_span(tasks[i], sun)
				subs.append(Texts.fmt("bingo_when", [Texts.phase(tasks[i]), TimeOfDay.format(span.x), TimeOfDay.format(span.y)]))
	for l in subs:
		_write(img, "g9", l, _c("ink_soft"), x0, y)
		y += 12
	y += 4
	var gap := 5
	var cw := inner / 3
	var cells: Array[Rect2i] = []
	var sheet := Rect2i(x0, y, cw * 3 + 1, CELL_H * 3 + 1)
	for i in 4:   # 누르는 단추로 보이지 않게, 칸을 띄우지 않고 종이에 줄만 긋는다
		img.fill_rect(Rect2i(sheet.position.x + i * cw, sheet.position.y, 1, sheet.size.y), _c("crease"))
		img.fill_rect(Rect2i(sheet.position.x, sheet.position.y + i * CELL_H, sheet.size.x, 1), _c("crease"))
	var marks := {}   # 채운 칸 → 사진 자리
	var prints := {}   # 채운 칸 → 그 흰 테두리까지 (누르면 내려간다)
	var mids: Array[Vector2i] = []   # 채운 줄이 지나는 자리
	for i in 9:
		var r := Rect2i(x0 + (i % 3) * cw + 1, y + (i / 3) * CELL_H + 1, cw - 1, CELL_H - 1)
		cells.append(r)
		if done[i] and i in look.get("photos", []):
			prints[i] = Rect2i(Vector2i(r.get_center().x - PRINT.x / 2, r.position.y + 3), PRINT)
			marks[i] = Rect2i(prints[i].position + Vector2i(3, 3), Vector2i(MARK, MARK))
			mids.append(prints[i].get_center())
			continue
		mids.append(r.get_center())
		if done[i]:
			_ring(img, r.get_center(), cw / 2 - 5, RING_H, i + n * 9)
	for l: Array in Bingo.LINES:   # 채운 줄에는 판 밖까지 줄을 긋는다
		if l.all(func(i: int) -> bool: return done[i]):
			_stroke(img, mids[l[0]], mids[l[2]], sheet.grow(LINE_OUT))
	for i in 9:   # 사진과 글은 줄을 덮는다. 사진 그림은 도감 화면이 얹는다
		var label := ["g9", PixelArt.even_lines("g9", Texts.bingo(tasks[i]), cw - 18)]   # 사진이 없는 칸은 채우면 동그라미를 친다. 그 안에 들어가게
		var mid := cells[i].get_center()
		if prints.has(i):
			var frame: Rect2i = prints[i]
			_box(img, frame, PRINT_WHITE, _c("crease"))
			PixelArt.lip(img, frame)
			_write_mid(img, "g7", Texts.day_tag(board["marks"][i].get("date", "")), _c("ink_soft"), mid.x, frame.end.y - 9)   # 찍은 날. 새를 가리지 않게 사진 아래에
			label = mark_label(Texts.bingo(tasks[i]), cw - 5)
			mid.y = (frame.end.y + cells[i].end.y) / 2
		var ty := mid.y - ((label[1] as PackedStringArray).size() * 12 - 3) / 2
		for l: String in label[1]:
			if done[i]:
				var w := PixelArt.ink_width(label[0], l)
				img.fill_rect(Rect2i(mid.x - w / 2 - 2, ty - 1, w + 4, 12), _c("paper"))
			_write_mid(img, label[0], l, _c("ink"), mid.x, ty)
			ty += 12
	y += 3 * CELL_H + 10
	var next := Rect2i()
	if past:   # 넘어간 판은 더 채울 수 없다
		pass
	elif Bingo.line_count(done) > 0:
		var t := PixelArt.text("g9", String(Texts.get_text("bingo_sure" if sure else "bingo_next")), _c("ink"))
		var w := int(t["w"]) + 24
		next = Rect2i(x0 + inner / 2 - w / 2, y, w, 20)
		PixelArt.tag_frame(img, next)
		PixelArt.lip(img, next)
		PixelArt.put_text(img, t, next.position.x + 12, next.position.y + 5)
		y += 28
	else:
		for l in PixelArt.wrap_lines("g9", String(Texts.get_text("bingo_need")), inner):
			_write_mid(img, "g9", l, _c("ink_soft"), x0 + inner / 2, y)
			y += 12
		y += 8
	var left_end := y
	if ps.size() > 1:   # 오른쪽 쪽으로 넘어간다
		x0 = ps[1].x
		inner = ps[1].y
		y = 4
	else:
		_dots(img, x0, y, inner)
		y += 11
	# 표지 색: 열린 것은 누를 수 있는 이름표, 고른 것은 눌린 채 붉은 밑줄, 아직인 것은 틀 없이 채워야 하는 줄만
	var head := _write(img, "b11", String(Texts.get_text("covers_title")), _c("ink"), x0, y)
	var filled := int(c.bingo["lines"])
	var sub := PixelArt.text("g9", Texts.fmt("bingo_stats", filled) if filled > 0 else String(Texts.get_text("covers_sub")), _c("ink_soft"))
	if head + 10 + int(sub["w"]) <= inner:
		PixelArt.put_text(img, sub, x0 + inner - int(sub["w"]), y + 1)
	else:   # 폴더블 바깥 화면의 영어: 다음 줄에
		y += LINE
		PixelArt.put_text(img, sub, x0, y)
	y += 21
	var covers := {}
	var frames := {}
	var step := inner / Covers.LIST.size()
	var needs := Covers.LIST.map(func(l: Array) -> String: return Texts.fmt("lines", Covers.need(l[0])))
	if not _all_fit("g7", needs, step - 5):   # 줄 수가 서로 붙으면 숫자만
		needs = Covers.LIST.map(func(l: Array) -> String: return str(Covers.need(l[0])))
	var need_key := "g9" if _all_fit("g9", needs, step - 6) else "g7"
	for i in Covers.LIST.size():
		var id: String = Covers.LIST[i][0]
		var open := c.cover_open(id)
		var cx := x0 + step * i + step / 2
		var on := id == c.cover
		var dy := int(on)
		if open:
			var f := Rect2i(cx - step / 2 + 1, y - 5 + dy, step - 2, FieldArt.COVER_SIZE.y + 23)
			if on:
				_box(img, f, _c("paper_lo"), _c("crease"))
				img.fill_rect(Rect2i(f.position.x + 1, f.end.y - 3, f.size.x - 2, 2), _c("seal"))
			else:
				PixelArt.tag_frame(img, f)
				PixelArt.lip(img, f)
				frames[id] = f
		PixelArt.put(img, FieldArt.cover(id, not open), Vector2i(cx - FieldArt.COVER_SIZE.x / 2, y + dy))
		var label := Texts.pick(Texts.COVERS[id]) if open else String(needs[i])
		var key := ("g9" if PixelArt.ink_width("g9", label) <= step - 6 else "g7") if open else need_key
		_write_mid(img, key, label, _c("ink") if open else _c("ink_soft"), cx, y + FieldArt.COVER_SIZE.y + 4 + dy)
		covers[id] = Rect2i(x0 + step * i, y - 5, step, FieldArt.COVER_SIZE.y + 24)
	y += FieldArt.COVER_SIZE.y + 30
	_dots(img, x0, y, inner)
	y += 11
	# 스티커: 붙인 것은 그림, 아직인 것은 옅은 자리와 얼마나 왔는지
	_write(img, "b11", Texts.fmt("stickers_title", "%d / %d" % [c.stickers.size(), Stickers.LIST.size()]), _c("ink"), x0, y)
	y += 18
	var labels := Stickers.LIST.map(func(s: Array) -> String:
		var label := Texts.pick(Texts.STICKERS[s[0]])
		var have := Stickers.count(c, s[1])   # 앞의 쉬운 조건으로 붙은 것에도, 지금 조건을 채울 때까지는 얼마나 왔는지 적는다
		return label if c.stickers.has(s[0]) and have >= Stickers.need(s) else label + "  %d/%d" % [mini(have, Stickers.need(s)), Stickers.need(s)])
	var longest := Stickers.LIST.map(func(s: Array) -> String:   # 별이 늘 때마다 한 줄과 두 줄을 오가지 않게, 수가 가장 길 때로 잰다
		return Texts.pick(Texts.STICKERS[s[0]]) + "  %s/%d" % ["0".repeat(str(Stickers.need(s) - 1).length()), Stickers.need(s)])
	var half := (inner - gap) / 2
	var cols := 2 if _all_fit("g7", longest, half - 20) else 1   # 작은 글자로도 두 줄에 안 들어가면 한 줄로
	var key := "g9" if cols == 1 or _all_fit("g9", longest, half - 20) else "g7"   # 한 목록은 한 크기로
	var rows: Array[Rect2i] = []
	for i in labels.size():
		var r := Rect2i(x0 + (i % cols) * (half + gap), y + (i / cols) * 20, half if cols == 2 else inner, 18)
		var had := c.stickers.has(Stickers.LIST[i][0])
		var pic := FieldArt.sticker(Stickers.LIST[i][0], had)
		PixelArt.put(img, pic, r.position + Vector2i(8, 8) - pic.get_size() / 2)
		_write(img, key, labels[i], _c("ink") if had else _c("ink_soft"), r.position.x + 20, r.position.y + (4 if key == "g9" else 5))
		rows.append(r)
	y = maxi(left_end, y + 20 * ((labels.size() + cols - 1) / cols))
	return {"img": img.get_region(Rect2i(0, 0, W, maxi(min_h, y + 14))), "next": next, "prev": prev, "later": later, "cells": cells, "marks": marks, "prints": prints,
			"covers": covers, "frames": frames, "stickers": rows}


## 빙고 칸의 사진 아래에 적는 목표: [글꼴, 줄들]. 두 줄에 안 들어가면(폴더블 바깥 화면) 작은 글자로 적는다.
static func mark_label(s: String, width: int) -> Array:
	var lines := PixelArt.even_lines("g9", s, width)
	return ["g9", lines] if lines.size() <= 2 else ["g7", PixelArt.even_lines("g7", s, width)]


## 판을 넘기는 화살표 단추 (way: -1 지난 판, 1 다음 판). on이 아니면 더 넘길 판이 없어 옅은 화살표만 있다.
static func _arrow(img: Image, r: Rect2i, way: int, on: bool) -> void:
	if on:
		PixelArt.tag_frame(img, r)
		PixelArt.lip(img, r)
	for k in 9:
		img.fill_rect(Rect2i(r.get_center().x - way * (absi(k - 4) - 2) - int(way < 0), r.position.y + 4 + k, 2, 1), _c("ink" if on else "slot"))


## a에서 b로 가던 줄이 box의 끝에 닿는 자리.
static func _to_edge(a: Vector2i, b: Vector2i, box: Rect2i) -> Vector2:
	var d := Vector2(b - a)
	var k := INF
	for i in 2:
		if d[i] != 0.0:
			k = minf(k, (float(box.end[i] if d[i] > 0.0 else box.position[i]) - b[i]) / d[i])
	return Vector2(b) + d * k


static func _all_fit(key: String, labels: Array, width: int) -> bool:
	return labels.all(func(l: String) -> bool: return PixelArt.ink_width(key, l) <= width)


## 색연필로 친 동그라미: 두께 2칸, 칸마다 조금씩 다르게 어긋난 타원.
static func _ring(img: Image, c: Vector2i, rx: float, ry: float, seed_n: int) -> void:
	var tilt := (float((seed_n * 37) % 11) - 5.0) * 0.03
	var col := Color(_c("seal"), 0.85)
	var steps := 180
	for i in steps + 14:   # 끝이 조금 겹치게
		var a := TAU * i / steps + seed_n
		var grow := 1.0 + 0.05 * float(i) / steps
		var p := Vector2(cos(a) * rx * grow, sin(a) * ry * grow).rotated(tilt) + Vector2(c)
		img.fill_rect(Rect2i(Vector2i(p.round()), Vector2i(2, 2)), col)


## 빙고 칸 a에서 b를 지나 box의 끝까지 긋는 색연필 줄.
static func _stroke(img: Image, a: Vector2i, b: Vector2i, box: Rect2i) -> void:
	var from := _to_edge(b, a, box)
	var to := _to_edge(a, b, box)
	var n := int(maxf(absf(to.x - from.x), absf(to.y - from.y)))
	for i in n + 1:
		var p := from.lerp(to, float(i) / n)
		var at := Vector2i(p.round())
		if Rect2i(Vector2i.ZERO, img.get_size() - Vector2i(2, 2)).has_point(at):
			img.fill_rect(Rect2i(at, Vector2i(2, 2)), Color(_c("seal"), 0.85))

