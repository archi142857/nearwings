extends "res://tests/test_case.gd"
## 도감 기록('봄'·'사진' 도장)과 저장, 옛 형식 옮기기.

const PATH := "user://test_save.json"


func _fresh() -> Collection:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	var c := Collection.new()
	c.load_file(PATH)
	return c


func _write(text: String) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_photo_counts() -> void:
	var c := _fresh()
	var r1 := c.photo("pica_serica", "2026-10-21")
	var r2 := c.photo("pica_serica", "2026-10-22")
	check(r1["new"] and r1["stamp"] and not r2["new"] and not r2["stamp"], "처음만 새로 찾은 것, 도장도 처음 한 번")
	eq(int(r2["count"]), 2, "두 번째 사진")
	eq(c.entry("pica_serica")["first"], "2026-10-21", "처음 본 날은 바뀌지 않는다")
	eq(c.found_count(), 1, "찾은 종 수")
	check(c.has_photo("pica_serica") and not c.has_seen("pica_serica"), "사진 도장만")
	check(not c.is_complete("pica_serica"), "사진만으로는 페이지가 완성되지 않는다")


func test_seen_then_photo_completes_page() -> void:
	var c := _fresh()
	var s1 := c.see("parus_cinereus", "2026-11-04")
	check(s1["new"] and s1["stamp"] and not s1["complete"], "쌍안경으로 처음 알아보면 도감에 오른다('봄')")
	check(c.is_found("parus_cinereus"), "'봄'만 있어도 도감에 오른다")
	var s2 := c.see("parus_cinereus", "2026-11-05")
	check(not s2["new"] and not s2["stamp"], "두 번째 '봄'")
	eq(int(s2["count"]), 2, "본 횟수")
	var p1 := c.photo("parus_cinereus", "2026-11-05")
	check(not p1["new"] and p1["stamp"] and p1["complete"], "'사진'이 더해지면 페이지 완성")
	check(not c.photo("parus_cinereus", "2026-11-06")["complete"], "완성은 한 번만 알린다")
	eq(c.entry("parus_cinereus")["first"], "2026-11-04", "처음 본 날은 처음 '봄'")
	eq(c.complete_count(), 1, "완성한 종 수")


func test_save_and_load_round_trip() -> void:
	var c := _fresh()
	c.photo("parus_cinereus", "2026-10-21")
	c.see("anas_platyrhynchos", "2026-10-21")
	c.photo("anas_platyrhynchos", "2026-10-21")
	c.photo("anas_platyrhynchos", "2026-10-22")
	check(c.save(), "저장 성공")
	var d := Collection.new()
	d.load_file(PATH)
	eq(d.found_count(), 2, "다시 읽은 종 수")
	eq(int(d.entry("anas_platyrhynchos")["photo"]), 2, "다시 읽은 찍은 횟수")
	eq(int(d.entry("anas_platyrhynchos")["seen"]), 1, "다시 읽은 본 횟수")
	check(not FileAccess.file_exists(PATH + ".tmp"), "임시 파일이 남지 않는다")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	eq(saved.keys(), ["schema", "species"], "저장 파일 맨 위 항목")
	eq(int(saved["schema"]), 2, "2판으로 저장")
	for id in saved["species"]:
		var keys: Array = (saved["species"][id] as Dictionary).keys()
		keys.sort()
		eq(keys, ["first", "photo", "seen"], "%s: 날짜와 횟수만 (위치 값 없음)" % id)


func test_old_file_is_moved_to_new_form() -> void:
	# 0.1.6까지의 1판(카메라만)과 옛 박새 ID(parus_minor)
	_write("{\"schema\": 1, \"species\": {\"parus_minor\": {\"first\": \"2026-10-22\", \"count\": 3}, \"pica_serica\": {\"first\": \"2026-10-21\", \"count\": 1}}}")
	var c := Collection.new()
	c.load_file(PATH)
	eq(c.found_count(), 2, "옛 기록이 그대로 남는다")
	check(not c.is_found("parus_minor") and c.is_found("parus_cinereus"), "박새는 새 ID로 옮긴다")
	eq(int(c.entry("parus_cinereus")["photo"]), 3, "옛 횟수는 찍은 횟수")
	eq(int(c.entry("parus_cinereus")["seen"]), 0, "'봄'은 없다")
	eq(c.entry("parus_cinereus")["first"], "2026-10-22", "처음 본 날")
	# 옛 ID와 새 ID가 함께 있으면 합친다
	_write("{\"schema\": 2, \"species\": {\"parus_minor\": {\"first\": \"2026-10-20\", \"seen\": 0, \"photo\": 1}, \"parus_cinereus\": {\"first\": \"2026-11-04\", \"seen\": 2, \"photo\": 0}}}")
	c.load_file(PATH)
	eq(c.found_count(), 1, "한 종으로 합친다")
	eq(c.entry("parus_cinereus"), {"first": "2026-10-20", "seen": 2, "photo": 1}, "횟수는 더하고 처음 본 날은 이른 쪽")
	DirAccess.remove_absolute(PATH)


func test_broken_or_unknown_file_is_ignored() -> void:
	_write("{\"schema\": 99, \"species\": {\"x\": {}}}")
	var c := Collection.new()
	c.load_file(PATH)
	eq(c.found_count(), 0, "모르는 형식은 읽지 않는다")
	_write("not json")
	c.load_file(PATH)
	eq(c.found_count(), 0, "깨진 파일도 빈 도감으로")
	_write("{\"schema\": 2, \"species\": {\"pica_serica\": {\"first\": \"2026-11-04\", \"seen\": 0, \"photo\": 0}, \"x\": 3}}")
	c.load_file(PATH)
	eq(c.found_count(), 0, "횟수가 없는 기록과 잘못된 항목은 건너뛴다")
	DirAccess.remove_absolute(PATH)
