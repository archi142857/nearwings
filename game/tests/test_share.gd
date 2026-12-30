extends "res://tests/test_case.gd"
## 사진 남기기와 보내기 (PC에서 볼 수 있는 것만: 안드로이드 쪽은 에뮬레이터에서 본다)


func test_names_are_safe_png_names() -> void:
	eq(Share.png_name("박새.png"), "박새.png", "그대로")
	eq(Share.png_name("박새"), "박새.png", ".png를 붙인다")
	check(not Share.png_name("12/24 13:05 박새").contains("/") and not Share.png_name("12/24 13:05 박새").contains(":"), "못 쓰는 글자를 바꾼다")


func test_save_keeps_only_the_last_picture() -> void:
	var img := Image.create_empty(6, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color.RED)
	var first := await Share.save(img.save_png_to_buffer(), "시험 하나")
	var path := await Share.save(img.save_png_to_buffer(), "시험 둘.png")
	check(path.ends_with("시험 둘.png") and FileAccess.file_exists(path), "남긴 자리를 돌려준다: %s" % path)
	check(not FileAccess.file_exists(first), "앱 폴더에는 마지막 한 장만 둔다")
	eq(Image.load_from_file(path).get_size(), Vector2i(6, 4), "크기가 그대로")
	DirAccess.remove_absolute(path)


## 아이폰의 사진첩이 아직 넣고 있는 그림은 다른 사진을 저장하거나 보내도 지우지 않는다.
func test_picture_being_saved_stays() -> void:
	var first := Share._keep(PackedByteArray([1]), "넣는 중")
	Share.saving = first
	var second := Share._keep(PackedByteArray([2]), "다음 사진")
	check(FileAccess.file_exists(first) and FileAccess.file_exists(second), "둘 다 있다")
	Share.saving = ""
	var third := Share._keep(PackedByteArray([3]), "그다음 사진")
	eq(DirAccess.get_files_at(Share.dir), PackedStringArray([third.get_file()]), "다 넣은 뒤에는 마지막 한 장만 있다")
	DirAccess.remove_absolute(third)


func test_iphone_calls_the_album_photos() -> void:
	var was := [Texts.lang, Texts.ios]
	Texts.choose("en")
	Texts.ios = true
	eq([Texts.get_text("save_photo"), Texts.get_text("saved"), Texts.get_text("send_photo")], ["Save to Photos", "Saved to Photos", "Share"], "아이폰의 영어")
	Texts.ios = false
	eq(Texts.get_text("save_photo"), "Save to gallery", "안드로이드의 영어")
	Texts.lang = was[0]
	Texts.ios = was[1]
	for key: String in Texts.T_IOS:
		check(Texts.T.has(key), "안드로이드에도 있는 글이다: %s" % key)


func test_pc_cannot_send() -> void:
	check(not Share.can_send(), "PC에는 공유 창이 없다")
	check(not Share.send(PackedByteArray([1]), "x.png", "보내기"), "보내지 못하면 false")
