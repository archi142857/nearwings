extends "res://tests/test_case.gd"
## 사용자 설정(Prefs), 설정의 소리 크기(SoundMix), 출처와 라이선스(Credits), 설정 화면의 글

const FILE := "user://test_prefs.json"


func _write(text: String) -> void:
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _loaded(text: String) -> Dictionary:
	_write(text)
	var p := Prefs.new()
	p.load_file(FILE)
	wipe(FILE)
	return p.values


func test_missing_file_gives_defaults() -> void:
	var p := Prefs.new()
	p.load_file("user://no_such_prefs.json")
	eq(p.values, Prefs.DEFAULTS, "파일이 없으면 처음 값")


func test_round_trip() -> void:
	var p := Prefs.new()
	p.path = FILE
	check(p.put("music", 0.3) and p.put("haptics", false), "바뀌면 true")
	check(not p.put("music", 0.3), "같은 값이면 false")
	check(p.save(), "저장")
	var q := Prefs.new()
	q.load_file(FILE)
	eq(q.values, p.values, "저장한 값을 다시 읽는다")
	check(not FileAccess.file_exists(FILE + ".tmp"), "임시 파일이 남지 않는다")
	wipe(FILE)


func test_bad_values_fall_back() -> void:
	for text in ["", "{", "[]", "null", "\"music\""]:
		eq(_loaded(text), Prefs.DEFAULTS, "깨진 파일 %s" % text)
	var v := _loaded('{"music": "loud", "ambience": 7, "sfx": -1, "haptics": 0, "language": "fr", "debug": true, "later": 1}')
	eq(v, {"music": 1.0, "ambience": 1.0, "sfx": 0.0, "haptics": true, "language": "", "debug": true}, "종류가 다르면 처음 값, 범위 밖은 끝값, 모르는 것은 버림")


func test_language() -> void:
	eq(_loaded('{"language": "en"}')["language"], "en", "고른 언어를 다시 읽는다")
	eq(_loaded('{"music": 1}')["language"], "", "옛 파일에는 없다: 기기 언어를 따른다")
	eq(_loaded('{"language": 1}')["language"], "", "글이 아니면 처음 값")
	var was := Texts.lang
	for id: String in ["ko", "en"]:
		Texts.choose(id)
		eq(Texts.current(), id, "고른 언어로 바뀐다")
	Texts.choose("")
	eq(Texts.current(), SplashPlan.name_lang(OS.get_locale_language()), "기기 언어로 돌아온다")
	Texts.lang = was


func test_steps() -> void:
	var p := Prefs.new()
	p.put("sfx", 0.4999)
	near(p.values["sfx"], 0.5, 1e-9, "열 단계에 맞춘다")
	for i in Prefs.STEPS + 1:
		p.put("sfx", float(i) / Prefs.STEPS)
		eq(roundi(p.values["sfx"] * Prefs.STEPS), i, "%d단계" % i)


func test_user_gain() -> void:
	eq(SoundMix.user_gain(0.0), 0.0, "0은 소리 없음")
	eq(SoundMix.user_gain(1.0), 1.0, "1은 원래 크기")
	near(linear_to_db(SoundMix.user_gain(0.5)), -10.0, 0.1, "반은 −10dB")
	for i in Prefs.STEPS:
		check(SoundMix.user_gain((i + 1.0) / Prefs.STEPS) > SoundMix.user_gain(float(i) / Prefs.STEPS), "단계마다 커진다")


func test_every_bus_has_a_level() -> void:
	for b in SoundMix.WORLD_BUSES + SoundMix.DIRECT_BUSES:
		check(SoundMix.BUS_PREF.has(b) and Prefs.DEFAULTS.has(SoundMix.BUS_PREF[b]), "%s 버스의 크기 설정" % b)


func test_sound_sources_are_credited() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/sounds.json"))
	for s: Dictionary in d["sounds"]:
		for src: String in s["source"]:
			var ok := src.contains("직접 만듦") or Credits.SOUNDS.any(func(c: Array) -> bool:
				return src.contains(c[0]) and (c[1] == "Versilian Studios" or src.contains(c[1])))
			check(ok, "%s의 출처가 Credits.SOUNDS에 없다: %s" % [s["id"], src])


## 줄을 다시 이은 라이선스 글이 원문과 낱말까지 같은지 (빼는 것은 줄 긋기뿐).
func test_licences_keep_every_word() -> void:
	var texts := Engine.get_license_info().values() + [Engine.get_license_text(), FileAccess.get_file_as_string(Credits.FONT_LICENSE)]
	var rule := RegEx.create_from_string("(?m)^\\s*[-=]{4,}\\s*$")
	for t: String in texts:
		check(t.length() > 300, "라이선스 글이 비어 있지 않다")
		eq(_words("\n\n".join(Credits.flow(t))), _words(rule.sub(t, "", true)), "라이선스 글 '%s…'" % t.left(30).c_escape())


func _words(t: String) -> String:
	return " ".join(t.replace("\n", " ").replace("\t", " ").split(" ", false))


func test_credits_have_all_licences() -> void:
	var all := "\n".join(Credits.sections().map(func(s: Array) -> String: return s[1]))
	var names := {}
	for c: Dictionary in Engine.get_copyright_info():
		check(all.contains(c["name"]), "부품 %s" % c["name"])
		for p: Dictionary in c["parts"]:
			for w in String(p["license"]).replace(" or ", " and ").split(" and "):
				names[w] = true
	for n: String in names:
		check(Engine.get_license_info().has(n), "라이선스 전문 %s" % n)
	check(Credits.sections().all(func(s: Array) -> bool: return String(s[1]).strip_edges() != ""), "빈 글이 없다")


## 광고 SDK의 알림(tools/ads_notices.py): 되풀이되는 글은 몇 번과 같은지만 적으므로, 가리키는 번호가 꼭 앞에 있어야 한다.
func test_ads_notices() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Credits.ADS))
	check(data["made_from"].any(func(l: String) -> bool: return "ads-mobile-sdk" in l), "광고 SDK가 목록에 있다")
	var link := RegEx.create_from_string("^\\[Same text as in ([0-9]+): ")
	var links := 0
	for i: int in data["texts"].size():
		var t: Array = data["texts"][i]
		check(String(t[0]).begins_with("%d. " % (i + 1)), "번호 %s" % t[0])
		check(not t[1].is_empty() and t[1].all(func(p: String) -> bool: return p.strip_edges() != ""), "빈 글이 없다: %s" % t[0])
		for p: String in t[1]:
			var m := link.search(p)
			if m:
				links += 1
				check(int(m.get_string(1)) <= i + 1, "앞의 글을 가리킨다: %s" % p.left(60))
	check(links > 50 and "Apache License" in data["texts"][0][1][0], "가장 많이 가리키는 Apache 라이선스가 맨 앞에 있다")
	var all := "\n".join(Credits.sections().map(func(s: Array) -> String: return s[1]))
	for l: String in ["Google Mobile Ads SDK", "The Chromium Authors", "ads-mobile-sdk"]:
		check(all.contains(l), "출처와 라이선스에 '%s'가 있다" % l)


## 설정 화면의 버전은 project.godot에서 읽는다. 저장소의 VERSION과 어긋나면 옛 번호가 보인다.
func test_version_matches() -> void:
	var file := ProjectSettings.globalize_path("res://").path_join("../VERSION")
	eq(ProjectSettings.get_setting("application/config/version"), FileAccess.get_file_as_string(file).strip_edges(), "project.godot의 config/version과 VERSION")
