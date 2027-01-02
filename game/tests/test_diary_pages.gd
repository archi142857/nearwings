extends "res://tests/fit_case.gd"
## 도감의 '일지' 탭: 달마다 묶는 것과 쪽에 놓는 것, 글이 제자리에 들어가는지.

const NARROW := [200, 204, 226, 270, 320, 440, 540, 640]   # 가장 좁은 창부터 두 쪽으로 펼친 화면까지 (UI 칸)


func _day(date: String, met: Dictionary, fresh := [], acts := []) -> Dictionary:
	return {"date": date, "met": met, "new": fresh, "acts": acts}


## 새도 행동도 가장 많은 날: 시간대마다 모든 새를 만났고 다 처음이다.
func _full_day(date: String) -> Dictionary:
	var ids := db.list.map(func(sp: Dictionary) -> String: return sp["id"])
	var acts := []
	for sp in db.list:
		for a: Dictionary in sp["act_info"].values():
			acts.append([sp["id"], a["id"]])
	return _day(date, {"dawn": ids, "day": ids, "evening": ids, "night": ids}, ids, acts)


func test_months() -> void:
	var got := DiaryPages.months([_day("2026-11-28", {"day": ["pica_serica"]}, ["pica_serica"]), _day("2026-12-31", {"night": ["no_such_bird"]}, ["no_such_bird"]),
			_day("2027-01-08", {"day": ["pica_serica", "no_such_bird"], "night": ["no_such_bird"]}, ["no_such_bird"], [["no_such_bird", "hop"], ["pica_serica", "hop"]]), _day("2027-01-09", {"day": ["passer_montanus"]})], db)
	eq(got.map(func(m: Dictionary) -> Array: return [m["month"], m["days"].map(func(d: Dictionary) -> String: return d["date"])]), [["2026-11", ["2026-11-28"]], ["2027-01", ["2027-01-09", "2027-01-08"]]],
			"달은 앞달부터, 날은 새 날부터. 모르는 새만 본 날은 없다")
	eq(got[1]["days"][1], _day("2027-01-08", {"day": ["pica_serica"]}, [], [["pica_serica", "hop"]]), "모르는 새는 뺀다")
	eq(DiaryPages.months([], db), [], "아무것도 안 적었을 때")


func test_dates_and_acts() -> void:
	Texts.lang = "ko"
	eq([Texts.diary_month("2027-01"), Texts.diary_day("2027-01-14"), Texts.diary_day("2026-12-27")], ["2027년 1월", "1월 14일 목요일", "12월 27일 일요일"], "날짜")
	Texts.lang = "en"
	eq([Texts.diary_month("2027-01"), Texts.diary_day("2027-01-14"), Texts.diary_day("2026-12-27", 1), Texts.diary_day("2026-12-27", 2)], ["January 2027", "Thursday 14 January", "Sunday 27 Dec", "Sun 27 Dec"], "영어 날짜")
	_each_lang(func(lang: String) -> void:
		for sp in db.list:
			for slot: String in sp["act_info"]:
				var s := Texts.diary_act(sp, sp["act_info"][slot]["id"])
				check(s.begins_with(Texts.slot_name(sp, slot)) and s.contains(Texts.name(sp)), "%s %s: '%s'" % [lang, sp["id"], s]))
	eq(Texts.diary_act(db.list[0], "no_such_act"), "", "그 종에 없는 행동")


## 달 이름과 화살표와 그 아래 줄이 겹치지 않고, 달을 넘겨도 화살표가 그 자리에 있다.
func test_head() -> void:
	_each_lang(func(lang: String) -> void:
		for W: int in NARROW:
			var p := PixelArt.pages(W)[0]
			var limit := Rect2i(p.x, 0, p.y, 999)
			_fits("빈 일지 %s %d칸" % [lang, W], func() -> Variant: return DiaryPages.head("2026-09", [], 0, 0, W, p), limit)
			for of: int in [1, 9, 12, 120]:
				var seen := {}
				for at: int in {0: 1, of / 2: 1, of - 1: 1}:
					for m in range(1, 13):
						var days := [_full_day("2026-%02d-28" % m), _day("2026-%02d-27" % m, {"day": ["pica_serica"]})] if m % 2 == 0 else [_day("2026-%02d-27" % m, {"day": ["pica_serica"]})]
						var what := "일지의 머리 %s %d칸 %d월 %d/%d" % [lang, W, m, at + 1, of]
						var month := "2026-%02d" % m
						_fits(what, func() -> Variant: return DiaryPages.head(month, days, at, of, W, p), limit)
						PixelArt.drawn = []
						var got := DiaryPages.head(month, days, at, of, W, p)
						var title: Array = PixelArt.drawn.filter(func(r: Array) -> bool: return r[0] in [Texts.diary_month(month), Texts.diary_month(month, true)])
						PixelArt.drawn = null
						seen[[got["prev"], got["later"], got["img"].get_height()]] = true
						check(title.size() == 1 and (of == 1 or not title[0][1].grow(2).intersects(got["prev"])), what + ": 달 이름이 화살표에 닿는다")
						check(W < 226 or of > 12 or title[0][0] == Texts.diary_month(month), what + ": 폴더블 바깥 화면부터는 한 해를 적어도 달 이름을 줄이지 않는다")
				eq(seen.size(), 1, "일지의 머리 %s %d칸 %d달: 화살표 자리와 높이가 그대로다 %s" % [lang, W, of, seen.keys()])
				eq(seen.keys()[0][0].has_area(), of > 1, "한 달뿐이면 화살표가 없다"))


## 날마다: 글이 쪽 안에 들어가고, 얼굴 칸과 시간대 표시가 겹치지 않고, 동그라미는 새로 찾은 새의 첫 칸에 하나씩이다.
func test_days() -> void:
	var busy := _full_day("2026-09-30")   # 영어에서 가장 긴 날짜: Wednesday 30 September
	var some := _day("2026-09-16", {"day": ["pica_serica", "passer_montanus"], "night": ["passer_montanus", "bubo_bubo"]}, ["passer_montanus"])
	_each_lang(func(lang: String) -> void:
		for W: int in NARROW:
			var ps := PixelArt.pages(W)
			var what := "일지 %s %d칸" % [lang, W]
			for one: Dictionary in DiaryPages.lay([busy, some], db, ps, 35):
				_fits(what, func() -> Variant: return DiaryPages.day(one, db, 9), Rect2i(0, 0, ps[0].y, 9999))
				var size: Vector2i = one["r"].size
				var boxes: Array = one["faces"].map(func(f: Array) -> Rect2i: return f[0]) + one["chips"].map(func(c: Array) -> Rect2i: return Rect2i(0, c[1], DiaryPages.CHIP_W, DiaryPages.FACE))
				check(boxes.all(func(r: Rect2i) -> bool: return Rect2i(0, 0, ps[0].y, size.y).encloses(r)), what + ": 칸이 쪽 안에 있다")
				var taken := {}
				for r: Rect2i in boxes:
					taken[r.position] = true
				eq(taken.size(), boxes.size(), what + ": 칸이 겹치지 않는다")
				check(one["says"].all(func(s: Array) -> bool: return boxes.all(func(r: Rect2i) -> bool: return r.end.y < s[1])), what + ": 글은 칸들 아래에 있다")
			var two: Dictionary = DiaryPages.lay([some], db, ps, 35)[0]
			eq([two["rings"], two["many"]], [[two["faces"][1][0]], Texts.fmt("diary_kinds", 3)], what + ": 동그라미는 처음 만난 칸에만, 종 수는 같은 새를 한 번만")
			eq(two["says"].map(func(s: Array) -> String: return s[0]), [Texts.fmt("diary_bird", Texts.name(db.by_id["passer_montanus"]))], what + ": 새로 찾은 새만 적는다"))


## 처음 켠 날에는 거의 다 새로 찾은 새다. 나란히 있어도 동그라미가 제 칸의 둘레 한 칸을 넘지 않아서 서로 닿지 않는다.
func test_rings_stay_apart() -> void:
	var ids := db.list.slice(0, 20).map(func(sp: Dictionary) -> String: return sp["id"])
	var one: Dictionary = DiaryPages.lay([_day("2027-01-01", {"day": ids}, ids)], db, PixelArt.pages(270), 35)[0]
	var around: Array = one["rings"].map(func(r: Rect2i) -> Rect2i: return r.grow(1))
	eq(around.size(), 20, "새로 찾은 새마다 하나씩")
	for i in around.size():
		for j in i:
			check(not around[i].grow(1).intersects(around[j]), "%d번째와 %d번째 동그라미가 닿는다" % [i, j])
	var bare := one.duplicate()
	bare["rings"] = []
	var plain := DiaryPages.day(bare, db, 1)
	for n in range(1, 32):   # 며칠이냐에 따라 동그라미의 모양이 조금씩 다르다
		one["nth"] = n
		var img := DiaryPages.day(one, db, 1)
		check(img.get_data() != plain.get_data(), "%d일: 동그라미가 있다" % n)
		for r: Rect2i in around:
			img.blit_rect(plain, r, r.position)
		check(img.get_data() == plain.get_data(), "%d일: 동그라미가 제 칸 둘레를 넘는다" % n)


## 이름이 아무리 길어도 한 이름이 두 줄로 나뉘지 않는다 (한 줄보다 길 때만 나뉜다).
func test_names_stay_whole() -> void:
	_each_lang(func(lang: String) -> void:
		for W: int in [226, 270]:
			var inner: int = PixelArt.pages(W)[0].y
			var says: Array = DiaryPages.lay([_full_day("2026-09-30")], db, PixelArt.pages(W), 35)[0]["says"].map(func(s: Array) -> String: return s[0])
			for sp in db.list:
				check(says.any(func(l: String) -> bool: return l.contains(Texts.name(sp))) or PixelArt.ink_width("g9", Texts.fmt("diary_birds", Texts.name(sp)) + ",") > inner, "%s %d칸: %s" % [lang, W, Texts.name(sp)]))


## 두 쪽으로 펼치면 앞의 절반(홀수면 하나 더)이 왼쪽이고 나머지는 오른쪽 맨 위에서 시작한다. 날끼리는 겹치지 않는다.
func test_two_pages() -> void:
	var days := range(7, 0, -1).map(func(n: int) -> Dictionary: return _day("2027-01-0%d" % n, {"day": ["pica_serica"], "night": ["bubo_bubo"]}))
	for n in range(1, 8):
		var ps := PixelArt.pages(540)
		var got := DiaryPages.lay(days.slice(0, n), db, ps, 37)
		var left := got.filter(func(o: Dictionary) -> bool: return o["r"].position.x == ps[0].x)
		eq([left.size(), got.size()], [ceili(n / 2.0), n], "%d날: 왼쪽에 절반" % n)
		eq(got[0]["r"].position.y, 37, "첫 날은 머리 바로 아래")
		if n > 1:
			eq([got[left.size()]["r"].position, got[left.size()]["line"]], [Vector2i(ps[1].x, DiaryPages.TOP), -1], "%d날: 오른쪽은 맨 위에서, 점선 없이" % n)
		for i in n:
			for j in i:
				check(not got[i]["r"].intersects(got[j]["r"]), "%d날: %d와 %d가 겹친다" % [n, i, j])
	var one := DiaryPages.lay(days, db, PixelArt.pages(270), 37)
	for i in range(1, 7):
		eq(one[i]["r"].position, Vector2i(one[0]["r"].position.x, one[i - 1]["r"].end.y), "한 쪽이면 차례로 잇는다")
