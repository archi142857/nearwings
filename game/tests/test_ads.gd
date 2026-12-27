extends "res://tests/fit_case.gd"
## 도감의 광고 띠와 단서 쪽 광고 단추: 디자인 세션 원본(art/ads/ = 1227 광고·아이폰)과 같은지, 어느 화면에서나 제자리에 있는지.
## 광고를 부르고 보이고 숨기는 차례는 자체 시험(scripts/selftest.gd)이 가짜 광고로 본다.

const SCREENS := [226, 270, 300, 439, 440, 600, 640]   # 화면 폭 (UI 칸). 440칸부터 두 쪽으로 펼친다


## 디자인 원본의 단추(높이 34)에서 틀과 그림자 줄만. h: 틀의 높이
func _frame(name: String, h: int) -> Image:
	var ref := _ref(name, "ads/")
	return ref.get_region(Rect2i(1, (34 - h) / 2, ref.get_width() - 2, h + 1))


func test_band_matches_design() -> void:
	_each_lang(func(lang: String) -> void:
		same(AdBand.strip_image(270), _ref("band_%s.png" % lang, "ads/"), "띠 " + lang)
		for W: int in SCREENS:
			_fits("띠 %s %d칸" % [lang, W], func() -> Variant: return AdBand.strip_image(W), Rect2i(PixelArt.pages(W)[0].x, 0, PixelArt.pages(W)[0].y, 99)))


## 광고는 홈 막대와 화면 아래끝에서 떨어져 있고, 그 위의 띠는 화면 칸에 맞으며 광고와의 틈이 한 칸보다 작다.
func test_band_place() -> void:
	for density: float in [1.5, 2.0, 2.625, 3.0, 3.5]:
		for home_dp: float in [0.0, 24.0, 34.0]:
			for u: int in [3, 4, 5, 7]:
				for ad_dp: float in [50.0, 63.0, 90.0]:
					var view := Vector2(360.0, 800.0) * density
					var h := roundf(ad_dp * density)
					var ad_y := AdBand.ad_top(view, h, home_dp * density, density)
					var top := AdBand.strip_top(ad_y, u)
					var what := "%.3f배 %d화소 칸, 홈 막대 %.0fdp, 광고 %.0fdp" % [density, u, home_dp, ad_dp]
					check(view.y - ad_y - h >= maxf(home_dp, AdBand.LOW_DP) * density, what + ": 광고 아래가 비어 있다")
					near(fmod(top, u), 0.0, 0.001, what + ": 띠가 칸에 맞는다")
					var gap := ad_y - top - AdBand.ROWS * u
					check(gap >= 0.0 and gap < u, "%s: 띠와 광고 사이 %.1f화소" % [what, gap])


func test_button_matches_design() -> void:
	_each_lang(func(lang: String) -> void:
		var wide := _frame("button_%s.png" % lang, 24)
		var two := _frame("button_two_%s.png" % lang, 30)
		var failed := _frame("button_failed_%s.png" % lang, 24)
		same(AdBand.button(400), wide, "단추 " + lang)
		same(AdBand.button(wide.get_width() + 1), two, "좁으면 두 줄 " + lang)
		same(AdBand.button(400, true), failed, "못 불러온 단추 " + lang)
		check(AdBand.button(two.get_width() + 1) == null and AdBand.button(failed.get_width() + 1, true) == null, "그래도 안 들어가면 없다 " + lang)
		for row in [[wide, 400, false], [two, wide.get_width() + 1, false], [failed, 400, true]]:
			_fits("단추 %s %d칸" % [lang, row[0].get_width()], func() -> Variant: return AdBand.button(row[1], row[2]), Rect2i(5, 0, row[0].get_width() - 10, 99))
		var down := _ref("button_down_%s.png" % lang, "ads/").get_region(Rect2i(1, 5, wide.get_width(), 25))
		eq(PixelArt.pressed(wide, Rect2i(0, 0, wide.get_width(), 24)).get_used_rect(), down.get_used_rect(), "누르면 한 칸 내려간다 " + lang))


## 단서 쪽: 단추와 '이름은 …' 줄은 '???'와 같은 높이의 오른쪽 끝에 있고, 그 밖은 광고가 없을 때와 같다.
func test_clue_page_with_ad() -> void:
	var sp: Dictionary = db.list[0]
	_each_lang(func(lang: String) -> void:
		for W: int in SCREENS:
			var ps := PixelArt.pages(W)
			var draw := func(watch: String) -> Dictionary: return DexPages.clue_page(sp, 1, db.list.size(), W, 400, 12, 12.0, "back_dex", ps, watch)
			var plain: Dictionary = draw.call("")
			check(not plain.has("watch"), "%d칸: 광고가 없으면 단추도 없다" % W)
			var line := Rect2i(ps[0].x, 244, ps[0].y, 31)   # '???'의 줄
			line = line.grow_side(SIDE_LEFT, -2 * int(PixelArt.text("b11", Texts.get_text("unknown"), Color.BLACK)["w"]) - 8)
			for watch: String in ["ready", "failed", "after"]:
				var what := "단서 쪽 %s %d칸 %s" % [lang, W, watch]
				var page: Dictionary = draw.call(watch)
				eq(page["img"].get_size(), plain["img"].get_size(), what + ": 쪽의 크기")
				var changed := _changed(page["img"], plain["img"])
				check(line.encloses(changed), "%s: 바뀐 곳 %s은 '???' 오른쪽 %s 안이다" % [what, changed, line])
				eq(changed.end.x, line.end.x, what + ": 오른쪽 끝에 맞춘다")
				eq(page.has("watch"), watch == "ready", what + ": 준비됐을 때만 누를 수 있다")
				if watch != "after":
					near(changed.position.y + (30 if changed.size.y > 25 else 24) / 2.0, 259.0, 0.0, what + ": 틀의 가운데")
				if watch == "ready":
					var r: Rect2i = page["watch"]
					eq(Rect2i(r.position, r.size + Vector2i(0, 1)), changed, what + ": 누르는 자리는 틀 그대로다"))


## 두 그림이 다른 곳을 감싸는 사각형.
func _changed(a: Image, b: Image) -> Rect2i:
	var out := Rect2i()
	for y in a.get_height():
		for x in a.get_width():
			if a.get_pixel(x, y) != b.get_pixel(x, y):
				var p := Rect2i(x, y, 1, 1)
				out = p if out.size == Vector2i.ZERO else out.merge(p)
	return out


## 미리 본 새는 그림자가 섰던 자리에 제 색으로 서 있다.
func test_peeked_bird_has_its_colours() -> void:
	for sp in db.list:
		var pic := SpeciesDB.picture(sp["tex"]["stand"])
		for peeked: bool in [false, true]:
			var page := DexPages.clue_page(sp, 1, 22, 270, 400, 12, 12.0, "back_dex", PixelArt.pages(270), "", peeked)
			var at: Vector3i = page["bird"]
			var bad := 0
			for y in pic.get_height():
				for x in pic.get_width():
					var c := pic.get_pixel(x, y)
					if c.a8 == 255 and page["img"].get_pixel(at.x + x * at.z, at.y + y * at.z).to_html() != (c if peeked else PixelArt.COL["crease"]).to_html():
						bad += 1
			eq(bad, 0, "%s: %s 다른 칸" % [sp["ko"], "제 색과" if peeked else "그림자와"])


## 그림자가 색으로 바뀌는 움직임: 0.4초는 그림자 그대로이고, 0.5초 뒤에는 새 그림과 같다. 광고를 보는 동안 지나간 시간은 치지 않는다.
func test_unveil() -> void:
	var tex: Texture2D = db.by_id["alcedo_atthis"]["tex"]["stand"]
	var pic := SpeciesDB.picture(tex)
	var shade: Color = PixelArt.COL["crease"]
	var v := Unveil.new()
	var ended := [0]
	v.finished.connect(func() -> void: ended[0] += 1)
	v.begin(tex, shade)
	eq(v.now.get_size(), pic.get_size(), "새 그림과 같은 크기")
	v._process(30.0)   # 광고를 닫고 돌아온 첫 장면
	check(_colours(v.now) == [shade.to_html()], "처음에는 그림자뿐이다")
	var sec := Unveil.STEP
	var rings := 0
	while ended[0] == 0 and sec < 3.0:
		v._process(1.0 / 60.0)
		sec += 1.0 / 60.0
		rings += int(Unveil.RING_COLOR.to_html() in _colours(v.now))
		if sec < Unveil.WAIT:
			check(_colours(v.now) == [shade.to_html()], "%.2f초: 아직 그림자다" % sec)
	near(sec, Unveil.WAIT + Unveil.SEC, 0.02, "걸린 시간")
	check(rings > 20, "밝은 고리가 지나간다 (%d장)" % rings)
	var want: Image = pic.duplicate()
	want.convert(Image.FORMAT_RGBA8)
	same(v.now, want, "다 드러난 새")
	v.free()


func _colours(img: Image) -> Array:
	var out := {}
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.0:
				out[img.get_pixel(x, y).to_html()] = true
	return out.keys()
