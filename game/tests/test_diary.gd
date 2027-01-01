extends "res://tests/test_case.gd"
## 관찰 일지: 날마다 적는 것과 곁의 파일로 옮기는 것.

const PATH := "user://test_diary.json"
const PAST := "user://test_diary_days.json"


func _fresh() -> Collection:
	wipe(PATH)
	wipe(PAST)
	var c := Collection.new()
	c.load_file(PATH)
	return c


func _again() -> Collection:
	var c := Collection.new()
	c.load_file(PATH)
	return c


func test_birds_of_the_day() -> void:
	var c := _fresh()
	c.see("tadorna_tadorna", "2027-01-14", "day")
	c.photo("numenius_arquata", "2027-01-14", "day")
	c.photo("tadorna_tadorna", "2027-01-14", "day")
	c.see("numenius_arquata", "2027-01-14", "day")
	c.see("tadorna_tadorna", "2027-01-14", "evening")
	check(c.watch("tadorna_tadorna", "sweep", "2027-01-14", "evening"), "처음 본 행동")
	check(not c.watch("tadorna_tadorna", "sweep", "2027-01-15", "day"), "두 번째는 처음이 아니다")
	var want := {"date": "2027-01-14", "met": {"day": ["tadorna_tadorna", "numenius_arquata"], "evening": ["tadorna_tadorna"]},
			"new": ["tadorna_tadorna", "numenius_arquata"], "acts": [["tadorna_tadorna", "sweep"]]}
	eq(c.diary_days(), [want] as Array[Dictionary], "같은 시간대에 같은 새는 한 번, 시간대가 바뀌면 다시. 만난 차례다")
	check(c.save() and not FileAccess.file_exists(PAST), "오늘 것은 도감 기록에 있다")
	eq(_again().diary_days(), [want] as Array[Dictionary], "앱을 다시 켜도 그대로다")
	wipe(PATH)


## 시간대를 안 준 기록은 일지에 적지 않는다. 0.5.0까지의 기록에는 일지가 없다.
func test_nothing_without_a_phase() -> void:
	var c := _fresh()
	c.see("pica_serica", "2026-12-24")
	c.photo("pica_serica", "2026-12-24")
	c.watch("pica_serica", "hop")
	check(c.diary_days().is_empty(), "시간대가 없으면 적지 않는다")
	SafeFile.write_json(PATH, {"schema": 3, "species": {"pica_serica": {"first": "2026-12-24", "seen": 2, "photo": 1}}})
	var old := _again()
	check(old.is_found("pica_serica") and old.diary_days().is_empty(), "앞 판의 기록에서는 아무 날도 채우지 않는다")
	old.see("pica_serica", "2027-01-05", "dawn")
	eq(old.diary_days(), [{"date": "2027-01-05", "met": {"dawn": ["pica_serica"]}, "new": [], "acts": []}] as Array[Dictionary], "이미 찾은 새는 새로 찾은 새가 아니다")
	wipe(PATH)


## 날이 바뀌면 지난날은 곁의 파일로 간다.
func test_past_days_move_out() -> void:
	var c := _fresh()
	c.see("pica_serica", "2027-01-14", "night")
	c.save()
	c.see("pica_serica", "2027-01-15", "night")   # 밤 열두 시가 지났다
	c.watch("pica_serica", "hop", "2027-01-15", "day")
	c.save()
	eq(c.diary.days.map(func(d: Dictionary) -> String: return d["date"]), ["2027-01-15"], "도감 기록에는 오늘 것만")
	var d := _again()
	eq(d.diary.days.size(), 1, "다시 켜도 오늘 것만")
	eq(d.diary_days().map(func(x: Dictionary) -> Array: return [x["date"], x["met"], x["new"], x["acts"]]),
			[["2027-01-14", {"night": ["pica_serica"]}, ["pica_serica"], []], ["2027-01-15", {"day": ["pica_serica"], "night": ["pica_serica"]}, [], [["pica_serica", "hop"]]]], "지난날과 오늘이 날짜 차례로 나온다")
	# 곁의 파일을 적고 도감 기록을 적기 전에 꺼졌다: 지난날이 두 군데에 있지만 한 번만 나온다
	var twice := _again()
	twice.diary.days = Diary.read([{"date": "2027-01-14", "met": {"night": ["pica_serica"]}, "new": ["pica_serica"]}, {"date": "2027-01-15", "met": {"night": ["pica_serica"]}}])
	twice.save()
	eq(twice.diary_days()[0], {"date": "2027-01-14", "met": {"night": ["pica_serica"]}, "new": ["pica_serica"], "acts": []}, "한 번만")
	eq(twice.diary_days().size(), 2, "이틀")
	wipe(PATH)
	wipe(PAST)


## 시계를 되돌리거나 다른 나라에 다녀와도 한 날이 둘로 나뉘지 않는다.
func test_clock_set_back() -> void:
	var c := _fresh()
	for day: Array in [["2027-01-14", "pica_serica"], ["2027-01-13", "passer_montanus"], ["2027-01-14", "parus_cinereus"], ["2027-01-13", "pica_serica"], ["2027-01-14", "pica_serica"]]:
		c.see(day[1], day[0], "day")
		c.save()
	eq(c.diary_days().map(func(d: Dictionary) -> Array: return [d["date"], d["met"]["day"], d["new"]]),
			[["2027-01-13", ["passer_montanus", "pica_serica"], ["passer_montanus"]], ["2027-01-14", ["pica_serica", "parus_cinereus"], ["pica_serica", "parus_cinereus"]]], "날마다 하나로 합친다")
	eq(_again().diary_days(), c.diary_days(), "다시 켜도 같다")
	wipe(PATH)
	wipe(PAST)


## 저장 공간이 꽉 차서 옮기지 못하면 지난날도 들고 있다가 다음에 옮긴다.
func test_full_storage_keeps_the_days() -> void:
	var c := _fresh()
	c.see("pica_serica", "2027-01-14", "day")
	c.save()
	c.see("passer_montanus", "2027-01-15", "day")
	DirAccess.make_dir_absolute(PAST + SafeFile.TMP)
	check(not c.save() and c.unsaved, "곁의 파일을 못 적으면 저장하지 못한 것이다")
	eq(_again().diary_days().size(), 2, "그래도 도감 기록에는 이틀이 다 있다")
	DirAccess.remove_absolute(PAST + SafeFile.TMP)
	check(c.save() and not c.unsaved and c.diary.days.size() == 1, "자리가 나면 옮긴다")
	eq(_again().diary_days().size(), 2, "잃은 날이 없다")
	wipe(PATH)
	wipe(PAST)


func test_odd_shapes_are_skipped() -> void:
	var day := {"date": "2027-01-14", "met": {"day": ["parus_minor", 3, "parus_cinereus"], "noon": ["pica_serica"], "night": "pica_serica"},
			"new": ["parus_minor", {}], "acts": [["parus_minor", "crack"], ["pica_serica"], [1, 2], "hop"]}
	var want := {"date": "2027-01-14", "met": {"day": ["parus_cinereus"]}, "new": ["parus_cinereus"], "acts": [["parus_cinereus", "crack"]]}
	eq(Diary.read([7, {"date": "어제", "met": {"day": ["pica_serica"]}}, {"date": "2027-13-40", "met": {"day": ["pica_serica"]}}, {"date": "2027-01-10", "met": {}}, day, {"met": {}}, {"date": "2027-01-12", "met": [1]}]),
			[want] as Array[Dictionary], "아는 것만 읽는다. 옛 ID는 새 ID로 읽고, 새를 못 본 날은 없다")
	for v: Variant in [null, 3, "x", {}, []]:
		check(Diary.read(v).is_empty(), "빈 일지 %s" % str(v))
	_fresh()
	var f := FileAccess.open(PAST, FileAccess.WRITE)
	f.store_string("{\"days\": [{\"date\"")   # 깨진 파일
	f.close()
	var c := _again()
	c.see("pica_serica", "2027-01-14", "day")
	eq(c.diary_days().size(), 1, "곁의 파일이 깨져도 오늘 것은 보인다")
	wipe(PATH)
	wipe(PAST)
