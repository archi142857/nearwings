extends "res://tests/fit_case.gd"
## 두 쪽으로 펼친 화면, 목표 쪽, 엽서의 글이 제자리에 들어가는지. 오래 걸려서 test_fit.gd 와 나눠 같이 돌린다.


## 두 쪽으로 펼친 화면(펼친 폴더블, 가로 태블릿): 글이 접는 선을 넘지 않고, 그림판과 사진 칸이 제 쪽 안에 있다.
func test_open_pages() -> void:
	var e := {"seen": 128, "photo": 128, "seen_first": "2026-12-24", "photo_first": "2026-12-24"}
	_each_lang(func(lang: String) -> void:
		for W: int in [440, 464, 540, 640, 700]:
			var ps := PixelArt.pages(W)
			var p := PixelArt.half(W)
			eq(ps.size(), 2, "%d칸: 두 쪽" % W)
			eq(ps[0].x + ps[0].y + ps[1].x, W, "%d칸: 두 쪽이 접는 선에서 똑같이 떨어져 있다" % W)
			var sides: Array = ps.map(func(q: Vector2i) -> Rect2i: return Rect2i(q.x - 4, 0, q.y + 8, 9999))
			var whole := Rect2i(0, 0, W, 9999)
			for sp in db.list:
				var what := "%s %s %d칸" % [lang, sp["ko"], W]
				_fits("펼친 단서 쪽 " + what, func() -> Variant: return DexPages.clue_page(sp, 21, 21, W, 400, 12, 12.0, "back_dex", ps), whole, func(_r: Variant) -> Array: return sides)
				var both := DexPages.spread(PixelArt.dex_page(sp, e, 21, 21, p, 400), DexPages.photo_page(sp, _full(sp, false), 21, 21, p, 400, 12, 12.0, "back_dex", "사진"), W, p, 21, 21, "back_dex")
				check(sides[0].encloses(both["board"]) and sides[0].encloses(both["stamps"]["seen"]) and sides[0].encloses(both["stamps"]["photo"]), what + ": 그림판과 도장은 왼쪽 쪽에 있다")
				for slot: String in both["slots"]:
					check(sides[1].encloses(both["slots"][slot]["card"]) and both["slots"][slot]["card"].encloses(both["slots"][slot]["photo"]), "%s %s: 사진 칸은 오른쪽 쪽에 있다" % [what, slot])
			for n in 24:
				var c := Collection.new()
				c.bingo = Collection.new_bingo(n, 128)
				c.bingo["done"] = [n % 2 == 1, true, true, true, true, true, true, true, true]
				_fits("펼친 목표 쪽 %s %d판 %d칸" % [lang, n + 1, W], func() -> Variant: return DexPages.goals_page(c, W, 400, false, TimeOfDay.sun_times(12, 27), ps), whole,
						func(res: Dictionary) -> Array: return res["cells"] + sides)
				_next_button(c, W, ps, sides[0].grow(-4)))
	for W: int in [226, 270, 320, 439]:
		eq(PixelArt.pages(W), [PixelArt.page(W)] as Array[Vector2i], "%d칸: 한 쪽" % W)


## 지난 빙고판과 사진이 붙은 칸: 채운 날과 화살표가 제 줄에 들어가고, 사진 아래의 글이 칸을 넘지 않는다.
func test_past_boards() -> void:
	_each_lang(func(lang: String) -> void:
		for W: int in [226, 270, 540]:
			for t: String in Bingo.TASKS:
				var label := DexPages.mark_label(Texts.bingo(t), PixelArt.pages(W)[0].y / 3 - 5)
				check(label[1].size() <= 2 and Array(label[1]).all(func(l: String) -> bool: return PixelArt.ink_width(label[0], l) <= PixelArt.pages(W)[0].y / 3 - 5), "%s %d칸: '%s'가 사진 아래 두 줄에 들어간다 %s" % [lang, W, Texts.bingo(t), label])
			for n in [0, 5, 12]:
				var tasks := Bingo.card(n)
				var board := {"card": n, "tasks": tasks, "done": [], "marks": []}
				for i in 9:
					board["done"].append(i != 4 or n % 3 > 0)
					board["marks"].append({"id": "pica_serica", "slot": "perch", "date": "2019-12-2%d" % i})
				var ps := PixelArt.pages(W)
				var c := Collection.new()
				c.bingo["card"] = 200
				for at: int in [n, 199]:   # 지난 판, 지금 하는 판
					var what := "%s %d판 %d칸 %d/200" % [lang, n + 1, W, at + 1]
					var look := {"board": board, "at": at, "of": 200, "photos": [0, 1, 2, 4, 5, 7, 8], "hint": true}
					var sides: Array = ps.map(func(q: Vector2i) -> Rect2i: return Rect2i(q.x - 2, 0, q.y + 4, 9999))
					_fits(what, func() -> Variant: return DexPages.goals_page(c, W, 400, false, TimeOfDay.sun_times(12, 27), ps, look), Rect2i(0, 0, W, 9999),
							func(res: Dictionary) -> Array: return sides + res["cells"] + [Rect2i(ps[0].x - 2, 0, res["prev"].position.x - ps[0].x + 4, 16)])
					var got := DexPages.goals_page(c, W, 400, false, Vector2.ZERO, ps, look)
					eq(got["marks"].keys(), [0, 1, 2, 5, 7, 8] if n % 3 == 0 else [0, 1, 2, 4, 5, 7, 8], what + ": 사진이 있는 채운 칸")
					eq((got["next"] as Rect2i).has_area(), at == 199 and Bingo.line_count(board["done"]) > 0, what + ": 지난 판에는 다음 판 단추가 없다")
					check(got["later"].end.x == ps[0].x + ps[0].y and not got["prev"].intersects(got["later"]), what + ": 화살표 자리")
					for i: int in got["marks"]:
						check(got["cells"][i].encloses(got["prints"][i]) and got["prints"][i].encloses(got["marks"][i]), what + ": 사진이 칸 안에 있다")
		for d in ["2019-12-28", "2026-10-30"]:
			check(PixelArt.ink_width("g7", Texts.day_tag(d)) <= DexPages.PRINT.x - 4, "%s: 날 %s이 사진의 흰 테두리에 들어간다" % [lang, Texts.day_tag(d)]))


## '지금 오는 새' 종이와 공원 이름표: 열두 달, 네 시간대, 화면 폭마다. 지금 시간대에는 점이 붙어 단추의 글이 길어진다.
func test_here_sheets() -> void:
	_each_lang(func(lang: String) -> void:
		var c := Collection.new()
		for month in range(1, 13):
			for W: int in [208, 226, 270]:
				var look := HereSheet.fit(db.list, month, Vector2i(W, 540), 0, 254, Rect2i(W - 33, 8, 21, 22))
				for p: String in Here.PHASES:
					var draw := func() -> Variant: return HereSheet.sheet("urban_river_park", db.list, c, month, p, p, TimeOfDay.sun_times(month, 28), look)
					var paper: Rect2i = draw.call()["paper"]
					_fits("지금 오는 새 %s %d월 %s %d칸" % [lang, month, p, W], draw, paper.grow_individual(-HereSheet.PAD, -HereSheet.PAD, -HereSheet.PAD, 0), func(res: Dictionary) -> Array: return res["phases"])
			for p: String in Here.PHASES:
				check(HereSheet.label("urban_river_park", month, p).get_width() <= 200, "%s: 공원 이름표 %d월 %s" % [lang, month, p]))


func test_goals_pages() -> void:
	_each_lang(func(lang: String) -> void:
		for n in 24:
			var c := Collection.new()
			c.bingo = Collection.new_bingo(n)
			if n % 2 == 1:   # 다 채운 판, 다 받은 스티커와 표지
				c.bingo["done"] = [true, true, true, true, true, true, true, true, true]
				c.bingo["lines"] = 128
				for s: Array in Stickers.LIST:
					c.add_sticker(s[0], "2026-12-24")
			for W: int in [226, 270, 439]:   # 440칸부터는 두 쪽이다 (test_open_pages)
				_fits("목표 쪽 %s %d판 %d칸" % [lang, n + 1, W], func() -> Variant: return DexPages.goals_page(c, W, 400, false, TimeOfDay.sun_times(12, 27), PixelArt.pages(W)),
						Rect2i(PixelArt.margin(W), 0, W - 2 * PixelArt.margin(W), 9999), func(res: Dictionary) -> Array: return res["cells"] + (res["covers"].values() + res["stickers"]).map(func(r: Rect2i) -> Rect2i: return r.grow(2)))
			if n % 2 == 1:
				for W: int in [200, 226, 270]:
					_next_button(c, W, PixelArt.pages(W), Rect2i(PixelArt.margin(W), 0, W - 2 * PixelArt.margin(W), 9999)))


## 다음 판으로 가는 단추는 누르기 전에도, 정말 바꿀지 물을 때도 쪽 안에 있고 글이 단추 안에 있다.
func _next_button(c: Collection, W: int, ps: Array[Vector2i], page: Rect2i) -> void:
	for sure: bool in [false, true]:
		var b: Rect2i = DexPages.goals_page(c, W, 400, sure, Vector2.ZERO, ps)["next"]
		var says := String(Texts.get_text("bingo_sure" if sure else "bingo_next"))
		check(page.encloses(b) and PixelArt.ink_width("g9", says) + 16 <= b.size.x, "%d칸: '%s' 단추 %s가 쪽 %s 안에 있다" % [W, says, b, page])


## 별을 모으는 동안 스티커 목록이 두 줄과 한 줄을 오가지 않는다.
func test_sticker_list_stays_put() -> void:
	_each_lang(func(lang: String) -> void:
		for W: int in [226, 270, 540]:
			var c := Collection.new()
			var was := []
			for i in 34:
				if i in [0, 7, 17, 18, 33]:   # 별 0, 21, 51, 54, 99개
					var now: Array = DexPages.goals_page(c, W, 400, false, TimeOfDay.sun_times(12, 27), PixelArt.pages(W))["stickers"]
					check(was.is_empty() or now == was, "%s %d칸: 별 %d개일 때 스티커 자리가 바뀐다" % [lang, W, c.total_stars()])
					was = now
				c.photo("bird_%d" % i, LONG["date"])
				c.add_shot("bird_%d" % i, "perch", 3, {}))


func test_postcards() -> void:
	_each_lang(func(lang: String) -> void:
		for sp in db.list:
			for slot in Shot.SLOTS:
				var rec := LONG.merged({"swim": slot == "perch"})
				_fits("엽서 %s %s %s" % [lang, sp["ko"], slot], func() -> Variant: return DexPages.postcard_paper(sp, slot, rec), Rect2i(DexPages.CARD_EDGE, 0, DexPages.CARD_W - 2 * DexPages.CARD_EDGE, 9999))
		var room := DexPages.CARD_W - 2 * DexPages.CARD_EDGE - (load("res://assets/splash/name_%s.png" % lang) as Texture2D).get_width()
		for season: String in Seasons.ORDER:   # 찍은 때가 같은 줄 오른쪽의 앱 이름까지 가지 않는다
			for phase: String in Arrivals.PHASES:
				var says := " · ".join(DexPages._when_taken({"date": LONG["date"], "season": season, "phase": phase}, true))
				check(PixelArt.ink_width("g9", says) + 6 <= room, "엽서 '%s'가 앱 이름과 떨어져 있다" % says))
