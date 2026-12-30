extends "res://tests/test_case.gd"
## '지금 여기서': 장소마다 올 수 있는 새의 목록과 표시, 달이 바뀐 알림 (Here).

const PARK := "urban_river_park"
const WOODS := "mountain_forest"


func _list() -> Array:
	var db := SpeciesDB.new()
	db.load_file("res://data/species.json")
	db.load_life("res://data/life.json", Places.ORDER)
	return db.list


func _ids(birds: Array, want := "*") -> Array:
	return birds.filter(func(b: Dictionary) -> bool: return want == "*" or b["mark"] == want).map(func(b: Dictionary) -> String: return b["sp"]["id"])


func test_december_list() -> void:
	var list := _list()
	var day := Here.birds(list, 12, "day", PARK)
	eq(day.size(), 31, "12월 낮 하천 공원에 올 수 있는 새")
	var by_month := _ids(day, "month")
	by_month.sort()
	eq(by_month, ["anas_crecca", "anas_platyrhynchos", "aythya_ferina", "cyanopica_cyanus", "emberiza_elegans", "fulica_atra", "suthora_webbiana", "tachybaptus_ruficollis"], "12월에 자주 보이는 새")
	eq(_ids(day, "phase"), [], "낮에는 시간대 표시가 없다")
	eq(_ids(day).slice(0, 8).all(func(id: String) -> bool: return id in by_month), true, "표시가 붙은 새가 앞에 온다")
	var night := Here.birds(list, 12, "night", PARK)
	var active := _ids(night, "phase")
	active.sort()
	eq(night.size(), 6, "12월 밤에 올 수 있는 새")
	eq(active, ["nycticorax_nycticorax", "otus_semitorques"], "밤에 활발한 새")
	eq(_ids(night, "month"), ["anas_platyrhynchos", "anas_crecca"], "밤에도 12월에 자주 보이는 새")
	eq(_ids(night).slice(2, 4), _ids(night, "month"), "시간대 표시, 달 표시, 나머지 차례다")


## 장소마다 오는 새가 다르다: 물새는 숲에 없고, 어치와 올빼미는 하천 공원에 없고, 숲의 밤에는 올빼미 둘뿐이다.
## 장소를 안 정하면 어느 한 곳에서라도 볼 수 있는 새가 다 나온다.
func test_each_place_has_its_own_birds() -> void:
	var list := _list()
	var park := _ids(Here.birds(list, 12, "day", PARK))
	var woods := _ids(Here.birds(list, 12, "day", WOODS))
	eq(woods.size(), 19, "12월 낮 산과 숲에 올 수 있는 새")
	check("anas_platyrhynchos" in park and not "anas_platyrhynchos" in woods, "청둥오리는 하천 공원에만 온다")
	check("garrulus_glandarius" in woods and not "garrulus_glandarius" in park, "어치는 산과 숲에만 온다")
	check(Here.birds(list, 12, "day").size() == list.filter(func(sp: Dictionary) -> bool: return sp["id"] in park or sp["id"] in woods).size(), "장소를 안 정하면 둘을 합친 것이다")
	for month in range(1, 13):
		var night := _ids(Here.birds(list, month, "night", WOODS))
		night.sort()
		eq(night, ["otus_semitorques", "strix_nivicolum"], "%d월 밤의 산과 숲" % month)
	for sp: Dictionary in list:
		eq(sp["months"], range(12).map(func(m: int) -> int: return maxi(sp["months_at"][PARK][m], sp["months_at"][WOODS][m])), "%s: 도감의 열두 달은 두 장소 가운데 큰 값이다" % sp["id"])
		check(sp["months"].max() > 0, "%s: 어느 장소에선가 온다" % sp["id"])


## 목록에 있는 새는 그때 정말 오고, 없는 새는 오지 않는다 (Arrivals의 무게와 같은 말을 한다).
func test_list_matches_arrivals() -> void:
	var list := _list()
	for place: String in Places.ORDER:
		for month in range(1, 13):
			for phase: String in Here.PHASES:
				var what := "%s %d월 %s" % [place, month, phase]
				var ids := _ids(Here.birds(list, month, phase, place))
				var can := list.filter(func(sp: Dictionary) -> bool: return Arrivals.weight(sp, month, [phase, phase, 0.0], place) > 0.0).map(func(sp: Dictionary) -> String: return sp["id"])
				var sorted := ids.duplicate()
				sorted.sort()
				can.sort()
				eq(sorted, can, what)
				check(not ids.is_empty(), what + "에 올 새가 있다")
				for i in 40:
					var hour: float = {"dawn": 5.75, "day": 12.0, "evening": 18.5, "night": 23.0}[phase]
					check(list[Arrivals.pick(list, month, hour, i / 40.0, place)]["id"] in ids, what + ": 뽑힌 새가 목록에 있다")


## 새벽이나 해 질 녘이 밤과 섞이는 시각에도 목록에 없는 새는 오지 않는다. 섞인 무게로만 고르면 밤의 처음과 마지막 30분 남짓에 낮의 새가 온다.
func test_only_listed_birds_come() -> void:
	var list := _list()
	for place: String in Places.ORDER:
		for month: int in [6, 12]:
			for i in 56:
				var hour := 4.45 + 0.1 * i if i < 26 else 17.0 + 0.1 * (i - 26)   # 색표의 시각에서 빛깔이 섞이는 두 때
				var ids := _ids(Here.birds(list, month, TimeOfDay.phase(hour), place))
				for k in 30:
					var id: String = list[Arrivals.pick(list, month, hour, (k + 0.5) / 30.0, place)]["id"]
					check(id in ids, "%s %d월 색표의 시각 %.2f: 목록에 없는 %s" % [place, month, hour, id])


func test_order_is_by_weight_within_a_mark() -> void:
	for place: String in Places.ORDER:
		var last := {}
		for b: Dictionary in Here.birds(_list(), 5, "evening", place):
			var w := Arrivals.weight(b["sp"], 5, ["evening", "evening", 0.0], place)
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
	eq(ids.call(4, 5), ["rare", ["anas_platyrhynchos", "fulica_atra", "anas_crecca"]], "그것도 없으면 드물어진 새")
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
					var s := HereSheet.sheet(PARK, list, c, month, p, "night", TimeOfDay.sun_times(month, 15), look)
					var paper := Rect2i(HereSheet.spot(s["paper"].size, look, Vector2i(v[0], v[1]), _bottom(v)), s["paper"].size)
					check(Rect2i(4, v[2] + 4, v[0] - 8, _bottom(v) - v[2] - 4).encloses(paper), "%s: 화면 안에 있다 %s" % [what, paper])
					check(not paper.grow(2).intersects(_gear(v)), "%s: 톱니에 닿지 않는다 %s" % [what, paper])
					var many: int = Here.birds(list, month, p, PARK).size()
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


## 폰과 폴더블과 태블릿에서는 아무것도 빠지지 않는다: 하늘 그림, 제목 아래 줄, 표시 풀이, 모든 새. 좁은 화면에서도 글과 새는 다 보인다.
## 갈 곳이 둘이면 단추가 한 줄 늘어, 노치가 있는 폰과 태블릿에서는 시간대의 하늘 그림이 빠진다. 장소의 풍경과 글은 그대로다.
## 폭이 1080화소인 폰은 높이(2340~2520)와 카메라 구멍의 자리가 기계마다 달라서 여럿을 다 본다.
func test_common_screens_show_everything() -> void:
	var list := _list()
	for v: Array in [VIEWS[2], VIEWS[3], VIEWS[6]]:
		for places: Array in [[PARK], Places.ORDER] if v != VIEWS[3] else [[PARK]]:
			var look := HereSheet.fit(list, 3, Vector2i(v[0], v[1]), v[2], _bottom(v), _gear(v), places)
			check(look["shape"]["sub"] and look["shape"]["key"] != "" and look["cap"] >= look["most"] and look["side"] >= HereSheet.CELL_TIGHT, "%d×%d, 장소 %d곳: %s" % [v[0], v[1], places.size(), look])
	for month in range(1, 13):
		for v: Array in [VIEWS[0], VIEWS[1], VIEWS[8], VIEWS[9], VIEWS[10]]:
			var both := HereSheet.fit(list, month, Vector2i(v[0], v[1]), v[2], _bottom(v), _gear(v), Places.ORDER)
			check(both["shape"]["view"] and both["shape"]["sub"] and both["shape"]["key"] != "" and both["cap"] >= both["most"] and both["side"] >= HereSheet.CELL_OK, "%d×%d, %d월, 장소 둘: %s" % [v[0], v[1], month, both])
		for high: int in [585, 600, 606, 630]:
			for top: int in [0, 15, 22, 29, 33, 40]:
				var v := [270, high, top]
				var phone := HereSheet.fit(list, month, Vector2i(270, high), top, _bottom(v), _gear(v), Places.ORDER)
				check(phone["shape"]["view"] and phone["shape"]["sub"] and phone["shape"]["key"] != "" and phone["cap"] >= phone["most"] and phone["side"] >= HereSheet.CELL_TIGHT, "폰 270×%d (노치 %d), %d월: %s" % [high, top, month, phone])
	for v: Array in [VIEWS[0], VIEWS[1], VIEWS[8], VIEWS[9], VIEWS[10], VIEWS[11]]:
		var look := _look(list, 3, v)
		check(look["shape"]["sky"] and look["shape"]["sub"] and look["shape"]["key"] == "g9" and look["cap"] >= look["most"] and look["side"] >= HereSheet.CELL_OK, "%d×%d: %s" % [v[0], v[1], look])
	eq(HereSheet.fit(list, 12, Vector2i(270, 110), 0, 47, Rect2i(237, 8, 21, 22)), {}, "한 줄도 둘 데가 없으면 두지 않는다")
	eq(HereSheet.fit_cells(22, 236, 130, 24), {"cols": 8, "side": 28}, "폰: 한 줄에 여덟")
	eq(HereSheet.fit_cells(5, 236, 130, 24)["side"], HereSheet.CELL_MAX, "적으면 가장 큰 칸")
	eq([HereSheet.fit_cells(32, 236, 118, 24), HereSheet.fit_cells(32, 236, 118, 24, 220)], [{"cols": 8, "side": 26}, {"cols": 9, "side": 25}], "글이 더 넓은 종이를 바라면 한 줄에 더 놓는다")
	eq([HereSheet.fit_cells(30, 152, 134, 22, 144), HereSheet.fit_cells(30, 152, 134, 22, 143 + HereSheet.SLACK + 1)], [{"cols": 6, "side": 23}, {}], "글이 몇 칸만 더 넓으면 봐준다")


## 큰 새는 부리와 머리 쪽이 남고, 작은 새는 통째로 보인다.
func test_portrait() -> void:
	for sp in _list():
		var src := Rect2i(SpeciesDB.used_rect(sp["tex"]["stand"])).size
		var used := HereSheet.portrait(sp["tex"]["stand"], 26).get_used_rect()
		check(used.size.x >= mini(src.x, 16) and used.size.y >= mini(src.y, 20), "%s: %s 가운데 %s" % [sp["id"], src, used.size])
		if src.x <= 24 and src.y <= 24:
			eq(used.size, src, "%s: 통째로 보인다" % sp["id"])
		eq(HereSheet.portrait(sp["tex"]["stand"], 26, true).get_used_rect(), used, "%s: 그림자도 같은 모양" % sp["id"])


## 찾은 새만 색으로 나온다. 광고로 색만 본 새는 도감의 격자에서처럼 그림자다.
func test_only_found_birds_have_colour() -> void:
	var list := _list()
	var look := _look(list, 12, VIEWS[0])
	var sheet := func(c: Collection) -> PackedByteArray: return HereSheet.sheet(PARK, list, c, 12, "day", "day", TimeOfDay.sun_times(12, 15), look)["img"].get_data()
	var id: String = Here.birds(list, 12, "day", PARK)[0]["sp"]["id"]
	var none := Collection.new()
	var peeked := Collection.new()
	peeked.peek(id)
	var found := Collection.new()
	found.photo(id, "2026-12-20")
	check(sheet.call(peeked) == sheet.call(none), "광고로 색만 본 새는 못 찾은 새와 같다")
	check(sheet.call(found) != sheet.call(none), "찾은 새는 다르다")


## 장소 단추의 풍경은 장소마다 계절마다 다르다.
func test_place_pictures() -> void:
	var seen := []
	for place: String in Places.open():
		for month: int in [4, 7, 10, 1]:
			var name := "place_%s_%s" % [place, Seasons.of_month(month)]
			check(name in HereSheet.files(month), name + ": 미리 읽는 그림에 있다")
			var img := FieldArt.file(name)
			eq(img.get_size(), Vector2i(160, HereSheet.SKY_H), name + ": 크기")
			check(not img.get_data() in seen, name + ": 다른 장소나 계절과 다른 그림이다")
			seen.append(img.get_data())


## 갈 수 있는 장소가 둘이면 어느 화면에나 장소 단추가 있고, 장소와 시간대를 바꿔 봐도 단추는 제자리다. 글은 종이와 제 단추를 넘지 않고 서로 겹치지 않는다.
func test_place_buttons() -> void:
	var list := _list()
	var c := Collection.new()
	c.photo("pica_serica", "2026-12-20")
	for lang: String in ["ko", "en"]:
		Texts.lang = lang
		for v: Array in VIEWS + [[200, 320, 0]]:
			var look := HereSheet.fit(list, 12, Vector2i(v[0], v[1]), v[2], _bottom(v), _gear(v), Places.ORDER)
			var buttons := []
			for place: String in Places.ORDER:
				for p: String in Here.PHASES:
					var what := "%s %s %s %d×%d (노치 %d)" % [lang, place, p, v[0], v[1], v[2]]
					PixelArt.drawn = []
					var s := HereSheet.sheet(place, list, c, 12, p, "night", TimeOfDay.sun_times(12, 15), look, PARK)
					var texts: Array = PixelArt.drawn.filter(func(t: Array) -> bool: return t[1].size.x > 0)
					PixelArt.drawn = null
					var paper := Rect2i(HereSheet.spot(s["paper"].size, look, Vector2i(v[0], v[1]), _bottom(v)), s["paper"].size)
					check(Rect2i(4, v[2] + 4, v[0] - 8, _bottom(v) - v[2] - 4).encloses(paper) and not paper.grow(2).intersects(_gear(v)), "%s: 화면 안에서 톱니를 비켜 있다 %s" % [what, paper])
					var tabs := []
					tabs.append_array(s["places"])
					tabs.append_array(s["phases"])
					eq(s["places"].size(), 2, what + ": 장소 단추")
					for i in tabs.size():
						check(s["paper"].grow(-1).encloses(tabs[i]), "%s: %d번 단추가 종이 안에 있다 %s" % [what, i, tabs[i]])
						check(s["birds"].all(func(r: Rect2i) -> bool: return not r.intersects(tabs[i])), "%s: %d번 단추가 새 칸과 겹친다" % [what, i])
					var at := tabs.map(func(r: Rect2i) -> Rect2i: return Rect2i(r.position + paper.position, r.size))
					check(buttons.is_empty() or buttons == at, what + ": 단추가 제자리에 있다")
					buttons = at
					for i in texts.size():
						var box: Rect2i = s["paper"].grow(-HereSheet.PAD)
						for t: Rect2i in tabs:
							if t.has_point(texts[i][1].get_center()):
								box = t.grow_individual(-2, 0, -2, 1)
						check(texts[i][1].position.x >= box.position.x and texts[i][1].end.x <= box.end.x, "%s: '%s' 글이 넘친다" % [what, texts[i][0]])
						for j in i:
							check(texts[j][2] != texts[i][2] or not texts[i][1].intersects(texts[j][1]), "%s: '%s'와 '%s'가 겹친다" % [what, texts[i][0], texts[j][0]])
	Texts.lang = ""
	eq(HereSheet.fit(list, 12, Vector2i(270, 110), 0, 47, Rect2i(237, 8, 21, 22), Places.ORDER), {}, "한 줄도 둘 데가 없으면 두지 않는다")


## 보고 있는 다른 장소의 단추만 '산과 숲으로 가기'가 된다. 제목도 거기 있지 않으니 '지금 오는 새'라고 하지 않는다.
func test_go_button() -> void:
	var list := _list()
	var look := HereSheet.fit(list, 12, Vector2i(270, 600), 0, _bottom([270, 600]), _gear([270, 600, 0]), Places.ORDER)
	Texts.lang = "ko"
	for place: String in Places.ORDER:
		PixelArt.drawn = []
		HereSheet.sheet(place, list, Collection.new(), 12, "day", "day", TimeOfDay.sun_times(12, 15), look, PARK)
		var says: Array = PixelArt.drawn.map(func(t: Array) -> String: return t[0])
		PixelArt.drawn = null
		eq("산과 숲으로 가기" in says, place == WOODS, place + ": 가기 단추")
		check(not "하천 공원으로 가기" in says, "지금 있는 곳으로 가는 단추는 없다")
		eq("지금 오는 새" in says, place == PARK, place + ": 제목")
	Texts.lang = ""
