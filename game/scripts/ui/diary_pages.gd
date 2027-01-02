class_name DiaryPages
extends DexPages
## 도감의 '일지' 탭에 그리는 것: 한 달의 머리(달 이름, 지난달과 다음 달로 넘기는 화살표, 본 새의 수)와 그 아래의 날들. 그리는 도구는 DexPages의 것이다.
## 날마다 그림이 따로다. 한 달을 한 장으로 그리면 새를 많이 만난 달을 펼칠 때 멈칫한다. 도감 화면(dex_ui.gd)이 이어 놓는다.

const TOP := 4                     # 쪽의 첫 줄
const FACE := 26                   # 새 얼굴 한 칸
const FACE_STEP := Vector2i(30, 30)
const CHIP_W := 34                 # 얼굴 줄 앞의 시간대 표시
const FACES_X := CHIP_W + 4
const RING := 12.8                 # 그날 새로 찾은 새에 치는 동그라미의 반지름: 얼굴 칸의 둘레 한 칸 안에 들어서 나란히 쳐도 서로 닿지 않는다
const SPARE := 4                   # 하루 그림의 오른쪽에 남기는 칸: 끝 칸에 친 동그라미가 잘리지 않게


## 적은 날들(Collection.diary_days, 앞날부터)을 달마다 묶는다. 결과: [{"month": "2027-01", "days": [새 날부터]}, …] 앞달부터.
## 이 판에 없는 새는 뺀다.
static func months(list: Array, db: SpeciesDB) -> Array:
	var out := []
	var known := func(id: String) -> bool: return db.by_id.has(id)
	for d: Dictionary in list:
		var met := {}
		for p: String in d["met"]:
			var ids: Array = d["met"][p].filter(known)
			if not ids.is_empty():
				met[p] = ids
		if met.is_empty():
			continue
		var m: String = d["date"].left(7)
		if out.is_empty() or out[-1]["month"] != m:
			out.append({"month": m, "days": []})
		out[-1]["days"].push_front({"date": d["date"], "met": met, "new": d["new"].filter(known),
				"acts": d["acts"].filter(func(a: Array) -> bool: return known.call(a[0]))})
	return out


## 그 시간대들에 만난 종들. 같은 새는 한 번만 친다.
static func _kinds(days: Array) -> Array:
	var out := {}
	for d: Dictionary in days:
		for ids: Array in d["met"].values():
			for id: String in ids:
				out[id] = true
	return out.keys()


## 한 달의 머리. month: "2027-01", days: 그달의 날들, at: 몇째 달인지(0부터), of: 모두 몇 달인지, W: 그림의 폭, p: 글을 놓는 자리 (PixelArt.pages).
## 날이 하나도 없으면 일지에 무엇이 적히는지 알려 준다. 결과: img, prev·later(지난달과 다음 달로 넘기는 화살표. 넘길 달이 없으면 빈 사각형). 그림의 끝 줄에서 첫 날이 시작한다.
static func head(month: String, days: Array, at: int, of: int, W: int, p: Vector2i) -> Dictionary:
	var says := PixelArt.wrap_lines("g9", String(Texts.get_text("diary_empty")), p.y)
	if not days.is_empty():
		var found := 0
		for d: Dictionary in days:
			found += d["new"].size()
		var many := _kinds(days).size()
		says = [Texts.fmt("diary_sum", [many, found]) if found > 0 else Texts.fmt("diary_sum_known", many)]
	var y := TOP + 15 + (2 if of > 1 else 0)   # 화살표가 아래 줄에 닿지 않게
	var img := Image.create_empty(W, y + says.size() * LINE + 2, false, Image.FORMAT_RGBA8)
	img.fill(_c("paper"))
	for i in says.size():
		_write(img, "g9", says[i], _c("ink_soft"), p.x, y + i * LINE)
	if of < 2:
		_write(img, "b11", Texts.diary_month(month), _c("ink"), p.x, TOP)
		return {"img": img, "prev": Rect2i(), "later": Rect2i()}
	var room: int = range(1, of + 1).map(func(n: int) -> int: return PixelArt.ink_width("g9", "%d / %d" % [n, of])).max()   # 달을 넘겨도 화살표는 그 자리다
	var later := Rect2i(Vector2i(p.x + p.y - ARROW.x, TOP - 3), ARROW)
	var prev := Rect2i(later.position - Vector2i(ARROW.x + room + 12, 0), ARROW)
	var title := Texts.diary_month(month)
	_write(img, "b11", title if p.x + PixelArt.ink_width("b11", title) + GAP <= prev.position.x else Texts.diary_month(month, true), _c("ink"), p.x, TOP)
	_arrow(img, prev, -1, at > 0)
	_arrow(img, later, 1, at < of - 1)
	_write_mid(img, "g9", "%d / %d" % [at + 1, of], _c("ink_soft"), (prev.end.x + later.position.x) / 2, TOP + 1)
	return {"img": img, "prev": prev, "later": later}


## 한 달의 날들을 쪽에 놓는다. ps: 글을 놓는 자리들. 둘이면 앞의 절반(홀수면 하나 더)이 왼쪽이다. y: 왼쪽 첫 날이 시작하는 줄.
## 결과는 날마다 하나씩: r(쪽에 놓는 자리), nth(며칠), line(위의 점선. 없으면 -1), title·many(날짜와 본 새의 수), y(그 줄), chips([[시간대, 줄], …]),
##   faces([[자리, 종], …]), rings(동그라미를 칠 얼굴의 자리들), says([[글, 줄], …]). r 말고는 그 날 그림 안의 자리다
static func lay(days: Array, db: SpeciesDB, ps: Array[Vector2i], y: int) -> Array:
	var out := []
	var half := days.size() if ps.size() == 1 else ceili(days.size() / 2.0)
	var short := 0   # 영어 날짜를 줄이는 정도. 한 날이라도 본 새의 수에 닿으면 다 줄인다
	while short < 2 and days.any(func(d: Dictionary) -> bool: return PixelArt.ink_width("b11", Texts.diary_day(d["date"], short)) + GAP + PixelArt.ink_width("g9", _many(d)) > ps[0].y):
		short += 1
	for i in days.size():
		var p := ps[int(i >= half)]
		var one := _lay_day(days[i], db, p.y, Vector2i(0, 9) if i == 0 else Vector2i(-1, 0) if i == half else Vector2i(3, 12), short)
		if i == half:
			y = TOP
		one["r"] = Rect2i(p.x, y, p.y + SPARE, one["h"])
		out.append(one)
		y += one["h"]
	return out


## 그날 본 새의 수: '8종'
static func _many(day: Dictionary) -> String:
	return Texts.fmt("diary_kinds", _kinds([day]).size())


## 하루를 놓는다. inner: 쪽의 폭, lead: 점선의 줄과 날짜의 줄, short: 영어 날짜를 줄이는 정도(Texts.diary_day).
static func _lay_day(day: Dictionary, db: SpeciesDB, inner: int, lead: Vector2i, short: int) -> Dictionary:
	var y := lead.y + 17
	var chips := []
	var faces := []
	var rings := {}   # 새로 찾은 새 → 그 새의 첫 칸
	var cols := (inner - FACES_X - FACE) / FACE_STEP.x + 1
	for p: String in PHASES:
		var ids: Array = day["met"].get(p, [])
		if ids.is_empty():
			continue
		chips.append([p, y])
		for i in ids.size():
			var r := Rect2i(Vector2i(FACES_X, y) + Vector2i(i % cols, i / cols) * FACE_STEP, Vector2i(FACE, FACE))
			faces.append([r, ids[i]])
			if ids[i] in day["new"] and not rings.has(ids[i]):
				rings[ids[i]] = r
		y += (ids.size() + cols - 1) / cols * FACE_STEP.y + 1
	y += 2
	var lines := PackedStringArray()
	var names: Array = day["new"].map(func(id: String) -> String: return Texts.name(db.by_id[id]))
	if not names.is_empty():
		for l in name_lines("g9", Texts.fmt("diary_bird" if names.size() == 1 else "diary_birds", ", ".join(names)), inner):
			lines.append_array(PixelArt.wrap_lines("g9", l, inner))   # 이름 하나가 한 줄보다 길 때만 나뉜다
	var acts: Array = day["acts"].map(func(a: Array) -> String: return Texts.diary_act(db.by_id[a[0]], a[1])).filter(func(s: String) -> bool: return s != "")
	if not acts.is_empty():
		lines.append_array(PixelArt.wrap_lines("g9", Texts.fmt("new_act" if acts.size() == 1 else "diary_acts", ", ".join(acts)), inner))
	var says := []
	for l in lines:
		says.append([l, y])
		y += LINE
	return {"h": y, "nth": int(day["date"].right(2)), "line": lead.x, "y": lead.y, "title": Texts.diary_day(day["date"], short), "many": _many(day), "chips": chips, "faces": faces, "rings": rings.values(), "says": says}


## 하루의 그림. one: lay의 하나, month: 그달(1~12). 새 얼굴은 그달의 모습이다.
static func day(one: Dictionary, db: SpeciesDB, month: int) -> Image:
	var size: Vector2i = one["r"].size
	var inner := size.x - SPARE
	var img := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	img.fill(_c("paper"))
	if one["line"] >= 0:
		_dots(img, 0, one["line"], inner)
	_write(img, "b11", one["title"], _c("ink"), 0, one["y"])
	_write(img, "g9", one["many"], _c("ink_soft"), inner - PixelArt.ink_width("g9", one["many"]), one["y"] + 1)
	for c: Array in one["chips"]:
		var r := Rect2i(0, c[1], CHIP_W, FACE)
		_box(img, r, _c("tag"), _c("crease"))
		HereSheet.strip(img, "sky_" + c[0], Rect2i(r.position + Vector2i.ONE, Vector2i(CHIP_W - 2, 14)))
		img.fill_rect(Rect2i(1, r.position.y + 15, CHIP_W - 2, 1), _c("crease"))
		_write_mid(img, "g7", Texts.phase(c[0]), _c("ink"), CHIP_W / 2, r.position.y + 17)
	for f: Array in one["faces"]:
		_box(img, f[0], _c("paper_lo"), _c("crease"))
		PixelArt.lip(img, f[0])
		PixelArt.put(img, HereSheet.portrait(SpeciesDB.stand_in(db.by_id[f[1]], month), FACE - 2), f[0].position + Vector2i.ONE)
	for i in one["rings"].size():
		_ring(img, one["rings"][i].get_center() - Vector2i.ONE, RING, RING, one["nth"] * 3 + i)
	for s: Array in one["says"]:
		_write(img, "g9", s[0], _c("ink"), 0, s[1])
	return img
