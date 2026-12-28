class_name HereSheet
extends RefCounted
## 가방 위의 땅에 놓인 '지금 오는 새' 종이와 공원 이름표의 그림 (띄우고 누르기를 받는 것은 here_list.gd, here_label.gd).
## 그 장소에 그 달 그 시간대에 올 수 있는 새를 모두(Here.birds) 찾은 새는 색으로, 못 찾은 새는 그림자로 보인다. 이름은 적지 않는다.
## PixelArt처럼 UI 칸(1칸 = 1화소) Image로 그린다. 상태가 없는 함수만 둔다 (단위 시험 대상).
## 그림: assets/ui/field/sky_<때>.png (128×16, 가운데를 잘라 쓴다), mark_<때나 계절>.png (디자인 원본 '1228 지금 오는 새·빙고판').

const EDGE := 11         # 화면 옆에서 종이까지. 가방보다 조금 좁다
const PAD := 6           # 종이 테두리에서 내용까지
const MAX_W := 300       # 종이의 폭은 도감 쪽보다 넓지 않다 (옆으로 나눈 모양은 빼고)
const CELL_MAX := 32     # 새 한 칸. 폰에서는 28~32
const CELL_OK := 24      # 이보다 작게 해야 하면 먼저 다른 것(하늘 그림, 제목 아래 줄)을 뺀다
const CELL_MIN := 20
const ROW_COST := 5      # 새 칸의 줄이 하나 느는 것을 칸이 이만큼 작아지는 것과 같게 친다
const SKY_H := 16        # 시간대 단추의 하늘 그림
const LEFT_W := 214      # 옆으로 나눈 모양의 왼쪽 (제목, 표시 풀이, 시간대 단추)
const SPLIT := 10        # 그 왼쪽과 새 칸 사이
const FADE := 0.35       # 고르지 않은 시간대의 하늘을 흐리는 정도
const SHADOW := Vector2i(2, 3)

## 화면이 좁거나 낮으면 앞에서부터, 들어가는 첫 모양을 쓴다. sky: 단추의 하늘 그림, sub: 제목 아래 줄,
## key: 표시 풀이의 글꼴(빈 글이면 적지 않는다), split: 새 칸을 오른쪽에 둔다(가로로 긴 화면).
const SHAPES := [
	{"sky": true, "sub": true, "key": "g9", "split": false},
	{"sky": true, "sub": true, "key": "g7", "split": false},
	{"sky": true, "sub": true, "key": "g9", "split": true},
	{"sky": false, "sub": true, "key": "g9", "split": false},
	{"sky": false, "sub": true, "key": "g7", "split": false},
	{"sky": false, "sub": true, "key": "g9", "split": true},
	{"sky": false, "sub": false, "key": "g7", "split": false},
	{"sky": false, "sub": false, "key": "", "split": false},
]


static func _c(name: String) -> Color:
	return PixelArt.COL[name]


# ---- 자리 ----

## 종이의 모양을 화면에 맞춘다 (칸): {"cols" 한 줄에 놓는 새, "side" 새 한 칸, "shape" SHAPES의 하나, "rows" 표시 풀이의 줄 수,
## "most" 새가 가장 많은 때의 수, "cap" 보일 수 있는 칸 수, "left" 가운데가 아니라 왼쪽에 붙인다}. 한 줄도 둘 데가 없으면 {}.
## 시간대를 바꿔 봐도 단추와 칸이 그대로이게 네 시간대가 다 들어가는 모양을 고른다.
## list·month: Here.birds와 같다. view: 화면 크기, top: 노치 아래 첫 줄, bottom: 종이의 아래끝, gear: 톱니 이름표가 보이는 자리.
static func fit(list: Array, month: int, view: Vector2i, top: int, bottom: int, gear: Rect2i) -> Dictionary:
	var most := 1
	var legends := []
	for p: String in Here.PHASES:
		var birds := Here.birds(list, month, p)
		most = maxi(most, birds.size())
		legends.append(_legend(birds, month, p))
	var free := gear.position.x - 5   # 톱니의 왼쪽으로 비켜난 오른쪽 끝
	var beside := bottom - top - 5
	var middle := [Vector2i(view.x - 2 * EDGE, bottom - gear.end.y - 3), Vector2i(2 * free - view.x, beside)]   # 가운데: 톱니 아래, 톱니 옆
	for least: int in [CELL_OK, CELL_MIN]:
		for shape: Dictionary in SHAPES:
			for area: Vector2i in middle:
				var f := _try(shape, legends, most, area, least)
				if not f.is_empty():
					return f
		for shape: Dictionary in SHAPES:   # 가운데에 못 두면 톱니를 피해 왼쪽에 붙인다
			var f := _try(shape, legends, most, Vector2i(free - EDGE, beside), least)
			if not f.is_empty():
				return f.merged({"left": true}, true)
	# 화면을 나눈 창처럼 아주 작은 곳: 들어가는 만큼 놓고 마지막 칸에 남은 수를 적는다
	var tiny: Dictionary = SHAPES[-1]
	var cols := (mini(free - EDGE, MAX_W) - 2 * PAD + 1) / (CELL_OK + 1)
	var rows := (beside - _head(tiny) - _foot(tiny, 0)) / (CELL_OK + 3)
	if cols < 4 or rows < 1:
		return {}
	return {"cols": cols, "side": CELL_OK, "shape": tiny, "rows": 0, "most": most, "cap": cols * rows, "left": true}


## 이 모양이 area(폭, 높이)에 들어가면 fit의 결과, 아니면 {}.
static func _try(shape: Dictionary, legends: Array, most: int, area: Vector2i, least: int) -> Dictionary:
	for rows: int in ([1, 2] if shape["key"] != "" else [0]):
		var around := _head(shape) + _foot(shape, rows)
		var cells := {}
		var wide := LEFT_W
		if shape["split"]:
			if area.y >= around:
				cells = fit_cells(most, mini(area.x - 2 * PAD - LEFT_W - SPLIT, MAX_W), area.y - 14, least)
		else:
			cells = fit_cells(most, mini(area.x, MAX_W) - 2 * PAD, area.y - around, least)
			wide = int(cells.get("cols", 0)) * (int(cells.get("side", 0)) + 1) - 1
		if not cells.is_empty() and wide >= 4 * CELL_OK and legends.all(func(l: Array) -> bool: return _legend_rows(l, wide, shape["key"]) <= rows):
			return cells.merged({"shape": shape, "rows": rows, "most": most, "cap": most, "left": false})
	return {}


## w×h칸에 새 n마리를 놓는 법: {"cols", "side"}. 칸이 클수록 좋지만, 한 줄이 늘 때마다 ROW_COST칸만큼 손해로 친다. least보다 작아지면 {}.
static func fit_cells(n: int, w: int, h: int, least: int) -> Dictionary:
	var best := {}
	var top_score := -999
	for cols in range(1, n + 1):
		var rows := ceili(float(n) / cols)
		var side := mini(mini(CELL_MAX, (w + 1) / cols - 1), h / rows - 3)   # 칸마다 아래에 그림자 한 줄과 사이 두 줄
		if side >= least and side - ROW_COST * rows >= top_score:
			top_score = side - ROW_COST * rows
			best = {"cols": cols, "side": side}
	return best


## 종이의 왼쪽 위 (칸). 아래끝은 늘 bottom이라, 시간대를 바꿔 종이의 길이가 달라져도 단추는 그 자리에 있다.
static func spot(size: Vector2i, look: Dictionary, view: Vector2i, bottom: int) -> Vector2i:
	return Vector2i(EDGE if look["left"] else (view.x - size.x) / 2, bottom - size.y)


## 종이 위끝에서 새들까지: 제목과 그 아래 줄.
static func _head(shape: Dictionary) -> int:
	return 37 if shape["sub"] else 26


## 새들에서 종이 아래끝까지: 표시 풀이 rows줄과 시간대 단추.
static func _foot(shape: Dictionary, rows: int) -> int:
	return (14 * rows + 3 if rows > 0 else 0) + _tab_h(shape["sky"]) + 6


static func _tab_h(sky: bool) -> int:
	return 17 + (SKY_H + 1 if sky else 0)


# ---- 종이 ----

## 종이 그림. c: 도감 기록, now: 지금 시간대, sun: TimeOfDay.sun_times, look: fit의 결과.
## 결과: img, paper(그림자를 뺀 자리), list([새]), birds([그 새의 칸]), phases([단추 자리], Here.PHASES 차례). 새가 cap보다 많으면 birds가 list보다 짧다.
static func sheet(place: String, list: Array, c: Collection, month: int, phase: String, now: String, sun: Vector2, look: Dictionary) -> Dictionary:
	var birds := Here.birds(list, month, phase)
	var shape: Dictionary = look["shape"]
	var cols: int = look["cols"]
	var side: int = look["side"]
	var grid := cols * (side + 1) - 1
	var left: int = LEFT_W if shape["split"] else grid
	var legend := _legend(birds, month, phase) if shape["key"] != "" else []
	var foot := _foot(shape, _legend_rows(legend, left, shape["key"]))
	var at := Vector2i(PAD, _head(shape))
	var size := Vector2i(grid + 2 * PAD, at.y + ceili(float(mini(birds.size(), look["cap"])) / cols) * (side + 3) + foot)
	if shape["split"]:   # 시간대를 바꿔도 종이의 크기가 그대로다
		at = Vector2i(PAD + LEFT_W + SPLIT, 10)
		size = Vector2i(at.x + grid + PAD, maxi(at.y + ceili(float(look["most"]) / cols) * (side + 3) + 4, _head(shape) + _foot(shape, look["rows"])))
	# 위를 뜯어 쓰는 수첩 한 장
	var img := Image.create_empty(size.x + SHADOW.x, size.y + SHADOW.y, false, Image.FORMAT_RGBA8)
	img.fill_rect(Rect2i(SHADOW, size), Color(_c("ink"), 0.28))
	img.fill_rect(Rect2i(Vector2i.ZERO, size), _c("crease"))
	img.fill_rect(Rect2i(Vector2i.ONE, size - Vector2i(2, 2)), _c("paper"))
	var holes := (size.x - 14) / 12
	for i in holes + 1:
		img.fill_rect(Rect2i((size.x - holes * 12 - 3) / 2 + i * 12, 3, 3, 3), _c("paper").lerp(_c("ink"), 0.55))
	if shape["split"]:
		img.fill_rect(Rect2i(at.x - SPLIT / 2 - 1, 10, 1, size.y - 16), _c("rule"))
	# 제목, 찾은 수, 장소와 시각
	PixelArt.put_text(img, PixelArt.text("b11", String(Texts.get_text("here_now")) if phase == now else Texts.pick(Texts.HERE_AT[phase]), _c("ink")), PAD, 10)
	var found := birds.filter(func(b: Dictionary) -> bool: return c.is_found(b["sp"]["id"])).size()
	var count := PixelArt.text("g9", "%d / %d" % [found, birds.size()], _c("ink_soft"))
	PixelArt.put_text(img, count, PAD + left - int(count["w"]), 11)
	if shape["sub"]:
		var line := Texts.here_line(place, month, phase, TimeOfDay.phase_span(phase, sun))
		PixelArt.put_text(img, PixelArt.text("g9" if PixelArt.ink_width("g9", line) <= left else "g7", line, _c("ink_soft")), PAD, 23)
	var rects := _birds(img, birds, c, month, phase, at, look)
	var y := size.y - foot
	if not legend.is_empty():
		y = _write_legend(img, legend, shape["key"], y, left)
	var counts := Here.PHASES.map(func(p: String) -> int: return Here.birds(list, month, p).size())
	return {"img": img, "paper": Rect2i(Vector2i.ZERO, size), "birds": rects, "list": birds.map(func(b: Dictionary) -> Dictionary: return b["sp"]),
			"phases": _phases(img, Vector2i(PAD, y), left, counts, phase, now, shape["sky"])}


## 새 칸들. 찾은 새와 광고로 미리 본 새는 색으로, 나머지는 그림자로. cap보다 많으면 마지막 칸에 남은 수를 적는다 (그 칸은 누를 수 없다).
static func _birds(img: Image, birds: Array, c: Collection, month: int, phase: String, at: Vector2i, look: Dictionary) -> Array[Rect2i]:
	var cols: int = look["cols"]
	var side: int = look["side"]
	var shown: int = birds.size() if birds.size() <= int(look["cap"]) else int(look["cap"]) - 1
	var rects: Array[Rect2i] = []
	for i in shown:
		var sp: Dictionary = birds[i]["sp"]
		var r := Rect2i(at + Vector2i(i % cols * (side + 1), i / cols * (side + 3)), Vector2i(side, side))
		img.fill_rect(r, _c("crease"))
		img.fill_rect(r.grow(-1), _c("paper_lo"))
		PixelArt.lip(img, r)
		PixelArt.put(img, portrait(sp["tex"]["stand"], side - 2, not (c.is_found(sp["id"]) or c.has_peeked(sp["id"]))), r.position + Vector2i.ONE)
		rects.append(r)
	for i in shown:   # 표시는 옆 칸 위로 조금 넘어가서, 새를 다 그린 뒤에 붙인다
		if birds[i]["mark"] != "":
			var m := _mark(birds[i]["mark"], month, phase)
			PixelArt.put(img, m, Vector2i(rects[i].end.x - m.get_width() + 2, rects[i].position.y - 3))
	if shown < birds.size():
		var t := PixelArt.text("g9", "+%d" % (birds.size() - shown), _c("ink_soft"))
		PixelArt.put_text(img, t, at.x + shown % cols * (side + 1) + (side - int(t["w"])) / 2, at.y + shown / cols * (side + 3) + side / 2 - 4)
	return rects


## 새 그림에서 한 변 side칸에 들어가는 부분. 작은 새는 발을 아래에 맞춰 가운데에 두고, 큰 새는 부리와 머리 쪽을 남긴다. shade면 그림자로.
static func portrait(tex: Texture2D, side: int, shade := false) -> Image:
	var src := SpeciesDB.picture(tex)
	var used := Rect2i(SpeciesDB.used_rect(tex))
	var x := (side - used.size.x) / 2 if used.size.x <= side - 2 else 2
	var y := 3
	if used.size.y <= side - 6:
		y = side - 4 - used.size.y
	elif used.size.y <= side - 2:
		y = mini(3, side - 1 - used.size.y)
	var out := Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	out.blit_rect(src, used, Vector2i(x, y))
	if shade:
		for yy in side:
			for xx in side:
				if out.get_pixel(xx, yy).a > 0.0:
					out.set_pixel(xx, yy, _c("crease"))
	return out


## 표시의 그림: '때'는 그 시간대, '달'은 그 계절.
static func _mark(mark: String, month: int, phase: String) -> Image:
	return FieldArt.file("mark_" + (phase if mark == "phase" else Seasons.of_month(month)))


## 그 달의 종이와 이름표를 그리는 그림들의 이름 (FieldArt.file).
static func files(month: int) -> Array[String]:
	var out: Array[String] = ["mark_" + Seasons.of_month(month)]
	for p: String in Here.PHASES:
		out.append("sky_" + p)
		if p != "day":
			out.append("mark_" + p)
	return out


## 표시 풀이: [[그림, 글]]. 종이에 붙은 표시만 적는다.
static func _legend(birds: Array, month: int, phase: String) -> Array:
	var out := []
	for m: String in ["phase", "month"]:
		if birds.any(func(b: Dictionary) -> bool: return b["mark"] == m):
			out.append([_mark(m, month, phase), Texts.here_mark(m, month, phase)])
	return out


static func _legend_w(item: Array, key: String) -> int:
	return (item[0] as Image).get_width() + 2 + PixelArt.ink_width(key, item[1])


## 풀이 둘이 한 줄에 나란히 들어가는지.
static func _in_a_row(legend: Array, inner: int, key: String) -> bool:
	return legend.size() == 2 and _legend_w(legend[0], key) + 5 + _legend_w(legend[1], key) <= inner


static func _legend_rows(legend: Array, inner: int, key: String) -> int:
	if key == "":
		return 0
	return 1 if _in_a_row(legend, inner, key) else legend.size()


## 표시 풀이를 적는다. 한 줄에 둘이면 양쪽 끝에 맞춘다. 다음 줄의 y를 돌려준다.
static func _write_legend(img: Image, legend: Array, key: String, y: int, inner: int) -> int:
	var one := _in_a_row(legend, inner, key)
	for i in legend.size():
		var m: Image = legend[i][0]
		var x := PAD + (inner - _legend_w(legend[1], key) if one and i == 1 else 0)
		PixelArt.put(img, m, Vector2i(x, y + (13 - m.get_height()) / 2))
		PixelArt.put_text(img, PixelArt.text(key, legend[i][1], _c("ink_soft")), x + m.get_width() + 2, y + (2 if key == "g9" else 3))
		if not one or i == 1:
			y += 14
	return y + 3


# ---- 시간대 단추 ----

## 단추 넷을 at부터 폭 w칸에 놓는다: 하늘 그림, 이름, 그때 올 수 있는 종 수. 고른 것은 한 칸 눌린 채 붉은 밑줄,
## 지금 때에는 붉은 딱지 '지금' (하늘 그림이 없으면 점).
static func _phases(img: Image, at: Vector2i, w: int, counts: Array, chosen: String, now: String, sky: bool) -> Array[Rect2i]:
	var h := _tab_h(sky)
	var names := []
	var key := "g9"
	for font: String in ["g9", "g7"]:   # 좁은 종이에서는 작은 글자로
		key = font
		names = range(4).map(func(i: int) -> int: return PixelArt.ink_width(font, Texts.phase(Here.PHASES[i])) + 4 + PixelArt.ink_width(font, str(counts[i])))
		if names.max() <= (w - 1) / 4 - 3:
			break
	var cuts := _cuts(names, w)
	var flag := PixelArt.text("g7", String(Texts.get_text("now")), _c("tag"))
	var rects: Array[Rect2i] = []
	for i in 4:
		var p: String = Here.PHASES[i]
		var on := p == chosen
		var r := Rect2i(at.x + cuts[i], at.y, cuts[i + 1] - cuts[i] + 1, h)
		rects.append(r)
		var o := r.position + Vector2i(0, int(on))
		img.fill_rect(Rect2i(o, r.size), _c("crease"))
		img.fill_rect(Rect2i(o + Vector2i.ONE, r.size - Vector2i(2, 2)), _c("paper_lo") if on else _c("tag"))
		if sky:
			_sky(img, p, Rect2i(o + Vector2i.ONE, Vector2i(r.size.x - 2, SKY_H)), 0.0 if on else FADE, int(flag["w"]) + 4 if p == now else 0)
			img.fill_rect(Rect2i(o + Vector2i(1, 1 + SKY_H), Vector2i(r.size.x - 2, 1)), _c("crease"))
		if on:
			img.fill_rect(Rect2i(o.x + 1, o.y + h - 3, r.size.x - 2, 2), _c("seal"))
		else:
			img.fill_rect(Rect2i(o.x + 1, o.y + h - 2, r.size.x - 2, 1), _c("tag_lo"))
			PixelArt.lip(img, r)
		var x: int = o.x + (r.size.x - int(names[i])) / 2
		var y := o.y + h - (13 if key == "g9" else 12)
		PixelArt.put_text(img, PixelArt.text(key, Texts.phase(p), _c("ink")), x, y)
		var n := PixelArt.text(key, str(counts[i]), _c("ink") if on else _c("ink_soft"))
		PixelArt.put_text(img, n, x + int(names[i]) - int(n["w"]), y)
		if p == now and sky:
			img.fill_rect(Rect2i(o + Vector2i.ONE, Vector2i(int(flag["w"]) + 4, 10)), _c("seal"))
			PixelArt.put_text(img, flag, o.x + 3, o.y + 2)
		elif p == now:
			img.fill_rect(Rect2i(o + Vector2i(2, 2), Vector2i(3, 3)), _c("seal"))
	return rects


## 단추가 나뉘는 자리 다섯. 폭이 같으면 글이 안 들어가는 좁은 종이에서는 글 길이에 맞춰 나눈다.
static func _cuts(names: Array, w: int) -> Array[int]:
	var out: Array[int] = [0]
	var even: bool = names.max() <= (w - 1) / 4 - 3
	var total: int = names.reduce(func(a: int, b: int) -> int: return a + b)
	var sum := 0
	for i in 4:
		sum += int(names[i])
		out.append(roundi((i + 1) * (w - 1) / 4.0) if even else sum + (i + 1) * (w - 1 - total) / 4)
	out[4] = w - 1
	return out


## 하늘 그림을 r에 그린다. fade: 이름표 색으로 흐리는 정도. keep: 왼쪽에서 이만큼은 딱지가 가리니 해나 달을 비켜 놓는다.
static func _sky(img: Image, phase: String, r: Rect2i, fade := 0.0, keep := 0) -> void:
	var src := FieldArt.file("sky_" + phase)
	var win := src.get_region(Rect2i((src.get_width() - r.size.x) / 2 - maxi(0, keep + 8 - r.size.x / 2), 0, r.size.x, r.size.y))
	if fade > 0.0:
		for y in win.get_height():
			for x in win.get_width():
				win.set_pixel(x, y, win.get_pixel(x, y).lerp(_c("tag"), fade))
	img.blit_rect(win, Rect2i(Vector2i.ZERO, win.get_size()), r.position)


# ---- 공원 이름표 ----

## 그때의 하늘, 장소(작은 줄)와 '12월 해 질 녘'(큰 줄), 가운데 맞춤.
static func label(place: String, month: int, phase: String) -> Image:
	var small := PixelArt.text("g9", Texts.pick(Texts.PLACES[place]), _c("ink_soft"))
	var big := PixelArt.text("b11", Texts.month_phase(month, phase), _c("ink"))
	var size := Vector2i(maxi(96, maxi(int(small["w"]), int(big["w"])) + 2 * 11), SKY_H + 38)
	var img := Image.create_empty(size.x, size.y + 1, false, Image.FORMAT_RGBA8)
	img.fill_rect(Rect2i(1, size.y, size.x - 2, 1), Color(_c("ink"), 0.28))
	PixelArt.tag_frame(img, Rect2i(Vector2i.ZERO, size))
	_sky(img, phase, Rect2i(2, 2, size.x - 4, SKY_H))
	img.fill_rect(Rect2i(2, 2 + SKY_H, size.x - 4, 1), _c("crease"))
	PixelArt.put_text(img, small, (size.x - int(small["w"])) / 2, SKY_H + 7)
	PixelArt.put_text(img, big, (size.x - int(big["w"])) / 2, SKY_H + 20)
	return img
