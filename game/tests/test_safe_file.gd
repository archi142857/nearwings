extends "res://tests/test_case.gd"
## 저장 공간이 꽉 차거나 파일이 깨져도 도감 기록이 남는지 (SafeFile, Collection, PhotoStore).

const PATH := "user://test_safe_file.json"


func _put(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _text(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else "(없음)"


## 저장을 막는다: 임시 파일 자리에 폴더가 있으면 파일을 열 수 없다.
func _block(path: String, on: bool) -> void:
	var dir := path + SafeFile.TMP
	if on:
		DirAccess.make_dir_recursive_absolute(dir)
	else:
		DirAccess.remove_absolute(dir)


func _read() -> Dictionary:
	return SafeFile.read_json(PATH, func(d: Dictionary) -> bool: return d.has("n"))


func _record(ids: Array) -> Collection:
	var c := Collection.new()
	c.path = PATH
	for id: String in ids:
		c.photo(id, "2026-12-27")
	return c


func test_keeps_the_one_before() -> void:
	wipe(PATH)
	eq(_read(), {}, "파일이 없으면 빈 것")
	check(SafeFile.write_json(PATH, {"n": 1}), "처음 적는다")
	check(not FileAccess.file_exists(PATH + SafeFile.BAK), "앞의 것이 없으면 .bak도 없다")
	check(SafeFile.write_json(PATH, {"n": 2}), "다시 적는다")
	eq(_read(), {"n": 2.0}, "새것을 읽는다")
	check('"n": 1' in _text(PATH + SafeFile.BAK), "바로 앞의 것이 .bak으로 남는다")
	eq(_text(PATH + SafeFile.TMP), "(없음)", "임시 파일이 남지 않는다")
	wipe(PATH)


func test_half_written_file_never_replaces_the_good_one() -> void:
	wipe(PATH)
	SafeFile.write_json(PATH, {"n": 1})
	SafeFile.write_json(PATH, {"n": 2})
	var want := '{"n": 3}'.to_utf8_buffer()
	for text: String in ["", '{"n"']:   # 저장 공간이 꽉 찼을 때: 하나도 안 적히거나 앞부분만 적힌다
		_put(PATH + SafeFile.TMP, text)
		check(not SafeFile.take(PATH, want, true), "덜 적힌 것은 받지 않는다")
		eq(_text(PATH + SafeFile.TMP), "(없음)", "덜 적힌 것은 치운다")
		eq(_read(), {"n": 2.0}, "앞의 것이 그대로다")
		check('"n": 1' in _text(PATH + SafeFile.BAK), ".bak도 그대로다")
	_block(PATH, true)
	check(not SafeFile.write_json(PATH, {"n": 3}), "파일을 못 열어도 알린다")
	eq(_read(), {"n": 2.0}, "앞의 것이 그대로다")
	_block(PATH, false)
	wipe(PATH)


func test_broken_file_falls_back() -> void:
	for text: String in ["", "not json", '{"other": 1}', "[1]"]:
		wipe(PATH)
		SafeFile.write_json(PATH, {"n": 1})
		SafeFile.write_json(PATH, {"n": 2})
		_put(PATH, text)
		eq(_read(), {"n": 1.0}, "깨졌으면 바로 앞의 것을 읽는다 (%s)" % text)
		eq(_text(PATH + SafeFile.BROKEN), text, "깨진 파일은 옮겨 두고 지우지 않는다")
		check(SafeFile.write_json(PATH, {"n": 3}), "이어서 적는다")
		eq(_read(), {"n": 3.0}, "새것을 읽는다")
		check('"n": 1' in _text(PATH + SafeFile.BAK), "깨진 파일이 .bak을 덮지 않는다")
	wipe(PATH)
	# 이름을 바꾸던 사이에 꺼졌다: 다 적힌 .tmp가 가장 새것이다
	_put(PATH + SafeFile.TMP, '{"n": 5}')
	_put(PATH + SafeFile.BAK, '{"n": 4}')
	eq(_read(), {"n": 5.0}, ".tmp가 다 적혀 있으면 그것을 읽는다")
	_put(PATH + SafeFile.TMP, '{"n"')
	eq(_read(), {"n": 4.0}, "덜 적힌 .tmp는 건너뛴다")
	wipe(PATH)


func test_record_survives_full_storage() -> void:
	wipe(PATH)
	var c := _record(["pica_serica", "passer_montanus"])
	check(c.save() and not c.unsaved, "저장")
	_block(PATH, true)
	c.photo("parus_cinereus", "2026-12-27")
	check(not c.save() and c.unsaved, "저장하지 못한 것을 안다")
	var d := Collection.new()
	d.load_file(PATH)
	eq(d.found_count(), 2, "앞의 기록이 그대로다")
	_block(PATH, false)
	check(c.save() and not c.unsaved, "자리가 나면 저장한다")
	d.load_file(PATH)
	eq(d.found_count(), 3, "그사이에 찾은 것도 남는다")
	_put(PATH, "")   # 0.2.1에서 비어 버린 파일
	d.load_file(PATH)
	eq(d.found_count(), 2, "비었으면 바로 앞의 기록으로 시작한다")
	wipe(PATH)


func test_photo_waits_for_room() -> void:
	var path := PhotoStore.file_for(PATH, "a", "perch")
	var dir := PhotoStore.dir_for(PATH)
	var red := Image.create_empty(20, 20, false, Image.FORMAT_RGB8)
	red.fill(Color(1, 0, 0))
	var blue := Image.create_empty(30, 30, false, Image.FORMAT_RGB8)
	PhotoStore.save(PATH, "a", "perch", red)
	PhotoStore.finish()
	check(not PhotoStore.has_unsaved(), "다 적었다")
	_block(path, true)
	PhotoStore.save(PATH, "a", "perch", blue)
	PhotoStore.finish()
	check(PhotoStore.has_unsaved(), "못 적은 사진이 있다")
	eq(PhotoStore.load_photo(PATH, "a", "perch").get_width(), 30, "앱이 켜져 있는 동안은 새 사진이 보인다")
	eq(Image.load_from_file(path).get_width(), 20, "파일은 앞의 사진 그대로다")
	PhotoStore.retry()
	PhotoStore.finish()
	check(PhotoStore.has_unsaved(), "아직 자리가 없으면 계속 들고 있는다")
	_block(path, false)
	PhotoStore.retry()
	PhotoStore.finish()
	check(not PhotoStore.has_unsaved(), "자리가 나면 적는다")
	eq(Image.load_from_file(path).get_width(), 30, "새 사진이 파일로 남는다")
	wipe(path)
	DirAccess.remove_absolute(dir)
