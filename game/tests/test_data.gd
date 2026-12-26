extends "res://tests/test_case.gd"
## 종 목록·그림·배경 세 벌·횃대 데이터가 서로 맞는지.

const HABITAT := "res://assets/habitats/urban_river_park"


func _db() -> SpeciesDB:
	var db := SpeciesDB.new()
	db.load_file("res://data/species.json")
	return db


func _perches(set_name: String) -> Perches:
	var p := Perches.new()
	p.load_file("%s/%s/perches.json" % [HABITAT, set_name])
	return p


func test_species_ids_and_sprites() -> void:
	var db := _db()
	eq(db.list.size(), 21, "0.2.0은 21종")
	var re := RegEx.create_from_string("^[a-z]+_[a-z]+$")
	for sp in db.list:
		var id: String = sp["id"]
		check(re.search(id) != null, "%s: ID는 소문자_소문자" % id)
		eq(String(sp["sci"]).to_lower().replace(" ", "_"), id, "%s: ID = 학명" % id)
		check(sp["tex"]["stand"] != null, "%s: 기본 자세 그림" % id)
		check(sp["flight"] in SpeciesDB.FLIGHT_TYPES, "%s: 비행 유형" % id)
	check(db.list.filter(func(sp: Dictionary) -> bool: return sp["plate"] != "").size() >= 10, "수채 도판은 처음 열 종에 있다")


## 날개 두 장은 크기가 같아야 번갈아 그려도 몸이 떨리지 않고, 앉은 그림의 발끝 줄과 맞출 줄이 있어야 앉을 때 튀지 않는다.
func test_wing_sprites() -> void:
	for sp in _db().list:
		var id: String = sp["id"]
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
		check(gap >= 0 and gap <= ceili((SpeciesDB.feet_row(sp) + 1) * 0.34), "%s: 몸 아랫줄이 발끝 줄에서 %d칸 위" % [id, gap])


## 두 발의 가운데(feet_x)가 횃대의 앉을 점에 온다. 발끝 줄에서 그 점의 양옆 한 칸 안에 발이 있어야 갈대처럼 가는 줄기에 걸친다.
## 나무줄기에만 붙는 새는 그 점이 줄기의 옆면이라 줄기 쪽에는 그림이 없다.
## 날 때와 헤엄칠 때도 같은 만큼 옮겨야 내려앉을 때 튀지 않고, 오른쪽을 볼 때는 좌우가 바뀐다.
func test_feet_on_the_perch_point() -> void:
	for sp in _db().list:
		var id: String = sp["id"]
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
			near(SpeciesDB.feet_point(sp, pose, true).x - middle, x - img.get_width() * 0.5, 1e-6, "%s: %s 그림도 같은 만큼" % [id, pose])


func test_three_sets_exist_with_right_shapes() -> void:
	for set_name in Layout.SET_NAMES:
		var img: Image = (load("%s/%s/index.png" % [HABITAT, set_name]) as Texture2D).get_image()
		var s := img.get_size()
		match set_name:
			"portrait":
				check(s.y > s.x, "세로형은 세로가 길다 (%s)" % str(s))
			"square":
				eq(s.x, s.y, "정사각형")
			"landscape":
				check(s.x > s.y, "가로형은 가로가 길다 (%s)" % str(s))
		for palette: String in _palettes():
			var baked: Texture2D = load("%s/%s/baked_%s.png" % [HABITAT, set_name, palette])
			eq(Vector2i(baked.get_size()), s, "%s: 구운 %s 그림 크기 = index 크기" % [set_name, palette])
			var blur: Texture2D = load("%s/%s/baked_blur_%s.png" % [HABITAT, set_name, palette])   # 가방 메뉴에서 흐린 공원
			eq(Vector2i(blur.get_size()), s, "%s: 흐린 %s 그림 크기 = index 크기" % [set_name, palette])
			for g in ["ground", "ground_blur"]:   # 가방 메뉴의 발밑 바닥: 장면과 같은 폭, 화면 높이만큼은 내려갈 수 있게
				var tex: Texture2D = load("%s/%s/%s_%s.png" % [HABITAT, set_name, g, palette])
				eq(Vector2i(tex.get_size()), s, "%s: %s_%s 크기 = 장면 크기" % [set_name, g, palette])


func test_every_species_has_a_perch_kind_in_each_set() -> void:
	var db := _db()
	for set_name in Layout.SET_NAMES:
		var perches := _perches(set_name)
		for sp in db.list:
			var w := SpeciesDB.sprite_size(sp, "stand").x
			check(not perches.for_species(sp, w).is_empty(), "%s/%s: 이 벌에 앉을 곳이 있다" % [set_name, sp["id"]])


func test_perches_inside_scene() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for set_name in Layout.SET_NAMES:
		var size: Vector2 = Vector2((load("%s/%s/index.png" % [HABITAT, set_name]) as Texture2D).get_size())
		var scene := Rect2(Vector2.ZERO, size)
		for p in _perches(set_name).items:
			check(p["kind"] in Perches.KINDS, "%s/%s: 횃대 종류" % [set_name, p["id"]])
			check(scene.encloses(Perches.bounds(p)), "%s/%s: 장면 안" % [set_name, p["id"]])
			for i in 20:
				check(Perches.bounds(p).grow(0.001).has_point(Perches.point_on(p, rng)), "%s/%s: 고른 점이 횃대 위" % [set_name, p["id"]])
			if p["shape"] == "area":   # 넓은 자리는 양 끝을 줄여서 고를 수 있다
				for i in 20:
					var at := Perches.point_on(p, rng, 4.0)
					check(at.x >= p["rect"][0] + 4.0 and at.x <= p["rect"][2] - 4.0, "%s/%s: 양 끝을 줄이고 고른다" % [set_name, p["id"]])


func test_palettes_cover_every_set() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HABITAT + "/palettes.json"))
	eq(data["seasons"], Seasons.ORDER, "계절 넷이 차례대로 있다")
	var day: Array = data["palettes"]["summer"]["day"]
	for season in Seasons.ORDER:
		for name in ["day", "dawn", "evening", "night"]:
			check(data["palettes"][season].has(name), "%s %s 색표가 있다" % [season, name])
			eq((data["palettes"][season][name] as Array).size(), day.size(), "%s %s 색 수가 여름 낮과 같다" % [season, name])
	for key in TimeOfDay.KEYS:
		check((data["order"] as Array).has(key[1]), "시간대 %s 색표가 order에 있다" % key[1])
	for set_name in Layout.SET_NAMES:
		for file in ["index", "index_spring", "index_autumn", "index_winter"]:
			var img: Image = (load("%s/%s/%s.png" % [HABITAT, set_name, file]) as Texture2D).get_image()
			img.convert(Image.FORMAT_R8)
			var top := 0
			for y in range(0, img.get_height(), 3):
				for x in range(0, img.get_width(), 3):
					top = maxi(top, int(round(img.get_pixel(x, y).r * 255.0)))
			check(top < day.size(), "%s %s: 색 번호가 색표 안에 있다 (최대 %d, 색 %d개)" % [set_name, file, top, day.size()])


## 구운 그림 이름의 뒤쪽: <계절>_<시간대>
func _palettes() -> Array:
	var out := []
	for season in Seasons.ORDER:
		for p in ["day", "dawn", "evening", "night"]:
			out.append("%s_%s" % [season, p])
	return out


func test_night_visitors() -> void:
	# 행동마다 하는 시간대(when)를, 종마다 밤에 앉는 곳(night_on)을 따로 정할 수 있다. 밤에 오는 새는 밤에도 할 행동이 있다
	check(SpeciesDB.does_at({"when": []}, "night") and SpeciesDB.does_at({"when": ["dawn", "night"]}, "night") and not SpeciesDB.does_at({"when": ["day"]}, "night"), "때를 적은 행동은 그때만 한다")
	var db := _db()
	db.load_life("res://data/life.json")
	for sp in db.list:
		var id: String = sp["id"]
		for a: Dictionary in sp["acts"]:
			for p in a["when"]:
				check(p in Arrivals.PHASES, "%s %s: 시간대 이름 %s" % [id, a["id"], p])
			if int(sp["active"]["night"]) > 0 and not SpeciesDB.does_at(a, "night"):
				check(sp["acts"].any(func(o: Dictionary) -> bool: return not o["air"] and o["on"].is_empty() and SpeciesDB.does_at(o, "night")), "%s: 밤에도 하는 행동이 있다" % id)
		for k in sp.get("night_on", []):
			check(k in sp["perches"], "%s: 밤에 앉는 곳 %s" % [id, k])
	# 큰 새도 앉는 곳으로 적은 데는 모두 앉을 수 있다 (단서 쪽의 '앉는 곳'이 맞게)
	for set_name in Layout.SET_NAMES:
		var perches := Perches.new()
		perches.load_file("%s/%s/perches.json" % [HABITAT, set_name])
		for sp in db.list:
			var width := SpeciesDB.sprite_size(sp, "stand").x
			for k in sp["perches"]:
				check(perches.for_species(sp, width).any(func(p: Dictionary) -> bool: return p["kind"] == k), "%s: %s(%d칸)가 %s에 앉을 수 있다" % [set_name, sp["id"], int(width), k])


func test_dex_text_for_every_species() -> void:
	# 도감 글(`05_도감 글.md` → data/dex_ko.json): 종마다 몸길이·상태·설명이 있고, 설명은 두 문장 100자 안팎
	# 영어(`05_도감 글.md` → data/dex_en.json)도 종마다 몸길이·상태·두 문장 설명이 있다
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
		check(desc.count("다. ") == 1, "%s: 설명은 두 문장" % id)
		check(desc.length() >= 50 and desc.length() <= 110, "%s: 설명 길이 %d자" % [id, desc.length()])
		var en: Dictionary = sp["text"]["en"]
		check(String(en["length"]).ends_with(" cm"), "%s: 영어 몸길이" % id)
		check(String(en["status"]) != "", "%s: 영어 상태" % id)
		check(String(en["desc"]).ends_with(".") and String(en["desc"]).count(". ") == 1, "%s: 영어 설명은 두 문장" % id)
		check((String(t["note"]) == "") == (String(en["note"]) == ""), "%s: 괄호 설명은 두 언어에 함께 있다" % id)