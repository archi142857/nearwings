extends "res://tests/test_case.gd"
## '지금 여기서': 올 수 있는 새의 목록과 표시, 달이 바뀐 알림 (Here).

func _list() -> Array:
	var db := SpeciesDB.new()
	db.load_file("res://data/species.json")
	db.load_life("res://data/life.json")
	return db.list


func _ids(birds: Array, want := "*") -> Array:
	return birds.filter(func(b: Dictionary) -> bool: return want == "*" or b["mark"] == want).map(func(b: Dictionary) -> String: return b["sp"]["id"])


func test_december_list() -> void:
	var list := _list()
	var day := Here.birds(list, 12, "day")
	eq(day.size(), 20, "12월 낮에 올 수 있는 새")
	var by_month := _ids(day, "month")
	by_month.sort()
	eq(by_month, ["anas_platyrhynchos", "fulica_atra", "phoenicurus_auroreus", "suthora_webbiana"], "12월에 자주 보이는 새")
	eq(_ids(day, "phase"), [], "낮에는 시간대 표시가 없다")
	eq(_ids(day).slice(0, 4).all(func(id: String) -> bool: return id in by_month), true, "표시가 붙은 새가 앞에 온다")
	var night := Here.birds(list, 12, "night")
	var active := _ids(night, "phase")
	active.sort()
	eq(night.size(), 5, "12월 밤에 올 수 있는 새")
	eq(active, ["nycticorax_nycticorax", "otus_semitorques"], "밤에 활발한 새")
	eq(_ids(night, "month"), ["anas_platyrhynchos"], "밤에도 12월에 자주 보이는 새")
	eq(_ids(night).slice(0, 3).slice(-1), ["anas_platyrhynchos"], "시간대 표시, 달 표시, 나머지 차례다")


## 목록에 있는 새는 그때 정말 오고, 없는 새는 오지 않는다 (Arrivals의 무게와 같은 말을 한다).
func test_list_matches_arrivals() -> void:
	var list := _list()
	for month in range(1, 13):
		for phase: String in Here.PHASES:
			var ids := _ids(Here.birds(list, month, phase))
			var can := list.filter(func(sp: Dictionary) -> bool: return Arrivals.weight(sp, month, [phase, phase, 0.0]) > 0.0).map(func(sp: Dictionary) -> String: return sp["id"])
			var sorted := ids.duplicate()
			sorted.sort()
			can.sort()
			eq(sorted, can, "%d월 %s" % [month, phase])
			check(not ids.is_empty(), "%d월 %s에 올 새가 있다" % [month, phase])


## 새벽이나 해 질 녘이 밤과 섞이는 시각에도 목록에 없는 새는 오지 않는다. 섞인 무게로만 고르면 밤의 처음과 마지막 30분 남짓에 낮의 새가 온다.
func test_only_listed_birds_come() -> void:
	var list := _list()
	for month: int in [6, 12]:
		for i in 56:
			var hour := 4.45 + 0.1 * i if i < 26 else 17.0 + 0.1 * (i - 26)   # 색표의 시각에서 빛깔이 섞이는 두 때
			var ids := _ids(Here.birds(list, month, TimeOfDay.phase(hour)))
			for k in 30:
				var id: String = list[Arrivals.pick(list, month, hour, (k + 0.5) / 30.0)]["id"]
				check(id in ids, "%d월 색표의 시각 %.2f: 목록에 없는 %s" % [month, hour, id])


func test_order_is_by_weight_within_a_mark() -> void:
	var birds := Here.birds(_list(), 5, "evening")
	var last := {}
	for b: Dictionary in birds:
		var w := Arrivals.weight(b["sp"], 5, ["evening", "evening", 0.0])
		check(w <= last.get(b["mark"], 99.0), "%s: 같은 표시 안에서는 잘 오는 새부터" % b["sp"]["id"])
		last[b["mark"]] = w


func test_month_change() -> void:
	var list := _list()
	var ids := func(was: int, now: int) -> Array:
		var c := Here.change(list, was, now)
		return [c.get("kind", ""), c.get("birds", []).map(func(sp: Dictionary) -> String: return sp["id"])]
	eq(ids.call(12, 1), ["", []], "달라지는 새가 없는 달")
	eq(ids.call(2, 3), ["new", ["hirundo_rustica"]], "3월에는 제비가 온다")
	eq(ids.call(3, 4)[0], "common", "새로 오는 새가 없으면 자주 보이게 된 새")
	eq(ids.call(4, 5), ["rare", ["anas_platyrhynchos", "fulica_atra"]], "그것도 없으면 드물어진 새")
	eq(ids.call(12, 3), ["new", ["hirundo_rustica"]], "몇 달 만에 켜도 두 달을 바로 견준다")


## 찾은 새의 이름은 둘까지, 못 찾은 새는 수만. 영어는 달 이름을 다 적는다.
func test_month_change_line() -> void:
	var list := _list()
	var c := Collection.new()
	Texts.lang = "ko"
	eq(Texts.month_change(Here.change(list, 2, 3), 3, c), "3월이에요. 새로 오는 새: 못 찾은 새 1종")
	c.photo("hirundo_rustica", "2026-05-01")
	eq(Texts.month_change(Here.change(list, 2, 3), 3, c), "3월이에요. 새로 오는 새: 제비")
	eq(Texts.month_change({}, 1, c), "", "달라진 새가 없으면 아무 말도 하지 않는다")
	var many := {"kind": "rare", "birds": list.slice(0, 5)}
	for sp: Dictionary in list.slice(0, 3):
		c.photo(sp["id"], "2026-05-01")
	eq(Texts.month_change(many, 10, c), "10월이에요. 드물어진 새: %s, %s, 못 찾은 새 2종" % [list[0]["ko"], list[1]["ko"]])
	Texts.lang = "en"
	eq(Texts.month_change(Here.change(list, 2, 3), 3, c), "March is here. New arrivals: Barn Swallow")
	eq(Texts.here_mark("month", 12, "night"), "Common in December")
	eq(Texts.month_phase(12, "evening"), "December dusk")
	Texts.lang = ""


## 마지막으로 공원을 본 달이 도감 파일에 남는다. 0.2.5까지의 파일이나 이상한 값이면 0이다.
func test_month_is_kept() -> void:
	var path := "user://test_month.json"
	wipe(path)
	var c := Collection.new()
	c.load_file(path)
	eq(c.month, 0, "처음에는 모른다")
	c.month = 11
	c.save()
	c = Collection.new()
	c.load_file(path)
	eq(c.month, 11, "적은 달을 다시 읽는다")
	for odd: String in ["\"11\"", "[3]", "null", "99", "-4"]:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string("{\"schema\": 3, \"species\": {}, \"month\": %s}" % odd)
		f.close()
		c.load_file(path)
		check(c.month >= 0 and c.month <= 12, "이상한 값 %s도 읽는다 (%d)" % [odd, c.month])
	wipe(path)


# 칸으로 잰 화면: 폭, 높이, 노치. 폰, 폴더블 바깥 화면, 좁은 폰, 짧은 폰, 태블릿, 펼친 폴더블, 가로 태블릿, 가로 폰, 나눈 창
const VIEWS := [[270, 600, 0], [270, 600, 24], [226, 579, 20], [213, 533, 0], [200, 440, 0], [250, 444, 0], [270, 480, 0], [240, 426, 0], [320, 512, 0],
	[600, 540, 0], [640, 400, 0], [600, 270, 0], [579, 226, 0], [270, 287, 0], [270, 287, 16], [360, 266, 0], [270, 200, 0]]


func _look(list: Array, month: int, v: Array) -> Dictionary:
	return HereSheet.fit(list, month, Vector2i(v[0], v[1]), v[2], _bottom(v), _gear(v))


func _bottom(v: Array) -> int:   # 가방 윗단에서 6칸 위
	return int(v[1] * 1160.0 / 2400.0) - 6


func _gear(v: Array) -> Rect2i:
	return Rect2i(v[0] - 33, 8 + v[2], 21, 22)


## 어느 화면, 어느 시간대에서나 종이가 화면 안에 있고 톱니에 닿지 않으며, 칸과 단추가 종이 안에서 겹치지 않는다. 시간대를 바꿔도 단추는 제자리다.
func test_sheet_fits_the_screen() -> void:
	var list := _list()
	var c := Collection.new()
	c.photo("pica_serica", "2026-12-20")
	for lang: String in ["ko", "en"]:
		Texts.lang = lang
		for month: int in [3, 9, 12]:
			for v: Array in VIEWS:
				var look := _look(list, month, v)
				var buttons := []
				for p: String in Here.PHASES:
					var what := "%s %d월 %s %d×%d (노치 %d)" % [lang, month, p, v[0], v[1], v[2]]
					var s := HereSheet.sheet("urban_river_park", list, c, month, p, "night", TimeOfDay.sun_times(month, 15), look)
					var paper := Rect2i(HereSheet.spot(s["paper"].size, look, Vector2i(v[0], v[1]), _bottom(v)), s["paper"].size)
					check(Rect2i(4, v[2] + 4, v[0] - 8, _bottom(v) - v[2] - 4).encloses(paper), "%s: 화면 안에 있다 %s" % [what, paper])
					check(not paper.grow(2).intersects(_gear(v)), "%s: 톱니에 닿지 않는다 %s" % [what, paper])
					var many: int = Here.birds(list, month, p).size()
					eq(s["birds"].size(), many if many <= look["cap"] else look["cap"] - 1, what + ": 새의 수")
					var all := []
					all.append_array(s["birds"])
					all.append_array(s["phases"].map(func(r: Rect2i) -> Rect2i: return r.grow_individual(0, 0, -1, 0)))   # 이웃한 단추는 테두리 한 줄을 같이 쓴다
					for i in all.size():
						check(s["paper"].grow(-1).encloses(all[i]), "%s: %d번 칸이 종이 안에 있다 %s" % [what, i, all[i]])
						for j in i:
							check(not all[i].intersects(all[j]), "%s: %d번과 %d번 칸이 겹친다" % [what, i, j])
					var at: Array = s["phases"].map(func(r: Rect2i) -> Rect2i: return Rect2i(r.position + paper.position, r.size))
					check(buttons.is_empty() or buttons == at, what + ": 단추가 제자리에 있다")
					buttons = at
	Texts.lang = ""


## 폰과 폴더블과 태블릿에서는 아무것도 빠지지 않는다: 하늘 그림, 제목 아래 줄, 표시 풀이, 모든 새.
func test_common_screens_show_everything() -> void:
	var list := _list()
	for v: Array in [VIEWS[0], VIEWS[1], VIEWS[2], VIEWS[3], VIEWS[8], VIEWS[9], VIEWS[10], VIEWS[11]]:
		var look := _look(list, 3, v)
		check(look["shape"]["sky"] and look["shape"]["sub"] and look["shape"]["key"] == "g9" and look["cap"] >= look["most"] and look["side"] >= HereSheet.CELL_OK, "%d×%d: %s" % [v[0], v[1], look])
	eq(HereSheet.fit(list, 12, Vector2i(270, 110), 0, 47, Rect2i(237, 8, 21, 22)), {}, "한 줄도 둘 데가 없으면 두지 않는다")
	eq(HereSheet.fit_cells(22, 236, 130, 24), {"cols": 8, "side": 28}, "폰: 한 줄에 여덟")
	eq(HereSheet.fit_cells(5, 236, 130, 24)["side"], HereSheet.CELL_MAX, "적으면 가장 큰 칸")


## 큰 새는 부리와 머리 쪽이 남고, 작은 새는 통째로 보인다.
func test_portrait() -> void:
	for sp in _list():
		var src := Rect2i(SpeciesDB.used_rect(sp["tex"]["stand"])).size
		var used := HereSheet.portrait(sp["tex"]["stand"], 26).get_used_rect()
		check(used.size.x >= mini(src.x, 16) and used.size.y >= mini(src.y, 20), "%s: %s 가운데 %s" % [sp["id"], src, used.size])
		if src.x <= 24 and src.y <= 24:
			eq(used.size, src, "%s: 통째로 보인다" % sp["id"])
		eq(HereSheet.portrait(sp["tex"]["stand"], 26, true).get_used_rect(), used, "%s: 그림자도 같은 모양" % sp["id"])
