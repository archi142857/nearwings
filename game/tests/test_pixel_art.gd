extends "res://tests/test_case.gd"
## 칸 그림(PixelArt)이 디자인 세션 원본(art/binoculars/ = 1104 쌍안경·도장, art/plates/ = 1224 영어판·수채 도판)과 화소까지 같은지.

func test_tags_match_design() -> void:
	var dj := PixelArt.image("stamp_dongjeong")
	var ph := PixelArt.image("stamp_photo")
	same(PixelArt.tag("까치")["img"], _ref("tag_plain_kkachi_1x.png"), "이름만")
	same(PixelArt.tag("직박구리", "새로 찾았다!", [dj])["img"], _ref("tag_new_dongjeong_jikbakguri_1x.png"), "새로 찾았다 + 관찰")
	same(PixelArt.tag("직박구리", "한 쪽 완성!", [dj, ph])["img"], _ref("tag_done_jikbakguri_1x.png"), "한 쪽 완성")
	same(PixelArt.tag("직박구리", "", [dj, ph])["img"], _ref("tag_again_jikbakguri_1x.png"), "다시 봄")
	same(PixelArt.tag("왜가리", "3번째 사진", [ph])["img"], _ref("tag_again_photo_waegari_1x.png"), "또 찍음")
	same(PixelArt.tag("왜가리", "새로 찾았다!", [ph])["img"], _ref("tag_new_photo_waegari_1x.png"), "새로 찾았다 + 사진")
	same(PixelArt.tag("붉은머리오목눈이", "새로 찾았다!", [dj])["img"], _ref("tag_long_bulgeunmeori_1x.png"), "긴 이름")


## 긴 영어 이름: 폰(270칸)에서는 거의 한 줄, 폴더블 바깥 화면(226칸)에서는 두 줄.
func test_long_name_tags_match_design() -> void:
	Texts.lang = "en"
	var stamps := [PixelArt.stamp("seen"), PixelArt.stamp("photo")]
	var small := String(Texts.get_text("complete_line"))
	var db := SpeciesDB.new()
	db.load_file("res://data/species.json")
	for row in [["passer_montanus", "sparrow"], ["suthora_webbiana", "parrotbill"]]:
		for W in [270, 226]:
			var got: Image = PixelArt.tag(Texts.name(db.by_id[row[0]]), small, stamps, W - 8)["img"]
			same(got, _ref("tag_%s_%d.png" % [row[1], W], "plates/"), "%s 이름표 %d칸" % [row[1], W])
	var two := {270: [], 226: []}   # 도장이 둘일 때 두 줄이 되는 종 (폰, 폴더블 바깥 화면)
	for sp in db.list:
		for W: int in two:
			var tag := PixelArt.tag(Texts.name(sp), small, stamps, W - 8)
			check(tag["img"].get_width() <= W - 8, "%s 이름표가 %d칸 화면에 들어간다 (%d칸)" % [sp["en"], W, tag["img"].get_width()])
			if (tag["frame"] as Rect2i).size.y > 31:
				two[W].append(sp["id"])
	eq(two[270], ["suthora_webbiana", "dendrocopos_major", "nycticorax_nycticorax", "yungipicus_kizuki", "picus_canus", "anser_albifrons", "dendrocopos_leucotos"], "폰에서 두 줄인 종")
	eq(two[226], ["hypsipetes_amaurotis", "passer_montanus", "streptopelia_orientalis", "suthora_webbiana", "anas_zonorhyncha", "dendrocopos_major", "alcedo_atthis", "nycticorax_nycticorax", "otus_semitorques", "emberiza_elegans", "phasianus_colchicus",
			"yungipicus_kizuki", "picus_canus", "cyanopica_cyanus", "turdus_naumanni", "mergus_merganser", "lanius_bucephalus", "bubo_bubo", "oriolus_chinensis", "ninox_japonica", "phylloscopus_inornatus", "turdus_hortulorum", "chloris_sinica", "spodiopsar_cineraceus",
			"anser_albifrons", "anser_serrirostris", "grus_japonensis", "antigone_vipio", "dendrocopos_leucotos", "tadorna_tadorna", "haematopus_ostralegus", "mergus_serrator", "urile_pelagicus", "gavia_arctica",
			"thinornis_dubius", "tarsiger_cyanurus", "otus_sunia", "numenius_madagascariensis", "numenius_phaeopus", "tringa_nebularia", "anarhynchus_mongolus",
			"cerorhinca_monocerata", "podiceps_cristatus", "podiceps_nigricollis"], "좁은 화면에서 두 줄인 종")
	eq(Array(PixelArt.name_lines("Vinous-throated Parrotbill", 40)), ["Vinous-", "throated", "Parrotbill"], "낱말 하나가 넘치면 붙임표 뒤에서 나누고, 더 나눌 데가 없으면 그대로 둔다")
	eq(PixelArt.name_lines("Eurasian Tree Sparrow", 60).size(), 3, "두 줄로도 넘치면 한 줄 더")
	Texts.lang = ""


## 두 도장은 테가 같고(색과 글자만 다르다), 아주 좁은 창(200칸)에서도 도감 쪽에서 겹치지 않는다.
func test_stamps_are_a_pair() -> void:
	var db := SpeciesDB.new()
	db.load_file("res://data/species.json")
	for lang in ["ko", "en"]:
		Texts.lang = lang
		for style in ["stamp", "mini", "mini_off"]:
			eq(_outline(PixelArt.stamp("seen", style)), _outline(PixelArt.stamp("photo", style)), "%s %s: 두 도장의 테" % [lang, style])
		eq(PixelArt.stamp("seen", "slot").get_size(), PixelArt.stamp("photo", "slot").get_size(), "%s: 두 빈 칸의 크기" % lang)
		for W in [200, 208, 226, 270, 300]:
			var at: Dictionary = PixelArt.dex_page(db.by_id["pica_serica"], {"seen": 1, "photo": 1}, 1, 22, W, 500)["stamps"]
			var a: Rect2i = at["seen"]
			var b: Rect2i = at["photo"]
			check(a.position.x >= 8 and b.end.x <= W - 8 and b.position.x - a.end.x >= 8, "%s %d칸: 두 도장이 쪽 안에서 떨어져 있다 (%s, %s)" % [lang, W, a, b])
	Texts.lang = ""


## 두 도장 밑의 글은 어느 폭에서나 서로 떨어져 있다: 본 횟수와 찍은 횟수, 처음 본 날, 빈 칸의 안내.
func test_stamp_captions_keep_apart() -> void:
	var db := SpeciesDB.new()
	db.load_file("res://data/species.json")
	for lang in ["ko", "en"]:
		Texts.lang = lang
		for entry in [{}, {"seen": 3}, {"photo": 188, "photo_first": "2026-12-28"}, {"seen": 188, "photo": 188, "seen_first": "2026-12-28", "photo_first": "2026-12-28"}, {"seen": 1, "photo": 1, "seen_first": "2025-12-28", "photo_first": "2025-12-28"}]:
			for W in [200, 204, 208, 226, 270, 300]:
				PixelArt.drawn = []
				var at: Dictionary = PixelArt.dex_page(db.by_id["pica_serica"], entry, 1, 49, W, 500)["stamps"]
				var below: int = (at["seen"] as Rect2i).end.y
				var rows: Array = PixelArt.drawn.filter(func(t: Array) -> bool: return (t[1] as Rect2i).position.y >= below and (t[1] as Rect2i).position.y < below + 8 + PixelArt.LINE * 2 - 4)
				PixelArt.drawn = null
				check(rows.size() >= 2, "%s %d칸 %s: 도장 밑에 글이 있다" % [lang, W, entry])
				for a in rows:
					for b in rows:
						var ra: Rect2i = a[1]
						var rb: Rect2i = b[1]
						if ra.position.x < rb.position.x and absi(ra.position.y - rb.position.y) < 9:
							check(rb.position.x - ra.end.x >= 4, "%s %d칸: '%s'과 '%s'이 떨어져 있다 (%s, %s)" % [lang, W, a[0], b[0], ra, rb])
	Texts.lang = ""


## 줄마다 그림의 왼쪽 끝과 오른쪽 끝 칸.
func _outline(img: Image) -> Array:
	return range(img.get_height()).map(func(y: int) -> Vector2i:
		var on := range(img.get_width()).filter(func(x: int) -> bool: return img.get_pixel(x, y).a > 0.0)
		return Vector2i(-1, -1) if on.is_empty() else Vector2i(on[0], on[-1]))


## 수채 도판을 붙이는 종이: 디자인 기준과 같고, 어느 폭에서나 도판이 비율대로 들어가며 그림판의 새를 다 덮는다.
func test_plate_cards_match_design() -> void:
	var db := SpeciesDB.new()
	db.load_file("res://data/species.json")
	for lang in ["ko", "en"]:
		Texts.lang = lang
		for row in [["hypsipetes_amaurotis", "bulbul"], ["suthora_webbiana", "parrotbill"]]:
			var size := Vector2i((load(db.by_id[row[0]]["plate"]) as Texture2D).get_size())
			for W in [270, 226]:
				same(PixelArt.plate_card(W, size, 197)["img"], _ref("card_%s_%d_%s.png" % [lang, W, row[1]], "plates/"), "도판 종이 %s %d칸 %s" % [lang, W, row[1]])
		for sp in db.list:
			if sp["plate"] == "":
				continue
			var size := Vector2i((load(sp["plate"]) as Texture2D).get_size())
			for W in [226, 240, 270, 300, 453, 640]:
				var card := PixelArt.plate_card(W, size)
				var pic: Rect2i = card["pic"]
				var what := "%s 도판 %s %d칸" % [sp["ko"], lang, W]
				var credit := PixelArt.credit_lines(String(Texts.get_text("plate_credit")), pic.size.x).size()
				check(pic.end.y + 10 + 9 + PixelArt.PLATE_CREDIT_LINE * (credit - 1) + 11 <= PixelArt.PLATE_CARD_H, "%s: 출처 %d줄까지 종이에 들어간다 (도판 %s)" % [what, credit, str(pic)])
				check(absf(pic.size.x * float(size.y) / size.x - pic.size.y) <= 0.5, "%s: 비율" % what)
				var at := Rect2i(card["pos"], (card["img"] as Image).get_size())
				check(at.position.x >= 4 and at.end.x <= W - 4 and at.end.y < 259, "%s: 쪽 안에 들어가고 이름에 닿지 않는다 %s" % [what, str(at)])
	Texts.lang = ""


func test_ink_width() -> void:
	# 그림을 만들지 않고 잰 너비가 그려진 글자의 너비와 같다
	for key in ["b11", "g11", "g9", "g7"]:
		for s in ["괄호 안에 새가 없어요", "Where to look: branches, lamp posts", "‹ 도감", "12 / 21", "???", " ", ""]:
			eq(PixelArt.ink_width(key, s), int(PixelArt.text(key, s, Color.RED)["w"]), "%s '%s'" % [key, s])


func test_hint_and_ring_match_design() -> void:
	same(PixelArt.note(["새를 가운데 고리에 잠깐 두면 이름이 떠요", "끌어서 둘러보기"]), _ref("hint_bino_1x.png"), "쌍안경 안내")
	same(PixelArt.ring(0.0), _ref("ring_idle_1x.png"), "고리 평소")
	same(PixelArt.ring(0.5), _ref("ring_half_1x.png"), "고리 반")
	same(PixelArt.ring(1.0), _ref("ring_full_1x.png"), "고리 다 참")


func test_bag_tags_match_bag_art() -> void:
	for pair in [["도감", "tag_dogam"], ["쌍안경", "tag_binoculars"], ["카메라", "tag_camera"]]:
		var want := (load("res://assets/bag/%s.png" % pair[1]) as Texture2D).get_image()
		want.convert(Image.FORMAT_RGBA8)
		same(PixelArt.bag_tag(pair[0]), want, "가방 이름표 " + pair[0])


## 그림판(새와 발끝 줄)과 가운데 맞춘 글(도장 아래 글, '한 쪽 완성')을 뺀 곳이 같은지.
## 새 그림 자리는 시안의 새 그림(둘레 여백이 있다)과 1~2칸 다르고, 시안의 가운데 맞춘 글은 도장 가운데보다 6~7칸 왼쪽이다.
## 코드는 그림판 가운데·도장 가운데·쪽 가운데에 맞춘다.
func _same_outside_board(got: Image, want: Image, what: String) -> void:
	var a := got.duplicate()
	var b := want.duplicate()
	for img in [a, b]:
		img.fill_rect(Rect2i(0, 46, img.get_width(), 194), Color(0, 0, 0, 0))
		img.fill_rect(Rect2i(0, 470, img.get_width(), 70), Color(0, 0, 0, 0))
	same(a, b, what)


func test_dex_pages_match_design() -> void:
	var db := SpeciesDB.new()
	db.load_file("res://data/species.json")
	db.load_text("res://data/dex_ko.json", "ko")
	Texts.lang = "ko"
	var e := {"first": "2026-11-04", "seen": 3, "photo": 1, "seen_first": "2026-11-04", "photo_first": "2026-11-04"}
	# 디자인 원본(2026-11-28)에는 고치기 전의 글이 그려져 있다. 견줄 때만 그 글로 그린다 (지금 글은 dex_ko.json)
	var then := {"length": "약 28cm", "status": "텃새", "note": "(봄·가을에 지나가는 무리도 많다)",
			"desc": "잿빛 몸에 귀 언저리의 밤색 무늬가 표시다. 시끄러운 목소리로 자주 울고, 나무 위를 오가며 열매와 벌레를 먹는다."}
	db.by_id["hypsipetes_amaurotis"]["text"]["ko"] = then
	db.by_id["ardea_cinerea"]["text"]["ko"]["desc"] = "우리나라 백로 무리에서 가장 큰 새로, 흰 머리에 검은 눈썹 줄과 댕기가 있다. 물가에 꼼짝 않고 서 있다가 물고기를 잡고, 날 때는 목을 S자로 접는다."
	var page := PixelArt.dex_page(db.by_id["hypsipetes_amaurotis"], e, 2, 10, 270, 600)
	_same_outside_board(page["img"], _ref("dex_jikbakguri_done_1x.png"), "도감 쪽 완성(직박구리)")
	var e2 := {"first": "2026-11-04", "seen": 0, "photo": 1, "photo_first": "2026-11-04"}
	var page2 := PixelArt.dex_page(db.by_id["ardea_cinerea"], e2, 9, 10, 270, 600)
	_same_outside_board(page2["img"], _ref("dex_waegari_photo_1x.png"), "도감 쪽 사진만(왜가리)")
	Texts.lang = ""


func test_dex_birds_stay_on_board() -> void:
	var db := SpeciesDB.new()
	db.load_file("res://data/species.json")
	for board: Rect2i in [Rect2i(12, 46, 202, 190), Rect2i(12, 46, 246, 190), Rect2i(12, 46, 403, 190)]:
		for sp in db.list:
			var at := PixelArt.board_stand(sp, board)
			check(at.y + SpeciesDB.below_feet(sp) * at.x < board.end.y - at.x, "%s: 꼬리 끝이 아래 테두리에서 새 한 칸만큼 떨어져 있다" % sp["ko"])
			check(at.y - (SpeciesDB.feet_row(sp) + 1) * at.x >= board.position.y + 8, "%s: 머리가 판 안에 있다" % sp["ko"])
			var line := PixelArt.board_line(sp, at, board)
			check(board.grow_individual(-8, -1, -8, -1).encloses(line) and (line.size.x == 1) == PixelArt.on_trunk(sp), "%s: 앉은 줄이 판 안에 있다 %s" % [sp["ko"], line])
			check(PixelArt.on_trunk(sp) or line.size.x >= sp["tex"]["stand"].get_width() * at.x + 8, "%s: 앉은 줄이 그림보다 길다 %s" % [sp["ko"], line])


## 키가 큰 새(수리부엉이의 귀깃)도 '수채 도판' 이름표에 붙지 않는다: 이름표 둘레 두 칸은 빈 종이다. 비켜 세워도 그림이 판 안에 있다.
func test_dex_birds_keep_off_the_plate_tag() -> void:
	var db := SpeciesDB.new()
	db.load_file("res://data/species.json")
	db.load_text("res://data/dex_ko.json", "ko")
	db.load_text("res://data/dex_en.json", "en")
	db.load_life("res://data/life.json", Places.ORDER)
	db.dress(1)
	var moved := {}
	for lang in ["ko", "en"]:
		Texts.lang = lang
		for W: int in [204, 226, 270, 300]:
			var board := Rect2i(PixelArt.margin(W), 46, W - 2 * PixelArt.margin(W), 190)
			var tag := PixelArt.plate_tag_rect(board)
			for sp: Dictionary in db.list:
				if sp["plate"] == "":
					continue
				var stand := PixelArt.board_stand(sp, board)
				var spot := PixelArt.board_spot(sp, stand, board)
				var aside: int = W / 2 - sp["tex"]["stand"].get_width() * stand.x / 2 - spot.x
				if aside == 0 and W != 226 and sp["id"] != "bubo_bubo":   # 안 비키는 새는 한 폭에서만 그려 본다
					continue
				moved[sp["id"]] = moved.get(sp["id"], 0) + int(aside > 0)
				check(spot.x >= board.position.x + 8, "%s %s %d칸: %d칸 비켜 세워도 판 안이다" % [sp["ko"], lang, W, aside])
				var img: Image = PixelArt.dex_page(sp, {"seen": 1, "photo": 1}, 1, 42, W, 600)["img"]
				var dirty := 0
				var around := tag.grow(2)   # 새는 4칸, 귀깃을 짚는 화살표는 3칸 떨어진다
				for y in range(around.position.y, around.end.y):
					for x in range(around.position.x, around.end.x):
						dirty += int(not tag.grow(1).has_point(Vector2i(x, y)) and img.get_pixel(x, y) != PixelArt.COL["paper_lo"])
				eq(dirty, 0, "%s %s %d칸: 이름표 둘레" % [sp["ko"], lang, W])
	Texts.lang = ""
	check(moved.get("bubo_bubo", 0) > 0 and moved.get("pica_serica", 0) == 0, "수리부엉이는 비켜 서고 까치는 그대로다 %s" % str(moved))


## 1080×2400 폰(270×600칸)에서는 두 언어 모두 모든 종의 도감 쪽이 한 화면에 들어간다(영어 이름이 두 줄이어도, 철마다 다른 모습이어도).
func test_dex_pages_fit_phone() -> void:
	var db := SpeciesDB.new()
	db.load_file("res://data/species.json")
	db.load_text("res://data/dex_ko.json", "ko")
	db.load_text("res://data/dex_en.json", "en")
	db.load_life("res://data/life.json", Places.ORDER)
	var e := {"first": "2026-11-28", "seen": 12, "photo": 12, "seen_first": "2026-11-28", "photo_first": "2026-11-28"}
	for m: int in [1, 5, 8, 10]:
		db.dress(m)
		for sp in db.list:
			if m > 1 and String(sp.get("look", "")) == "":
				continue
			for lang in ["ko", "en"]:
				Texts.lang = lang
				eq((PixelArt.dex_page(sp, e, 1, 10, 270, 600)["img"] as Image).get_height(), 600, "%d월 %s 도감 쪽 %s" % [m, lang, sp["ko"]])
	Texts.lang = ""


## 구별할 곳을 짚는 화살표는 어느 모습, 어느 폭에서나 꼬리까지 그림판 안에 있고, 촉의 끝은 짚는 칸 바로 곁이다.
func test_arrows_stay_on_the_board() -> void:
	var db := SpeciesDB.new()
	db.load_file("res://data/species.json")
	db.load_life("res://data/life.json", Places.ORDER)
	for m: int in [1, 5, 8, 10]:
		db.dress(m)
		for W: int in [200, 204, 226, 270, 300]:
			var board := Rect2i(PixelArt.margin(W), 46, W - 2 * PixelArt.margin(W), 190)
			for sp: Dictionary in db.list:
				var stand := PixelArt.board_stand(sp, board)
				var spot := PixelArt.board_spot(sp, stand, board)
				for p: Array in SpeciesDB.points(sp):
					var what := "%d월 %s %d칸 %s" % [m, sp["ko"], W, p]
					var img := Image.create_empty(W, 300, false, Image.FORMAT_RGBA8)
					var from: Vector2i = PixelArt.FROM[p[2]]
					PixelArt.arrow(img, PixelArt._beside(spot, Vector2i(p[0], p[1]), stand.x, from), from, Rect2i(0, 0, W, 300))
					check(board.grow(-1).encloses(img.get_used_rect()), "%s: 화살표 %s가 그림판 %s 밖으로 나간다" % [what, img.get_used_rect(), board])
					var cell := Rect2i(spot + Vector2i(p[0], p[1]) * stand.x, Vector2i(stand.x, stand.x))
					var clear := 0
					for i in cell.get_area():
						clear += int(img.get_pixel(cell.position.x + i % cell.size.x, cell.position.y + i / cell.size.x).a8 == 0)
					check(cell.grow(2).intersects(img.get_used_rect().grow(-1)) and clear * 2 >= cell.get_area(), "%s: 짚는 칸 %s의 반은 보이게 곁에서 짚는다 (%d칸이 보임)" % [what, cell, clear])


## 가장 좁은 화면(폴더블 바깥 화면 904×2316, UI 칸 4화소 → 226칸)에서도 한국어·영어 글이 잘리지 않는지.
func test_texts_fit_narrow_screen() -> void:
	var db := SpeciesDB.new()
	db.load_file("res://data/species.json")
	db.load_text("res://data/dex_ko.json", "ko")
	db.load_text("res://data/dex_en.json", "en")
	for lang in ["ko", "en"]:
		Texts.lang = lang
		var hint := String(Texts.get_text("camera_hint"))
		check(PixelArt.note_lines(hint, 270).size() == 1, "%s 카메라 안내: 폰에서 한 줄" % lang)
		var narrow := PixelArt.note(PixelArt.note_lines(hint, 226)).get_width()
		check(narrow <= 226 - 2 * PixelArt.SIDE_GAP, "%s 카메라 안내: 좁은 화면에서 %d칸" % [lang, narrow])
		check(PixelArt.note_lines(hint, 20).size() > 1, "%s 카메라 안내: 아주 좁아도 끝난다" % lang)
		for k: String in ["no_bird", "no_bird_near", "bird_part", "bird_big"]:   # 안 찍힌 까닭 (capture_ui.show_empty)
			var why_w := PixelArt.note([Texts.get_text(k)]).get_width()
			check(why_w <= 226 - 2 * PixelArt.SIDE_GAP, "%s %s: 좁은 화면에서도 한 줄 (%d칸)" % [lang, k, why_w])
		var credit := String(Texts.get_text("plate_credit"))
		check(PixelArt.credit_lines(credit, 242).size() == 1, "%s 도판 출처: 폰에서 한 줄" % lang)
		for l in PixelArt.credit_lines(credit, 226 - 28):   # plate_card: 화면 226칸에서 도판 폭
			var w: int = PixelArt.text("g9", l, Color.BLACK)["w"]
			check(w <= 226 - 28, "%s 도판 출처: 좁은 화면에서 %d칸" % [lang, w])
		# 도장 아래 글: 세 자리 횟수와 날짜, 아직 없는 도장 둘 다
		for n in [128, 0]:
			var e := {"seen": n, "photo": n, "seen_first": "2026-11-28", "photo_first": "2026-11-28"}
			var page := PixelArt.dex_page(db.by_id["pica_serica"], e, 1, 10, 226, 579)
			var img: Image = page["img"]
			for kind in ["seen", "photo"]:
				var r: Rect2i = page["stamps"][kind]
				check(r.position.x >= 12 and r.end.x <= 226 - 12, "%s 도장 %s: 좁은 화면에서도 본문 여백 안 (x %d~%d)" % [lang, kind, r.position.x, r.end.x])
			var y0: int = page["stamps"]["seen"].end.y
			var spill := 0
			var touch := 0
			for y in range(y0, y0 + 36):
				for x in 12:   # 본문과 같은 여백 12칸 안에 있고, 두 도장의 글이 가운데에서 서로 닿지 않는다
					spill += int(img.get_pixel(x, y) != PixelArt.COL["paper"]) + int(img.get_pixel(225 - x, y) != PixelArt.COL["paper"])
				for x in range(111, 115):
					touch += int(img.get_pixel(x, y) != PixelArt.COL["paper"])
			check(spill == 0, "%s 도장 아래 글(%d번): 본문 여백을 %d칸 넘는다" % [lang, n, spill])
			check(touch == 0, "%s 도장 아래 글(%d번): 가운데에서 %d칸 닿는다" % [lang, n, touch])
	Texts.lang = ""


## 화면 글과 도감 글에 글꼴에 없는 글자가 없는지.
func test_fonts_have_every_letter() -> void:
	var all := ""
	for key in Texts.T:
		all += str(Texts.T[key]) + str(Texts.T_IOS.get(key, ""))
	all += str(Texts.HOW_TO)
	for path in ["res://data/dex_ko.json", "res://data/dex_en.json"]:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		for id in data["species"]:
			for v in data["species"][id].values():
				all += str(v)
	for key in ["g9", "b11"]:
		var missing := ""
		for ch in all:
			if not PixelArt.font(key).has_char(ch.unicode_at(0)) and not missing.contains(ch):
				missing += ch
		check(missing == "", "%s 글꼴에 없는 글자: %s" % [key, missing])
