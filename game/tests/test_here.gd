extends "res://tests/test_case.gd"
## '지금 여기서': 장소마다 올 수 있는 새의 목록과 표시, 달이 바뀐 알림 (Here).

const PARK := "urban_river_park"
const WOODS := "mountain_forest"


func _list() -> Array:
	var db := SpeciesDB.new()
	db.load_file("res://data/species.json")
	db.load_life("res://data/life.json", Places.ORDER)
	return db.list


## 그림이 아직 없는 장소의 단추에는 산과 숲의 그림을 넣고 본다.
func _init() -> void:
	for place: String in Places.ORDER:
		for season in Seasons.ORDER:
			var name := "place_%s_%s" % [place, season]
			if not ResourceLoader.exists(FieldArt.DIR + name + ".png"):
				FieldArt._cache[name] = FieldArt.file("place_mountain_forest_" + season)


func _ids(birds: Array, want := "*") -> Array:
	return birds.filter(func(b: Dictionary) -> bool: return want == "*" or b["mark"] == want).map(func(b: Dictionary) -> String: return b["sp"]["id"])


func test_december_list() -> void:
	var list := _list()
	var day := Here.birds(list, 12, "day", PARK)
	eq(day.size(), 58, "12월 낮 하천 공원에 올 수 있는 새")
	var by_month := _ids(day, "month")
	by_month.sort()
	eq(by_month, ["aix_galericulata", "anas_crecca", "anas_platyrhynchos", "aythya_ferina", "cyanopica_cyanus", "emberiza_elegans", "fringilla_montifringilla", "fulica_atra", "mergus_merganser",
			"suthora_webbiana", "tachybaptus_ruficollis"], "12월에 자주 보이는 새")
	eq(_ids(day, "phase"), [], "낮에는 시간대 표시가 없다")
	eq(_ids(day).slice(0, by_month.size()).all(func(id: String) -> bool: return id in by_month), true, "표시가 붙은 새가 앞에 온다")
	var night := Here.birds(list, 12, "night", PARK)
	var active := _ids(night, "phase")
	active.sort()
	eq(night.size(), 8, "12월 밤에 올 수 있는 새")
	eq(active, ["bubo_bubo", "nycticorax_nycticorax", "otus_semitorques"], "밤에 활발한 새")
	eq(_ids(night, "month"), ["anas_platyrhynchos", "anas_crecca"], "밤에도 12월에 자주 보이는 새")
	eq(_ids(night).slice(active.size(), active.size() + 2), _ids(night, "month"), "시간대 표시, 달 표시, 나머지 차례다")


## 장소마다 오는 새가 다르다: 물새는 숲에 없고, 어치와 올빼미는 하천 공원에 없고, 숲의 밤에는 올빼미과뿐이다(솔부엉이는 4월에 와서 10월에, 소쩍새는 4월에 와서 9월에 떠난다).
## 겨울의 도요와 물떼새는 갯벌에만 오고, 밤에도 펄에서 먹이를 찾는다. 장소를 안 정하면 어느 한 곳에서라도 볼 수 있는 새가 다 나온다.
func test_each_place_has_its_own_birds() -> void:
	var list := _list()
	var park := _ids(Here.birds(list, 12, "day", PARK))
	var woods := _ids(Here.birds(list, 12, "day", WOODS))
	eq(woods.size(), 40, "12월 낮 산과 숲에 올 수 있는 새")
	check("anas_platyrhynchos" in park and not "anas_platyrhynchos" in woods, "청둥오리는 하천 공원에만 온다")
	check("garrulus_glandarius" in woods and not "garrulus_glandarius" in park, "어치는 산과 숲에만 온다")
	var all := {}
	for place: String in Places.ORDER:
		for id: String in _ids(Here.birds(list, 12, "day", place)):
			all[id] = all.get(id, []) + [place]
	eq(Here.birds(list, 12, "day").size(), all.size(), "장소를 안 정하면 모두 합친 것이다")
	for id: String in ["haematopus_ostralegus", "pluvialis_squatarola", "numenius_arquata", "calidris_alpina"]:
		eq(all.get(id), ["tidal_flat"], "%s: 갯벌에만 온다" % id)
		check(range(1, 13).all(func(m: int) -> bool: return id in _ids(Here.birds(list, m, "night", "tidal_flat"))), "%s: 밤에도 펄에 있다" % id)
	eq(all.get("chroicocephalus_ridibundus"), [PARK, "tidal_flat", "sea"], "붉은부리갈매기는 강에도 온다")
	for id: String in ["histrionicus_histrionicus", "mergus_serrator", "urile_pelagicus", "gavia_arctica", "monticola_solitarius"]:
		eq(all.get(id), ["sea"], "%s: 바다에만 온다" % id)
	for month in range(1, 13):
		var night := _ids(Here.birds(list, month, "night", WOODS))
		night.sort()
		var owls := ["bubo_bubo", "otus_semitorques", "strix_nivicolum"] + (["ninox_japonica"] if month in range(4, 11) else []) + (["otus_sunia"] if month in range(4, 10) else [])
		owls.sort()
		eq(night, owls, "%d월 밤의 산과 숲" % month)
	for sp: Dictionary in list:
		eq(sp["months"], range(12).map(func(m: int) -> int: return Places.ORDER.map(func(p: String) -> int: return sp["months_at"][p][m]).max()), "%s: 도감의 열두 달은 장소들 가운데 큰 값이다" % sp["id"])
		check(sp["months"].max() > 0, "%s: 어느 장소에선가 온다" % sp["id"])


## 목록에 있는 새는 그때 정말 오고, 없는 새는 오지 않는다 (Arrivals의 무게와 같은 말을 한다).
func test_list_matches_arrivals() -> void:
	var list := _list()
	for place: String in Places.open():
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
	for place: String in Places.open():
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
	eq(ids.call(2, 3), ["new", ["hirundo_rustica", "turdus_hortulorum", "thinornis_dubius", "numenius_madagascariensis", "limosa_lapponica", "calidris_tenuirostris"]], "3월에는 제비와 되지빠귀와 꼬마물떼새와 도요 셋이 온다")
	eq(ids.call(3, 4), ["new", ["oriolus_chinensis", "ninox_japonica", "phylloscopus_inornatus", "otus_sunia", "xenus_cinereus", "numenius_phaeopus", "anarhynchus_mongolus"]], "4월에는 꾀꼬리와 솔부엉이와 노랑눈썹솔새와 소쩍새, 도요 둘과 왕눈물떼새가 온다")
	eq(ids.call(4, 5), ["common", ["egretta_garzetta", "oriolus_chinensis", "ninox_japonica", "phylloscopus_inornatus", "otus_sunia"]], "새로 오는 새가 없으면 자주 보이게 된 새")
	eq(ids.call(5, 6), ["rare", ["phylloscopus_inornatus", "periparus_ater", "chloris_sinica", "pluvialis_squatarola", "calidris_alpina",
			"limosa_lapponica", "calidris_tenuirostris", "xenus_cinereus", "numenius_phaeopus", "tringa_nebularia", "anarhynchus_mongolus"]], "그것도 없으면 드물어진 새")
	eq(ids.call(12, 3), ["new", ["hirundo_rustica", "turdus_hortulorum", "thinornis_dubius", "numenius_madagascariensis", "limosa_lapponica", "calidris_tenuirostris"]], "몇 달 만에 켜도 두 달을 바로 견준다")


## 찾은 새의 이름은 둘까지 적고 나머지는 '외 1종', 못 찾은 새는 수만. 영어는 달 이름을 다 적는다.
func test_month_change_line() -> void:
	var list := _list()
	var c := Collection.new()
	Texts.lang = "ko"
	eq(Texts.month_change(Here.change(list, 2, 3), 3, c), "3월이에요. 새로 오는 새: 못 찾은 새 6종")
	c.photo("hirundo_rustica", "2026-05-01")
	eq(Texts.month_change(Here.change(list, 2, 3), 3, c), "3월이에요. 새로 오는 새: 제비, 못 찾은 새 5종")
	c.photo("turdus_hortulorum", "2026-05-01")
	eq(Texts.month_change(Here.change(list, 2, 3), 3, c), "3월이에요. 새로 오는 새: 제비, 되지빠귀, 못 찾은 새 4종")
	eq(Texts.month_change({}, 1, c), "", "달라진 새가 없으면 아무 말도 하지 않는다")
	var many := {"kind": "rare", "birds": list.slice(0, 5)}
	for sp: Dictionary in list.slice(0, 3):
		c.photo(sp["id"], "2026-05-01")
	eq(Texts.month_change(many, 10, c), "10월이에요. 드물어진 새: %s, %s 외 1종, 못 찾은 새 2종" % [list[0]["ko"], list[1]["ko"]], "이름은 둘까지, 나머지는 수로")
	Texts.lang = "en"
	eq(Texts.month_change(Here.change(list, 2, 3), 3, c), "March is here. New arrivals: Barn Swallow, Grey-backed Thrush, plus 4 not yet found")
	eq(Texts.month_change(many, 10, c), "October is here. Now rare: %s, %s and 1 more, plus 2 not yet found" % [list[0]["en"], list[1]["en"]])
	for id: String in ["thinornis_dubius", "numenius_madagascariensis", "limosa_lapponica", "calidris_tenuirostris"]:
		c.photo(id, "2026-05-01")
	eq(Texts.month_change(Here.change(list, 2, 3), 3, c), "March is here. New arrivals: Barn Swallow, Grey-backed Thrush and 4 more", "다 찾았으면 못 찾은 새를 적지 않는다")
	Texts.lang = "ko"
	eq(Texts.month_change(Here.change(list, 2, 3), 3, c), "3월이에요. 새로 오는 새: 제비, 되지빠귀 외 4종")
	Texts.lang = "en"
	eq(Texts.month_change(many, 10, Collection.new()), "October is here. Now rare: 5 not yet found")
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
	[600, 540, 0], [640, 400, 0], [600, 270, 0], [579, 226, 0], [270, 287, 0], [270, 287, 16], [360, 266, 0], [270, 200, 0], [270, 585, 26], [270, 585, 38], [240, 533, 20]]


func _look(list: Array, month: int, v: Array, places := [PARK]) -> Dictionary:
	return HereSheet.fit(list, month, Vector2i(v[0], v[1]), v[2], _bottom(v), _gear(v), places)


## 새가 more종 더 들어온 셈 친 목록: 12월 낮에 하천 공원에 오는 새들을 ID만 바꿔 되풀이한다.
func _more(list: Array, more: int) -> Array:
	var day := Here.birds(list, 12, "day", PARK)
	var out := list.duplicate()
	for i in more:
		var sp: Dictionary = day[i % day.size()]["sp"].duplicate()
		sp["id"] = "%s_%d" % [sp["id"], i]
		out.append(sp)
	return out


func _bottom(v: Array) -> int:   # 가방 윗단에서 6칸 위
	return int(v[1] * 1160.0 / 2400.0) - 6


func _gear(v: Array) -> Rect2i:
	return Rect2i(v[0] - 33, 8 + v[2], 21, 22)


## 어느 화면, 어느 시간대에서나 종이가 화면 안에 있고 톱니에 닿지 않으며, 칸과 단추가 종이 안에서 겹치지 않는다. 새가 훨씬 많아져도 그렇다.
## 시간대를 바꾸거나 쪽을 넘겨도 단추는 제자리고, 쪽마다의 새를 이으면 목록이 된다. 쪽을 넘기면 새 칸과 넘기는 단추 말고는 한 칸도 달라지지 않는다.
func test_sheet_fits_the_screen() -> void:
	for lang: String in ["ko", "en"]:
		Texts.lang = lang
		for month: int in [3, 4, 9, 12]:
			for v: Array in VIEWS:
				_check_pages(_list_now, month, v, Here.PHASES)
	Texts.lang = "ko"
	for more: int in [7, 65]:
		var list := _more(_list_now, more)
		for i: int in [1, 2, 4, 10, 11, 13]:
			_check_pages(list, 12, VIEWS[i], ["evening", "night"])
	Texts.lang = ""


var _list_now := _list()


func _check_pages(list: Array, month: int, v: Array, phases: Array) -> void:
	var c := Collection.new()
	c.photo("pica_serica", "2026-12-20")
	var look := _look(list, month, v)
	var buttons := []
	var turners := [Rect2i(), Rect2i()]   # 넘기는 단추 둘의 화면 자리
	for p: String in phases:
		var ids := _ids(Here.birds(list, month, p, PARK))
		var many := HereSheet.pages(ids.size(), look)
		var seen := []
		var size := Vector2i.ZERO
		var rest: Image = null   # 첫 쪽의 종이에서 넘기는 단추를 지운 것
		for page in many:
			var what := "%s %d종 %d월 %s %d×%d (노치 %d) %d/%d쪽" % [Texts.current(), list.size(), month, p, v[0], v[1], v[2], page + 1, many]
			PixelArt.drawn = []
			var s := HereSheet.sheet(PARK, list, c, month, p, "night", TimeOfDay.sun_times(month, 15), look, "", page)
			var count: Array = PixelArt.drawn.filter(func(t: Array) -> bool: return String(t[0]).replace(" ", "") == "%d/%d" % [page + 1, many])
			PixelArt.drawn = null
			var paper := Rect2i(HereSheet.spot(s["paper"].size, look, Vector2i(v[0], v[1]), _bottom(v)), s["paper"].size)
			eq([s["page"], s["pages"]], [page, many], what)
			check(size == Vector2i.ZERO or size == paper.size, what + ": 쪽마다 종이의 크기가 같다")
			size = paper.size
			check(Rect2i(4, v[2] + 4, v[0] - 8, _bottom(v) - v[2] - 4).encloses(paper) and paper.end.y == _bottom(v), "%s: 화면 안에 있다 %s" % [what, paper])
			check(not paper.grow(2).intersects(_gear(v)), "%s: 톱니에 닿지 않는다 %s" % [what, paper])
			if many > 1:
				rest = _check_split(s, look, rest, what)
			eq(s["first"], seen.size(), what + ": 이 쪽의 첫 새")
			seen.append_array(s["list"].slice(s["first"], s["first"] + s["birds"].size()).map(func(sp: Dictionary) -> String: return sp["id"]))
			var all := []
			all.append_array(s["birds"])
			all.append_array(s["phases"].map(func(r: Rect2i) -> Rect2i: return r.grow_individual(0, 0, -1, 0)))   # 이웃한 단추는 테두리 한 줄을 같이 쓴다
			all.append_array(s["knobs"].filter(func(r: Rect2i) -> bool: return r.has_area()))
			for i in all.size():
				check(s["paper"].grow(-1).encloses(all[i]), "%s: %d번 칸이 종이 안에 있다 %s" % [what, i, all[i]])
				for j in i:
					check(not all[i].intersects(all[j]), "%s: %d번과 %d번 칸이 겹친다" % [what, i, j])
			var at: Array = s["phases"].map(func(r: Rect2i) -> Rect2i: return Rect2i(r.position + paper.position, r.size))
			check(buttons.is_empty() or buttons == at, what + ": 단추가 제자리에 있다")
			buttons = at
			eq(s["knobs"].map(func(r: Rect2i) -> bool: return r.has_area()), [page > 0, page < many - 1] if many > 1 else [], what + ": 넘길 쪽이 있는 데만 누를 수 있다")
			for k in s["knobs"].size():
				if s["knobs"][k].has_area():
					var r := Rect2i(s["knobs"][k].position + paper.position, s["knobs"][k].size)
					check(not turners[k].has_area() or turners[k].size == r.size and turners[k].position.x == r.position.x, what + ": 넘기는 단추가 제자리에 있다")
					turners[k] = r
					for t: Array in count:
						var gap: int = s["knobs"][k].position.x - t[1].end.x if k == 1 else t[1].position.x - s["knobs"][k].end.x
						check(gap >= (3 if many < 10 else 2), "%s: '%s'가 넘기는 단추에서 %d칸이다" % [what, t[0], gap])   # 열 쪽이 넘는 것은 가장 작은 창뿐이다
		eq(seen, ids, "%d×%d %s: 쪽마다의 새를 이으면 목록이다" % [v[0], v[1], p])


## 여러 쪽일 때: 새 칸은 두 창 안에만 있고, 창은 넘기는 단추를 가리지 않고, 옆 쪽의 새 칸은 창 밖에 있다. 쪽마다 종이(rest: 앞 쪽의 것)는 넘기는 단추 말고는 그대로다.
func _check_split(s: Dictionary, look: Dictionary, rest: Image, what: String) -> Image:
	var wide: Rect2i = s["windows"][0]
	var last: Rect2i = s["windows"][1]
	var knobs := Rect2i(last.end.x, last.position.y, wide.end.x - last.end.x, last.size.y)
	check(s["paper"].grow(-1).encloses(wide.merge(last)) and not wide.intersects(last) and wide.position.x == last.position.x, "%s: 두 창이 종이 안에 있다 %s" % [what, s["windows"]])
	for r: Rect2i in s["knobs"]:
		check(not r.has_area() or knobs.encloses(r.grow_individual(0, 0, 0, 1)), "%s: 새 칸이 넘기는 단추 %s 위로 지나가지 않는다 %s" % [what, r, knobs])
	var cells: Rect2i = s["cells"].get_used_rect()
	check(wide.merge(last).grow_individual(0, 0, 2, 0).encloses(cells) and cells.size.x <= wide.size.x, "%s: 새 칸 %s이 창 %s 안에 있다" % [what, cells, s["windows"]])   # 표시는 옆 칸 위로 두 칸까지 나온다
	for r: Rect2i in s["birds"]:
		check((wide if r.end.y < last.position.y else last).encloses(r), "%s: 새 칸 %s이 창에 다 보인다" % [what, r])
	var paper: Image = s["bare"].duplicate()
	paper.fill_rect(knobs, Color.BLACK)
	check(rest == null or paper.get_data() == rest.get_data(), what + ": 쪽을 넘겨도 종이와 글은 그대로다")
	return paper


## 폰과 폴더블과 태블릿에서는 새가 백 종이 되어도 아무것도 빠지지 않는다: 하늘 그림, 풍경 그림, 제목 아래 줄, 표시 풀이. 좁은 폰은 하늘 그림이, 작은 폰은 그림이 빠져도 글은 남는다.
func test_common_screens_show_everything() -> void:
	for more: int in [0, 7, 65]:
		var list := _more(_list_now, more)
		for month: int in range(1, 13) if more == 0 else [3, 12]:
			for v: Array in VIEWS:
				var what := "%d월 %d×%d (노치 %d) %d종" % [month, v[0], v[1], v[2], list.size()]
				var shape: Dictionary = _look(list, month, v, Places.ORDER)["shape"]
				if v[0] >= 270 and v[1] >= 400 and v[1] != 480:
					check(shape["sky"] and shape["view"], what + ": 그림이 다 있다")
				elif v[0] >= 213 and v[1] >= 533:
					check(shape["view"], what + ": 장소 그림은 있다")
				if v[0] >= 213 and v[1] >= 426 or v[0] >= 579:
					check(shape["sub"] and shape["key"] != "", what + ": 글이 다 있다")
				elif v[1] >= 426:
					check(shape["key"] != "", what + ": 표시 풀이는 있다")
	for month: int in range(1, 13):   # 폭이 1080화소인 폰은 높이(2340~2520)와 카메라 구멍의 자리가 기계마다 달라서 여럿을 다 본다
		for high: int in [585, 600, 606, 630]:
			for top: int in [0, 15, 22, 29, 33, 40]:
				var phone := _look(_list_now, month, [270, high, top], Places.ORDER)
				check(phone["shape"]["sky"] and phone["shape"]["view"] and phone["shape"]["sub"] and phone["shape"]["key"] != "", "폰 270×%d (노치 %d), %d월: %s" % [high, top, month, phone])
	eq(HereSheet.fit(_list_now, 12, Vector2i(270, 110), 0, 47, Rect2i(237, 8, 21, 22)), {}, "한 줄도 둘 데가 없으면 두지 않는다")


## 한꺼번에 다 들어가면 칸을 크게 잡고, 안 들어가면 쪽 수를 가장 적게, 그다음에 칸을 크게 잡는다.
func test_cells() -> void:
	eq(HereSheet.fit_cells(22, 236, 130), {"cols": 8, "side": 28, "lines": 3}, "폰: 한 줄에 여덟")
	eq(HereSheet.fit_cells(5, 236, 130)["side"], HereSheet.CELL_MAX, "적으면 가장 큰 칸")
	eq(HereSheet.fit_cells(40, 236, 90), {}, "다 안 들어가면 한 쪽으로 하지 않는다")
	eq(HereSheet.fit_pages(40, 236, 90, 0, 18), {"cols": 8, "side": 27, "lines": 3}, "폰: 스물한 마리씩 두 쪽")
	eq(HereSheet.fit_pages(48, 236, 90, 0, 18), {"cols": 9, "side": 25, "lines": 3}, "더 많으면 칸을 줄여 두 쪽에 넣는다")
	eq(HereSheet.fit_pages(40, 236, 40, 0, 18), {}, "한 쪽에 너무 적게 들어가면 나누지 않는다")
	var look := {"cols": 9, "side": 25, "lines": 3}
	eq([1, 27, 28, 48, 49].map(func(n: int) -> int: return HereSheet.pages(n, look)), [1, 1, 2, 2, 3], "스물일곱까지는 한 쪽, 여러 쪽이면 스물넷씩")


## 큰 새는 부리와 머리 쪽이 남고, 작은 새는 통째로 보인다.
func test_portrait() -> void:
	for sp in _list():
		var src := Rect2i(SpeciesDB.used_rect(sp["tex"]["stand"])).size
		var used := HereSheet.portrait(sp["tex"]["stand"], 26).get_used_rect()
		check(used.size.x >= mini(src.x, 16) and used.size.y >= mini(src.y, 20), "%s: %s 가운데 %s" % [sp["id"], src, used.size])
		if src.x <= 24 and src.y <= 24:
			eq(used.size, src, "%s: 통째로 보인다" % sp["id"])
		for side: int in [22, 24, 26]:   # 부리가 아주 긴 새도 얼굴이 칸 밖으로 잘리지 않는다
			var img := HereSheet.portrait(sp["tex"]["stand"], side)
			var crown := img.get_region(Rect2i(0, img.get_used_rect().position.y, side, 2)).get_used_rect()
			check(crown.position.x <= side - 9, "%s: %d칸에서 정수리가 %d칸부터" % [sp["id"], side, crown.position.x])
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


## 갈 수 있는 장소가 둘 이상이면 어느 화면에나 장소 단추가 있고, 장소와 시간대를 바꿔 봐도, 다른 장소에 가 있어도 단추는 제자리다. 하나만 홀쭉하지 않고, 글은 종이와 제 단추를 넘지 않고 서로 겹치지 않는다.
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
					eq(s["places"].size(), Places.ORDER.size(), what + ": 장소 단추")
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
			for k in Places.ORDER.size():
				var phase: String = Here.PHASES[k % Here.PHASES.size()]
				var what := "%s %d×%d (노치 %d), 지금 %s %s" % [lang, v[0], v[1], v[2], Places.ORDER[k], phase]
				PixelArt.drawn = []
				var s := HereSheet.sheet(Places.ORDER[k], list, c, 12, phase, phase, TimeOfDay.sun_times(12, 15), look, Places.ORDER[k])
				var texts: Array = PixelArt.drawn
				PixelArt.drawn = null
				var up := HereSheet.spot(s["paper"].size, look, Vector2i(v[0], v[1]), _bottom(v))
				eq((s["places"] + s["phases"]).map(func(r: Rect2i) -> Rect2i: return Rect2i(r.position + up, r.size)), buttons, what + ": 단추가 제자리에 있다")
				var wide: Array = s["places"].map(func(r: Rect2i) -> int: return r.size.x)
				check(wide.min() >= 0.6 * wide.max(), "%s: 홀쭉한 단추가 있다 %s" % [what, wide])
				for i in s["places"].size() if s["paper"].size.x - 2 * HereSheet.PAD >= (149 if lang == "ko" else 185) else 0:   # 더 좁은 종이에는 이름만 적는다
					var n := str(Here.birds(list, 12, phase, Places.ORDER[i]).size())
					check(texts.any(func(t: Array) -> bool: return t[0] == n and s["places"][i].encloses(t[1])), "%s: %d번 단추에 종 수가 있다" % [what, i])
	Texts.lang = ""
	eq(HereSheet.fit(list, 12, Vector2i(270, 110), 0, 47, Rect2i(237, 8, 21, 22), Places.ORDER), {}, "한 줄도 둘 데가 없으면 두지 않는다")


## 보고 있는 다른 장소의 단추만 붉고, 종 수 대신 꺾쇠가 붙는다. 제목도 거기 있지 않으니 '지금 오는 새'라고 하지 않는다.
func test_go_button() -> void:
	var list := _list()
	Texts.lang = "ko"
	for v: Array in [[270, 600, 0], [360, 800, 0]]:
		var look := HereSheet.fit(list, 12, Vector2i(v[0], v[1]), 0, _bottom(v), _gear(v), Places.ORDER)
		for place: String in Places.ORDER:
			PixelArt.drawn = []
			var s := HereSheet.sheet(place, list, Collection.new(), 12, "day", "day", TimeOfDay.sun_times(12, 15), look, PARK)
			var says: Array = PixelArt.drawn.map(func(t: Array) -> String: return t[0])
			var on_tab: Array = PixelArt.drawn.filter(func(t: Array) -> bool: return s["places"][Places.ORDER.find(place)].encloses(t[1]) and t[1].size.x > 0).map(func(t: Array) -> String: return t[0])
			PixelArt.drawn = null
			var what := "%d×%d %s" % [v[0], v[1], place]
			var red: Array = s["places"].map(func(r: Rect2i) -> bool: return s["img"].get_pixel(r.position.x + 2, r.end.y - 5).is_equal_approx(HereSheet._c("seal")))
			eq(red, Places.ORDER.map(func(p: String) -> bool: return p == place and p != PARK), what + ": 붉은 단추")
			eq(on_tab, [Texts.pick(Texts.PLACES[place])] if place != PARK else ["여기", "하천 공원", str(Here.birds(list, 12, "day", PARK).size())], what + ": 누른 단추의 글")
			eq("지금 오는 새" in says, place == PARK, what + ": 제목")
	Texts.lang = ""
