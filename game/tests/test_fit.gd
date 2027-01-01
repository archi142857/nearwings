extends "res://tests/fit_case.gd"
## 인화지, 이름표, 도감의 쪽, 알림의 글이 제자리에 들어가는지.


func test_prints() -> void:
	var W := FieldArt.PRINT_PHOTO + 2 * FieldArt.PRINT_EDGE
	var paper := Rect2i(3, 0, W - 6, 999)
	_each_lang(func(lang: String) -> void:
		for small: String in ["new", "complete_line", "new_slot", "better", "four_slots"].map(func(k: String) -> String: return Texts.get_text(k)) + [Texts.nth_photo(2), Texts.nth_photo(888)]:
			_fits("인화지 %s '%s'" % [lang, small], func() -> Variant: return FieldArt.print_card(small, "까치", "앉은 모습"), paper)
		for sp in db.list:
			for n: String in _slot_names(sp):
				_fits("인화지 %s %s" % [lang, sp["ko"]], func() -> Variant: return FieldArt.print_card(Texts.nth_photo(12), Texts.name(sp), n), paper))


## 이름표는 도장이 둘 다 있어도 가장 좁은 화면부터 안에 들어간다. 긴 이름과 구별 포인트, 행동 이름은 줄을 나누고 빠지는 글이 없다.
func test_binocular_tags() -> void:
	_each_lang(func(lang: String) -> void:
		var stamps := [PixelArt.stamp("seen"), PixelArt.stamp("photo")]
		for sp in db.list:
			for small: String in Shot.SLOTS.map(func(slot: String) -> String: return Texts.fmt("new_act", Texts.slot_name(sp, slot))) + [Texts.mark(sp), String(Texts.get_text("complete_line"))]:
				for W in [200, 226, 270]:
					PixelArt.drawn = []
					var tag := PixelArt.tag(Texts.name(sp), small, stamps, W - 8)
					var says: Array = PixelArt.drawn.map(func(t: Array) -> String: return t[0])
					PixelArt.drawn = null
					var what := "이름표 %s %s '%s'" % [lang, sp["ko"], small]
					check(tag["img"].get_width() <= (W - 8 if W > 200 else W - 4), "%s %d칸이 %d칸 화면을 넘는다" % [what, tag["img"].get_width(), W])   # Oystercatcher는 나눌 데가 없다
					eq("".join(says).replace(" ", ""), (small + Texts.name(sp)).replace(" ", ""), "%s %d칸: 빠진 글이 없다" % [what, W]))


func test_pages() -> void:
	var e := {"seen": 128, "photo": 128, "seen_first": LONG["date"], "photo_first": LONG["date"]}   # 해까지 적는 지난해 날짜가 더 길다
	_each_lang(func(lang: String) -> void:
		for sp in db.list:
			for W: int in [204, 208, 216]:   # 옛 폴더블 바깥 화면, 화면 표시 크기를 가장 크게 한 폰
				_fits("설명 쪽 %s %s %d칸" % [lang, sp["ko"], W], func() -> Variant: return PixelArt.dex_page(sp, e, 49, 49, W, 600), Rect2i(4, 0, W - 8, 9999))
			eq(PixelArt.wrap_lines("b11", Texts.name(sp), 101, 105).size(), PixelArt.wrap_lines("b11", Texts.name(sp), 101).size(), "%s %s: 폴더블 바깥 화면(226칸)부터는 이름을 붙임표에서 나누지 않는다" % [lang, sp["ko"]])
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
					for note: String in ["", "kept_same", "kept_fewer", "swapped"]:
						_fits("큰 사진 %s %s %s" % [what, slot, note], func() -> Variant: return DexPages.photo_view(sp, slot, LONG.merged({"swim": slot == "perch"}), W, 9999,
								"" if note == "" else String(Texts.get_text(note)), note in ["kept_same", "swapped"], note == "swapped"), Rect2i(6, 0, w - 12, 9999)))


## 쪽 왼쪽 위의 돌아가기 이름표: 장소 이름이 길어도 번호와 겹치지 않는다.
func test_back_tags() -> void:
	_each_lang(func(lang: String) -> void:
		for back: String in ["back_dex", "back_bag"] + Places.ORDER.map(func(p: String) -> String: return "back_" + p):
			for W: int in [208, 226, 270]:
				check(Texts.T.has(back), back + ": 글이 있다")
				_fits("돌아가기 %s %s %d칸" % [lang, back, W], func() -> Variant: return DexPages.clue_page(db.list[0], 128, 128, W, 600, 12, 12.0, back), Rect2i(PixelArt.margin(W) - 4, 0, W - 2 * PixelArt.margin(W) + 8, 9999)))


## 도감 목록의 위 띠: 돌아가기, 제목, 찾은 수, 별이 가장 좁은 화면(200칸)부터 겹치지 않는다. 자리가 되면 제목은 큰 글씨다.
func test_list_band() -> void:
	var total := db.list.size()
	var big: int = PixelArt.text("b11", "가", Color.BLACK)["h"]
	_each_lang(func(lang: String) -> void:
		for W: int in range(200, 281) + [320, 439, 440, 520, 640]:
			for n: Array in [[0, 0], [9, 27], [total, total * 12]]:   # 처음, 조금 찾은 뒤, 다 모은 뒤
				var side: int = PixelArt.pages(W)[0].x
				_fits("도감 위 띠 %s %d칸 %s" % [lang, W, n], func() -> Variant: return DexPages.list_band(W, n[0], total, n[1]), Rect2i(side, 0, W - 2 * side, 99))
			PixelArt.drawn = []
			DexPages.list_band(W, total, total, total * 12)
			var title: Array = PixelArt.drawn.filter(func(r: Array) -> bool: return r[0] == Texts.get_text("dex"))
			PixelArt.drawn = null
			eq(title.size(), 1, "제목이 한 번 있다")
			check(W < (200 if lang == "ko" else 226) or title[0][1].size.y >= big, "%s %d칸: 제목이 작은 글씨다" % [lang, W]))


## 크게 본 사진의 마지막 줄은 렌즈로 끝난다. 폴더블 바깥 화면부터는 날짜, 계절, 시간대가 다 있고, 더 좁은 창에서는 렌즈가 잘리지 않게 앞의 것을 뺀다.
func test_view_ends_with_lens() -> void:
	_each_lang(func(lang: String) -> void:
		for W: int in [160] + WIDTHS:
			PixelArt.drawn = []
			DexPages.photo_view(db.list[0], "perch", LONG, W, 9999)
			var rows: Array = PixelArt.drawn.filter(func(r: Array) -> bool: return String(r[0]).ends_with(Shot.lens_name(LONG["lens"])))
			PixelArt.drawn = null
			var what := "%s %d칸" % [lang, W]
			eq(rows.size(), 1, what + ": 렌즈를 적은 줄")
			if rows.size() == 1:
				check(rows[0][1].end.x <= mini(W - 20, 250) - 6, "%s: '%s'가 종이를 넘는다" % [what, rows[0][0]])
				check(W < 226 or String(rows[0][0]).count(" · ") == 3, "%s: '%s'에서 빠진 것이 있다" % [what, rows[0][0]]))


## 크게 본 사진의 종이는 준 높이를 넘지 않는다. '이 사진으로 바꾸기' 단추는 사진 아래, 종이 안에 있고, 바꾼 뒤에도 종이 크기가 그대로다.
func test_view_paper() -> void:
	_each_lang(func(lang: String) -> void:
		for sp in db.list:
			for size: Vector2i in [Vector2i(226, 520), Vector2i(270, 540), Vector2i(270, 237), Vector2i(160, 520)]:   # 폴더블 바깥, 폰, 창을 반으로 나눈 폰, 좁은 창
				var same := DexPages.photo_view(sp, "special", LONG, size.x, size.y, Texts.get_text("kept_same"), true)
				var done := DexPages.photo_view(sp, "special", LONG, size.x, size.y, Texts.get_text("swapped"), true, true)
				var what := "%s %s %s칸" % [lang, sp["ko"], size]
				check(same["size"].y <= size.y, "%s: 종이 높이 %d칸" % [what, same["size"].y])
				check(same["swap"].y > same["photo"].end.y and same["swap"].y + 34 <= same["size"].y, "%s: 단추 자리 %s, 종이 %s" % [what, same["swap"], same["size"]])
				eq(done["size"], same["size"], what + ": 바꾼 뒤의 종이"))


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


## '지금 볼 수 있어요' 같은 말은 장소와 달과 시간대마다 다르다. 같은 말은 자리도 같으니 한 번만 그려 본다.
func test_when_lines() -> void:
	var widths := _card_widths()
	_each_lang(func(lang: String) -> void:
		var seen := {}
		for sp in db.list:
			for place: String in sp["months_at"]:
				for m in range(1, 13):
					for hour: float in [5.5, 12.0, 18.0, 23.0]:
						var says := [Texts.status(sp, m, hour, place)["text"], Texts.found_in(sp)]
						if seen.has(says):
							continue
						seen[says] = true
						for card_w: int in widths:   # 아직 못 찾은 새의 칸에는 같은 말을 두 줄까지 적는다
							var lines := DexPages.card_says(says[0], card_w)
							check(lines.size() <= 2 and lines.all(func(l: Array) -> bool: return PixelArt.ink_width(l[0], l[1]) <= card_w - 6), "%s %d칸: %s" % [lang, card_w, lines])
						for W: int in [200, 204, 208, 216, 226, 270]:
							var img := Image.create_empty(W, 110, false, Image.FORMAT_RGBA8)
							_fits("만날 때 %s %s %s %d월 %d시 %d칸" % [lang, sp["ko"], place, m, int(hour), W], func() -> Variant: return DexPages._when(img, sp, m, hour, place, 4), Rect2i(8, 0, W - 16, 999)))


## 도감 목록의 칸이 될 수 있는 폭들. 200칸보다 좁은 화면은 없고, 160칸보다 넓은 칸에는 어느 글이나 들어간다.
func _card_widths() -> Array:
	var widths := {}
	for W in range(200, 900):
		widths[mini(DexPages.cards(PixelArt.pages(W)[0].y).x, 160)] = true
	return widths.keys()


## 도감 목록의 칸에는 어느 화면에서나 이름이 다 들어간다: 'White-cheeked'처럼 긴 낱말은 붙임표 뒤에서 나뉜다.
func test_card_names() -> void:
	var widths := _card_widths()
	_each_lang(func(lang: String) -> void:
		for card_w: int in widths:
			for sp in db.list:
				var lines := DexPages.card_name(Texts.name(sp), card_w)
				check(lines.size() <= 3 and lines.all(func(l: Array) -> bool: return PixelArt.ink_width(l[0], l[1]) <= card_w - 4), "%s %d칸: %s" % [lang, card_w, lines])
				eq("".join(lines.map(func(l: Array) -> String: return l[1])).replace(" ", ""), Texts.name(sp).replace(" ", ""), "%s %d칸: 빠진 글자가 없다" % [lang, card_w]))
	eq(DexPages.card_name("Greater White-fronted Goose", 90), [["g9", "Greater"], ["g9", "White-fronted"], ["g9", "Goose"]], "세 줄을 넘는 이름은 작은 글자로")


## 모든 장소에 다 오는 새의 '만나는 곳'은 길어도 두 줄이고, 장소 이름의 가운데에서 나뉘지 않는다.
func test_all_places_line() -> void:
	var year := [3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3]
	var sp: Dictionary = db.list[0].duplicate()
	var at := {}
	for p: String in Places.ORDER:
		at[p] = year
	SpeciesDB.put_months(sp, at, Places.ORDER)
	_each_lang(func(lang: String) -> void:
		for W: int in [200, 204, 226, 270]:
			var what := "%s %d칸" % [lang, W]
			PixelArt.drawn = []
			var img := Image.create_empty(W, 130, false, Image.FORMAT_RGBA8)
			var end := DexPages._when(img, sp, 12, 12.0, Places.HOME, 4)
			var rows: Array = PixelArt.drawn.filter(func(r: Array) -> bool: return Texts.PLACES.values().any(func(n: Array) -> bool: return Texts.pick(n).to_lower() in String(r[0]).to_lower()))
			PixelArt.drawn = null
			eq(" ".join(rows.map(func(r: Array) -> String: return r[0])), Texts.found_in(sp), what + ": 빠진 글이 없다")
			eq(rows.size(), 2 if lang == "en" or W < 270 else 1, what + ": 줄 수")
			for r: Array in rows:
				check(r[1].position.x >= PixelArt.margin(W) and r[1].end.x <= W - PixelArt.margin(W), "%s: '%s'가 쪽을 넘는다" % [what, r[0]])
				check(r[1].end.y <= end, "%s: '%s'가 다음 글과 겹친다" % [what, r[0]]))


## 화면 아래 한 줄 알림(첫 안내, 빙고, 스티커)은 화면 폭에 맞춰 줄을 나눈다: 가장 좁은 화면(옛 폴더블 바깥 208칸)에서도 종이가 화면 안에 있다.
func test_notices_fit_the_screen() -> void:
	_each_lang(func(lang: String) -> void:
		var says := Texts.T.keys().filter(func(k: String) -> bool: return k.begins_with("tip_")).map(func(k: String) -> String: return Texts.get_text(k))
		says += [Texts.get_text("back_again"), Texts.get_text("bingo_line"), Texts.get_text("bingo_full"), Texts.get_text("bird_big"), Texts.get_text("bird_part"), Texts.get_text("no_bird_near")]
		for task: String in Bingo.TASKS:
			says.append(Texts.fmt("bingo_first", Texts.bingo(task)))
		for id: String in Texts.STICKERS:
			says.append(Texts.fmt("sticker", Texts.pick(Texts.STICKERS[id])))
		var all := Collection.new()   # 달이 바뀐 알림: 다 찾았을 때와 반만 찾았을 때
		var half := Collection.new()
		for i in db.list.size():
			for c: Collection in ([all, half] if i % 2 == 0 else [all]):
				c.photo(db.list[i]["id"], "2026-05-01")
		for m in range(1, 13):
			for c: Collection in [all, half]:
				var t := Texts.month_change(Here.change(db.list, m, m % 12 + 1), m % 12 + 1, c)
				if t != "":
					says.append(t)
		for W: int in [208, 226, 270]:
			for t: String in says:
				var lines := PixelArt.note_lines(t, W)
				var img := PixelArt.note(lines)
				check(img.get_width() <= W, "%s %d칸: 알림 '%s'가 %d칸이다" % [lang, W, t, img.get_width()])
				check(lines.size() <= 4, "%s %d칸: 알림 '%s'가 %d줄이다" % [lang, W, t, lines.size()]))


## 단추 글: 영어의 g, y 꼬리가 잘리지 않는다.
func test_button_text_keeps_tails() -> void:
	var a := FieldArt.text_image("g9", "Save to gallery", Color.BLACK)
	var b := FieldArt.text_image("g9", "Save to", Color.BLACK)
	check(a.get_used_rect().end.y > b.get_used_rect().end.y + 3 and a.get_height() == b.get_height() + 6, "꼬리까지 그린다 (%s, %s)" % [str(a.get_used_rect()), str(b.get_used_rect())])
