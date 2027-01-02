extends "res://tests/test_case.gd"
## 종 목록·그림·장소마다의 배경 세 벌·횃대 데이터가 서로 맞는지.


func _db() -> SpeciesDB:
	var db := SpeciesDB.new()
	db.load_file("res://data/species.json")
	return db


func _live_db() -> SpeciesDB:
	var db := _db()
	db.load_life("res://data/life.json", Places.ORDER)
	return db


func _perches(place: String, set_name: String) -> Perches:
	var p := Perches.new()
	p.load_file("%s/%s/perches.json" % [Places.dir(place), set_name])
	return p


func test_species_ids_and_sprites() -> void:
	var db := _db()
	eq(db.list.size(), 105, "105종")
	var re := RegEx.create_from_string("^[a-z]+_[a-z]+$")
	for sp in db.list:
		var id: String = sp["id"]
		check(re.search(id) != null, "%s: ID는 소문자_소문자" % id)
		eq(String(sp["sci"]).to_lower().replace(" ", "_"), id, "%s: ID = 학명" % id)
		check(sp["tex"]["stand"] != null, "%s: 기본 자세 그림" % id)
		check(sp["flight"] in SpeciesDB.FLIGHT_TYPES, "%s: 비행 유형" % id)
	check(db.list.filter(func(sp: Dictionary) -> bool: return sp["plate"] != "").size() >= 10, "수채 도판은 처음 열 종에 있다")


## 새가 오는 달에 그곳에서 하는 행동은 할 자리도 있다. 없으면 도감의 빈칸이 '쌍안경으로 지켜보기'라고 해서 헛되이 기다린다
## (하는 장소를 tools/life_import.py ACTS의 places에 적는다). 땅을 헤치는 행동(soil)은 포장된 길에서 하지 않는다.
func test_every_act_has_a_spot() -> void:
	var db := _db()
	db.load_life("res://data/life.json")
	for place: String in Places.open():
		for set_name in Layout.SET_NAMES:
			var perches := _perches(place, set_name)
			for p in perches.items:
				if p["kind"] == "ground":
					eq(p["id"] in Perches.PAVED, place != "mountain_forest", "%s %s의 %s: 숲의 땅만 흙이다" % [place, set_name, p["id"]])
			for sp in db.list:
				for month in range(1, 13):
					if sp["months_at"][place][month - 1] == 0:
						continue
					var season := Seasons.of_month(month)
					var can := perches.for_species(sp, SpeciesDB.sprite_size(sp, "stand").x, season)
					for a: Dictionary in sp["acts"]:
						if not SpeciesDB.does_at(a.merged({"phases": []}, true), "day", month, place):
							continue
						var spots := can.filter(func(p: Dictionary) -> bool: return SpeciesDB.does_on(a, p))
						if a["air"]:   # 하늘에서 하는 것은 어디서나 한다. 물을 스치는 것은 물이, 내리꽂혔다 오르는 것은 그 횃대가 있어야 한다
							var touches: Array = a["on"] if a.has("rise") else [] if a.has("hover") or a.has("drop") else ["water"]
							spots = perches.items.filter(func(p: Dictionary) -> bool: return Perches.in_season(p, season) and (touches.is_empty() or p["kind"] in touches))
						check(not spots.is_empty() and not (a["soil"] and spots.any(func(p: Dictionary) -> bool: return p["id"] in Perches.PAVED)),
								"%s %s, %d월: %s의 %s을 할 자리" % [place, set_name, month, sp["ko"], a["id"]])


## 철마다 모습이 다른 새는 모습마다 한 번씩 본다: body(종, 종 이름과 모습).
func _each_look(body: Callable) -> void:
	var db := _db()
	db.load_life("res://data/life.json")
	var done := {}
	for month in range(1, 13):
		db.dress(month)
		for sp in db.list:
			var name: String = String(sp["id"]) + ("" if sp.get("look", "") == "" else "-" + sp["look"])
			if not done.has(name):
				done[name] = true
				body.call(sp, name)


## 날개 두 장은 크기가 같아야 번갈아 그려도 몸이 떨리지 않고, 앉은 그림의 발끝 줄과 맞출 줄이 있어야 앉을 때 튀지 않는다.
func test_wing_sprites() -> void:
	_each_look(func(sp: Dictionary, id: String) -> void:
		var up: Texture2D = sp["tex"]["fly"][0]
		var down: Texture2D = sp["tex"]["fly"][1]
		eq(up.get_size(), down.get_size(), "%s: 날개 올림과 내림의 크기" % id)
		var h := up.get_height()
		var row := int(sp["fly_feet_row"])
		check(row > h / 2 and row < h, "%s: fly_feet_row %d (그림 높이 %d)" % [id, row, h])
		eq(SpeciesDB.below_feet(sp, "fly"), h - 1 - row, "%s: 발끝 줄 아래로 내려가는 날개" % id)
		# 날개 올린 그림의 몸은 앉은 그림의 몸 자리에 온다: 다리를 접거나 뒤로 뻗은 만큼(앉은 키의 3분의 1까지) 발끝 줄보다 위에서 끝난다
		var used := up.get_image().get_used_rect()
		var gap := row - (used.end.y - 1)
		check(gap >= 0 and gap <= ceili((SpeciesDB.feet_row(sp) + 1) * 0.34), "%s: 몸 아랫줄이 발끝 줄에서 %d칸 위" % [id, gap]))


## 두 발의 가운데(feet_x)가 횃대의 앉을 점에 온다. 발끝 줄에서 그 점의 양옆 한 칸 안에 발이 있어야 갈대처럼 가는 줄기에 걸친다.
## 나무줄기에만 붙는 새는 그 점이 줄기의 옆면이라 줄기 쪽에는 그림이 없다.
## 날 때와 헤엄칠 때도 같은 만큼 옮겨야 내려앉을 때 튀지 않고, 오른쪽을 볼 때는 좌우가 바뀐다.
func test_feet_on_the_perch_point() -> void:
	_each_look(func(sp: Dictionary, id: String) -> void:
		var img: Image = (sp["tex"]["stand"] as Texture2D).get_image()
		var row := SpeciesDB.feet_row(sp)
		var x := float(sp["feet_x"])
		var left := false
		var right := false
		for c in img.get_width():
			if img.get_pixel(c, row).a > 0.5:
				left = left or (c < x and c + 1.0 >= x - 1.0)
				right = right or (c + 1.0 > x and c <= x + 1.0)
		check(right and (left or sp["perches"] == ["trunk"]), "%s: feet_x %.1f 양옆에 발이 있다" % [id, x])
		near(SpeciesDB.feet_point(sp, "stand", true).x, x, 1e-6, "%s: 왼쪽을 볼 때" % id)
		near(SpeciesDB.feet_point(sp, "stand", false).x, img.get_width() - x, 1e-6, "%s: 오른쪽을 볼 때" % id)
		for pose in ["fly", "swim"]:
			var middle := SpeciesDB.sprite_size(sp, pose).x * 0.5
			near(SpeciesDB.feet_point(sp, pose, true).x - middle, x - img.get_width() * 0.5, 1e-6, "%s: %s 그림도 같은 만큼" % [id, pose]))


## 행동 그림 두 장은 크기가 같고, 발끝 점이 그림 안에 있다. 물 위 그림도 같다.
func test_act_sprites() -> void:
	_each_look(func(sp: Dictionary, id: String) -> void:
		eq(sp["acts"].size(), 2, "%s: 그림이 있는 행동 둘" % id)
		for a: Dictionary in sp["acts"]:
			for act: Dictionary in [a, a["wet"]] if a.has("wet") else [a]:
				var s: Vector2 = act["tex"][0].get_size()
				eq(act["tex"][1].get_size(), s, "%s %s: 두 장의 크기" % [id, a["id"]])
				check(act["feet"][0] >= 0 and act["feet"][0] <= s.x and act["feet"][1] >= 0 and act["feet"][1] < s.y, "%s %s: 발끝 점이 그림 안" % [id, a["id"]]))


## 물에서 놀라면 잠수하는 새: 그림 두 장은 크기가 같고, 발끝 점 아래에는 물결 한 줄만 있다. 이런 새는 물에만 앉는다.
func test_dive_sprites() -> void:
	var divers := []
	_each_look(func(sp: Dictionary, id: String) -> void:
		if sp.has("dive"):
			divers.append(id)
			var s: Vector2 = sp["dive"]["tex"][0].get_size()
			eq(sp["dive"]["tex"][1].get_size(), s, "%s: 잠수하는 두 장의 크기" % id)
			check(sp["dive"]["feet"][0] > 0 and sp["dive"]["feet"][0] < s.x, "%s: 발끝 점이 그림 안" % id)
			eq(int(sp["dive"]["feet"][1]), int(s.y) - 2, "%s: 맨 아랫줄은 물결이다" % id)
			check(sp["tex"]["swim"] != null and sp["perches"] == ["water"], "%s: 물에만 앉는다" % id))
	divers.sort()
	eq(divers, ["aythya_ferina", "cerorhinca_monocerata", "gavia_arctica", "podiceps_cristatus", "podiceps_cristatus-summer", "podiceps_nigricollis", "podiceps_nigricollis-summer", "synthliboramphus_antiquus",
			"tachybaptus_ruficollis", "tachybaptus_ruficollis-winter"], "잠수하는 새")


## 철마다 다른 모습(looks)에는 그림 한 벌과 그 모습인 달이 다 있고 달이 겹치지 않는다. 갈아입었다가 돌아오면 처음 그대로다.
func test_looks_by_month() -> void:
	var db := _db()
	db.load_life("res://data/life.json")
	for sp in db.list:
		var id: String = sp["id"]
		var worn := []
		for look: String in sp.get("looks", {}):
			var at: Dictionary = sp["looks"][look]
			check(at.has("acts"), "%s-%s: 그림이 있다" % [id, look])
			check(not at["months"].is_empty(), "%s-%s: 그 모습인 달이 있다" % [id, look])
			for m in at["months"]:
				check(int(m) in range(1, 13) and not int(m) in worn, "%s-%s: %d월" % [id, look, int(m)])
				worn.append(int(m))
	var was := db.list.map(func(sp: Dictionary) -> Array: return _worn(sp))
	for month in [1, 4, 7, 10]:
		db.dress(month)
		for sp in db.list:
			eq(sp.get("look", ""), SpeciesDB.look_of(sp, month), "%s: %d월의 모습" % [sp["id"], month])
	for i in db.list.size():
		if db.list[i].has("plain"):
			for month in range(1, 13):
				if SpeciesDB.look_of(db.list[i], month) == "":
					db.dress(month)
					eq(_worn(db.list[i]), was[i], "%s: %d월에는 기본 모습" % [db.list[i]["id"], month])


## 지금 입은 그림과 발 자리.
func _worn(sp: Dictionary) -> Array:
	return [sp["tex"]["stand"], sp["tex"]["fly"], sp["tex"]["swim"], sp["feet_row"], sp["feet_x"], sp["fly_feet_row"], sp.get("dive", {}).duplicate(),
			sp["acts"].map(func(a: Dictionary) -> Array: return [a["tex"], a["feet"], a["wet"]["tex"] if a.has("wet") else null])]


func test_three_sets_exist_with_right_shapes() -> void:
	for place: String in Places.open():
		for set_name in Layout.SET_NAMES:
			var dir := "%s/%s" % [Places.dir(place), set_name]
			var what := "%s/%s" % [place, set_name]
			var s: Vector2i = (load(dir + "/index.png") as Texture2D).get_size()
			match set_name:
				"portrait":
					check(s.y > s.x, "%s: 세로형은 세로가 길다 (%s)" % [what, s])
				"square":
					eq(s.x, s.y, what + ": 정사각형")
				"landscape":
					check(s.x > s.y, "%s: 가로형은 가로가 길다 (%s)" % [what, s])
			for palette: String in _palettes():
				# 흐린 그림은 가방 메뉴에서, 발밑 바닥은 장면과 같은 폭으로 화면 높이만큼은 내려갈 수 있게
				for file in ["baked_", "baked_blur_", "ground_", "ground_blur_"]:
					eq(Vector2i((load("%s/%s%s.png" % [dir, file, palette]) as Texture2D).get_size()), s, "%s: %s%s 크기 = index 크기" % [what, file, palette])
					if file.contains("blur"):   # 앱에는 손실 압축으로 넣는다 (tools/bake_palettes.py). 빠뜨리면 앱이 11MB 커진다
						var cfg := ConfigFile.new()
						cfg.load("%s/%s%s.png.import" % [dir, file, palette])
						eq(cfg.get_value("params", "compress/mode", -1), 1, "%s: %s%s은 손실 압축" % [what, file, palette])


## 수채 도판은 손실 압축으로 넣는다 (tools/life_import.py). 0.3.4에서 여섯 장이 무손실로 들어가 앱이 5MB 커졌다.
func test_plates_are_lossy() -> void:
	var files := Array(DirAccess.get_files_at("res://assets/plates")).filter(func(f: String) -> bool: return f.ends_with(".webp.import"))
	check(files.size() >= 45, "도판 %d장" % files.size())
	for f: String in files:
		var cfg := ConfigFile.new()
		cfg.load("res://assets/plates/" + f)
		eq(cfg.get_value("params", "compress/mode", -1), 1, f + ": 손실 압축")


func test_every_species_has_a_perch_kind_in_each_set() -> void:
	for place: String in Places.open():
		for set_name in Layout.SET_NAMES:
			var perches := _perches(place, set_name)
			_each_look(func(sp: Dictionary, id: String) -> void:
				for season in _seasons_of(sp, place):
					check(not perches.for_species(sp, SpeciesDB.sprite_size(sp, "stand").x, season).is_empty(), "%s/%s/%s: %s에 이 벌에 앉을 곳이 있다" % [place, set_name, id, season]))


## 그 새가 그 장소에 오는 계절들.
func _seasons_of(sp: Dictionary, place: String) -> Array:
	return Seasons.ORDER.filter(func(s: String) -> bool: return range(1, 13).any(func(m: int) -> bool: return Seasons.of_month(m) == s and sp["months_at"][place][m - 1] > 0))


## 계절을 적은 횃대에는 그 계절에만 앉는다. 적지 않은 횃대는 늘 있다.
func test_seasonal_perches() -> void:
	var p := Perches.new()
	p.items.assign([{"id": "stubble", "kind": "paddy", "max_w": 80, "seasons": ["autumn", "winter"]}, {"id": "flooded", "kind": "shallow", "max_w": 80, "seasons": ["spring"]}, {"id": "bank", "kind": "grass", "max_w": 70}])
	var sits := func(width: float) -> Array: return Seasons.ORDER.map(func(s: String) -> Array:
		return p.for_species({"perches": ["paddy", "shallow", "grass"]}, width, s).map(func(o: Dictionary) -> String: return o["id"]))
	eq(sits.call(60.0), [["flooded", "bank"], ["bank"], ["stubble", "bank"], ["stubble", "bank"]], "봄, 여름, 가을, 겨울에 앉을 곳")
	eq(sits.call(75.0), [["flooded"], [], ["stubble"], ["stubble"]], "큰 새는 넓은 자리에만")
	check(Perches.in_season({}, "summer"), "아직 앉지 않은 새의 횃대(빈 사전)는 계절을 타지 않는다")


## 아직 갈 수 없는 장소에 처음 나오는 횃대는 도감의 '앉는 곳'과 행동을 볼 수 있는 자리에 적지 않는다.
func test_perches_of_closed_places_are_left_out() -> void:
	for n in range(1, Places.ORDER.size() + 1):
		var places: Array = Places.ORDER.slice(0, n)
		var db := _db()
		db.list[0]["perches"] = Perches.KINDS.duplicate()
		db.load_life("res://data/life.json", places)
		eq(db.list[0]["perches"], Perches.KINDS.filter(func(k: String) -> bool: return Perches.FIRST_IN.get(k, Places.HOME) in places), "갈 곳이 %d곳일 때" % places.size())
		check(db.list.all(func(sp: Dictionary) -> bool: return not sp["perches"].is_empty() or sp["months"].max() == 0), "오는 새는 앉는 곳이 있다")
		eq(db.by_id["pica_serica"]["act_info"]["special"]["on"], ["ground", "grass"] + (["mud"] if "tidal_flat" in places else []) + (["sand"] if "sea" in places else []), "갈 곳이 %d곳일 때 까치가 뛰는 자리" % places.size())
		for sp in db.list:
			for a: Dictionary in sp["act_info"].values():
				check(a["on"].all(func(k: String) -> bool: return Perches.open_in(k, places)) or a["on"].all(func(k: String) -> bool: return not Perches.open_in(k, places)),
						"갈 곳이 %d곳일 때 %s의 %s: 못 가는 곳의 횃대가 섞여 있지 않다" % [places.size(), sp["ko"], a["id"]])


func test_perches_inside_scene() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for place: String in Places.open():
		for set_name in Layout.SET_NAMES:
			var scene := Rect2(Vector2.ZERO, (load("%s/%s/index.png" % [Places.dir(place), set_name]) as Texture2D).get_size())
			for p in _perches(place, set_name).items:
				var what := "%s/%s/%s" % [place, set_name, p["id"]]
				check(p["kind"] in Perches.KINDS, what + ": 횃대 종류")
				check(not p.has("seasons") or (p["seasons"].size() in [1, 2, 3] and p["seasons"].all(func(s: String) -> bool: return s in Seasons.ORDER)), what + ": 계절 이름")
				check(scene.encloses(Perches.bounds(p)), what + ": 장면 안")
				for i in 20:
					check(Perches.bounds(p).grow(0.001).has_point(Perches.point_on(p, rng)), what + ": 고른 점이 횃대 위")
				if p["shape"] == "area":   # 넓은 자리는 양 끝을 줄여서 고를 수 있다
					for i in 20:
						var at := Perches.point_on(p, rng, 4.0)
						check(at.x >= p["rect"][0] + 4.0 and at.x <= p["rect"][2] - 4.0, what + ": 양 끝을 줄이고 고른다")


func test_palettes_cover_every_set() -> void:
	for place: String in Places.open():
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Places.dir(place) + "/palettes.json"))
		eq(data["seasons"], Seasons.ORDER, place + ": 계절 넷이 차례대로 있다")
		var day: Array = data["palettes"]["summer"]["day"]
		for season in Seasons.ORDER:
			for name in ["day", "dawn", "evening", "night"]:
				check(data["palettes"][season].has(name), "%s: %s %s 색표가 있다" % [place, season, name])
				eq((data["palettes"][season][name] as Array).size(), day.size(), "%s: %s %s 색 수가 여름 낮과 같다" % [place, season, name])
		for key in TimeOfDay.KEYS:
			check((data["order"] as Array).has(key[1]), "%s: 시간대 %s 색표가 order에 있다" % [place, key[1]])
		for set_name in Layout.SET_NAMES:
			for file in ["index", "index_spring", "index_autumn", "index_winter"]:   # 계절 그림이 없으면 늘 index를 쓴다
				var path := "%s/%s/%s.png" % [Places.dir(place), set_name, file]
				if not ResourceLoader.exists(path):
					continue
				var img: Image = (load(path) as Texture2D).get_image()
				img.convert(Image.FORMAT_R8)
				var top := 0
				for y in range(0, img.get_height(), 3):
					for x in range(0, img.get_width(), 3):
						top = maxi(top, int(round(img.get_pixel(x, y).r * 255.0)))
				check(top < day.size(), "%s/%s %s: 색 번호가 색표 안에 있다 (최대 %d, 색 %d개)" % [place, set_name, file, top, day.size()])


## 구운 그림 이름의 뒤쪽: <계절>_<시간대>
func _palettes() -> Array:
	var out := []
	for season in Seasons.ORDER:
		for p in ["day", "dawn", "evening", "night"]:
			out.append("%s_%s" % [season, p])
	return out


func test_acts_in_their_time() -> void:
	# 행동마다 하는 시간대와 달(when)을, 종마다 밤에 앉는 곳(night_on)을 따로 정할 수 있다. 새는 언제 오든 할 행동이 하나는 있다
	check(SpeciesDB.does_at({"phases": [], "months": []}, "night", 7), "때를 안 적은 행동은 아무 때나 한다")
	var spring := {"phases": ["dawn", "day"], "months": [2, 3, 4]}
	check(SpeciesDB.does_at(spring, "day", 3) and not SpeciesDB.does_at(spring, "night", 3) and not SpeciesDB.does_at(spring, "day", 7), "때를 적은 행동은 그 달 그 시간대에만 한다")
	check(SpeciesDB.does_at({"phases": [], "months": [12, 1]}, "night", 12), "달만 적으면 시간대는 아무 때나")
	var woods := {"phases": [], "months": [], "places": ["mountain_forest"]}
	check(SpeciesDB.does_at(woods, "day", 1, "mountain_forest") and not SpeciesDB.does_at(woods, "day", 1, Places.HOME) and SpeciesDB.does_at(woods, "day", 1), "장소를 적은 행동은 그곳에서만 한다")
	var db := _db()
	db.load_life("res://data/life.json")
	for sp in db.list:
		var id: String = sp["id"]
		for a: Dictionary in sp["acts"]:
			for p in a["phases"]:
				check(p in Arrivals.PHASES, "%s %s: 시간대 이름 %s" % [id, a["id"], p])
			for m in a["months"]:
				check(m in range(1, 13), "%s %s: %d월" % [id, a["id"], m])
			for p: String in a["places"]:
				check(sp["months_at"].has(p) and sp["months_at"][p].max() > 0, "%s %s: 그 새가 오는 장소를 적었다 (%s)" % [id, a["id"], p])
		for month in range(1, 13):
			for phase: String in Arrivals.PHASES:
				if int(sp["months"][month - 1]) > 0 and int(sp["active"][phase]) > 0:
					check(sp["acts"].any(func(o: Dictionary) -> bool: return not o["air"] and o["on"].is_empty() and SpeciesDB.does_at(o, phase, month)),
							"%s: %d월 %s에도 하는 행동이 있다" % [id, month, phase])
		check(sp["alone"].all(func(m: Variant) -> bool: return m is int and m >= 1 and m <= 12), "%s: 혼자 지내는 달 %s" % [id, sp["alone"]])
		for k in sp.get("night_on", []):
			check(k in sp["perches"], "%s: 밤에 앉는 곳 %s" % [id, k])
	eq(db.by_id["troglodytes_troglodytes"]["act_info"]["special"]["places"], ["mountain_forest"], "바위가 그려진 굴뚝새의 행동은 공원의 자전거길에서 나오지 않는다")
	# 큰 새도 앉는 곳으로 적은 데는 그 새가 오는 장소 어디엔가 다 있다 (단서 쪽의 '앉는 곳'이 맞게)
	for set_name in Layout.SET_NAMES:
		var perches := {}
		for place: String in Places.open():
			perches[place] = _perches(place, set_name)
		_each_look(func(sp: Dictionary, name: String) -> void:
			var width := SpeciesDB.sprite_size(sp, "stand").x
			var can := []
			for place: String in perches:
				for season in _seasons_of(sp, place):
					can.append_array(perches[place].for_species(sp, width, season).map(func(p: Dictionary) -> String: return p["kind"]))
			for k in sp["perches"]:
				check(k in can, "%s: %s(%d칸)가 %s에 앉을 수 있다" % [set_name, name, int(width), k]))


## 땅에서 어치와 지빠귀 무리는 커도 뛰고, 까치와 할미새와 찌르레기는 걷는다 (근거.md '걷는 새와 뛰는 새')
func test_hoppers_and_walkers() -> void:
	var db := _db()
	for id: String in ["garrulus_glandarius", "cyanopica_cyanus", "turdus_naumanni", "turdus_hortulorum", "passer_montanus"]:
		check(SpeciesDB.hops(db.by_id[id]), "%s: 뛴다" % id)
	for id: String in ["pica_serica", "corvus_macrorhynchos", "motacilla_alba", "motacilla_grandis", "spodiopsar_cineraceus", "streptopelia_orientalis", "corvus_frugilegus", "alauda_arvensis"]:
		check(not SpeciesDB.hops(db.by_id[id]), "%s: 걷는다" % id)
	check(not SpeciesDB.hops({"length_cm": 18, "gait": "walk"}), "작아도 걷는다고 적은 새는 걷는다")
	for sp in db.list:
		check(String(sp.get("gait", "hop")) in ["hop", "walk"], "%s: gait는 hop이나 walk (%s)" % [sp["id"], sp.get("gait", "")])


## 구별할 곳을 짚는 칸: 앉은 그림과 헤엄치는 그림, 철마다의 모습마다 하나에서 세 칸이 있고 그 칸은 비어 있지 않다. 그림을 고치면 여기서 걸린다.
func test_marked_cells() -> void:
	var db := _live_db()
	for m in range(1, 13):
		db.dress(m)
		for sp in db.list:
			for pose: String in ["stand", "swim"]:
				var what := "%d월의 %s %s" % [m, sp["id"], pose]
				var tex: Texture2D = sp["tex"][pose]
				var spots := SpeciesDB.points(sp, pose)
				check(spots.is_empty() if tex == null else spots.size() in [1, 2, 3], "%s: 짚는 칸 %d개" % [what, spots.size()])
				for p: Array in spots:
					check(PixelArt.FROM.has(p[2]) and SpeciesDB.picture(tex).get_pixel(p[0], p[1]).a > 0.0, "%s: 짚는 칸 %s" % [what, p])


## 철마다 모습이 다른 새: 지난 달의 그림과 구별 포인트를 지금 입은 모습과 상관없이 찾는다.
func test_looks_of_other_months() -> void:
	var db := _live_db()
	var then := _live_db()
	var changed := 0
	for m in range(1, 13):
		then.dress(m)
		for i in db.list.size():
			eq(SpeciesDB.stand_in(db.list[i], m).resource_path, then.list[i]["tex"]["stand"].resource_path, "%d월의 그림" % m)
			for lang: String in ["ko", "en"]:
				Texts.lang = lang
				eq(Texts.mark(db.list[i], m), Texts.mark(then.list[i]), "%d월의 구별 포인트" % m)
				changed += int(Texts.mark(db.list[i], m) != Texts.mark(db.list[i]))
	Texts.lang = "ko"
	check(changed > 0 and Texts.mark(db.by_id["anas_platyrhynchos"], 1).contains("초록 머리") and not Texts.mark(db.by_id["anas_platyrhynchos"], 8).contains("초록 머리"), "여름 깃의 청둥오리에는 초록 머리가 없다")
	Texts.lang = ""


func test_dex_text_for_every_species() -> void:
	# 도감 글(`05_도감 글.md` → data/dex_ko.json): 종마다 몸길이·상태·설명이 있고, 설명은 한 문장에서 세 문장, 100자 안팎
	# 영어(`05_도감 글.md` → data/dex_en.json)도 그렇다
	var db := _db()
	db.load_text("res://data/dex_ko.json", "ko")
	db.load_text("res://data/dex_en.json", "en")
	for path in ["res://data/dex_ko.json", "res://data/dex_en.json"]:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		for id in data["species"]:
			check(db.by_id.has(id), "%s의 %s가 종 목록에 있다" % [path, id])
	for sp in db.list:
		var t: Dictionary = sp["text"]["ko"]
		var id: String = sp["id"]
		check(String(t["length"]).ends_with("cm"), "%s: 몸길이" % id)
		check(String(t["status"]) != "" and not String(t["status"]).contains("("), "%s: 상태(괄호 설명은 note로 나눈다)" % id)
		check(String(t["note"]) == "" or String(t["note"]).begins_with("("), "%s: 상태의 괄호 설명" % id)
		var desc := String(t["desc"])
		check(desc.ends_with("다."), "%s: 설명은 '-다.'로 끝난다" % id)
		check(desc.count("다. ") <= 2, "%s: 설명은 한 문장에서 세 문장" % id)
		check(desc.length() >= 50 and desc.length() <= 110, "%s: 설명 길이 %d자" % [id, desc.length()])
		var en: Dictionary = sp["text"]["en"]
		check(String(en["length"]).ends_with(" cm"), "%s: 영어 몸길이" % id)
		check(String(en["status"]) != "", "%s: 영어 상태" % id)
		check(String(en["desc"]).ends_with(".") and String(en["desc"]).count(". ") <= 2, "%s: 영어 설명은 한 문장에서 세 문장" % id)
		check((String(t["note"]) == "") == (String(en["note"]) == ""), "%s: 괄호 설명은 두 언어에 함께 있다" % id)