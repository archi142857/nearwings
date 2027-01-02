extends "res://tests/test_case.gd"
## 0.2.0 들판의 규칙: 새의 경계심과 행동(BirdMind), 사진 채점(Shot), 계절(Seasons), 출현표(Arrivals), 빙고, 스티커, 사진 그리기.

const DT := 1.0 / 30.0
const ACTS := [{"id": "preen", "special": false}, {"id": "hop", "special": true}]


func _rng(s := 5) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r


func test_calm_bird_acts() -> void:
	# 가만히 두면 머무는 동안 행동을 한다. 대표 행동도 네 번에 세 번은 본다
	var seen_act := 0
	var seen_special := 0
	for n in 200:
		var rng := _rng(n)
		var m := BirdMind.new(0.4)
		m.settle(rng)
		var acts := {}
		var t := 0.0
		while t < 28.0:
			m.tick(DT, rng, ACTS)
			if m.act != "":
				acts[m.act] = true
			t += DT
		seen_act += int(not acts.is_empty())
		seen_special += int(acts.has("hop"))
	check(seen_act == 200, "가만히 두면 모두 행동한다 (%d/200)" % seen_act)
	check(seen_special > 130 and seen_special < 190, "대표 행동을 본 새 %d/200 (늘 나오지는 않는다)" % seen_special)


## 흔한 행동을 못 하는 자리(포장된 길의 꿩)에서도 대표 행동만 이어서 하지는 않는다. 그동안은 쉰다.
func test_special_act_stays_special() -> void:
	var rng := _rng()
	var hops := 0
	for i in 1000:
		var id := BirdMind.pick(rng, [ACTS[1]])
		check(id in ["hop", ""], "할 수 있는 것만 고른다 (%s)" % id)
		hops += int(id == "hop")
	check(absf(hops / 1000.0 - BirdMind.SPECIAL_CHANCE) < 0.06, "대표 행동만 할 수 있는 자리에서 1000번에 %d번 했다" % hops)
	eq(BirdMind.pick(rng, []), "", "할 수 있는 것이 없으면 쉰다")


func test_first_shot_never_flushes() -> void:
	# 가장 예민한 새도 막 앉았을 때 한 번 찍었다고 바로 날아가지 않는다
	var rng := _rng()
	var m := BirdMind.new(0.9)
	m.hear_shutter()
	for i in 60:
		m.tick(DT, rng, ACTS)
		check(not m.flushed(), "첫 셔터로는 날아가지 않는다")


func test_flush_only_after_alert() -> void:
	# 셔터를 마구 누르면 날아가는데, 경계 자세를 적어도 ALERT_MIN_SEC 보인 뒤다
	var rng := _rng()
	var m := BirdMind.new(0.7)
	var alert_at := -1.0
	var flush_at := -1.0
	var t := 0.0
	while t < 10.0 and flush_at < 0.0:
		if fmod(t, 0.3) < DT:
			m.hear_shutter()
		m.tick(DT, rng, ACTS)
		if m.mood == BirdMind.Mood.ALERT and alert_at < 0.0:
			alert_at = t
			eq(m.act, "", "경계하면 하던 행동을 멈춘다")
		if m.flushed():
			flush_at = t
		t += DT
	check(alert_at >= 0.0 and flush_at > 0.0, "마구 누르면 날아간다")
	check(flush_at - alert_at >= BirdMind.ALERT_MIN_SEC - 2 * DT, "경계 자세를 %.2f초 보였다" % (flush_at - alert_at))


func test_waiting_calms_down() -> void:
	var rng := _rng()
	var m := BirdMind.new(0.7)
	m.hear_shutter()
	m.hear_shutter()
	m.tick(DT, rng, ACTS)
	eq(m.mood, BirdMind.Mood.ALERT, "두 번 이어 찍으면 경계한다")
	for i in int(12.0 / DT):
		m.tick(DT, rng, ACTS)
		check(not m.flushed(), "기다리면 날아가지 않는다")
	check(m.mood != BirdMind.Mood.ALERT and m.alarm < BirdMind.CALM_BELOW, "가만히 있으면 풀린다 (%.2f)" % m.alarm)
	check(m.spooked, "놀란 적이 있다고 남는다")


func test_slow_finder_does_not_scare() -> void:
	var m := BirdMind.new(0.9)
	var a := m.alarm
	m.see_move(BirdMind.MOVE_FROM * 0.9, 1.0)
	eq(m.alarm, a, "천천히 움직이면 새가 신경 쓰지 않는다")
	m.see_move(BirdMind.MOVE_FROM * 3.0, 0.2)
	check(m.alarm > a, "휙 움직이면 신경 쓴다")


func test_grade_stars() -> void:
	var frame := Rect2(100, 100, 42, 42)
	var sharp3 := Shot.grade(Rect2(108, 112, 26, 18), frame, true)
	check(sharp3["hit"] and sharp3["stars"] == 3, "가운데에 크게, 초점까지: 별 셋 (%s)" % str(sharp3))
	eq(Shot.grade(Rect2(108, 112, 26, 18), frame, false)["stars"], 2, "초점이 안 맞으면 별 둘")
	var tail := Shot.grade(Rect2(108, 112, 26, 18), frame, true, false)
	eq([tail["stars"], tail["big"], tail["hit"], tail["whole"]], [2, false, true, false], "물속으로 들어가느라 다 안 보이면 찍히기는 해도 '크게'는 아니다")
	var small := Shot.grade(Rect2(115, 115, 12, 10), frame, true)
	check(small["hit"] and not small["big"] and small["center"], "작게 찍히면 '크게'가 없다")
	var side := Shot.grade(Rect2(115, 112, 27, 18), frame, true)
	check(side["hit"] and not side["center"], "옆으로 치우치면 '가운데'가 없다")
	var cut := Shot.grade(Rect2(96, 95, 50, 50), frame, true)
	check(cut["hit"] and cut["big"] and not cut["center"], "잘리면 '가운데'가 없다 (%s)" % str(cut))
	check(not Shot.grade(Rect2(70, 100, 40, 20), frame, true)["hit"], "반도 안 들어오면 찍힌 것이 아니다")
	eq(Shot.grade(Rect2(), frame, true)["stars"], 0, "빈 새")


func test_every_bird_has_a_three_star_lens() -> void:
	# 어떤 새든 앉은 모습을 별 셋으로 찍을 렌즈가 있어야 한다
	var db := SpeciesDB.new()
	db.load_file("res://data/species.json")
	var used := {}
	for sp in db.list:
		var r := SpeciesDB.used_rect(sp["tex"]["stand"]).size * 0.8
		var i := Shot.best_lens(r)
		var frame := Rect2(0, 0, Shot.LENSES[i], Shot.LENSES[i])
		var g := Shot.grade(Rect2(frame.get_center() - r * 0.5, r), frame, true)
		eq(g["stars"], 3, "%s: %s 렌즈로 별 셋 (%s칸)" % [sp["ko"], Shot.lens_name(i), str(r)])
		used[i] = true
	eq(used.size(), Shot.LENSES.size(), "렌즈 셋이 다 쓸모 있다 (%s)" % str(used.keys()))


## 행동하는 동안 나오는 그림은 모두 가장 긴 렌즈로 '크게'가 된다. 둘 가운데 한 장이라도 작으면 별이 깜빡여서 셋을 받기 어렵다.
## 줄기 뒤로 숨는 그림(hide)만 빼고. 그 새는 나와 있을 때 찍는다.
func test_act_pictures_are_big() -> void:
	var db := SpeciesDB.new()
	db.load_file("res://data/species.json")
	db.load_life("res://data/life.json", Places.ORDER)
	var seen := 0
	for month: int in range(1, 13):   # 철마다 모습이 다른 새의 그림까지
		db.dress(month)
		for sp: Dictionary in db.list:
			for act: Dictionary in sp["acts"]:
				if act["id"] == "hide":
					continue
				for tex: Texture2D in act["tex"] + act.get("wet", {}).get("tex", []):
					var r := SpeciesDB.used_rect(tex).size * 0.8
					check(maxf(r.x, r.y) >= Shot.LENSES[-1] * Shot.BIG_SHARE, "%s의 %s: 그림이 작아 '크게'가 안 된다 (%s칸)" % [sp["ko"], act["id"], str(r)])
					seen += 1
	check(seen > 1000, "그림을 다 봤다 (%d장)" % seen)


## 렌즈에 적은 초점거리가 괄호 크기와 맞고(한 변에 반비례한다), 눌린 그림까지 단추 안에 들어가는지.
func test_focal_lengths() -> void:
	var last := Shot.LENSES.size() - 1
	for i in Shot.LENSES.size():
		var real: float = Shot.LENS_MM[last] * Shot.LENSES[last] / Shot.LENSES[i]
		check(absf(Shot.LENS_MM[i] / real - 1.0) < 0.01, "%s 렌즈의 괄호는 %.1fmm다" % [Shot.lens_name(i), real])
		var art := FieldArt.focal(Shot.LENS_MM[i]).get_size()
		check(art.x + 10 <= 40 and art.y + 9 <= 32, "%s 글(%s칸)이 단추에 들어간다" % [Shot.lens_name(i), art])   # 단추는 40×34칸(capture_ui.gd의 BUTTON_W)
	var goal: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/bingo.json"))["tasks"]["tele3"]
	for lang: String in goal:
		check(Shot.lens_name(last) in String(goal[lang]), "가장 긴 렌즈를 쓰는 빙고 목표에 단추에 적힌 %s가 있다: %s" % [Shot.lens_name(last), goal[lang]])


## 안 찍혔을 때 까닭을 바르게 말하는지. 몸이 거의 다 들어와 있는데 '밖에 있다'고 하면 안 된다.
func test_why_missed() -> void:
	var frame := Rect2(100, 100, 42, 42)
	eq(Shot.why_missed([], frame), "no_bird", "새가 없으면")
	eq(Shot.why_missed([Rect2(200, 100, 20, 20)], frame), "no_bird", "멀리 있으면 없는 것")
	eq(Shot.why_missed([Rect2(150, 110, 20, 20)], frame), "no_bird_near", "바로 밖에 있으면")
	eq(Shot.why_missed([Rect2(140, 110, 20, 20)], frame), "no_bird_near", "끝만 걸치면 밖에 있는 것")
	eq(Shot.why_missed([Rect2(130, 110, 20, 20)], frame), "bird_part", "반쯤 들어왔으면")
	eq(Shot.why_missed([Rect2(90, 90, 62, 62)], frame), "bird_big", "괄호를 꽉 채우고도 넘치면")
	eq(Shot.why_missed([Rect2(150, 110, 20, 20), Rect2(128, 110, 20, 20)], frame), "bird_part", "두 마리면 더 많이 들어온 새")
	# 어떤 새든 어느 렌즈로든, 가운데에 맞췄는데 '없다'거나 '밖에 있다'고 하지 않는다
	var db := SpeciesDB.new()
	db.load_file("res://data/species.json")
	var big := 0
	for sp in db.list:
		var r := SpeciesDB.used_rect(sp["tex"]["stand"]).size * 0.8
		for side: float in Shot.LENSES:
			var f := Rect2(0, 0, side, side)
			var bird := Rect2(f.get_center() - r * 0.5, r)
			if not Shot.grade(bird, f, true)["hit"]:
				eq(Shot.why_missed([bird], f), "bird_big", "%s: 괄호 %d칸보다 크다" % [sp["ko"], int(side)])
				big += 1
	check(big > 0, "가장 긴 렌즈에 안 들어가는 새가 있다 (%d)" % big)


func test_main_subject() -> void:
	var frame := Rect2(0, 0, 64, 64)
	var rects := [Rect2(40, 40, 20, 20), Rect2(20, 20, 34, 24), Rect2(-30, 0, 20, 20)]
	var grades := []
	for r in rects:
		grades.append(Shot.grade(r, frame, true))
	eq(Shot.main_subject(grades, rects, frame), 1, "크고 가운데인 새가 주인공")
	eq(Shot.main_subject([], [], frame), -1, "새가 없으면 -1")


func test_seasons() -> void:
	for m in range(1, 13):
		check(Seasons.of_month(m) in Seasons.ORDER, "%d월" % m)
	eq(Seasons.of_month(12), "winter", "12월")
	eq(Seasons.of_month(4), "spring", "4월")
	var kinds := {}
	for m in range(1, 13):
		for d in range(1, 29):
			var a := Seasons.drift(2026, m, d, 9.0, Places.HOME)
			eq(a, Seasons.drift(2026, m, d, 9.5, Places.HOME), "같은 때에는 같은 하늘")
			for place: String in ["farmland", "tidal_flat", "sea"]:
				eq(Seasons.drift(2026, m, d, 9.0, place), a if a == "snow" else "", "%s에는 눈만 흩날린다 (%d월)" % [place, m])
			if a != "":
				kinds[a] = kinds.get(a, 0) + 1
				check(not (a == "snow" and m in [4, 5, 6, 7, 8, 9, 10, 11]), "눈은 겨울에만 (%d월)" % m)
	check(kinds.has("snow") and kinds.has("petal") and kinds.has("leaf"), "눈, 꽃잎, 낙엽이 다 있다 %s" % str(kinds))


func test_drift_keeps_falling() -> void:
	# 달력은 30초마다 다시 본다. 그때마다 새로 뿌리면 내리던 눈이 한꺼번에 튄다
	var d := Drift.new()
	var view := Rect2(3.0, 5.0, 216.0, 480.0)
	d.set_kind("snow", view)
	var first := d.bits.duplicate()
	check(first.size() > 30, "눈 조각이 있다 (%d)" % first.size())
	d.set_kind("snow", view)
	check(d.bits == first, "같은 것이 흩날리는 동안에는 다시 뿌리지 않는다")
	d.free()


func test_next_month() -> void:
	var swallow := [0, 0, 1, 5, 5, 5, 5, 4, 3, 1, 0, 0]
	eq(Seasons.next_month(swallow, 12), 3, "12월에 제비는 3월에 돌아온다")
	eq(Seasons.next_month(swallow, 6), 6, "6월에는 지금 있다")
	check(Seasons.leaving_soon(swallow, 10) and not Seasons.leaving_soon(swallow, 7), "10월이 지나면 떠난다")
	eq(Seasons.next_month([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], 5), 0, "늘 없는 새")


func test_arrivals() -> void:
	var list := [
		{"id": "a", "months": [5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5], "active": {"day": 3, "dawn": 3, "evening": 2, "night": 0}},
		{"id": "b", "months": [0, 0, 0, 5, 5, 5, 5, 5, 5, 0, 0, 0], "active": {"day": 3, "dawn": 3, "evening": 2, "night": 0}},
		{"id": "c", "months": [3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3], "active": {"day": 1, "dawn": 2, "evening": 3, "night": 3}},
	]
	var rng := _rng()
	var got := {"a": 0, "b": 0, "c": 0}
	for i in 2000:
		got[list[Arrivals.pick(list, 1, 12.0, rng.randf())]["id"]] += 1
	check(got["b"] == 0 and got["a"] > got["c"] * 5, "1월 낮: 여름새는 안 오고 낮 새가 많다 %s" % str(got))
	for i in 300:
		eq(list[Arrivals.pick(list, 1, 23.0, rng.randf())]["id"], "c", "밤에는 밤에 움직이는 새만")
	var day_only := [list[0], list[1]]
	eq(Arrivals.pick(day_only, 1, 23.0, 0.7), -1, "밤에 올 새가 없으면 아무도 안 온다")
	eq(Arrivals.pick([], 1, 12.0, 0.7), -1, "고를 새가 없다")
	list[0]["alone"] = [1, 2]
	var ids := func(month: int, here: Array) -> Array: return Arrivals.free_to_come(list, month, here).map(func(sp: Dictionary) -> String: return sp["id"])
	eq(ids.call(1, ["a", "c"]), ["b", "c"], "혼자 지내는 달에는 와 있는 종을 뺀다")
	eq(ids.call(3, ["a", "c"]), ["a", "b", "c"], "다른 달에는 둘이 와도 된다")
	eq(ids.call(1, ["c"]), ["a", "b", "c"], "그 종이 없으면 온다")


func test_bingo_cards() -> void:
	for places: Array in [[Places.HOME], Places.ORDER]:
		var elsewhere := 0
		for n in 40:
			var c := Bingo.card(n, places)
			eq(c.size(), 9, "%d판은 아홉 칸" % n)
			var uniq := {}
			var timed := 0
			for t: String in c:
				uniq[t] = true
				check(Bingo.TASKS.has(t), "%d판 목표 %s" % [n, t])
				timed += int(t in Bingo.TIMES)
				elsewhere += int(Perches.FIRST_IN.has(t))
				check(Perches.open_in(t, places), "%d판: 갈 수 없는 장소의 칸 %s" % [n, t])
			eq(uniq.size(), 9, "%d판에 겹치는 칸이 없다" % n)
			check(timed <= 1, "%d판에 때를 맞추는 칸은 하나까지" % n)
		eq(elsewhere > 0, places.size() > 1, "다른 장소의 칸은 그곳에 갈 수 있을 때만 나온다 (%d번)" % elsewhere)
	for k in range(1, Places.ORDER.size() + 1):
		var stuck := range(300).filter(func(n: int) -> bool: return not Bingo.has_free_line(Bingo.card(n, Places.ORDER.slice(0, k))))
		eq(stuck, [], "장소 %d곳: 어느 판에나 하천 공원에서 아무 때나 채울 수 있는 줄이 있다" % k)
	check(not Bingo.has_free_line(["lamp", "dawn", "fly", "water", "log", "two", "mud", "tele3", "bush"]), "갯벌, 통나무, 덤불, 새벽이 줄마다 낀 판")
	check(["wire", "mud", "breakwater"].all(func(t: String) -> bool: return range(40).any(func(n: int) -> bool: return t in Bingo.card(n, Places.ORDER))), "논밭에 갈 수 있으면 전깃줄 칸이, 갯벌은 갯벌 칸이, 바다는 방파제 칸이 나온다")
	eq(Bingo.card(4, Places.ORDER.slice(0, 3)), ["star3", "small", "two", "special3", "calm", "rock", "dawn", "fly", "lamp"], "0.4.1까지 세 곳에서 받은 판은 그때의 아홉 칸이다")
	eq(Bingo.card(4, Places.ORDER.slice(0, 2)), Bingo.card(4, ["urban_river_park", "mountain_forest"]), "논밭이 없으면 그대로다")
	eq(Bingo.card(3), Bingo.card(3), "같은 판은 늘 같다")
	eq(Bingo.card(4, [Places.HOME]), ["nap", "small", "night", "special3", "black", "tele3", "bench", "fly3", "fly"], "0.2.7까지 받은 판은 그때의 아홉 칸이다")
	eq(Bingo.line_count([true, true, true, false, false, false, false, false, false]), 1, "한 줄")
	eq(Bingo.line_count([true, true, true, true, true, true, true, true, true]), 8, "다 채우면 여덟 줄")


func test_bingo_tasks_can_match() -> void:
	# 모든 목표에 맞는 사진이 있다
	var shots := []
	for id in ["corvus_macrorhynchos", "poecile_palustris", "ardea_cinerea"]:
		var len_cm := {"corvus_macrorhynchos": 57.0, "poecile_palustris": 12.5, "ardea_cinerea": 86.0}[id] as float
		for slot in Shot.SLOTS:
			for perch in ["branch", "lamp", "bench", "reed", "grass", "water", "bush", "rock", "log", "wire", "mud", "breakwater"]:
				for phase in ["day", "dawn", "evening", "night"]:
					for act in ["", "nap", "peck"]:
						shots.append({"id": id, "length_cm": len_cm, "slot": slot, "flying": slot == "fly", "act": act, "stars": 3, "lens": 2, "perch": perch,
								"phase": phase, "present": 2, "new_slot": true, "seen": true, "calm": 3})
	for t: String in Bingo.TASKS:
		check(shots.any(func(s: Dictionary) -> bool: return Bingo.matches(t, s)), "목표 %s에 맞는 사진이 있다" % t)
		check(not Bingo.matches(t, {}), "빈 사진은 %s에 안 맞는다" % t)


## 하늘을 맴돌거나 물을 스치는 새는 사진이 대표 행동 칸에 들어가지만, 빙고에서는 날고 있는 새이기도 하다.
func test_air_acts_count_as_flying() -> void:
	var soar := {"slot": "special", "flying": true, "act": "soar", "stars": 3, "perch": ""}
	eq(["fly", "fly3", "special", "special3", "branch", "ground", "water", "common"].map(func(t: String) -> bool: return Bingo.matches(t, soar)),
			[true, true, true, true, false, false, false, false], "맴도는 말똥가리")
	check(not Bingo.matches("fly3", soar.merged({"stars": 2}, true)), "별 둘이면 '날고 있는 새로 별 셋'은 아니다")
	eq(Perches.KINDS.filter(func(k: String) -> bool: return Bingo.matches("ground", {"slot": "perch", "flying": false, "perch": k})), Perches.LAND, "땅에 내려온 새: 땅과 풀밭, 논바닥, 갯벌 바닥, 모래밭")
	var sit := {"slot": "special", "flying": false, "act": "berry", "stars": 3, "perch": "branch"}
	eq(["fly", "fly3", "special3", "branch"].map(func(t: String) -> bool: return Bingo.matches(t, sit)), [false, false, true, true], "앉아서 하는 행동은 나는 새가 아니다")


## 새가 하는 행동은 빠짐없이 먹는 것, 쉬는 것, 그 밖의 것 가운데 하나다. 새 행동을 넣고 빙고 칸('먹고 마시는 새', '쉬는 새')에 빠뜨리지 않게 한다.
func test_every_act_is_sorted() -> void:
	var other := ["aim", "bathe", "blink", "bob", "bow", "call", "caw", "chase", "climb", "crest", "crouch", "crown", "curtsy", "dance", "dash", "down", "drum", "dry", "duet", "dust", "ears", "fan", "feather", "feign", "flap", "flick", "flutter", "guard", "hide", "hop", "hover", "look", "neck", "nod", "parachute", "pause", "peer", "pellet", "perk", "pipe", "prance", "preen",
			"pump", "quiver", "red", "roll", "sail", "salt", "salute", "scan", "scurry", "shake", "side", "sing", "skip", "skysong", "skyward", "slim", "soar", "split", "still", "stretch", "sway", "swing", "tail", "threat", "throat", "throw", "tilt", "tremble", "turn", "twitch", "wag", "whiffle", "whirr", "wipe", "yawn"]
	var db := SpeciesDB.new()
	db.load_file("res://data/species.json")
	db.load_life("res://data/life.json")
	for sp: Dictionary in db.list:
		for slot: String in sp["act_info"]:
			var act := String(sp["act_info"][slot]["id"])
			eq(int(act in Bingo.FEEDING) + int(act in Bingo.SLEEPY) + int(act in other), 1, "%s의 %s" % [sp["ko"], act])
	check(Bingo.matches("feed", {"act": "hang", "slot": "common"}) and Bingo.matches("feed", {"act": "acorn", "slot": "special"}), "숲의 새가 먹이를 먹거나 묻는 사진도 '먹고 마시는 새'다")


## 바닥을 쪼는 새의 부리 끝은 늘 횃대 위에 있다: 바위 끝에서는 안쪽을 보고 쪼고, 방파제 끝처럼 좁으면 서서 쉬기만 한다.
func test_pecks_only_over_the_perch() -> void:
	var db := SpeciesDB.new()
	db.load_file("res://data/species.json")
	db.load_life("res://data/life.json")
	for set_name in Layout.SET_NAMES:
		var can := {}   # "종 행동 장소/횃대": 횃대의 왼쪽 끝, 가운데, 오른쪽 끝에서 쪼을 수 있는 쪽들 (왼쪽 L, 오른쪽 R)
		for place: String in Places.open():
			var perches := Perches.new()
			perches.load_file("%s/%s/perches.json" % [Places.dir(place), set_name])
			for p in perches.items:
				var r := Perches.bounds(p)
				for sp in db.list:
					if sp["months_at"][place].max() == 0 or not p["kind"] in sp["perches"]:
						continue
					for a: Dictionary in sp["acts"]:
						if a["pecks"] and SpeciesDB.does_on(a, p):
							can["%s %s %s/%s" % [sp["id"], a["id"], place, p["id"]]] = [0.0, 0.5, 1.0].map(func(u: float) -> String:
								var x := r.position.x + r.size.x * u
								return ("" if SpeciesDB.pecks_air(a, p, x, true, 0.8) else "L") + ("" if SpeciesDB.pecks_air(a, p, x, false, 0.8) else "R"))
		var nowhere := can.keys().filter(func(k: String) -> bool: return can[k] == ["", "", ""])
		nowhere.sort()
		eq(nowhere, ["larus_canus dab sea/pod", "numenius_phaeopus pick tidal_flat/rock"], "%s: 쪼지 않고 쉬기만 하는 자리는 방파제 끝의 갈매기와 갯벌 바위의 중부리도요" % set_name)
		for key: String in ["larus_canus dab sea/rock", "monticola_solitarius bash sea/rock", "parus_cinereus crack urban_river_park/bench", "passer_montanus peck urban_river_park/bench"]:
			eq([can[key][0], can[key][2]], ["R", "L"], "%s %s: 끝에서는 안쪽을 보고 한다" % [set_name, key])
		for key: String in ["numenius_phaeopus pick tidal_flat/mud_front", "larus_canus dab sea/sand"]:
			eq(can[key], ["LR", "LR", "LR"], "%s %s: 펄과 모래밭은 끝 너머로도 이어진다" % [set_name, key])


## 쌍안경 이름표는 행동하는 동안 나올 그림을 다 덮는 자리(act_rect)에 맞추니 그림이 바뀌어도 뛰지 않는다. 어느 그림도 그 밖으로 나가지 않는다.
func test_act_rect_covers_every_picture() -> void:
	var db := SpeciesDB.new()
	db.load_file("res://data/species.json")
	db.load_life("res://data/life.json")
	for sp in db.list:
		var stand := SpeciesDB.act_rect(sp, {}, "stand", true)
		eq(stand, SpeciesDB.seen_from(sp["tex"]["stand"], SpeciesDB.feet_point(sp, "stand", true), true), "%s: 쉴 때는 앉은 그림" % sp["ko"])
		for a: Dictionary in sp["acts"]:
			var pose := "fly" if a["air"] else "stand"
			for left: bool in [true, false]:
				var r := SpeciesDB.act_rect(sp, a, pose, left)
				for s: Array in a["seq"]:
					if int(s[0]) > 0:
						var one := SpeciesDB.seen_from(a["tex"][int(s[0]) - 1], SpeciesDB.act_point(a, left), left)
						one.position.y -= float(s[2]) if s.size() > 2 else 0.0
						check(r.encloses(one), "%s %s: 그림 %d이 %s 안에 있다 %s" % [sp["ko"], a["id"], int(s[0]), str(r), str(one)])
				if a["seq"].any(func(s: Array) -> bool: return int(s[0]) == 0) and not a["air"]:
					check(r.encloses(SpeciesDB.act_rect(sp, {}, pose, left)), "%s %s: 사이사이 나오는 앉은 그림도 덮는다" % [sp["ko"], a["id"]])


func test_slots_and_stickers() -> void:
	var c := Collection.new()
	c.photo("pica_serica", "2026-12-24")
	var a := c.add_shot("pica_serica", "perch", 1, {"date": "2026-12-24", "phase": "night", "season": "winter", "lens": 1})
	check(a["new"] and a["keep"] and a["gain"] == 1 and not a["full"], "첫 사진 %s" % str(a))
	var b := c.add_shot("pica_serica", "perch", 3, {"date": "2026-12-25", "phase": "day", "season": "winter"})
	check(not b["new"] and b["keep"] and b["gain"] == 2, "더 좋은 사진 %s" % str(b))
	var worse := c.add_shot("pica_serica", "perch", 2, {"date": "2026-12-26"})
	check(not worse["keep"] and worse["gain"] == 0, "못한 사진은 남기지 않는다")
	eq(c.slot("pica_serica", "perch")["stars"], 3, "별은 줄지 않는다")
	eq(c.slot("pica_serica", "perch")["n"], 3, "찍은 횟수는 센다")
	var same := c.add_shot("pica_serica", "perch", 3, {"date": "2026-12-27", "phase": "day", "season": "winter"})
	check(not same["keep"] and c.slot("pica_serica", "perch")["date"] == "2026-12-25", "별이 같으면 먼저 찍은 사진을 둔다")
	c.swap_shot("pica_serica", "perch", same["rec"])
	var now := c.slot("pica_serica", "perch")
	eq([now["date"], now["stars"], now["n"], now["fresh"]], ["2026-12-27", 3, 4, false], "고르면 새로 찍은 사진으로 바꾼다")
	for s in ["fly", "common"]:
		c.add_shot("pica_serica", s, 0, {})
	check(c.add_shot("pica_serica", "special", 0, {"phase": "night"})["full"] and c.is_full("pica_serica"), "네 칸을 다 채웠다")
	eq(c.total_stars(), 3, "별 합계")
	eq(Stickers.earned(c), ["feather"] as Array[String], "첫 새에는 첫 깃털 한 장만 붙는다")
	c.stickers["feather"] = "2026-12-24"
	eq(Stickers.earned(c), [] as Array[String], "붙인 스티커는 다시 주지 않는다")
	# 밤과 계절 스티커는 그때 찍은 적이 있는 종을 센다: 칸의 사진이 낮 사진으로 바뀌어도, 못 찍어서 칸에 안 남았어도 센다
	eq(c.met_count("night"), 1, "밤에 찍은 적이 있다")
	c.add_shot("pica_serica", "special", 3, {"phase": "day", "season": "spring"})
	c.add_shot("pica_serica", "perch", 0, {"phase": "dawn", "season": "autumn"})
	eq([c.met_count("night"), c.met_count("winter"), c.met_count("spring"), c.met_count("autumn"), c.met_count("summer")], [1, 1, 1, 1, 0], "찍은 적이 있는 때는 줄지 않는다")
	check(c.watch("pica_serica", "hop") and not c.watch("pica_serica", "hop") and c.has_watched("pica_serica", "hop"), "지켜본 행동은 처음 한 번")
	check(not c.watch("passer_montanus", "peck"), "도감에 없는 새는 적지 않는다")


func test_sticker_needs() -> void:
	var birds: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/species.json"))["species"].map(func(s: Dictionary) -> String: return s["id"])
	var c := Collection.new()
	for i in birds.size():
		for k in 2:
			c.see(birds[i], "2026-12-24")
			c.photo(birds[i], "2026-12-24")
		for slot: String in Shot.SLOTS if i < 10 else ["perch"]:
			c.add_shot(birds[i], slot, 3, {"phase": "night" if i < 5 else "day", "season": "winter"})
		var got := Stickers.earned(c)
		var n := i + 1
		eq(["bird" in got, "moon" in got, "camera" in got, "film" in got, "snow" in got, "binoculars" in got, "wing" in got],
				[n >= 15, n >= 5, n >= 3, n >= 10, n >= 35, n >= 40, n == birds.size()], "%d종" % n)
	check(not Stickers.earned(c).any(func(id: String) -> bool: return id in ["star", "bingo", "blossom", "sun", "maple"]), "별 %d개, 줄 0" % c.total_stars())
	c.bingo["lines"] = 100
	check("bingo" in Stickers.earned(c), "빙고 백 줄")
	for id: String in birds:
		for slot: String in Shot.SLOTS:
			if c.total_stars() < 450:
				check(not "star" in Stickers.earned(c), "별 %d개" % c.total_stars())
				c.add_shot(id, slot, 3, {})
	check(c.total_stars() == 450 and "star" in Stickers.earned(c), "별 450개 (%d)" % c.total_stars())


func test_extras_round_trip() -> void:
	var path := "user://test_extras.json"
	var c := Collection.new()
	c.path = path
	c.see("passer_montanus", "2026-12-24")
	c.photo("passer_montanus", "2026-12-24")
	c.add_shot("passer_montanus", "special", 2, {"date": "2026-12-24", "lens": 2, "phase": "day", "season": "winter"})
	c.watch("passer_montanus", "dust")
	var r := c.mark_bingo({"slot": "common", "length_cm": 14.0, "stars": 2, "perch": "ground", "seen": true})
	eq(r["cells"], [1, 4, 6, 7] as Array[int], "한 장으로 여러 칸을 채운다")
	eq(r["lines"], 1, "가운데 줄 %s" % str(c.bingo["done"]))
	eq(r["covers"], [] as Array[String], "한 줄로는 아직 표지가 안 열린다")
	check(not c.choose_cover("moss") and c.cover == Covers.PLAIN, "안 열린 표지 색은 고를 수 없다")
	c.bingo["lines"] = 8
	check(c.choose_cover("sky") and c.cover == "sky", "열린 표지 색을 고른다")
	c.stickers["feather"] = "2026-12-24"
	check(c.take_tip("alert") and not c.take_tip("alert"), "안내는 한 번만")
	check(c.save(), "저장")
	var d := Collection.new()
	d.load_file(path)
	eq(d.slot("passer_montanus", "special"), c.slot("passer_montanus", "special"), "칸")
	eq(d.entry("passer_montanus")["met"], ["day", "winter"], "찍은 적이 있는 때")
	check(d.has_watched("passer_montanus", "dust") and d.stickers.has("feather") and not d.take_tip("alert"), "지켜본 행동, 스티커, 안내")
	eq(d.bingo, c.bingo, "빙고")
	d.next_bingo()
	eq(int(d.bingo["card"]), 1, "다음 판")
	eq(int(d.bingo["lines"]), 8, "채운 줄은 남는다")
	eq(d.cover, "sky", "표지 색")
	check(d.goals_new and d.has_news(), "목표에 안 본 것이 있다고 남는다")
	d.goals_new = false
	check(d.has_news(), "안 본 새 사진과 도장도 소식이다")
	d.see_photos("passer_montanus")
	d.mark_shown("passer_montanus", "seen")
	d.mark_shown("passer_montanus", "photo")
	check(not d.has_news(), "다 보면 소식이 없다")
	wipe(path)
	wipe("user://test_extras_boards.json")


## 칸마다 처음 채운 새와 날이 남고, 넘어간 판은 다시 읽을 수 있다.
func test_past_bingo_boards() -> void:
	var path := "user://test_past.json"
	var boards := "user://test_past_boards.json"
	wipe(path)
	wipe(boards)
	var c := Collection.new()
	c.path = path
	c.mark_bingo({"id": "passer_montanus", "date": "2026-12-28", "slot": "common", "length_cm": 14.0, "stars": 2, "perch": "ground", "seen": true})
	c.mark_bingo({"id": "pica_serica", "date": "2026-12-29", "slot": "perch", "length_cm": 46.0, "stars": 3, "perch": "branch", "seen": true})
	var sparrow := {"id": "passer_montanus", "slot": "common", "date": "2026-12-28"}
	eq(c.bingo["marks"], [{"id": "pica_serica", "slot": "perch", "date": "2026-12-29"}, sparrow, {}, {}, sparrow, {}, sparrow, sparrow, {}], "찬 칸은 처음 채운 사진 그대로다")
	var first: Dictionary = c.bingo
	check(c.past_boards().is_empty(), "처음에는 지난 판이 없다")
	check(c.next_bingo() and c.save(), "다음 판으로")
	eq(c.bingo["marks"], Collection.new_bingo(1)["marks"], "새 판은 비어 있다")
	var d := Collection.new()
	d.load_file(path)
	var want := {"card": 0, "tasks": Bingo.card(0), "done": first["done"], "marks": first["marks"]}
	eq(d.past_boards(), [want] as Array[Dictionary], "앱을 다시 켜도 지난 판이 그대로다")
	# 지난 판을 남기고 도감을 적기 전에 꺼졌다: 그 판은 아직 지금 판이고, 다시 넘기면 한 번만 남는다
	check(d.next_bingo(), "넘긴 것을 도감에 적지 않았다")
	d.load_file(path)
	eq(d.past_boards().size(), 1, "지금 판은 지난 판에 안 나온다")
	check(d.next_bingo() and d.past_boards().map(func(b: Dictionary) -> int: return b["card"]) == [0, 1], "다시 넘겨도 한 번씩이다")
	# 저장 공간이 꽉 찼다: 넘어가지 않는다
	DirAccess.make_dir_absolute(boards + SafeFile.TMP)
	check(not d.next_bingo() and int(d.bingo["card"]) == 2, "남기지 못하면 그 판에 머문다")
	DirAccess.remove_absolute(boards + SafeFile.TMP)
	# 모양이 이상한 판은 건너뛰고, 모르는 칸은 비워 둔다. 옛 ID는 새 ID로 읽는다
	SafeFile.write_json(boards, {"boards": [3, {"card": 0, "done": [true]}, {"card": 1, "done": [true, true, 1, false, false, false, false, false, false],
			"tasks": ["branch", "moon", "fly", "water", "common", "small", "id", "star2", "new"],
			"marks": [{"id": "parus_minor", "slot": "fly", "date": "2026-12-28"}, 7, {}, {"id": "pica_serica"}, {}, {}, {}, {}, {}]}]})
	var odd := d.past_boards()
	eq(odd.size(), 1, "읽을 수 있는 판만")
	eq([odd[0]["done"], odd[0]["marks"], odd[0]["tasks"]], [[true, true, false, false, false, false, false, false, false],
			[{"id": "parus_cinereus", "slot": "fly", "date": "2026-12-28"}, {}, {}, {}, {}, {}, {}, {}, {}], Bingo.card(1, [Places.HOME])], "아는 것만 읽는다")
	wipe(path)
	wipe(boards)


## 하던 판의 목표는 기록에 적혀 있다: 앱이 새 칸을 배워 같은 번호의 판이 달라져도 하던 판은 그대로다.
func test_running_board_keeps_its_tasks() -> void:
	var path := "user://test_running.json"
	wipe(path)
	var c := Collection.new()
	c.path = path
	var tasks := ["ground", "bush", "fly", "water", "log", "small", "rock", "star2", "new"]
	c.bingo = Collection.new_bingo(6)
	c.bingo["tasks"] = tasks
	eq(c.mark_bingo({"id": "emberiza_elegans", "date": "2026-12-28", "slot": "common", "length_cm": 15.5, "stars": 1, "perch": "log", "seen": true})["cells"], [4] as Array[int], "적힌 목표로 칸을 채운다")
	check(c.save(), "저장")
	var d := Collection.new()
	d.load_file(path)
	eq([d.bingo["tasks"], d.board()["tasks"], d.bingo["done"][4]], [tasks, tasks, true], "다시 켜도 그 목표다")
	wipe(path)


## 마지막에 간 장소에서 다시 시작한다. 지금 갈 수 없거나 모르는 장소면 처음 장소다.
func test_place_is_kept() -> void:
	var path := "user://test_place.json"
	for row: Array in [["\"mountain_forest\"", "mountain_forest"], ["\"urban_river_park\"", Places.HOME], ["\"moon\"", Places.HOME], ["3", Places.HOME], ["null", Places.HOME]]:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string("{\"schema\": 3, \"species\": {}, \"place\": %s}" % row[0])
		f.close()
		var c := Collection.new()
		c.load_file(path)
		eq(c.place, row[1] if row[1] in Places.open() else Places.HOME, "적힌 장소 %s" % row[0])
	wipe(path)


## 0.2.5까지의 기록에는 칸을 채운 사진이 없다: 채운 칸은 그대로 두고 사진만 모르는 것으로 읽는다.
func test_old_bingo_without_marks() -> void:
	var path := "user://test_old_bingo.json"
	SafeFile.write_json(path, {"schema": 3, "species": {}, "bingo": {"card": 4, "done": [true, false, false, true, false, false, false, false, false], "lines": 9, "full": 1}})
	var c := Collection.new()
	c.load_file(path)
	eq(c.bingo, Collection.new_bingo(4, 9, 1).merged({"tasks": Bingo.card(4, [Places.HOME]), "done": [true, false, false, true, false, false, false, false, false]}, true), "채운 칸과 수는 그대로")
	check(c.past_boards().is_empty(), "그 전에 지나간 판은 없다")
	wipe(path)


func test_covers() -> void:
	# 표지 색은 빙고 줄로만 열리고, 뒤로 갈수록 줄이 더 든다. 표지 종이만 바뀌고 흰 깃은 그대로다
	var before := -1
	for c: Array in Covers.LIST:
		check(Covers.has(c[0]) and Texts.COVERS.has(c[0]), "표지 %s의 색과 이름" % c[0])
		check(int(c[1]) > before, "표지 %s는 앞의 것보다 늦게 열린다" % c[0])
		before = int(c[1])
	eq(Covers.opened(0, 2), [] as Array[String], "두 줄")
	eq(Covers.opened(2, 9), ["moss", "sky"] as Array[String], "한 번에 여러 줄을 채우면 여러 색")
	eq(Covers.opened(3, 3), [] as Array[String], "이미 열린 색은 다시 알리지 않는다")
	for name in ["dogam", "dogam_en"]:
		var src := (load("res://assets/bag/%s.png" % name) as Texture2D).get_image()
		src.convert(Image.FORMAT_RGBA8)
		for c: Array in Covers.LIST:
			var img: Image = src.duplicate()
			Covers.paint(img, c[0])
			var changed := 0
			var white := 0
			for y in img.get_height():
				for x in img.get_width():
					var a := src.get_pixel(x, y)
					changed += int(a != img.get_pixel(x, y))
					white += int(a.to_html(false) == "ffffff" and a != img.get_pixel(x, y))
			check(white == 0 and (changed == 0) == (c[0] == Covers.PLAIN), "%s %s: 바뀐 칸 %d" % [name, c[0], changed])


func test_stickers_fit_the_cover() -> void:
	# 스티커마다 이름과 그림(받은 것, 아직인 것)과 표지 안의 자리가 있고, 서로 거의 겹치지 않는다
	eq(Stickers.AT.size(), Stickers.LIST.size(), "스티커 자리")
	var page := Rect2i(Vector2i.ZERO, (load("res://assets/bag/dogam.png") as Texture2D).get_size())
	var seen: Array[Rect2i] = []
	for s: Array in Stickers.LIST:
		var id: String = s[0]
		check(Texts.STICKERS.has(id) and Stickers.AT.has(id), "스티커 이름과 자리 %s" % id)
		var size := FieldArt.sticker(id).get_size()
		eq(FieldArt.sticker(id, false).get_size(), size, "아직인 자리의 크기 %s" % id)
		var r := Rect2i(Stickers.AT[id], size)
		check(page.encloses(r), "%s가 표지 안에 있다 %s" % [id, str(r)])
		for other in seen:
			check(r.intersection(other).get_area() * 4 <= mini(r.get_area(), other.get_area()), "%s가 다른 스티커를 가리지 않는다 %s %s" % [id, str(r), str(other)])
		seen.append(r)


func test_compose_photo() -> void:
	# 배경 칸은 5화소, 새 칸은 4화소로, 있던 자리에 그려진다
	var a := Image.create_empty(40, 40, false, Image.FORMAT_RGB8)
	a.fill(Color(0.2, 0.4, 0.6))
	a.set_pixel(12, 13, Color(1, 0, 0))
	var b := a.duplicate()
	b.fill(Color(0.4, 0.4, 0.6))
	var bird := Image.create_empty(5, 5, false, Image.FORMAT_RGBA8)
	bird.set_pixel(0, 0, Color(0, 1, 0))
	var frame := Rect2(10, 10, 20, 20)
	var img := PhotoStore.compose(a, b, 0.0, frame, [{"img": bird, "at": Vector2(16, 16), "flip": false, "cell": 0.8}], Color.WHITE, [], true)
	eq(img.get_size(), Vector2i(100, 100), "사진 크기")
	eq(img.get_pixel(12, 17).to_html(false), "ff0000", "배경 칸 (12, 13)은 사진의 (10~14, 15~19)")
	eq(img.get_pixel(9, 17).to_html(false), a.get_pixel(0, 0).to_html(false), "그 왼쪽은 배경")
	eq(img.get_pixel(30, 30).to_html(false), "00ff00", "새 왼쪽 위 칸은 (30, 30)부터 4화소")
	eq(img.get_pixel(33, 33).to_html(false), "00ff00", "새 칸 끝")
	check(img.get_pixel(34, 34).to_html(false) != "00ff00", "새 칸 밖")
	var flipped := PhotoStore.compose(a, b, 0.5, frame, [{"img": bird, "at": Vector2(16, 16), "flip": true, "cell": 0.8}], Color(0.5, 0.5, 0.5), [], true)
	near(flipped.get_pixel(46, 30).g, 0.5, 0.02, "좌우를 바꾸고 시간대 빛깔을 곱한다")
	near(flipped.get_pixel(1, 1).r, 0.3, 0.01, "두 배경을 섞는다")
	var edge := PhotoStore.compose(a, b, 0.0, Rect2(30, 30, 20, 20), [], Color.WHITE, [], false)
	eq(edge.get_size(), Vector2i(100, 100), "장면 끝에 걸쳐도 크기는 같다")


func test_photo_files() -> void:
	# 사진은 다른 스레드에서 적지만, 바로 읽어도 다 적힌 것이 나온다. 다시 찍으면 새 사진으로 바뀐다
	var path := "user://test_photo_files.json"
	var red := Image.create_empty(320, 320, false, Image.FORMAT_RGB8)
	red.fill(Color(1, 0, 0))
	var blue := Image.create_empty(210, 210, false, Image.FORMAT_RGB8)
	blue.fill(Color(0, 0, 1))
	PhotoStore.save(path, "a", "perch", red)
	PhotoStore.save(path, "b", "fly", red)
	var got := PhotoStore.load_photo(path, "a", "perch")
	check(got != null and got.get_size() == Vector2i(320, 320), "적자마자 읽는다")
	PhotoStore.save(path, "a", "perch", blue)
	got = PhotoStore.load_photo(path, "a", "perch")
	check(got != null and got.get_size() == Vector2i(210, 210) and got.get_pixel(9, 9).b > 0.9, "다시 찍으면 새 사진이 남는다")
	PhotoStore.finish()
	check(PhotoStore.writing.is_empty(), "적던 것이 남지 않는다")
	var dir := PhotoStore.dir_for(path)
	eq(Array(DirAccess.get_files_at(dir)), ["a_perch.png", "b_fly.png"], "쓰다 만 파일이 없다")
	check(PhotoStore.load_photo(path, "c", "perch") == null, "없는 사진은 null")
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func test_print_waits_for_its_tip() -> void:
	# 누르면 크게 볼 수 있다는 안내가 나온 인화지는 안내를 다 읽을 때까지 떠 있다. 다음 인화지는 원래대로다
	var c := PrintCard.new()
	var shot := {"photo": Image.create(64, 64, false, Image.FORMAT_RGB8), "small": "", "name": "까치", "slot": "앉은 모습", "stars": [true, true, true], "stamp": null}
	c.start(shot, 4, Vector2(1080, 2400), false, 0.0, null, 0.0)
	var out := c.all_landed() + PrintCard.STAY
	c.t = PrintCard.IN_SEC * 0.5
	check(c.can_tap(), "들어오는 동안에도 누를 수 있다")
	c.t = out - 0.05
	check(c.can_tap(), "별이 다 붙고도 잠깐 떠 있다")
	c.t = out + 0.05
	check(not c.can_tap(), "그 뒤에는 내려간다")
	c.stay_until(out + 2.0)
	check(c.can_tap(), "안내가 나오면 더 머문다")
	c.t = out + 2.05
	check(not c.can_tap(), "안내가 끝나면 내려간다")
	c.stay_until(0.1)
	c.t = out - 0.05
	check(c.can_tap(), "원래보다 짧아지지는 않는다")
	c.start(shot, 4, Vector2(1080, 2400), false, 0.0, null, 0.0)
	eq(c.stay, PrintCard.STAY, "다음 인화지는 원래대로다")
	c.free()


func test_slot_card_texts_fit() -> void:
	# 사진 칸 아래의 안내는 폰(115칸)에서도 접은 화면(81칸)에서도 칸 밖으로 나가지 않는다
	var db := SpeciesDB.new()
	db.load_file("res://data/species.json")
	db.load_life("res://data/life.json")
	var was := Texts.lang
	for lang in ["ko", "en"]:
		Texts.lang = lang
		for key in ["slot_watch", "slot_shoot", "slot_anywhere", "slot_air"]:
			check(PixelArt.ink_width("g7", String(Texts.get_text(key))) <= 81, "%s (%s)" % [key, lang])
		for sp in db.list:
			for w in [115, 81]:
				for slot in ["common", "special"]:
					for months: Array in [[], [5], [2, 3, 4, 5, 6], [1, 2, 3, 10, 11, 12]]:
						var line := DexPages.act_where(sp["act_info"][slot].merged({"months": months}, true), w)
						check(line != "" and PixelArt.ink_width("g7", line) <= w, "%s: '%s'가 %d칸에 들어간다" % [sp["ko"], line, w])
	Texts.lang = was


## 하는 달이 정해진 행동은 도감 칸의 '어디서' 줄에 달도 적는다. 좁으면 달만 적는다.
func test_act_months() -> void:
	var trunk := {"on": ["trunk"], "months": [2, 3, 4, 5, 6]}
	var calm := {"months": [1, 2, 3, 10, 11, 12]}
	var was := Texts.lang
	Texts.lang = "ko"
	eq([DexPages.act_where(trunk), DexPages.act_where(calm), DexPages.act_where(trunk, 40)], ["2~6월, 나무줄기에서", "10월~3월, 마음이 편할 때", "2~6월에"], "한국어")
	eq([Texts.months([5]), Texts.months([3, 4, 9, 10]), Texts.months([12, 1])], ["5월", "3~4월, 9~10월", "12월~1월"], "한 달, 떨어진 달, 해를 넘긴 달")
	Texts.lang = "en"
	eq([DexPages.act_where(trunk), DexPages.act_where(calm), DexPages.act_where(trunk, 60)], ["Feb to Jun, on tree trunks", "Oct to Mar, when it is calm", "Feb to Jun"], "영어")
	Texts.lang = was


## 아직 못 본 행동의 빈칸: 지금 하면 지켜보라고 하고, 지금은 안 하면 언제 하는지 적는다. 어느 달 어느 때에 펼쳐도 칸 안에 들어간다.
func test_unseen_act_says_when() -> void:
	var db := SpeciesDB.new()
	db.load_file("res://data/species.json")
	db.load_life("res://data/life.json", Places.ORDER)
	var drum := {"months": [2, 3, 4, 5, 6], "phases": []}
	var sun := {"months": [], "phases": ["day"]}
	var throat := {"months": [], "phases": ["dawn", "evening", "night"]}
	var both := {"months": [3, 4], "phases": ["dawn", "evening"]}
	var was := Texts.lang
	for lang in ["ko", "en"]:
		Texts.lang = lang
		eq([Texts.act_when(drum, 12, "day"), Texts.act_when(sun, 12, "night"), Texts.act_when(throat, 12, "day"), Texts.act_when(both, 4, "night"), Texts.act_when(both, 5, "dawn")],
				["2~6월에", "낮에", "해 질 녘부터 새벽까지", "새벽에, 해 질 녘에", "3~4월에"] if lang == "ko" else ["Feb to Jun", "By day", "Dusk to dawn", "At dawn, at dusk", "Mar to Apr"], "안 하는 때 (%s)" % lang)
		eq([Texts.act_when(drum, 3, "night"), Texts.act_when(sun, 12, "day"), Texts.act_when(throat, 12, "dawn"), Texts.act_when({}, 1, "day")], ["", "", "", ""], "지금 하는 행동")
		var nook: Dictionary = db.by_id["troglodytes_troglodytes"]["act_info"]["special"]
		eq([Texts.act_when(nook, 1, "day", Places.HOME), Texts.act_when(nook, 1, "day", "mountain_forest"), DexPages.act_where(nook)],
				["산과 숲에서", "", "바위에서"] if lang == "ko" else ["In the wooded hills", "", "On rocks"], "여기서는 안 하는 행동은 하는 곳을 적는다 (%s)" % lang)
		for p: String in Places.ORDER:
			check(PixelArt.ink_width("g7", Texts.act_when({"places": [p]}, 1, "day", "")) == 0 and PixelArt.ink_width("g7", Texts.act_when({"places": [p]}, 1, "day", "딴 곳")) <= 81, "하는 곳이 사진 칸에 들어간다 (%s, %s)" % [p, lang])
		eq(Places.ORDER.map(func(p: String) -> String: return Texts.act_when({"places": [p]}, 1, "day", "딴 곳")),
				["하천 공원에서", "산과 숲에서", "논밭에서", "갯벌에서", "바다에서"] if lang == "ko" else ["In the river park", "In the wooded hills", "In the rice fields", "On the mudflats", "On the coast"], "하는 곳을 적는 말 (%s)" % lang)
		var pluck: Dictionary = db.by_id["astur_gentilis"]["act_info"]["special"]
		eq([Texts.act_when(pluck, 1, "day", Places.HOME), Texts.act_when(pluck, 1, "day", "farmland"), DexPages.act_where(pluck)],
				["산과 숲에서", "", "땅, 논바닥에서"] if lang == "ko" else ["In the wooded hills", "", "On the ground or the paddies"], "흙에서 하는 행동은 땅도 적는다 (%s)" % lang)
		var watch := String(Texts.get_text("slot_watch"))
		for sp: Dictionary in db.list:
			for month: int in range(1, 13):
				for hour: float in [5.5, 12.0, 18.0, 23.0]:
					var p := TimeOfDay.phase(hour)
					var want: Array = ["common", "special"].map(func(s: String) -> String: return watch if SpeciesDB.does_at(sp["act_info"][s], p, month) else Texts.act_when(sp["act_info"][s], month, p))
					check(not "" in want and want.all(func(s: String) -> bool: return PixelArt.ink_width("g7", s) <= 81), "%s %d월 %s: %s" % [sp["ko"], month, p, want])
		for at: Array in [["dendrocopos_major", 12, 12.0], ["dendrocopos_major", 3, 12.0], ["tachybaptus_ruficollis", 12, 23.0]]:   # 쪽에 정말 그렇게 적히는지
			var sp: Dictionary = db.by_id[at[0]]
			PixelArt.drawn = []
			DexPages.photo_page(sp, Collection.new(), 1, 42, 270, 600, at[1], at[2])
			var says: Array = PixelArt.drawn.map(func(t: Array) -> String: return t[0])
			PixelArt.drawn = null
			var when := Texts.act_when(sp["act_info"]["special"], at[1], TimeOfDay.phase(at[2]))
			eq([says.count(watch), says.has(when) if when != "" else true], [2 if when == "" else 1, true], "%s %d월 %d시 사진 쪽 (%s)" % [sp["ko"], at[1], int(at[2]), lang])
	Texts.lang = was


## 지금 만날 수 있는지 한마디의 차례. 달과 시간대가 맞아도 드문 때와 대표 행동을 안 하는 때는 그렇게 적는다.
func test_status_lines() -> void:
	var sp := {"months": [5, 5, 2, 0, 0, 0, 0, 0, 0, 1, 5, 5], "active": {"dawn": 3, "day": 2, "evening": 1, "night": 0},
			"act_info": {"special": {"phases": ["dawn"], "months": [12]}}}
	var was := Texts.lang
	Texts.lang = "ko"
	var says := func(m: int, hour: float) -> Array:
		var st := Texts.status(sp, m, hour)
		return [st["text"], st["soft"]]
	eq(says.call(6, 12.0), ["10월에 와요", false], "안 오는 달")
	eq(says.call(12, 23.0), ["새벽에 볼 수 있어요", false], "안 오는 시간대")
	eq(says.call(3, 12.0), ["곧 떠나요", false], "드물어도 떠나는 달이 먼저다")
	eq(says.call(10, 12.0), ["지금은 드물어요", true], "드문 달")
	eq(says.call(12, 18.5), ["지금은 드물어요", true], "드문 시간대")
	eq(says.call(12, 12.0), ["지금은 쉬고 있어요", true], "이달에 하는 대표 행동을 이 시간대에는 안 한다")
	eq(says.call(12, 5.75), ["지금 볼 수 있어요", false], "하는 때")
	eq(says.call(1, 12.0), ["지금 볼 수 있어요", false], "이달에는 안 하는 행동이면 쉰다고 하지 않는다")
	Texts.lang = was


## 여기에는 드물고 다른 장소에 많은 새는 그 장소를 알려 준다. 안 오는 달과 시간대가 먼저다. 만나는 곳은 한 번이라도 오는 장소만 적는다.
func test_other_place_lines() -> void:
	var park := Places.ORDER[0] as String
	var woods := Places.ORDER[1] as String
	var sp := {"active": {"dawn": 3, "day": 3, "evening": 2, "night": 0}, "act_info": {}}
	SpeciesDB.put_months(sp, {park: [2, 2, 2, 2, 2, 0, 0, 0, 1, 2, 2, 2], woods: [4, 4, 4, 2, 2, 0, 0, 0, 3, 4, 4, 4]}, Places.ORDER)
	var was := Texts.lang
	Texts.lang = "ko"
	var says := func(m: int, hour: float, place: String) -> String: return Texts.status(sp, m, hour, place)["text"]
	eq(says.call(12, 12.0, park), "산과 숲에서 볼 수 있어요", "여기에는 드물고 거기에 많다")
	eq(says.call(12, 12.0, woods), "지금 볼 수 있어요", "그곳에 가 있으면 지금 볼 수 있다")
	eq([says.call(7, 12.0, park), says.call(12, 23.0, park)], ["9월에 와요", "낮에 볼 수 있어요"], "안 오는 달과 시간대가 먼저다")
	eq(says.call(5, 12.0, park), "곧 떠나요", "두 곳 다 드물면 장소를 권하지 않는다")
	eq(Texts.found_in(sp), "만나는 곳: 하천 공원, 산과 숲", "두 곳")
	Texts.lang = "en"
	eq([says.call(12, 12.0, park), Texts.found_in(sp)], ["Try the wooded hills", "Found in: river park, wooded hills"], "영어")
	SpeciesDB.put_months(sp, {woods: [3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3]}, Places.ORDER)
	eq([says.call(12, 12.0, park), Texts.found_in(sp)], ["Try the wooded hills", "Found in: wooded hills"], "여기에 아예 안 오는 새")
	SpeciesDB.put_months(sp, {woods: [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1]}, Places.ORDER)
	eq([says.call(12, 12.0, park), says.call(12, 12.0, woods)], ["Try the wooded hills", "Rare right now"], "거기에도 드물지만 여기에는 아예 안 온다. 기다려도 안 오는 새를 드물다고 적지 않는다")
	SpeciesDB.put_months(sp, {park: [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1], woods: [2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2], "farmland": [4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4]}, Places.ORDER)
	eq([says.call(12, 12.0, park), Texts.found_in(sp)], ["Try the rice fields", "Found in: river park, wooded hills, rice fields"], "세 곳")
	SpeciesDB.put_months(sp, {park: [3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3]}, [park])
	eq([says.call(12, 12.0, park), Texts.found_in(sp)], ["Around right now", ""], "갈 곳이 하나뿐이면 장소를 적지 않는다")
	Texts.lang = was


## 지난 빙고판을 채운 날: 처음과 끝. 끝난 날이 올해면 해를 안 적고, 아니면 둘 다 적는다. 모르는 날이 섞여 있으면 적지 않는다.
func test_days_of_a_board() -> void:
	var now := int(Time.get_date_dict_from_system()["year"])
	var was := Texts.lang
	Texts.lang = "ko"
	eq(Texts.days(["%d-01-05" % now, "%d-12-24" % (now - 1), "%d-12-31" % (now - 1)]), "12월 24일부터 1월 5일까지", "해를 넘긴 판")
	eq(Texts.days(["2019-12-24", "2020-01-05"]), "2019.12.24부터 2020.1.5까지", "오래된 판")
	eq(Texts.days(["%d-12-24" % now, "%d-12-24" % now]), "12월 24일", "하루에 다 채운 판")
	eq([Texts.days([]), Texts.days(["%d-12-24" % now, ""])], ["", ""], "모르는 날")
	eq([Texts.day_tag("2019-12-04"), Texts.day_tag("")], ["12/4", ""], "사진 위의 날")
	Texts.lang = "en"
	eq([Texts.days(["%d-12-24" % (now - 1), "%d-01-27" % now]), Texts.days(["%d-12-24" % now]), Texts.days(["2019-12-24", "2019-12-27"])],
			["24 Dec to 27 Jan", "24 Dec", "24 Dec 2019 to 27 Dec 2019"], "영어")
	eq(Texts.day_tag("2019-12-04"), "4 Dec", "사진 위의 날")
	Texts.lang = was


## 날짜에는 올해가 아닐 때만 해를 적는다. 남에게 보내는 엽서에는 늘 적는다.
func test_dates() -> void:
	var now := int(Time.get_date_dict_from_system()["year"])
	var was := Texts.lang
	Texts.lang = "ko"
	eq([Texts.date("%d-11-04" % now), Texts.date("2019-11-04"), Texts.date("2019-11-04", true)], ["11월 4일", "2019.11.4", "2019년 11월 4일"], "한국어")
	eq(Texts.date("%d-11-04" % now, true), "%d년 11월 4일" % now, "엽서에는 올해도 적는다")
	Texts.lang = "en"
	eq([Texts.date("%d-11-04" % now), Texts.date("2019-11-04"), Texts.date("2019-11-04", true)], ["4 Nov", "4 Nov 2019", "4 Nov 2019"], "영어")
	eq(Texts.date("언젠가"), "언젠가", "날짜가 아니면 그대로")
	Texts.lang = was


func test_postcard() -> void:
	# 어떤 새의 사진이든 이름이 잘리지 않는 엽서 한 장이 된다
	var db := SpeciesDB.new()
	db.load_file("res://data/species.json")
	db.load_life("res://data/life.json")
	var was := Texts.lang
	for lang in ["ko", "en"]:
		Texts.lang = lang
		for sp in db.list:
			for l in PixelArt.wrap_lines("b11", Texts.name(sp), (DexPages.CARD_W - 2 * DexPages.CARD_EDGE) / 2):
				check(int(PixelArt.text("b11", l, Color.BLACK)["w"]) * 2 <= DexPages.CARD_W - 2 * DexPages.CARD_EDGE, "%s: 엽서 폭에 들어간다" % l)
		var photo := Image.create_empty(210, 210, false, Image.FORMAT_RGB8)
		photo.fill(Color(0.2, 0.5, 0.7))
		var paper := DexPages.postcard_paper(db.by_id["anas_zonorhyncha"], "special", {"stars": 2, "date": "2026-12-24", "season": "winter", "phase": "day"})
		var img := DexPages.postcard(paper, photo)
		eq(img.get_width(), 1080, "엽서 폭 (%s)" % lang)
		check(img.get_height() >= 1352 and img.get_height() <= 1500, "엽서 높이 %d (%s)" % [img.get_height(), lang])
		near(img.get_pixel(540, 540).b, 0.7, 0.01, "사진이 들어간다")
		eq(img.get_pixel(4, img.get_height() - 4).to_html(false), "fffdf6", "종이가 끝까지 이어진다")
	Texts.lang = was
