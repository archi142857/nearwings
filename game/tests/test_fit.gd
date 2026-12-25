extends "res://tests/test_case.gd"
## 글이 종이나 칸 밖으로 나가거나 서로 겹치지 않는지. 모든 새 × 모습 × 한국어·영어 × 화면 폭으로 인화지, 도감의 쪽, 엽서, 목표 쪽을 그려 본다.
## 화면 캡처에는 안 나오는 드문 글(네 모습을 다 모았을 때, 백 번째 사진, 다 채운 빙고판)까지 본다.

const WIDTHS := [226, 270, 640]   # 폴더블 바깥 화면, 폰, 넓은 화면 (UI 칸)
const LONG := {"date": "2026-12-24", "lens": 2, "phase": "evening", "season": "autumn", "stars": 3}

var db: SpeciesDB


func _init() -> void:
	db = SpeciesDB.new()
	db.load_file("res://data/species.json")
	db.load_text("res://data/dex_ko.json", "ko")
	db.load_text("res://data/dex_en.json", "en")
	db.load_life("res://data/life.json")
	check(db.list.all(func(sp: Dictionary) -> bool: return Texts.of(sp, "hint") != "" and Texts.dex(sp).get("desc", "") != ""), "자료를 다 읽었다")


## draw가 찍은 글이 모두 limit(그림마다 같다) 안에 있고, 칸(boxes: 결과에서 뽑는다) 안의 글은 그 칸 안에 있으며, 서로 겹치지 않는지.
func _fits(what: String, draw: Callable, limit: Rect2i, boxes := Callable()) -> void:
	PixelArt.drawn = []
	var res: Variant = draw.call()
	var rows: Array = PixelArt.drawn
	PixelArt.drawn = null
	check(not rows.is_empty(), what + ": 찍은 글이 없다")
	var cells: Array = boxes.call(res) if boxes.is_valid() else []
	for i in rows.size():
		var r: Rect2i = rows[i][1]
		if r.size.x == 0:
			continue
		var box := limit
		for c: Rect2i in cells:
			if c.has_point(r.get_center()):
				box = c.grow(-2)
		check(r.position.x >= box.position.x and r.end.x <= box.end.x, "%s: '%s' %d~%d가 %d~%d 밖으로 나간다" % [what, rows[i][0], r.position.x, r.end.x, box.position.x, box.end.x])
		for j in i:
			var o: Rect2i = rows[j][1]
			if rows[j][2] == rows[i][2] and o.size.x > 0 and r.intersects(o):
				check(false, "%s: '%s'와 '%s'가 겹친다" % [what, rows[j][0], rows[i][0]])


func _each_lang(f: Callable) -> void:
	for lang in ["ko", "en"]:
		Texts.lang = lang
		f.call(lang)
	Texts.lang = ""


func _slot_names(sp: Dictionary) -> Array:
	return [String(Texts.get_text("slot_swim"))] + Shot.SLOTS.map(func(s: String) -> String: return Texts.slot_name(sp, s))


func test_prints() -> void:
	var W := FieldArt.PRINT_PHOTO + 2 * FieldArt.PRINT_EDGE
	var paper := Rect2i(3, 0, W - 6, 999)
	_each_lang(func(lang: String) -> void:
		for small: String in ["new", "complete_line", "new_slot", "better", "four_slots"].map(func(k: String) -> String: return Texts.get_text(k)) + [Texts.nth_photo(2), Texts.nth_photo(888)]:
			_fits("인화지 %s '%s'" % [lang, small], func() -> Variant: return FieldArt.print_card(small, "까치", "앉은 모습"), paper)
		for sp in db.list:
			for n: String in _slot_names(sp):
				_fits("인화지 %s %s" % [lang, sp["ko"]], func() -> Variant: return FieldArt.print_card(Texts.nth_photo(12), Texts.name(sp), n), paper))


func test_binocular_tags() -> void:
	_each_lang(func(lang: String) -> void:
		for sp in db.list:
			for slot in Shot.SLOTS:
				var small := Texts.fmt("new_act", Texts.slot_name(sp, slot))
				for W in [226, 270]:
					var tag := PixelArt.tag(Texts.name(sp), small, [], W - 8)
					check(tag["img"].get_width() <= W - 8, "이름표 %s %s '%s' %d칸이 %d칸 화면을 넘는다" % [lang, sp["ko"], small, tag["img"].get_width(), W]))


func _full(sp: Dictionary, swim: bool) -> Collection:
	var c := Collection.new()
	c.photo(sp["id"], LONG["date"])
	for s in Shot.SLOTS:
		c.add_shot(sp["id"], s, 3, LONG.merged({"swim": swim}))
	return c


func test_pages() -> void:
	var e := {"seen": 128, "photo": 128, "seen_first": "2026-12-24", "photo_first": "2026-12-24"}
	_each_lang(func(lang: String) -> void:
		for sp in db.list:
			for W: int in WIDTHS:
				var what := "%s %s %d칸" % [lang, sp["ko"], W]
				var side := PixelArt.margin(W) - 4
				var page := Rect2i(side, 0, W - 2 * side, 9999)
				_fits("설명 쪽 " + what, func() -> Variant: return PixelArt.dex_page(sp, e, 21, 21, W, 600), page.grow(4))   # 두 배 크기 이름은 오른쪽 여백을 조금 넘어도 된다
				_fits("단서 쪽 " + what, func() -> Variant: return DexPages.clue_page(sp, 21, 21, W, 600, 12, 12.0), page)
				for c: Collection in [Collection.new(), _full(sp, true), _full(sp, false)]:
					_fits("사진 쪽 " + what, func() -> Variant: return DexPages.photo_page(sp, c, 21, 21, W, 600, 12, 12.0), page,
							func(res: Dictionary) -> Array: return res["slots"].values().map(func(s: Dictionary) -> Rect2i: return s["card"]))
				for slot in Shot.SLOTS:
					var w := mini(W - 20, 250)
					_fits("큰 사진 %s %s" % [what, slot], func() -> Variant: return DexPages.photo_view(sp, slot, LONG.merged({"swim": slot == "perch"}), W), Rect2i(6, 0, w - 12, 9999)))


## 넓은 화면에서 쪽의 글과 그림판은 가운데 300칸 안에 있다. 사진 네 칸만 한 줄에 다 들어가는 화면에서 글보다 넓게 놓는다.
func test_wide_pages_are_centred() -> void:
	var sp: Dictionary = db.list[0]
	for W: int in [300, 320, 492, 540, 600, 640]:
		var board: Rect2i = PixelArt.dex_page(sp, {"seen": 1, "photo": 1}, 1, 21, W, 400)["board"]
		check(board.size.x == 276 and absi(board.position.x + board.end.x - W) <= 1, "%d칸: 그림판이 가운데 276칸 (%s)" % [W, board])
		var res := DexPages.photo_page(sp, Collection.new(), 1, 21, W, 400, 12, 12.0)
		eq((res["back"] as Rect2i).position.x, board.position.x, "%d칸: 돌아가기 이름표가 그림판 왼쪽에 맞는다" % W)
		var cards: Array = res["slots"].values().map(func(s: Dictionary) -> Rect2i: return s["card"])
		var row: Rect2i = (cards[0] as Rect2i).merge(cards[3])
		check(row.position.x >= 12 and row.end.x <= W - 12 and absi(row.position.x + row.end.x - W) <= 1, "%d칸: 사진 칸이 화면 가운데 (%s)" % [W, row])
		eq(cards[0].position.y == cards[3].position.y, W >= 576, "%d칸: 사진 네 칸이 한 줄" % W)


## '지금 볼 수 있어요' 같은 말은 달과 시간대마다 다르다. 같은 말은 자리도 같으니 한 번만 그려 본다.
func test_when_lines() -> void:
	_each_lang(func(lang: String) -> void:
		var seen := {}
		for sp in db.list:
			for m in range(1, 13):
				for hour: float in [5.5, 12.0, 18.0, 23.0]:
					var says := Texts.status(sp, m, hour)
					if seen.has(says):
						continue
					seen[says] = true
					for W: int in [226, 270]:
						var img := Image.create_empty(W, 90, false, Image.FORMAT_RGBA8)
						_fits("만날 때 %s %s %d월 %d시 %d칸" % [lang, sp["ko"], m, int(hour), W], func() -> Variant: return DexPages._when(img, sp, m, hour, 4), Rect2i(8, 0, W - 16, 999)))


## 화면 아래 한 줄 알림(첫 안내, 빙고, 스티커)은 화면 폭에 맞춰 줄을 나눈다: 가장 좁은 화면(옛 폴더블 바깥 208칸)에서도 종이가 화면 안에 있다.
func test_notices_fit_the_screen() -> void:
	_each_lang(func(lang: String) -> void:
		var says := Texts.T.keys().filter(func(k: String) -> bool: return k.begins_with("tip_")).map(func(k: String) -> String: return Texts.get_text(k))
		says += [Texts.get_text("back_again"), Texts.get_text("bingo_line"), Texts.get_text("bingo_full"), Texts.get_text("bird_big"), Texts.get_text("bird_part"), Texts.get_text("no_bird_near")]
		for task: String in Bingo.TASKS:
			says.append(Texts.fmt("bingo_first", Texts.bingo(task)))
		for id: String in Texts.STICKERS:
			says.append(Texts.fmt("sticker", Texts.pick(Texts.STICKERS[id])))
		for W: int in [208, 226, 270]:
			for t: String in says:
				var lines := PixelArt.note_lines(t, W)
				var img := PixelArt.note(lines)
				check(img.get_width() <= W, "%s %d칸: 알림 '%s'가 %d칸이다" % [lang, W, t, img.get_width()])
				check(lines.size() <= 4, "%s %d칸: 알림 '%s'가 %d줄이다" % [lang, W, t, lines.size()]))


func test_goals_pages() -> void:
	_each_lang(func(lang: String) -> void:
		for n in 24:
			var c := Collection.new()
			c.bingo["card"] = n
			if n % 2 == 1:   # 다 채운 판, 다 받은 스티커와 표지
				c.bingo["done"] = [true, true, true, true, true, true, true, true, true]
				c.bingo["lines"] = 128
				for s: Array in Stickers.LIST:
					c.add_sticker(s[0], "2026-12-24")
			for W: int in WIDTHS:
				var inner := W - 24   # 도감 화면이 양옆 12칸을 뺀 폭으로 그린다
				_fits("목표 쪽 %s %d판 %d칸" % [lang, n + 1, W], func() -> Variant: return DexPages.goals_page(c, inner, 400), Rect2i(0, 0, inner, 9999),
						func(res: Dictionary) -> Array: return res["cells"] + (res["covers"].values() + res["stickers"]).map(func(r: Rect2i) -> Rect2i: return r.grow(2))))


## 단추 글: 영어의 g, y 꼬리가 잘리지 않는다.
func test_button_text_keeps_tails() -> void:
	var a := FieldArt.text_image("g9", "Save to gallery", Color.BLACK)
	var b := FieldArt.text_image("g9", "Save to", Color.BLACK)
	check(a.get_used_rect().end.y > b.get_used_rect().end.y + 3 and a.get_height() == b.get_height() + 6, "꼬리까지 그린다 (%s, %s)" % [str(a.get_used_rect()), str(b.get_used_rect())])


func test_postcards() -> void:
	_each_lang(func(lang: String) -> void:
		for sp in db.list:
			for slot in Shot.SLOTS:
				var rec := LONG.merged({"swim": slot == "perch"})
				_fits("엽서 %s %s %s" % [lang, sp["ko"], slot], func() -> Variant: return DexPages.postcard_paper(sp, slot, rec), Rect2i(DexPages.CARD_EDGE, 0, DexPages.CARD_W - 2 * DexPages.CARD_EDGE, 9999)))
