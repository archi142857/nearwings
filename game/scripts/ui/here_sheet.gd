class_name HereSheet
extends RefCounted
## 가방 위의 땅에 놓인 '지금 오는 새' 종이와 공원 이름표의 그림 (띄우고 누르기를 받는 것은 here_list.gd, here_label.gd).
## 그 장소에 그 달 그 시간대에 올 수 있는 새를 모두(Here.birds) 찾은 새는 색으로, 못 찾은 새는 그림자로 보인다. 이름은 적지 않는다.
## 한 장에 다 들어가지 않으면 여러 장으로 나눈다. 새 칸 마지막 줄의 끝이 넘기는 단추고, 남은 장과 넘긴 장이 종이 밑으로 조금씩 비어져 나온다(pile).
## 갈 수 있는 장소가 둘 이상이면 시간대 단추 위에 장소 단추가 있고, 지금 있는 곳이 아닌 장소를 고르면 그 단추가 그곳으로 가는 단추로 바뀐다.
## PixelArt처럼 UI 칸(1칸 = 1화소) Image로 그린다. 상태가 없는 함수만 둔다 (단위 시험 대상).
## 그림: assets/ui/field/sky_<때>.png (128×16, 가운데를 잘라 쓴다), mark_<때나 계절>.png (디자인 원본 '1228 지금 오는 새·빙고판'),
## place_<장소>_<계절>.png (160×16, 역시 가운데를 잘라 쓴다. 디자인 원본 '1230 장소 단추 계절·통나무').

const EDGE := 11         # 화면 옆에서 종이까지. 가방보다 조금 좁다
const PAD := 6           # 종이 테두리에서 내용까지
const MAX_W := 300       # 종이의 폭은 도감 쪽보다 넓지 않다 (옆으로 나눈 모양은 빼고)
const CELL_MAX := 32     # 새 한 칸
const CELL_OK := 24      # 이보다 작게 하지 않는다. 다 못 들어가면 장을 나눈다
const ROW_COST := 5      # 새 칸의 줄이 하나 느는 것을 칸이 이만큼 작아지는 것과 같게 친다
const LEAST := [18, 18, 12, 12, 12]   # 여러 장으로 나눌 때 SHAPES의 묶음마다 한 장에 새가 이만큼은 있어야 한다. 그림은 새를 더 보이려고 빼도, 글은 웬만하면 지킨다
const KNOBS := 3         # 여러 장이면 마지막 줄의 끝 세 칸은 새가 아니라 넘기는 단추다: ‹ 1/2 ›
const LEAF := Vector2i(3, 1)   # 밑에 깔린 장이 한 장마다 비어져 나오는 만큼
const LEAVES := 2        # 한쪽에 이만큼까지만 비어져 나온다
const SKY_H := 16        # 시간대 단추의 하늘 그림, 장소 단추의 풍경 그림
const LEFT_W := 214      # 옆으로 나눈 모양의 왼쪽 (제목, 표시 풀이, 시간대 단추)
const SPLIT := 10        # 그 왼쪽과 새 칸 사이
const FADE := 0.35       # 고르지 않은 시간대의 하늘을 흐리는 정도
const STEP := 4          # 장소 단추와 시간대 단추 사이
const DOT := 4           # 그림이 없을 때 딱지 대신 찍는 점의 자리
const TAB_WAYS := [["g9", "go", true], ["g7", "go", true], ["g7", "go", false], ["g7", "name", true], ["g7", "name", false],
		["g9", "short", true], ["g7", "short", true], ["g7", "short", false]]   # 단추 줄에 글을 적는 법 (_tabs)
const SHADOW := Vector2i(2, 3)
const SHADE := 0.28      # 그 그림자의 진하기

## 화면이 좁거나 낮으면 앞 묶음부터, 들어가는 모양을 쓴다(fit). 한 묶음은 빠진 것이 같다. sky: 시간대 단추의 하늘 그림, view: 장소 단추의 풍경 그림, sub: 제목 아래 줄,
## key: 표시 풀이의 글꼴(빈 글이면 적지 않는다), split: 새 칸을 오른쪽에 둔다(가로로 긴 화면).
const SHAPES := [
	[{"sky": true, "view": true, "sub": true, "key": "g9", "split": false},
	{"sky": true, "view": true, "sub": true, "key": "g7", "split": false},
	{"sky": true, "view": true, "sub": true, "key": "g9", "split": true}],
	[{"sky": false, "view": true, "sub": true, "key": "g9", "split": false},
	{"sky": false, "view": true, "sub": true, "key": "g7", "split": false},
	{"sky": false, "view": true, "sub": true, "key": "g9", "split": true}],
	[{"sky": false, "view": false, "sub": true, "key": "g9", "split": false},
	{"sky": false, "view": false, "sub": true, "key": "g7", "split": false},
	{"sky": false, "view": false, "sub": true, "key": "g9", "split": true},
	{"sky": false, "view": false, "sub": true, "key": "g7", "split": true}],
	[{"sky": false, "view": false, "sub": false, "key": "g7", "split": true},
	{"sky": false, "view": false, "sub": false, "key": "g7", "split": false}],
	[{"sky": false, "view": false, "sub": false, "key": "", "split": true},
	{"sky": false, "view": false, "sub": false, "key": "", "split": false}],
]


static func _c(name: String) -> Color:
	return PixelArt.COL[name]


# ---- 자리 ----

## 종이의 모양을 화면에 맞춘다 (칸): {"cols" 한 줄에 놓는 새, "side" 새 한 칸, "lines" 한 장에 놓는 가장 많은 줄 수, "shape" SHAPES의 하나, "rows" 표시 풀이의 줄 수,
## "left" 가운데가 아니라 왼쪽에 붙인다, "places" 고를 장소들}. 한 줄도 둘 데가 없으면 {}.
## 장소와 시간대를 바꿔 봐도 단추와 칸이 그대로이게 모든 장소의 네 시간대가 다 들어가는 모양을 고른다.
## list·month: Here.birds와 같다. view: 화면 크기, top: 노치 아래 첫 줄, bottom: 종이의 아래끝, gear: 톱니 이름표가 보이는 자리.
static func fit(list: Array, month: int, view: Vector2i, top: int, bottom: int, gear: Rect2i, places := [Places.HOME]) -> Dictionary:
	var most := 1
	var legends := []
	var line := 0   # 제목 아래 줄의 폭
	for place: String in places:
		for p: String in Here.PHASES:
			var birds := Here.birds(list, month, p, place)
			most = maxi(most, birds.size())
			legends.append(_legend(birds, month, p))
			line = maxi(line, PixelArt.ink_width("g7", Texts.here_line(place, month, p, Vector2(20.0, 20.0))))
	var words := {"sub": line}   # 글이 들어갈 폭: 제목 아래 줄과, 글꼴마다 표시 풀이를 한 줄이나 두 줄에 적을 때
	for key: String in ["g9", "g7"]:
		words[key] = [1, 2].map(func(rows: int) -> int: return legends.map(func(l: Array) -> int: return _legend_need(l, key, rows)).max())
	var free := gear.position.x - 5   # 톱니의 왼쪽으로 비켜난 오른쪽 끝
	var beside := bottom - top - 5
	var under := Vector2i(view.x - 2 * EDGE, bottom - gear.end.y - 3)   # 톱니 아래
	var out := LEAF.x * LEAVES   # 여러 장이면 톱니 옆에서는 밑에 깔린 장이 나올 만큼을 비워 둔다. 톱니 아래에서는 화면 옆의 틈에 들어간다
	for i in SHAPES.size():
		var shapes: Array = SHAPES[i]
		for shape: Dictionary in shapes:
			for area: Vector2i in [under, Vector2i(2 * free - view.x, beside)]:   # 가운데
				var f := _try(shape, words, most, 0, area, places)
				if not f.is_empty():
					return f
		for shape: Dictionary in shapes:   # 가운데에 못 두면 톱니를 피해 왼쪽에 붙인다
			var f := _try(shape, words, most, 0, Vector2i(free - EDGE, beside), places)
			if not f.is_empty():
				return f.merged({"left": true}, true)
		var best := {}   # 한 장에 다 들어가지 않으면 그림과 글을 빼기 전에 장을 나눈다. 장 수가 가장 적은 모양을 쓴다
		for shape: Dictionary in shapes:
			for area: Vector2i in [under, Vector2i(2 * (free - out) - view.x, beside), Vector2i(free - out - EDGE, beside)]:
				var f := _try(shape, words, most, LEAST[i], area, places)
				if not f.is_empty() and (best.is_empty() or pages(most, f) < pages(most, best)):
					best = f.merged({"left": area.x == free - out - EDGE}, true)
		if not best.is_empty():
			return best
	# 화면을 나눈 창처럼 아주 작은 곳: 들어가는 만큼씩 넘겨 본다. 한 줄도 안 들어가면 시간대 단추를 뺀다(장소를 고르는 데는 여기뿐이다)
	var cols := (mini(free - out - EDGE, MAX_W) - 2 * PAD + 1) / (CELL_OK + 1)
	var bare: Dictionary = SHAPES[-1][-1]
	for tiny: Dictionary in [bare] + ([bare.merged({"times": false})] if places.size() > 1 else []):
		var lines := (beside - _head(tiny) - _foot(tiny, 0) - _place_row(tiny, places)) / (CELL_OK + 3)
		if cols >= 4 and lines >= 1:
			return {"cols": cols, "side": CELL_OK, "lines": lines, "shape": tiny, "rows": 0, "left": true, "places": places}
	return {}


## 이 모양이 area(폭, 높이)에 들어가면 fit의 결과, 아니면 {}. part: 여러 장으로 나눌 때 한 장에 있어야 하는 새의 수. 0이면 나누지 않는다.
static func _try(shape: Dictionary, words: Dictionary, most: int, part: int, area: Vector2i, places: Array) -> Dictionary:
	for rows: int in ([1, 2] if shape["key"] != "" else [0]):
		var around := _head(shape) + _foot(shape, rows) + _place_row(shape, places)
		var room := Vector2i(mini(area.x, MAX_W) - 2 * PAD, area.y - around)
		if shape["split"]:
			room = Vector2i(mini(area.x - 2 * PAD - LEFT_W - SPLIT, MAX_W), area.y - 14 if area.y >= around else 0)
		var least := 4 * CELL_OK   # 글이 들어갈 폭
		if rows > 0:
			least = maxi(least, words[shape["key"]][rows - 1])
		if shape["sub"]:
			least = maxi(least, words["sub"])
		if shape["split"]:
			if least > LEFT_W:
				continue
			least = 0
		var cells := fit_cells(most, room.x, room.y, least) if part == 0 else fit_pages(most, room.x, room.y, least, part)
		if not cells.is_empty():
			return cells.merged({"shape": shape, "rows": rows, "left": false, "places": places})
	return {}


## w×h칸에 새 n마리를 한 장으로 놓는 법: {"cols", "side", "lines"}. 칸이 클수록 좋지만, 한 줄이 늘 때마다 ROW_COST칸만큼 손해로 친다.
## 한 줄의 폭은 least 이상이다. 칸이 CELL_OK보다 작아지면 {}.
static func fit_cells(n: int, w: int, h: int, least := 0) -> Dictionary:
	var best := {}
	var top_score := -999
	for cols in range(1, n + 1):
		var lines := ceili(float(n) / cols)
		var side := mini(mini(CELL_MAX, (w + 1) / cols - 1), h / lines - 3)   # 칸마다 아래에 그림자 한 줄과 사이 두 줄
		if side >= CELL_OK and cols * (side + 1) - 1 >= least and side - ROW_COST * lines >= top_score:
			top_score = side - ROW_COST * lines
			best = {"cols": cols, "side": side, "lines": lines}
	return best


## 여러 장으로 놓는 법. 장 수가 적은 것, 칸이 큰 것, 한 장에 많이 드는 것 차례로 좋다. 한 장에 part마리도 안 들어가면 {}.
static func fit_pages(n: int, w: int, h: int, least: int, part: int) -> Dictionary:
	var best := {}
	var top_score := []
	for cols in range(KNOBS + 1, (w + 1) / (CELL_OK + 1) + 1):
		for lines in range(1, h / (CELL_OK + 3) + 1):
			var look := {"cols": cols, "side": mini(mini(CELL_MAX, (w + 1) / cols - 1), h / lines - 3), "lines": lines}
			var score := [-pages(n, look), look["side"], per_page(n, look)]
			if score[2] >= part and cols * (int(look["side"]) + 1) - 1 >= least and (best.is_empty() or score > top_score):
				top_score = score
				best = look
	return best


## 새가 n마리면 몇 장인지.
static func pages(n: int, look: Dictionary) -> int:
	return ceili(float(maxi(1, n)) / per_page(n, look))


## 새가 n마리일 때 한 장에 드는 수. 여러 장이면 끝의 몇 칸을 넘기는 단추에 내준다.
static func per_page(n: int, look: Dictionary) -> int:
	var cells: int = look["cols"] * look["lines"]
	return cells if n <= cells else cells - _knobs(look)


## 넘기는 단추가 차지하는 칸. 몇 칸 안 되는 작은 창에서는 몇째 장인지를 적지 않는다.
static func _knobs(look: Dictionary) -> int:
	return KNOBS if look["cols"] * look["lines"] >= 8 else 2


## 종이의 왼쪽 위 (칸). 아래끝은 늘 bottom이라, 시간대를 바꿔 종이의 길이가 달라져도 단추는 그 자리에 있다.
static func spot(size: Vector2i, look: Dictionary, view: Vector2i, bottom: int) -> Vector2i:
	return Vector2i(EDGE if look["left"] else (view.x - size.x) / 2, bottom - size.y)


## 종이 위끝에서 새들까지: 제목과 그 아래 줄.
static func _head(shape: Dictionary) -> int:
	return 37 if shape["sub"] else 26


## 새들에서 종이 아래끝까지: 표시 풀이 rows줄과 시간대 단추.
static func _foot(shape: Dictionary, rows: int) -> int:
	return (14 * rows + 3 if rows > 0 else 0) + (_tab_h(shape["sky"]) if shape.get("times", true) else 0) + 6


static func _tab_h(sky: bool) -> int:
	return 17 + (SKY_H + 1 if sky else 0)


## 장소 단추의 줄. 갈 곳이 하나뿐이면 없다.
static func _place_row(shape: Dictionary, places: Array) -> int:
	return 0 if places.size() < 2 else _tab_h(shape["view"]) + (STEP if shape.get("times", true) else 0)


# ---- 종이 ----

## 종이 그림. place: 보고 있는 장소, c: 도감 기록, now: 지금 시간대, sun: TimeOfDay.sun_times, look: fit의 결과, here: 지금 있는 장소(""이면 place), page: 몇째 장(0부터).
## 결과: img, paper(종이의 자리), list([새] 모든 장의 것), page, pages(장 수), first(이 장의 첫 새가 list의 몇째인지), birds([이 장에 있는 새의 칸]),
## knobs([앞 장, 다음 장 단추]. 한 장뿐이면 [], 더 넘길 장이 없는 쪽은 빈 사각형), phases([단추 자리], Here.PHASES 차례. 자리가 없으면 []), places([단추 자리], look["places"] 차례).
## 장을 넘겨도 종이의 크기와 단추 자리는 그대로다. 땅의 그림자는 pile이 그린다.
static func sheet(place: String, list: Array, c: Collection, month: int, phase: String, now: String, sun: Vector2, look: Dictionary, here := "", page := 0) -> Dictionary:
	var birds := Here.birds(list, month, phase, place)
	var away := here != "" and here != place
	var shape: Dictionary = look["shape"]
	var cols: int = look["cols"]
	var side: int = look["side"]
	var many := pages(birds.size(), look)
	var per := per_page(birds.size(), look)
	page = clampi(page, 0, many - 1)
	var part := birds.slice(page * per, (page + 1) * per)
	var grid := cols * (side + 1) - 1
	var left: int = LEFT_W if shape["split"] else grid
	var legend := _legend(birds, month, phase) if shape["key"] != "" else []
	var foot := _foot(shape, _legend_rows(legend, left, shape["key"])) + _place_row(shape, look["places"])
	var at := Vector2i(PAD, _head(shape))
	var size := Vector2i(grid + 2 * PAD, at.y + (int(look["lines"]) if many > 1 else ceili(float(birds.size()) / cols)) * (side + 3) + foot)
	if shape["split"]:   # 장소와 시간대를 바꿔도 종이의 크기가 그대로다
		at = Vector2i(PAD + LEFT_W + SPLIT, 10)
		size = Vector2i(at.x + grid + PAD, maxi(at.y + int(look["lines"]) * (side + 3) + 4,
				_head(shape) + _foot(shape, look["rows"]) + _place_row(shape, look["places"])))
	# 위를 뜯어 쓰는 수첩 한 장
	var img := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	_leaf(img, Rect2i(Vector2i.ZERO, size))
	var holes := (size.x - 14) / 12
	for i in holes + 1:
		img.fill_rect(Rect2i((size.x - holes * 12 - 3) / 2 + i * 12, 3, 3, 3), _c("paper").lerp(_c("ink"), 0.55))
	if shape["split"]:
		img.fill_rect(Rect2i(at.x - SPLIT / 2 - 1, 10, 1, size.y - 16), _c("rule"))
	# 제목, 찾은 수, 장소와 시각
	var title := PixelArt.text("b11", String(Texts.get_text("here_now")) if phase == now and not away else Texts.pick(Texts.HERE_AT[phase]), _c("ink"))
	PixelArt.put_text(img, title, PAD, 10)
	var found := birds.filter(func(b: Dictionary) -> bool: return c.is_found(b["sp"]["id"])).size()
	var count := PixelArt.text("g9", "%d / %d" % [found, birds.size()], _c("ink_soft"))
	if int(title["w"]) + 4 + int(count["w"]) <= left:
		PixelArt.put_text(img, count, PAD + left - int(count["w"]), 11)
	if shape["sub"]:
		var line := Texts.here_line(place, month, phase, TimeOfDay.phase_span(phase, sun))
		PixelArt.put_text(img, PixelArt.text("g9" if PixelArt.ink_width("g9", line) <= left else "g7", line, _c("ink_soft")), PAD, 23)
	var rects := _birds(img, part, c, month, phase, at, look)
	var knobs: Array[Rect2i] = []
	if many > 1:
		knobs = _turners(img, at, look, page, many)
	var y := size.y - foot
	if not legend.is_empty():
		var on_leaf := _legend(part, month, phase)
		_write_legend(img, on_leaf, shape["key"], y, left)
		y += 14 * _legend_rows(legend, left, shape["key"]) + 3
	var place_rects: Array[Rect2i] = []
	if look["places"].size() > 1:
		var in_each: Array = look["places"].map(func(p: String) -> int: return Here.birds(list, month, phase, p).size())
		place_rects = _places(img, Vector2i(PAD, y), left, look["places"], in_each, place, here if away else place, shape["view"], month)
		y += _place_row(shape, look["places"])
	var counts := Here.PHASES.map(func(p: String) -> int: return Here.birds(list, month, p, place).size())
	return {"img": img, "paper": Rect2i(Vector2i.ZERO, size), "birds": rects, "list": birds.map(func(b: Dictionary) -> Dictionary: return b["sp"]),
			"page": page, "pages": many, "first": page * per, "knobs": knobs,
			"places": place_rects, "phases": _phases(img, Vector2i(PAD, y), left, counts, phase, now, shape["sky"]) if shape.get("times", true) else []}


## 빈 종이 한 장.
static func _leaf(img: Image, r: Rect2i) -> void:
	img.fill_rect(r, _c("crease"))
	img.fill_rect(r.grow(-1), _c("paper"))


## 종이 밑의 것: 땅의 그림자와, 여러 장이면 밑에 깔린 장들. 남은 장은 오른쪽으로, 넘긴 장은 왼쪽으로 LEAF만큼씩 비어져 나온다.
## size: 종이의 크기. 결과: {"img", "at" 종이의 왼쪽 위에서 잰 그림의 왼쪽 위}.
static func pile(size: Vector2i, page := 0, many := 1) -> Dictionary:
	var before := mini(page, LEAVES)
	var after := mini(many - 1 - page, LEAVES)
	var o := Vector2i(LEAF.x * before, 0)
	var under: Array[Rect2i] = []   # 아래에 있는 것부터
	for i in range(LEAVES, 0, -1):
		if i <= after:
			under.append(Rect2i(o + LEAF * i, size))
		if i <= before:
			under.append(Rect2i(o + Vector2i(-LEAF.x, LEAF.y) * i, size))
	var img := Image.create_empty(o.x + size.x + LEAF.x * after + SHADOW.x, size.y + LEAF.y * maxi(before, after) + SHADOW.y, false, Image.FORMAT_RGBA8)
	for r: Rect2i in under + ([Rect2i(o, size)] as Array[Rect2i]):
		img.fill_rect(Rect2i(r.position + SHADOW, r.size), Color(_c("ink"), SHADE))
	for r in under:
		_leaf(img, r)
	if not under.is_empty():   # 맨 위의 장이 아랫장에 드리운 그림자
		for strip: Rect2i in [Rect2i(o.x + size.x, SHADOW.y, SHADOW.x, size.y), Rect2i(o.x + SHADOW.x, size.y, size.x - SHADOW.x, SHADOW.y)]:
			for y in range(strip.position.y, mini(strip.end.y, img.get_height())):
				for x in range(strip.position.x, mini(strip.end.x, img.get_width())):
					var c := img.get_pixel(x, y)
					if c.a == 1.0:
						img.set_pixel(x, y, c.lerp(_c("ink"), SHADE))
	return {"img": img, "at": -o}


## 넘어가는 장이 오른쪽에 드리운 그림자의 한 줄.
static func cast() -> Image:
	var img := Image.create_empty(SHADOW.x, 1, false, Image.FORMAT_RGBA8)
	img.fill(Color(_c("ink"), SHADE))
	return img


## 새 칸들. 찾은 새는 색으로, 나머지는 그림자로(광고로 색만 본 새도 아직 못 찾은 새다).
static func _birds(img: Image, birds: Array, c: Collection, month: int, phase: String, at: Vector2i, look: Dictionary) -> Array[Rect2i]:
	var rects: Array[Rect2i] = []
	for i in birds.size():
		var sp: Dictionary = birds[i]["sp"]
		var r := _cell(at, look, i)
		img.fill_rect(r, _c("crease"))
		img.fill_rect(r.grow(-1), _c("paper_lo"))
		PixelArt.lip(img, r)
		PixelArt.put(img, portrait(sp["tex"]["stand"], r.size.x - 2, not c.is_found(sp["id"])), r.position + Vector2i.ONE)
		rects.append(r)
	for i in birds.size():   # 표시는 옆 칸 위로 조금 넘어가서, 새를 다 그린 뒤에 붙인다
		if birds[i]["mark"] != "":
			var m := _mark(birds[i]["mark"], month, phase)
			PixelArt.put(img, m, Vector2i(rects[i].end.x - m.get_width() + 2, rects[i].position.y - 3))
	return rects


## 한 장의 i번째 칸.
static func _cell(at: Vector2i, look: Dictionary, i: int) -> Rect2i:
	var side: int = look["side"]
	return Rect2i(at + Vector2i(i % int(look["cols"]) * (side + 1), i / int(look["cols"]) * (side + 3)), Vector2i(side, side))


## 넘기는 단추: 새 칸 마지막 줄의 끝에 앞 장, 몇째 장인지, 다음 장. 어느 장에서나 그 자리다.
static func _turners(img: Image, at: Vector2i, look: Dictionary, page: int, many: int) -> Array[Rect2i]:
	var last: int = look["cols"] * look["lines"] - 1
	var out: Array[Rect2i] = []
	for way: int in [-1, 1]:
		var r := _cell(at, look, last if way > 0 else last - _knobs(look) + 1)
		var on := page + way >= 0 and page + way < many
		if on:
			PixelArt.tag_frame(img, r)
			PixelArt.lip(img, r)
		for k in 11:
			img.fill_rect(Rect2i(r.get_center().x - way * (absi(k - 5) - 2) - int(way < 0), r.get_center().y - 6 + k, 3, 1), _c("ink" if on else "slot"))
		out.append(r if on else Rect2i())
	if _knobs(look) == KNOBS:
		var mid := _cell(at, look, last - 1)
		var says := "%d / %d" % [page + 1, many]
		if PixelArt.ink_width("g9", says) > mid.size.x - 6:   # 단추와 세 칸은 떨어지게: 붙여 적고, 그래도 넓으면(열 장부터) 작은 글꼴로
			says = says.replace(" ", "")
		var t := PixelArt.text("g9" if PixelArt.ink_width("g9", says) <= mid.size.x - 6 else "g7", says, _c("ink_soft"))
		PixelArt.put_text(img, t, mid.position.x + (mid.size.x - int(t["w"])) / 2, mid.get_center().y - 5)
	return out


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
	for p: String in Places.open() if Places.open().size() > 1 else []:
		out.append(_view(p, month))
	for p: String in Here.PHASES:
		out.append("sky_" + p)
		if p != "day":
			out.append("mark_" + p)
	return out


## 장소 단추에 넣는 그곳의 그 달 풍경.
static func _view(place: String, month: int) -> String:
	return "place_%s_%s" % [place, Seasons.of_month(month)]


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


## 풀이를 rows줄 안에 적으려면 필요한 폭.
static func _legend_need(legend: Array, key: String, rows: int) -> int:
	if legend.is_empty():
		return 0
	var each := legend.map(func(l: Array) -> int: return _legend_w(l, key))
	return each[0] + 5 + each[1] if legend.size() > rows else each.max()


static func _legend_rows(legend: Array, inner: int, key: String) -> int:
	if key == "":
		return 0
	return 1 if _in_a_row(legend, inner, key) else legend.size()


## 표시 풀이를 적는다. 한 줄에 둘이면 양쪽 끝에 맞춘다.
static func _write_legend(img: Image, legend: Array, key: String, y: int, inner: int) -> void:
	var one := _in_a_row(legend, inner, key)
	for i in legend.size():
		var m: Image = legend[i][0]
		var x := PAD + (inner - _legend_w(legend[1], key) if one and i == 1 else 0)
		PixelArt.put(img, m, Vector2i(x, y + (13 - m.get_height()) / 2))
		PixelArt.put_text(img, PixelArt.text(key, legend[i][1], _c("ink_soft")), x + m.get_width() + 2, y + (2 if key == "g9" else 3))
		if not one or i == 1:
			y += 14


# ---- 장소 단추, 시간대 단추 ----

## 장소 단추들: 그곳의 풍경, 이름, 보고 있는 때에 그곳에 올 수 있는 종 수. 지금 있는 곳에는 붉은 딱지 '여기'.
## 다른 장소를 고르면 그 단추가 '산과 숲으로 가기'로 바뀐다.
static func _places(img: Image, at: Vector2i, w: int, places: Array, counts: Array, chosen: String, here: String, view: bool, month: int) -> Array[Rect2i]:
	return _tabs(img, at, w, range(places.size()).map(func(i: int) -> Dictionary:
		var p: String = places[i]
		return {"pic": _view(p, month), "name": Texts.pick(Texts.PLACES[p]), "short": Texts.pick(Texts.PLACES_SHORT[p]), "n": counts[i], "on": p == chosen,
				"flag": String(Texts.get_text("here")) if p == here else "", "go": Texts.pick(Texts.GO_TO[p]) if p != here else ""}), view)


## 시간대 단추 넷: 그때의 하늘, 이름, 그때 올 수 있는 종 수. 지금 때에는 붉은 딱지 '지금'.
static func _phases(img: Image, at: Vector2i, w: int, counts: Array, chosen: String, now: String, sky: bool) -> Array[Rect2i]:
	return _tabs(img, at, w, range(4).map(func(i: int) -> Dictionary:
		var p: String = Here.PHASES[i]
		return {"pic": "sky_" + p, "name": Texts.phase(p), "n": counts[i], "on": p == chosen, "flag": String(Texts.get_text("now")) if p == now else "", "go": ""}), sky)


## 단추들을 at부터 폭 w칸에 나란히 놓는다. pic: 그림을 넣는다. 그림이 없으면 딱지는 점이 된다. 고른 것은 한 칸 눌린 채 붉은 밑줄이다.
## tabs의 "go"는 그 단추를 골랐을 때 이름 대신 적는 말이다. 한 번 더 누를 수 있으니 눌려 있지 않고, 이름 줄이 붉고 꺾쇠가 붙는다.
## 글이 다 안 들어가면 TAB_WAYS의 앞에서부터 들어가는 것을 쓴다: 작은 글자로, 종 수를 빼고, 종 수를 두고 '산과 숲으로 가기'를 '산과 숲'으로 줄이고, 둘 다 하고, 이름까지 줄이고(종 수를 두고, 빼고).
static func _tabs(img: Image, at: Vector2i, w: int, tabs: Array, pic: bool) -> Array[Rect2i]:
	var h := _tab_h(pic)
	var key := "g9"
	var on_go := "go"   # 다른 장소를 골랐을 때 적는 것
	var name := "name"
	var counted := true
	var names := []   # 단추마다 글이 차지하는 폭. 고르거나 종 수가 달라져도 단추가 나뉘는 자리는 그대로이게, 가장 길 때로 잰다 (두 자리 수는 44가 가장 넓다)
	for way: Array in TAB_WAYS:
		key = way[0]
		on_go = way[1]
		name = "short" if on_go == "short" and tabs[0].has("short") else "name"
		counted = way[2]
		names = tabs.map(func(t: Dictionary) -> int: return maxi(_name_w(way[0], t[name], "44" if way[2] else "") + (DOT if t["flag"] != "" and not pic else 0),
				_go_w(way[0], t[way[1]]) if t["go"] != "" else 0))
		if names.max() <= (w - 1) / tabs.size() - 3 or key == "g7" and names.reduce(func(a: int, b: int) -> int: return a + b) <= w - 1 - 4 * tabs.size():
			break
	var cuts := _cuts(names, w)
	var rects: Array[Rect2i] = []
	for i in tabs.size():
		var t: Dictionary = tabs[i]
		var on: bool = t["on"]
		var go: bool = on and t["go"] != ""
		var r := Rect2i(at.x + cuts[i], at.y, cuts[i + 1] - cuts[i] + 1, h)
		rects.append(r)
		var o := _tab(img, r, on, go)
		var flag := PixelArt.text("g7", t["flag"], _c("tag"))
		var flag_w := int(flag["w"]) + 4 if t["flag"] != "" else 0
		if pic:
			_strip(img, t["pic"], Rect2i(o + Vector2i.ONE, Vector2i(r.size.x - 2, SKY_H)), 0.0 if on else FADE, flag_w)
			img.fill_rect(Rect2i(o + Vector2i(1, 1 + SKY_H), Vector2i(r.size.x - 2, 1)), _c("crease"))
		if flag_w > 0 and pic:
			img.fill_rect(Rect2i(o + Vector2i.ONE, Vector2i(flag_w, 10)), _c("seal"))
			PixelArt.put_text(img, flag, o.x + 3, o.y + 2)
		elif flag_w > 0:
			img.fill_rect(Rect2i(o + Vector2i(2, 2), Vector2i(3, 3)), _c("seal"))
		var says: String = t[on_go if go else name]
		var num := str(t["n"]) if counted and not go else ""
		var wide := _go_w(key, says) if go else _name_w(key, says, num)
		var x: int = o.x + (r.size.x - wide) / 2
		var y := o.y + h - (13 if key == "g9" else 12)
		if flag_w > 0 and not pic:
			x = maxi(x, o.x + DOT + 2)
		PixelArt.put_text(img, PixelArt.text(key, says, _c("paper") if go else _c("ink")), x, y)
		if go:
			for k in 7:
				img.fill_rect(Rect2i(x + wide - 2 - absi(k - 3), y + int(key == "g9") + k, 2, 1), _c("paper"))
		elif num != "":
			var n := PixelArt.text(key, num, _c("ink") if on else _c("ink_soft"))
			PixelArt.put_text(img, n, x + wide - int(n["w"]), y)
	return rects


## 단추에 적는 글의 폭: 이름과 종 수, 꺾쇠까지 '산과 숲으로 가기'.
static func _name_w(key: String, name: String, num: String) -> int:
	return PixelArt.ink_width(key, name) + (4 + PixelArt.ink_width(key, num) if num != "" else 0)


static func _go_w(key: String, says: String) -> int:
	return PixelArt.ink_width(key, says) + 9


## 단추 하나의 바탕. 고른 것(on)은 한 칸 눌린 채 붉은 밑줄, 다른 장소로 가는 단추(go)는 붉은 바탕이다. 글과 그림을 놓을 왼쪽 위를 돌려준다.
static func _tab(img: Image, r: Rect2i, on: bool, go := false) -> Vector2i:
	var o := r.position + Vector2i(0, int(on and not go))
	img.fill_rect(Rect2i(o, r.size), _c("crease"))
	img.fill_rect(Rect2i(o + Vector2i.ONE, r.size - Vector2i(2, 2)), _c("seal") if go else _c("paper_lo") if on else _c("tag"))
	if on and not go:
		img.fill_rect(Rect2i(o.x + 1, o.y + r.size.y - 3, r.size.x - 2, 2), _c("seal"))
	else:
		img.fill_rect(Rect2i(o.x + 1, o.y + r.size.y - 2, r.size.x - 2, 1), _c("seal").lerp(_c("ink"), 0.35) if go else _c("tag_lo"))
		PixelArt.lip(img, r)
	return o


## 단추들이 나뉘는 자리 (단추보다 하나 많다). 폭이 같으면 글이 안 들어가는 좁은 종이에서는 글마다 옆에 세 칸씩 두고, 남은 폭은 가장 좁은 단추부터 넓힌다.
static func _cuts(names: Array, w: int) -> Array[int]:
	var n := names.size()
	var out: Array[int] = [0]
	if names.max() <= (w - 1) / n - 3:
		for i in n:
			out.append(roundi((i + 1) * (w - 1) / float(n)))
		return out
	var left: int = w - 1 - names.reduce(func(a: int, b: int) -> int: return a + b)
	var side := mini(6, left / n)
	var wide := names.map(func(k: int) -> int: return k + side)
	for i in left - side * n:
		wide[wide.find(wide.min())] += 1
	for i in n:
		out.append(out[i] + int(wide[i]))
	return out


## 하늘이나 장소의 그림을 r에 그린다. fade: 이름표 색으로 흐리는 정도. keep: 왼쪽에서 이만큼은 딱지가 가리니 가운데 것을 비켜 놓는다.
static func _strip(img: Image, name: String, r: Rect2i, fade := 0.0, keep := 0) -> void:
	var src := FieldArt.file(name)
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
	_strip(img, "sky_" + phase, Rect2i(2, 2, size.x - 4, SKY_H))
	img.fill_rect(Rect2i(2, 2 + SKY_H, size.x - 4, 1), _c("crease"))
	PixelArt.put_text(img, small, (size.x - int(small["w"])) / 2, SKY_H + 7)
	PixelArt.put_text(img, big, (size.x - int(big["w"])) / 2, SKY_H + 20)
	return img
