extends "res://tests/test_case.gd"
## 시간대: 시각 → 색표 섞기, 게임 시각 = 기기 시계 (03_개발 계획 '시간대', 결정 기록 2026-10-23).


func test_blend_at_key_hours() -> void:
	eq(TimeOfDay.phase(12.0), "day", "정오는 낮")
	eq(TimeOfDay.phase(18.5), "evening", "18:30은 저녁")
	eq(TimeOfDay.phase(23.0), "night", "23시는 밤")
	eq(TimeOfDay.phase(2.0), "night", "2시는 밤")
	eq(TimeOfDay.phase(5.75), "dawn", "5:45는 새벽")
	var b := TimeOfDay.blend(12.0)
	eq(b[0], "day", "정오 a")
	eq(b[1], "day", "정오 b")


func test_blend_is_continuous() -> void:
	# 시각을 조금씩 옮겨도 새 빛깔이 갑자기 바뀌지 않는다 (색표가 바뀌는 점에서도)
	var prev := TimeOfDay.bird_tint(0.0)
	var h := 0.0
	while h < 24.0:
		h += 0.05
		var c := TimeOfDay.bird_tint(h)
		var d := maxf(maxf(absf(c.r - prev.r), absf(c.g - prev.g)), absf(c.b - prev.b))
		check(d < 0.03, "%.2f시에 빛깔이 튄다 (%.3f)" % [h, d])
		prev = c


func test_blend_t_in_range() -> void:
	for i in 96:
		var b := TimeOfDay.blend(i * 0.25)
		check(b[2] >= 0.0 and b[2] <= 1.0, "%.2f시 섞는 정도 %.3f" % [i * 0.25, b[2]])


## 공원 위의 선(가방 화살표, 카메라 괄호, 쌍안경 고리)은 어느 시각에나 배경과 밝기가 달라야 보인다. 벌마다 구운 그림에서
## 선이 놓이는 곳(괄호와 고리는 화면 가운데, 화살표는 아래 잔디)의 대비(WCAG) 가운데값을 잰다. 가장 낮은 때는 색이 바뀌는 19:03, 5:18쯤이다.
func test_lines_are_visible_all_day() -> void:
	for s in Layout.SET_NAMES:
		for season in Seasons.ORDER:
			_check_lines(s, season)


func _check_lines(s: String, season: String) -> void:
	var baked := {}
	for p in TimeOfDay.BIRD_TINT:
		baked[p] = (load("res://assets/habitats/urban_river_park/%s/baked_%s_%s.png" % [s, season, p]) as Texture2D).get_image()
	var size: Vector2 = baked["day"].get_size()
	for i in 96:
		var hour := i * 0.25
		var light := float(TimeOfDay.is_dark(hour))
		var c := PixelArt.line_color(light)
		var arrow := Color(c, 0.7 if TimeOfDay.is_dark(hour) else 1.0)
		# 네 계절에서 가장 안 보이는 한순간(겨울 해 질 녘, 여름 새벽 색이 바뀌는 때)이 괄호 1.99, 고리 1.50 이다
		var rows := [["괄호", Rect2(0.1, 0.25, 0.8, 0.5), c, 1.95], ["고리", Rect2(0.1, 0.25, 0.8, 0.5), Color(c, 0.6), 1.45],
				["화살표", Rect2(0.45, 0.93, 0.1, 0.05), arrow, 1.6]]
		var b := TimeOfDay.blend(hour)
		if b[0] == b[1]:   # 고리가 차오르는 색은 붉어서, 색이 바뀌는 새벽과 해 질 녘에는 밝기가 비슷해도 빛깔로 갈린다(ΔE 35 이상)
			rows.append(["차오른 고리", Rect2(0.1, 0.25, 0.8, 0.5), PixelArt.ring_color(light), 2.2])
		for row in rows:
			var got := _contrast(baked, hour, Rect2((row[1] as Rect2).position * size, (row[1] as Rect2).size * size), row[2])
			check(got >= float(row[3]), "%s %s %s %s: 대비 %.2f (%.2f 이상이어야 보인다)" % [s, season, TimeOfDay.format(hour), row[0], got, row[3]])


## 이 시각의 배경에서 area 안의 점들과 그 위에 line을 얹은 색의 대비 가운데값.
func _contrast(baked: Dictionary, hour: float, area: Rect2, line: Color) -> float:
	var b := TimeOfDay.blend(hour)
	var out := []
	for y in 12:
		for x in 12:
			var p := Vector2i(area.position + area.size * Vector2(x, y) / 12.0)
			var bg: Color = (baked[b[0]] as Image).get_pixelv(p).lerp((baked[b[1]] as Image).get_pixelv(p), b[2])
			var l0 := bg.srgb_to_linear().get_luminance()
			var l1 := bg.lerp(Color(line, 1.0), line.a).srgb_to_linear().get_luminance()
			out.append((maxf(l0, l1) + 0.05) / (minf(l0, l1) + 0.05))
	out.sort()
	return out[out.size() / 2]


func test_real_hour_is_device_clock() -> void:
	var t := Time.get_time_dict_from_system()
	var h := TimeOfDay.real_hour()
	check(h >= 0.0 and h < 24.0, "0~24시 (%.4f)" % h)
	var expect := float(t["hour"]) + float(t["minute"]) / 60.0 + float(t["second"]) / 3600.0
	var d := absf(h - expect)
	check(minf(d, absf(d - 24.0)) < 2.0 / 3600.0, "기기 시계와 같다 (%.4f, %.4f)" % [h, expect])


func test_format() -> void:
	eq(TimeOfDay.format(5.75), "05:45", "5.75시")
	eq(TimeOfDay.format(24.0), "00:00", "24시는 0시")
