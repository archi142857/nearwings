extends "res://tests/test_case.gd"
## 칸 그림(PixelArt)이 디자인 세션 원본(art/binoculars/, 1104 쌍안경·도장)과 화소까지 같은지.

const ART := "res://../art/binoculars/"


func _ref(name: String) -> Image:
	var img := Image.load_from_file(ProjectSettings.globalize_path(ART + name))
	img.convert(Image.FORMAT_RGBA8)
	return img


## 크기와 칸마다 색이 같은지(투명한 칸은 색을 보지 않는다). 다르면 처음 몇 곳을 알린다.
func same(got: Image, want: Image, what: String) -> void:
	if got.get_size() != want.get_size():
		check(false, "%s: 크기 %s, 원본 %s" % [what, str(got.get_size()), str(want.get_size())])
		return
	var bad := 0
	var first := ""
	for y in want.get_height():
		for x in want.get_width():
			var a := got.get_pixel(x, y)
			var b := want.get_pixel(x, y)
			var differ := (a.a8 != b.a8) or (b.a8 > 0 and (a.r8 != b.r8 or a.g8 != b.g8 or a.b8 != b.b8))
			if differ:
				bad += 1
				if bad <= 3:
					first += " (%d,%d) %s≠%s" % [x, y, a.to_html(), b.to_html()]
	check(bad == 0, "%s: %d칸 다르다%s" % [what, bad, first])


func test_tags_match_design() -> void:
	var dj := PixelArt.image("stamp_dongjeong")
	var ph := PixelArt.image("stamp_photo")
	same(PixelArt.tag("까치")["img"], _ref("tag_plain_kkachi_1x.png"), "이름만")
	same(PixelArt.tag("직박구리", "새로 찾았다!", [dj])["img"], _ref("tag_new_dongjeong_jikbakguri_1x.png"), "새로 찾았다 + 동정")
	same(PixelArt.tag("직박구리", "한 쪽 완성!", [dj, ph])["img"], _ref("tag_done_jikbakguri_1x.png"), "한 쪽 완성")
	same(PixelArt.tag("직박구리", "", [dj, ph])["img"], _ref("tag_again_jikbakguri_1x.png"), "다시 봄")
	same(PixelArt.tag("왜가리", "3번째 사진", [ph])["img"], _ref("tag_again_photo_waegari_1x.png"), "또 찍음")
	same(PixelArt.tag("왜가리", "새로 찾았다!", [ph])["img"], _ref("tag_new_photo_waegari_1x.png"), "새로 찾았다 + 사진")
	same(PixelArt.tag("붉은머리오목눈이", "새로 찾았다!", [dj])["img"], _ref("tag_long_bulgeunmeori_1x.png"), "긴 이름")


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
	var page := PixelArt.dex_page(db.by_id["hypsipetes_amaurotis"], e, 2, 10, 270, 600)
	_same_outside_board(page["img"], _ref("dex_jikbakguri_done_1x.png"), "도감 쪽 완성(직박구리)")
	var e2 := {"first": "2026-11-04", "seen": 0, "photo": 1, "photo_first": "2026-11-04"}
	var page2 := PixelArt.dex_page(db.by_id["ardea_cinerea"], e2, 9, 10, 270, 600)
	_same_outside_board(page2["img"], _ref("dex_waegari_photo_1x.png"), "도감 쪽 사진만(왜가리)")
	Texts.lang = ""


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
		var credit := String(Texts.get_text("plate_credit"))
		check(PixelArt.credit_lines(credit, 242).size() == 1, "%s 도판 출처: 폰에서 한 줄" % lang)
		for l in PixelArt.credit_lines(credit, 226 - 28):   # dex_ui.show_plate: 화면 226칸에서 도판 폭
			var w: int = PixelArt.text("g9", l, Color.BLACK)["w"]
			check(w <= 226 - 28, "%s 도판 출처: 좁은 화면에서 %d칸" % [lang, w])
		# 도장 아래 글: 세 자리 횟수와 날짜, 아직 없는 도장 둘 다
		for n in [128, 0]:
			var e := {"seen": n, "photo": n, "seen_first": "2026-11-28", "photo_first": "2026-11-28"}
			var page := PixelArt.dex_page(db.by_id["pica_serica"], e, 1, 10, 226, 579)
			var img: Image = page["img"]
			for kind in ["seen", "photo"]:
				var r: Rect2i = page["stamps"][kind]
				check(r.position.x >= PixelArt.SIDE_GAP and r.end.x <= 226 - PixelArt.SIDE_GAP, "%s 도장 %s: 좁은 화면 안 (x %d~%d)" % [lang, kind, r.position.x, r.end.x])
			var y0: int = page["stamps"]["seen"].end.y
			var spill := 0
			for y in range(y0, y0 + 36):
				for x in [0, 1, 2, 3, 222, 223, 224, 225]:
					spill += int(img.get_pixel(x, y) != PixelArt.COL["paper"])
			check(spill == 0, "%s 도장 아래 글(%d번): 쪽 끝을 %d칸 넘는다" % [lang, n, spill])
	Texts.lang = ""


## 화면 글과 도감 글에 글꼴에 없는 글자가 없는지.
func test_fonts_have_every_letter() -> void:
	var all := ""
	for key in Texts.T:
		all += str(Texts.T[key])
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
