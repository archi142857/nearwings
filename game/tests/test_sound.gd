extends "res://tests/test_case.gd"
## 소리: 넘겨받은 파일과 값(SoundBank), 섞기 계산(SoundMix, 04_사운드 계획 '넘겨주기'), 음악과 환경음의 움직임.

const MUSIC := preload("res://scripts/audio/park_music.gd")
const AMBIENCE := preload("res://scripts/audio/ambience.gd")


func test_files_match_sounds_json() -> void:
	var bank := SoundBank.new()
	check(bank.sounds.size() >= 58, "소리 가짓수 %d" % bank.sounds.size())
	var buses: Array = SoundMix.WORLD_BUSES + SoundMix.DIRECT_BUSES
	for id: String in bank.sounds:
		var s: Dictionary = bank.sounds[id]
		check(s["bus"] in buses, "%s 버스 %s" % [id, s["bus"]])
		for i in s["files"].size():
			var f: String = s["files"][i]
			var st: AudioStream = load(SoundBank.DIR + f)
			check(st != null, "%s가 있다" % f)
			if st == null:
				continue
			near(st.get_length(), float(s["sec"][i]), 0.002, "%s 길이" % f)
			if st is AudioStreamOggVorbis:
				eq(st.loop, s["loop"], "%s 루프" % f)
				eq(st.loop_offset, 0.0, "%s 루프 자리" % f)
				eq(st.bpm, float(s.get("bpm", 0)), "%s bpm" % f)
				eq(st.beat_count, int(s.get("beat_count", 0)), "%s 박 수" % f)
				if s.has("bpm"):
					near(st.get_length(), st.beat_count * 60.0 / st.bpm, 1e-3, "%s 길이 = 박자 길이" % f)
			else:
				eq((st as AudioStreamWAV).loop_mode, AudioStreamWAV.LOOP_DISABLED, "%s 루프" % f)
		var out := bank.stream(id)
		if out is AudioStreamRandomizer:
			eq(out.streams_count, s["files"].size(), "%s 변형 수" % id)
			near(out.random_pitch_semitones, float(s.get("random_pitch_semitones", 0.0)), 1e-4, "%s 무작위 음높이" % id)
			near(out.random_volume_offset_db, float(s.get("random_volume_db", 0.0)), 1e-4, "%s 무작위 음량" % id)


func test_loading_in_background() -> void:
	var bank := SoundBank.new()
	check(not bank.is_ready("sfx_shutter"), "읽으라고 하기 전에는 준비되지 않았다")
	bank.request()
	bank.finish()
	for id: String in bank.sounds:
		check(bank.is_ready(id) and bank.stream(id) != null, "%s를 뒤에서 읽었다" % id)


func test_no_old_files() -> void:
	# 목록에 없는 소리가 앱에 따라 들어가지 않는다
	var listed := {}
	var bank := SoundBank.new()
	for id: String in bank.sounds:
		for f: String in bank.sounds[id]["files"]:
			listed[f] = true
	for dir in DirAccess.get_directories_at(SoundBank.DIR):
		for f in DirAccess.get_files_at(SoundBank.DIR + dir):
			if f.get_extension() in ["ogg", "wav"]:
				check(listed.has(dir + "/" + f), "%s/%s가 sounds.json에 있다" % [dir, f])


func test_every_bird_and_perch_has_a_sound() -> void:
	var bank := SoundBank.new()
	var db := SpeciesDB.new()
	db.load_file("res://data/species.json")
	for sp in db.list:
		for what in ["in", "out", "pass"]:
			var id := "sfx_wing_%s_%s" % [bank.wing.get(sp["flight"], "?"), what]
			check(bank.sounds.has(id), "%s 날갯짓 %s" % [sp["ko"], id])
	for place: String in Places.open():
		check(bank.sounds.has("sfx_walk_" + place), "%s로 걸어가는 소리" % place)
		for kind: String in Perches.KINDS.filter(func(k: String) -> bool: return Perches.open_in(k, Places.open())):
			check(bank.land.has(kind) and bank.sounds.has(bank.land_sound(place, kind)), "%s의 %s에 앉는 소리" % [place, kind])
	eq(bank.land_sound("mountain_forest", "ground"), "sfx_land_leaves", "숲의 땅에는 낙엽이 있다")
	eq(bank.land_sound("urban_river_park", "ground"), "sfx_land_ground", "공원의 땅은 그대로")


func test_acts_have_sounds() -> void:
	var bank := SoundBank.new()
	var life: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/life.json"))["species"]
	var made := {}
	for id: String in life:
		for act: Dictionary in life[id]["acts"]:
			for s: Array in act["seq"]:
				var sound := SoundMix.act_sound(act["id"], int(s[0]), true, 0) if int(s[0]) > 0 else ""
				if sound != "":
					check(bank.sounds.has(sound), "%s의 %s: %s" % [id, act["id"], sound])
					made[act["id"]] = true
	for act: String in SoundMix.ACT_SOUND:   # 그림 번호가 어긋나면 그 행동은 조용해진다
		check(made.has(act), "%s 소리가 나는 때가 있다" % act)
	# 어치는 도토리를 묻을 때와 낙엽을 덮을 때의 소리가 다르다
	eq(SoundMix.act_sound("acorn", 1, true, 1), "act_bury", "두 바퀴째에도 묻는다")
	eq(SoundMix.act_sound("acorn", 2, true, 0), "act_leaf", "낙엽을 덮는다")
	eq(SoundMix.act_sound("acorn", 0, true, 0), "", "다른 그림에는 소리가 없다")
	eq([1, 2].map(func(n: int) -> String: return SoundMix.act_sound("peer", n, false, 3)), ["act_dunk", "act_drip"], "논병아리는 머리를 담글 때와 들 때의 소리가 다르다")
	check(bank.sounds.has("sfx_dive_big") and bank.sounds.has("sfx_dive_small") and bank.sounds.has("sfx_dive_smooth"), "놀라 잠수하는 소리")
	eq(SoundMix.act_sound("없는 행동", 1, true, 0), "", "없는 행동은 조용하다")


func test_phase_weights_follow_background() -> void:
	# 낮 12시는 낮 줄기만, 0시는 밤, 5:45는 새벽, 18:30은 해 질 녘
	for row in [[12.0, 2], [0.0, 4], [5.75, 1], [18.5, 3]]:
		var w := SoundMix.stem_weights(row[0])
		near(w[row[1]], 1.0, 1e-6, "%s시 무게" % str(row[0]))
		near(w[0], 1.0, 1e-6, "바탕은 늘 1")
		var db := SoundMix.stem_db(row[0])
		near(db[row[1]], 0.0, 1e-4, "%s시 그 줄기 0dB" % str(row[0]))
	# 배경 색표와 같은 무게: 17:45는 낮과 해 질 녘이 반씩
	var w2 := SoundMix.stem_weights(17.75)
	near(w2[2], 0.5, 1e-6, "17:45 낮")
	near(w2[3], 0.5, 1e-6, "17:45 해 질 녘")
	near(SoundMix.stem_db(17.75)[2], -3.01, 0.02, "반씩 섞일 때 −3dB (같은 힘)")


func test_equal_power_and_no_nan() -> void:
	var h := 0.0
	while h < 24.0:
		var w := SoundMix.stem_weights(h)
		var power := 0.0
		for i in range(1, 5):
			power += pow(SoundMix.stem_gain(w[i]), 2.0)
		near(power, 1.0, 1e-5, "%.2f시 시간대 층 세기 합" % h)
		for colour in [1.0, 0.7, 0.0]:
			for v in SoundMix.stem_db(h, colour):
				check(is_finite(v) and v >= -80.01 and v <= 0.0001, "%.2f시 음량 %s" % [h, str(v)])
		h += 0.05


func test_colour_layers_step_back() -> void:
	var bank := SoundBank.new()
	near(SoundMix.colour_gain(0.0, 0.0, bank.bird_db), 1.0, 1e-6, "새가 없으면 그대로")
	near(linear_to_db(SoundMix.colour_gain(1.0, 0.0, bank.bird_db)), -3.0, 1e-3, "새가 있으면 −3dB")
	near(SoundMix.colour_gain(1.0, 1.0, bank.bird_db), 0.0, 1e-6, "도구를 들면 끈다")
	near(SoundMix.stem_db(12.0, 0.0)[0], 0.0, 1e-6, "그래도 바탕은 0dB")
	near(SoundMix.stem_db(12.0, 0.0)[2], -80.0, 0.01, "낮 층은 꺼진다")


func test_ambience_follows_hour() -> void:
	var bank := SoundBank.new()
	var breeze: Dictionary = bank.sounds["amb_urban_river_park_breeze"]["time_of_day_db"]
	var insects: Dictionary = bank.sounds["amb_urban_river_park_night"]["time_of_day_db"]
	near(SoundMix.phase_gain(12.0, breeze), 1.0, 1e-6, "낮 바람 0dB")
	near(linear_to_db(SoundMix.phase_gain(0.0, breeze)), -5.0, 1e-3, "밤 바람 −5dB")
	eq(SoundMix.phase_gain(12.0, insects), 0.0, "낮에는 풀벌레가 없다")
	near(SoundMix.phase_gain(23.0, insects), 1.0, 1e-6, "밤 풀벌레 0dB")
	near(linear_to_db(SoundMix.phase_gain(5.75, insects)), -10.0, 1e-3, "새벽 풀벌레 −10dB")


func test_ambience_follows_month() -> void:
	var bank := SoundBank.new()
	var loud := func(id: String, month: int, hour: float) -> float:
		var s: Dictionary = bank.sounds["amb_urban_river_park_" + id]
		return SoundMix.month_gain(month, s.get("month_db", [])) * SoundMix.phase_gain(hour, s["time_of_day_db"])
	check(loud.call("cicada", 8, 13.0) > 0.5, "8월 낮에는 매미가 운다")
	for m in [1, 4, 6, 10, 12]:
		eq(loud.call("cicada", m, 13.0), 0.0, "%d월에는 매미가 없다" % m)
	eq(loud.call("cicada", 8, 23.0), 0.0, "밤에는 매미가 없다")
	check(loud.call("night", 9, 23.0) > 0.5, "9월 밤에는 풀벌레가 운다")
	eq(loud.call("night", 1, 23.0), 0.0, "겨울밤에는 풀벌레가 없다")
	check(loud.call("winter", 1, 13.0) > loud.call("winter", 11, 13.0), "한겨울 바람이 가장 세다")
	eq(loud.call("winter", 7, 13.0), 0.0, "여름에는 겨울바람이 없다")
	eq(SoundMix.month_gain(3, []), 1.0, "달을 적지 않은 소리는 늘 그대로")


func test_far_sounds_by_month_and_night() -> void:
	var bank := SoundBank.new()
	var summer := AMBIENCE.shot_choices(bank, true, 7, "")
	summer.sort()
	eq(summer, ["amb_shot_plop", "amb_shot_reeds"] as Array[String], "여름밤에는 물고기와 갈대만")
	eq(AMBIENCE.shot_choices(bank, true, 7, "amb_shot_plop"), ["amb_shot_reeds"] as Array[String], "앞에 난 것은 뺀다")
	check(not "amb_shot_plop" in AMBIENCE.shot_choices(bank, false, 1, ""), "겨울에는 물고기가 뛰지 않는다")
	check("amb_shot_leaves" in AMBIENCE.shot_choices(bank, false, 11, ""), "늦가을에는 마른 잎이 구른다")
	for month in range(1, 13):
		for night in [false, true]:
			var at := {}
			for place: String in Places.open():
				at[place] = AMBIENCE.shot_choices(bank, night, month, "", place)
				check(at[place].size() >= 2, "%d월 %s %s에도 고를 소리가 둘은 있다" % [month, "밤" if night else "낮", place])
			for place: String in at:
				for other: String in at:
					check(place == other or not at[place].any(func(id: String) -> bool: return id in at[other]), "%d월에 %s와 %s의 먼 소리가 섞이지 않는다" % [month, place, other])


func test_world_filter() -> void:
	var end := SoundBank.new().muffle
	eq(end, Vector2(1200.0, -5.0), "다 연 가방의 끝값 (사운드 세션, 2026-12-24)")
	var closed := SoundMix.world_filter(0.0, end)
	near(closed.x, 20000.0, 1e-3, "닫힌 가방: 저역 통과 없음")
	near(closed.y, 0.0, 1e-6, "닫힌 가방: 음량 그대로")
	var open := SoundMix.world_filter(1.0, end)
	near(open.x, end.x, 1e-3, "다 연 가방: 끝값")
	near(open.y, end.y, 1e-6, "다 연 가방: 끝 음량")
	near(SoundMix.world_filter(0.5, end).x, sqrt(20000.0 * end.x), 1e-2, "가운데는 기하 평균")


func test_one_sound_after_shutter() -> void:
	var new := {"new": true, "complete": false}
	var done := {"new": false, "complete": true}
	var again := {"new": false, "complete": false}
	eq(SoundMix.shot_sound([]), "sfx_photo_empty", "빈 사진")
	eq(SoundMix.shot_sound([again]), "sfx_photo_again", "이미 찾은 새")
	eq(SoundMix.shot_sound([new, again]), "jingle_new", "새로 찾은 새가 먼저")
	eq(SoundMix.shot_sound([again, new]), "jingle_new", "차례가 바뀌어도")
	eq(SoundMix.shot_sound([new, done]), "jingle_page", "한 쪽 완성이 가장 먼저")


func test_music_ducks_for_jingles() -> void:
	var m: Node = MUSIC.new()
	m.bank = SoundBank.new()
	m.duck_for(m.bank.duck_hold["jingle_new"])
	var t := 0.0
	var seen := {}
	while t < 3.2:
		m.tick_duck(0.01)
		t += 0.01
		seen[snappedf(t, 0.01)] = m.duck
	near(seen[0.06], 0.5, 0.06, "0.06초에 반쯤 내려간다")
	near(seen[0.13], 1.0, 1e-6, "0.12초에 다 내려간다")
	near(seen[1.79], 1.0, 1e-6, "1.8초까지 내려 둔다")
	near(seen[2.25], 0.5, 0.03, "0.9초에 걸쳐 돌아온다")
	near(seen[2.75], 0.0, 1e-6, "다 돌아왔다")
	m.duck_for(m.bank.duck_hold["sfx_photo_again"])
	m.tick_duck(0.01)
	eq(m.duck, 0.0, "작은 확인음에는 내리지 않는다")
	m.free()


func test_music_rests_after_long_stay() -> void:
	var m: Node = MUSIC.new()
	m.bank = SoundBank.new()
	var t := 0.0
	while m.rest < 1.0 and t < 1200.0:
		m.tick_rest(0.1)
		t += 0.1
	check(t > 8.0 * 60.0 + 7.9 and t < 8.0 * 60.0 + 10.2, "8분 뒤 8~10초에 걸쳐 끈다 (%.1f초)" % t)
	var quiet := 0.0
	while m.rest >= 1.0 and quiet < 1200.0:
		m.tick_rest(0.1)
		quiet += 0.1
	check(quiet > 59.0 and quiet < 181.0, "1~3분 쉰다 (%.1f초)" % quiet)
	var part := 32.0 * 60.0 / 72.0
	near(fposmod((m.start_at + m.rest_fade) / part + 0.5, 1.0), 0.5, 1e-4, "다 커졌을 때 여덟 마디 경계가 온다 (%.2f초부터)" % m.start_at)
	check(m.start_at >= 0.0 and m.start_at < 133.3, "곡 안에서")
	while m.rest > 0.0 and quiet < 1200.0:
		m.tick_rest(0.1)
		quiet += 0.1
	eq(m.rest, 0.0, "다시 다 켜진다")
	m.free()
