extends "res://tests/test_case.gd"
## 도감 기록('봄'·'사진' 도장)과 저장, 옛 형식 옮기기.

const PATH := "user://test_save.json"


func _fresh() -> Collection:
	wipe(PATH)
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
	c.peek("alcedo_atthis")
	c.peek("alcedo_atthis")
	check(c.save(), "저장 성공")
	var d := Collection.new()
	d.load_file(PATH)
	eq(d.found_count(), 2, "다시 읽은 종 수")
	eq(d.peeked, ["alcedo_atthis"] as Array[String], "색을 미리 본 새는 한 번만 적고, 찾은 새로 치지 않는다")
	check(d.has_peeked("alcedo_atthis") and not d.is_found("alcedo_atthis") and not d.has_peeked("ardea_cinerea"), "다시 읽은 미리 본 새")
	eq(int(d.entry("anas_platyrhynchos")["photo"]), 2, "다시 읽은 찍은 횟수")
	eq(int(d.entry("anas_platyrhynchos")["seen"]), 1, "다시 읽은 본 횟수")
	check(not FileAccess.file_exists(PATH + ".tmp"), "임시 파일이 남지 않는다")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	eq(saved.keys(), ["bingo", "cover", "days", "goals_new", "month", "peeked", "place", "schema", "species", "stickers", "tips"], "저장 파일 맨 위 항목")
	eq(int(saved["schema"]), 3, "3판으로 저장")
	for id in saved["species"]:
		var keys: Array = (saved["species"][id] as Dictionary).keys()
		keys.sort()
		eq(keys, ["first", "met", "photo", "photo_first", "seen", "seen_first", "shown", "slots", "watched"], "%s: 날짜·횟수·도장 받은 날·보여 준 도장만 (위치 값 없음)" % id)


## 본 안내는 바로 적지 않고 표시만 해 둔다. 저장하면 표시가 지워지고, 다시 읽으면 본 것으로 남아 있다.
func test_tips_are_saved_later() -> void:
	var c := _fresh()
	check(not c.later, "새 기록에는 미뤄 둔 것이 없다")
	check(c.take_tip("here") and c.later, "처음 본 안내는 나중에 적을 것으로 표시한다")
	c.save()
	check(not c.later and not c.take_tip("here") and not c.later, "저장하면 표시가 지워지고, 이미 본 안내는 다시 표시하지 않는다")
	var d := Collection.new()
	d.take_tip("bag")
	d.load_file(PATH)
	eq(d.tips, ["here"] as Array[String], "다시 읽은 본 안내")
	check(not d.later, "방금 읽은 기록에는 미뤄 둔 것이 없다")


## 색을 미리 본 새: 옛 ID는 새 ID로 읽고, 이상한 것은 버린다. 그 항목이 없던 때의 파일도 읽는다.
func test_peeked_birds() -> void:
	_write("{\"schema\": 3, \"species\": {}, \"peeked\": [\"parus_minor\", 3, \"alcedo_atthis\"]}")
	var c := Collection.new()
	c.load_file(PATH)
	eq(c.peeked, ["parus_cinereus", "alcedo_atthis"] as Array[String], "읽은 새")
	_write("{\"schema\": 3, \"species\": {}}")
	c.load_file(PATH)
	check(c.peeked.is_empty(), "없던 때의 파일")


func test_old_file_is_moved_to_new_form() -> void:
	# 0.1.6까지의 1판(카메라만)과 옛 박새 ID(parus_minor)
	_write("{\"schema\": 1, \"species\": {\"parus_minor\": {\"first\": \"2026-10-22\", \"count\": 3}, \"pica_serica\": {\"first\": \"2026-10-21\", \"count\": 1}}}")
	var c := Collection.new()
	c.load_file(PATH)
	eq(c.found_count(), 2, "옛 기록이 그대로 남는다")
	check(not c.is_found("parus_minor") and c.is_found("parus_cinereus"), "박새는 새 ID로 옮긴다")
	eq(int(c.entry("parus_cinereus")["photo"]), 3, "옛 횟수는 찍은 횟수")
	eq(int(c.entry("parus_cinereus")["seen"]), 0, "'관찰'은 없다")
	eq(c.entry("parus_cinereus")["first"], "2026-10-22", "처음 본 날")
	eq(c.entry("parus_cinereus")["photo_first"], "2026-10-22", "옛 기록은 사진을 처음 받은 날 = 처음 본 날")
	eq(c.unshown("parus_cinereus"), ["photo"], "도감 쪽에서 아직 찍는 움직임을 보여 주지 않은 도장")
	# 옛 ID와 새 ID가 함께 있으면 합친다
	_write("{\"schema\": 2, \"species\": {\"parus_minor\": {\"first\": \"2026-10-20\", \"seen\": 0, \"photo\": 1}, \"parus_cinereus\": {\"first\": \"2026-11-04\", \"seen\": 2, \"photo\": 0}}}")
	c.load_file(PATH)
	eq(c.found_count(), 1, "한 종으로 합친다")
	eq(c.entry("parus_cinereus"), {"first": "2026-10-20", "seen": 2, "photo": 1, "seen_first": "2026-11-04", "photo_first": "2026-10-20", "shown": [], "slots": {}, "watched": [], "met": []},
		"횟수는 더하고 처음 본 날은 이른 쪽")
	wipe(PATH)


func test_met_times_are_filled_from_old_slots() -> void:
	# 0.2.1까지의 기록에는 찍은 적이 있는 때가 따로 없다: 칸에 남은 사진으로 채운다. 모르는 값은 버린다
	_write("{\"schema\": 3, \"species\": {\"pica_serica\": {\"first\": \"2026-12-24\", \"seen\": 0, \"photo\": 2, \"slots\": {\"perch\": {\"stars\": 2, \"phase\": \"night\", \"season\": \"winter\"}, \"fly\": {\"stars\": 1, \"phase\": \"day\", \"season\": \"\"}}},"
			+ " \"passer_montanus\": {\"first\": \"2026-12-24\", \"seen\": 1, \"photo\": 0, \"met\": [\"spring\", \"x\", \"spring\", 3]}}}")
	var c := Collection.new()
	c.load_file(PATH)
	eq(c.entry("pica_serica")["met"], ["night", "winter", "day"], "칸에 남은 사진으로 채운다")
	eq(c.entry("passer_montanus")["met"], ["spring"], "아는 값만 한 번씩")
	wipe(PATH)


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
	wipe(PATH)


func test_stamp_dates_and_shown_flags() -> void:
	var c := Collection.new()
	c.path = PATH
	c.photo("pica_serica", "2026-11-04")
	c.see("pica_serica", "2026-11-05")
	c.see("pica_serica", "2026-11-06")
	var e := c.entry("pica_serica")
	eq(e["photo_first"], "2026-11-04", "사진을 처음 받은 날")
	eq(e["seen_first"], "2026-11-05", "관찰을 처음 받은 날 (그다음 날짜로 바뀌지 않는다)")
	eq(c.unshown("pica_serica"), ["seen", "photo"], "둘 다 아직 도감 쪽에서 찍지 않았다")
	c.mark_shown("pica_serica", "seen")
	eq(c.unshown("pica_serica"), ["photo"], "보여 준 도장은 빠진다")
	c.save()
	var d := Collection.new()
	d.load_file(PATH)
	eq(d.unshown("pica_serica"), ["photo"], "보여 준 도장은 저장된다")
	eq(d.entry("pica_serica")["seen_first"], "2026-11-05", "받은 날도 저장된다")
	wipe(PATH)
