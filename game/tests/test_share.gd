extends "res://tests/test_case.gd"
## 사진 남기기와 보내기 (PC에서 볼 수 있는 것만: 안드로이드 쪽은 에뮬레이터에서 본다)


func test_names_are_safe_png_names() -> void:
	eq(Share.png_name("박새.png"), "박새.png", "그대로")
	eq(Share.png_name("박새"), "박새.png", ".png를 붙인다")
	check(not Share.png_name("12/24 13:05 박새").contains("/") and not Share.png_name("12/24 13:05 박새").contains(":"), "못 쓰는 글자를 바꾼다")


func test_save_keeps_only_the_last_picture() -> void:
	var img := Image.create_empty(6, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color.RED)
	var first := Share.save(img.save_png_to_buffer(), "시험 하나")
	var path := Share.save(img.save_png_to_buffer(), "시험 둘.png")
	check(path.ends_with("시험 둘.png") and FileAccess.file_exists(path), "남긴 자리를 돌려준다: %s" % path)
	check(not FileAccess.file_exists(first), "앱 폴더에는 마지막 한 장만 둔다")
	eq(Image.load_from_file(path).get_size(), Vector2i(6, 4), "크기가 그대로")
	DirAccess.remove_absolute(path)


func test_pc_cannot_send() -> void:
	check(not Share.can_send(), "PC에는 공유 창이 없다")
	check(not Share.send(PackedByteArray([1]), "x.png", "보내기"), "보내지 못하면 false")
