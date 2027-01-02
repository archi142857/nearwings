class_name PixelArt
extends RefCounted
## 칸 그림 만들기: 이름표, 도장, 겨눈 곳 고리, 안내, 도감 쪽을 'UI 칸'(1칸 = 1화소) Image로 그린다.
## 화면에서는 UI 칸 화소(App.ui_cell, 1080×2400 폰은 4)만큼 가장 가까운 화소로 키워 그린다.
## 모양과 값은 디자인 세션 원본 `art/binoculars/`(1104 쌍안경·도장, design_layout.json = 배치.json)을 따른다.
## 글자는 갈무리 글꼴을 안티에일리어싱 없이 제 크기로 찍는다(굵게 12px·9 10px·7 8px, 1 글자 화소 = 1칸).
## 그렇게 하면 디자인 원본과 화소까지 같다(tests/test_pixel_art.gd).

const COL := {
	"dark": Color("1d1a16"), "tag": Color("efe8d6"), "tag_lo": Color("d5ccb5"), "crease": Color("b2a482"),
	"ink": Color("4f4436"), "ink_soft": Color("6f6250"), "seal": Color("c25440"), "seal_hi": Color("d9806b"),
	"photo": Color("44558a"), "photo_hi": Color("7686b0"), "paper": Color("f6f1e3"), "paper_lo": Color("e9e1cc"),
	"rule": Color("e6dec8"), "slot": Color("d5ccb5"), "flash": Color("fffaf0"),
}
## 글꼴: 파일, 크기(px), 글자 높이(칸, 한글이 차지하는 줄 수). 글자 줄의 위끝 = 바탕선 - 높이.
const FONTS := {
	"b11": ["res://assets/fonts/Galmuri11-Bold-ksx1001.ttf", 12, 11],
	"g11": ["res://assets/fonts/Galmuri11-ksx1001.ttf", 12, 11],
	"g9": ["res://assets/fonts/Galmuri9-ksx1001.ttf", 10, 9],
	"g7": ["res://assets/fonts/Galmuri7-ksx1001.ttf", 8, 7],
}
const UI_DIR := "res://assets/ui/"
## 이름표 (배치값 '이름표'): 테두리 1칸, 여백 좌우 5·위아래 3, 맨 아래 줄 tag_lo, 작은 줄은 이름 위 2칸.
const TAG_PAD_X := 5
const TAG_PAD_Y := 3
const TAG_LINE_GAP := 2
const TAG_STAMP_GAP := 7        # 글자 오른끝에서 첫 도장까지
const TAG_STAMP_OUT := 3        # 마지막 도장이 테두리 밖으로 나가는 칸
const TAG_STAMP_SEP := 1        # 도장끼리
const TAG_NAME_LINE := 13       # 이름이 두 줄일 때 줄 간격
const PLATE_GAP := 4            # 도감 쪽의 새와 '수채 도판' 이름표 사이
const RING_R := 18              # 겨눈 곳 고리 바깥 반지름 (칸)
const FROM := {"N": Vector2i(0, -1), "NE": Vector2i(1, -1), "E": Vector2i(1, 0), "SE": Vector2i(1, 1), "S": Vector2i(0, 1), "SW": Vector2i(-1, 1), "W": Vector2i(-1, 0), "NW": Vector2i(-1, -1)}   # 화살표의 꼬리가 있는 쪽 (life.json의 points)
const ARROW_LEN := 14           # 구별할 곳을 짚는 화살표의 길이 (칸)
const RING_LIT := Color("ee8a72")   # 어두울 때 고리가 차오르는 색: 밤 배경에서 seal은 대비가 1.5뿐이라 차오를수록 어두워 보인다

static var _fonts := {}
static var _glyphs := {}
static var _images := {}
static var drawn: Variant = null   # 시험에서만: 배열을 넣어 두면 찍은 글마다 [글, 자리, 그림]이 쌓인다 (tests/test_fit.gd)


static func font(key: String) -> FontFile:
	if not _fonts.has(key):
		var f := FontFile.new()
		f.data = (load(String(FONTS[key][0])) as FontFile).data   # .ttf는 내보낸 앱에 들어가지 않는다. 가져온 글꼴에서 꺼낸다
		f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		f.hinting = TextServer.HINTING_NONE
		f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		f.generate_mipmaps = false
		f.allow_system_fallback = false
		_fonts[key] = f
	return _fonts[key]


## 그림 파일(assets/ui/<name>.png)을 Image로 (한 번 읽어 둔다).
static func image(name: String) -> Image:
	if not _images.has(name):
		var tex: Texture2D = load(UI_DIR + name + ".png")
		var img := tex.get_image()
		img.convert(Image.FORMAT_RGBA8)
		_images[name] = img
	return _images[name]


## 글자 한 줄. 결과: img(바탕선이 asc 줄인 그림), x(잉크 왼끝), w(잉크 너비), top(글자 줄 위끝), h(글자 높이), adv.
## 배치는 잉크 왼끝과 글자 줄 위끝에 맞춘다(디자인 원본과 같다). 영문의 아래로 내려가는 획(g, p)은 글자 줄 밑으로 나간다.
static func text(key: String, s: String, color: Color) -> Dictionary:
	var f := font(key)
	var size: int = FONTS[key][1]
	var box: int = FONTS[key][2]
	var asc := int(round(f.get_ascent(size)))
	var desc := int(round(f.get_descent(size)))
	var pen := 0
	var glyphs := []
	for ch in s:
		var g := _glyph(key, ch)
		glyphs.append([g["dots"], pen])
		pen += int(g["adv"])
	var img := Image.create_empty(maxi(1, pen + 2), asc + desc + 1, false, Image.FORMAT_RGBA8)
	var x0 := 1 << 20
	var x1 := -1
	for gp: Array in glyphs:
		for d: Vector2i in gp[0]:
			var px: int = int(gp[1]) + d.x
			if px >= 0 and d.y >= 0 and px < img.get_width() and d.y < img.get_height():
				img.set_pixel(px, d.y, color)
				x0 = mini(x0, px)
				x1 = maxi(x1, px)
	if x1 < 0:
		x0 = 0
	return {"img": img, "x": x0, "w": maxi(0, x1 - x0 + 1), "top": asc - box, "h": box, "adv": pen, "s": s}


## 글자 하나의 칸들(펜 자리와 글자 그림 위끝에서)과 나아가는 폭. 한 번 읽으면 기억해 둔다: 도감 한 쪽에 같은 글자가 수십 번 나온다.
static func _glyph(key: String, ch: String) -> Dictionary:
	var k := key + ch
	if _glyphs.has(k):
		return _glyphs[k]
	var f := font(key)
	var size: int = FONTS[key][1]
	var asc := int(round(f.get_ascent(size)))
	var ts := TextServerManager.get_primary_interface()
	var rid := f.get_rids()[0]
	var sz := Vector2i(size, 0)
	var g := ts.font_get_glyph_index(rid, size, ch.unicode_at(0), 0)
	ts.font_render_glyph(rid, sz, g)
	var dots: Array[Vector2i] = []
	var left := 1 << 20
	var right := -(1 << 20)
	var ti := ts.font_get_glyph_texture_idx(rid, sz, g)
	if ti >= 0:
		var atlas := ts.font_get_texture_image(rid, sz, ti)
		var uv := ts.font_get_glyph_uv_rect(rid, sz, g)
		var off := ts.font_get_glyph_offset(rid, sz, g)
		var la := atlas.get_format() == Image.FORMAT_LA8
		for yy in int(uv.size.y):
			for xx in int(uv.size.x):
				var c := atlas.get_pixel(int(uv.position.x) + xx, int(uv.position.y) + yy)
				if (c.a if la else c.r) > 0.5:
					dots.append(Vector2i(int(round(off.x)) + xx, asc + int(round(off.y)) + yy))
					left = mini(left, dots[-1].x)
					right = maxi(right, dots[-1].x)
	_glyphs[k] = {"dots": dots, "adv": int(round(ts.font_get_glyph_advance(rid, size, g).x)), "left": left, "right": right}
	return _glyphs[k]


## 글자 한 줄의 잉크 너비 (text의 "w"와 같다). 그림을 만들지 않아서 줄을 나눌 때처럼 여러 번 잴 때 쓴다.
static func ink_width(key: String, s: String) -> int:
	var pen := 0
	var x0 := 1 << 20
	var x1 := -1
	for ch in s:
		var g := _glyph(key, ch)
		if not (g["dots"] as Array).is_empty():
			x0 = mini(x0, pen + int(g["left"]))
			x1 = maxi(x1, pen + int(g["right"]))
		pen += int(g["adv"])
	return 0 if x1 < 0 else mini(x1, pen + 1) - maxi(x0, 0) + 1


## 글자 한 줄을 dst에 찍는다: 잉크 왼끝 = x, 글자 줄 위끝 = y. scale이면 1 글자 화소 = scale칸.
static func put_text(dst: Image, t: Dictionary, x: int, y: int, scale := 1) -> void:
	if drawn != null:
		drawn.append([t["s"], Rect2i(x, y, int(t["w"]) * scale, int(t["h"]) * scale), dst])
	var src: Image = t["img"]
	if scale != 1:
		src = src.duplicate()
		src.resize(src.get_width() * scale, src.get_height() * scale, Image.INTERPOLATE_NEAREST)
	var at := Vector2i(x - int(t["x"]) * scale, y - int(t["top"]) * scale)
	dst.blit_rect_mask(src, src, Rect2i(Vector2i.ZERO, src.get_size()), at)


## 그림 하나를 찍는다(불투명 칸만, 알파는 그대로).
static func put(dst: Image, src: Image, at: Vector2i) -> void:
	dst.blit_rect_mask(src, src, Rect2i(Vector2i.ZERO, src.get_size()), at)


## 크림색 천 이름표 틀(가방 이름표와 같다): 테두리 crease 1칸(네 귀는 비움), 속 tag, 맨 아래 줄 tag_lo.
static func tag_frame(dst: Image, r: Rect2i) -> void:
	var x0 := r.position.x
	var y0 := r.position.y
	var w := r.size.x
	var h := r.size.y
	dst.fill_rect(Rect2i(x0 + 1, y0, w - 2, 1), COL["crease"])
	dst.fill_rect(Rect2i(x0 + 1, y0 + h - 1, w - 2, 1), COL["crease"])
	dst.fill_rect(Rect2i(x0, y0 + 1, 1, h - 2), COL["crease"])
	dst.fill_rect(Rect2i(x0 + w - 1, y0 + 1, 1, h - 2), COL["crease"])
	dst.fill_rect(Rect2i(x0 + 1, y0 + 1, w - 2, h - 2), COL["tag"])
	dst.fill_rect(Rect2i(x0 + 1, y0 + h - 2, w - 2, 1), COL["tag_lo"])


const LIP := 0.42     # 그림자 줄이 바탕보다 진한 정도 (ink 쪽으로)
const PRESS := 0.12   # 눌린 것이 어두워지는 정도

## 누를 수 있다는 표시: 틀 r 바로 아래의 그림자 한 줄. 누를 수 없는 것과 이미 골라 둔 것(탭, 표지 색)에는 긋지 않는다.
static func lip(dst: Image, r: Rect2i) -> void:
	var y := r.end.y
	if y >= dst.get_height():
		return
	for x in range(maxi(0, r.position.x + 1), mini(dst.get_width(), r.end.x - 1)):
		var c := dst.get_pixel(x, y)
		dst.set_pixel(x, y, Color(COL["ink"], LIP) if c.a < 1.0 else c.lerp(COL["ink"], LIP))


## 눌린 모양: 틀 r이 한 칸 내려앉아 그림자 줄을 덮는다. 결과는 r보다 한 줄 긴 그림이고 r의 왼쪽 위에 놓는다.
static func pressed(img: Image, r: Rect2i) -> Image:
	var out := Image.create_empty(r.size.x, r.size.y + 1, false, Image.FORMAT_RGBA8)
	if r.position.y > 0:   # 비켜난 첫 줄은 틀 위의 바탕색
		out.fill_rect(Rect2i(0, 0, r.size.x, 1), img.get_pixel(r.get_center().x, r.position.y - 1))
	out.blit_rect(img, r, Vector2i(0, 1))
	var shade := Image.create_empty(r.size.x, r.size.y, false, Image.FORMAT_RGBA8)   # 조금 어두워진다: 손가락에 가려도 가장자리로 보이게
	shade.fill(Color(COL["ink"], PRESS))
	out.blend_rect_mask(shade, img.get_region(r), Rect2i(Vector2i.ZERO, r.size), Vector2i(0, 1))
	return out


## 이름표: 이름(굵게), 그 위 작은 글(9, 없으면 ""), 오른쪽 끝 도장들(Image, 왼쪽부터). 그림이 max_w칸보다 넓어지면
## 이름과 작은 글을 여러 줄로 나눈다(0이면 나누지 않는다).
## 결과: img, frame(틀 자리), stamps([Rect2i] 도장 자리). 도장이 있으면 마지막 도장이 틀 밖으로 3칸 나가고,
## 그림 높이 = max(틀, 도장) + 2칸이다(배치값 '이름표').
static func tag(name: String, small := "", stamps: Array = [], max_w := 0) -> Dictionary:
	var sw := 0
	var sh := 0
	for st: Image in stamps:
		sw += st.get_width()
		sh = maxi(sh, st.get_height())
	sw += TAG_STAMP_SEP * maxi(0, stamps.size() - 1)
	var out := 0 if stamps.is_empty() else TAG_STAMP_OUT
	var side := 2 * (1 + TAG_PAD_X) if stamps.is_empty() else 1 + TAG_PAD_X + TAG_STAMP_GAP + sw   # 글 말고 폭을 쓰는 칸
	var names := []
	var ink_w := 0
	for l in name_lines(name, max_w - side) if max_w > 0 else PackedStringArray([name]):
		names.append(text("b11", l, COL["ink"]))
		ink_w = maxi(ink_w, int(names[-1]["w"]))
	var content_h: int = int(names[0]["h"]) + TAG_NAME_LINE * (names.size() - 1)
	var smalls := []
	for l in PackedStringArray() if small == "" else even_lines("g9", small, max_w - side) if max_w > 0 else PackedStringArray([small]):
		smalls.append(text("g9", l, COL["ink_soft"]))
		ink_w = maxi(ink_w, int(smalls[-1]["w"]))
		content_h += int(smalls[-1]["h"]) + TAG_LINE_GAP
	var fh := 1 + TAG_PAD_Y + content_h + TAG_PAD_Y + 1 + 1
	var iw := ink_w + side
	var fw := iw - out
	var ih := fh if stamps.is_empty() else maxi(fh, sh) + 2
	var img := Image.create_empty(iw, ih, false, Image.FORMAT_RGBA8)
	var fy := (ih - fh) / 2
	var frame := Rect2i(0, fy, fw, fh)
	tag_frame(img, frame)
	var ty := fy + 1 + TAG_PAD_Y
	for sm: Dictionary in smalls:
		put_text(img, sm, 1 + TAG_PAD_X, ty)
		ty += int(sm["h"]) + TAG_LINE_GAP
	for i in names.size():
		put_text(img, names[i], 1 + TAG_PAD_X, ty + TAG_NAME_LINE * i)
	var rects: Array[Rect2i] = []
	var sx := iw - sw
	var cy := fy + fh / 2
	for st: Image in stamps:
		var r := Rect2i(sx, cy - st.get_height() / 2, st.get_width(), st.get_height())
		put(img, st, r.position)
		rects.append(r)
		sx += st.get_width() + TAG_STAMP_SEP
	return {"img": img, "frame": frame, "stamps": rects}


## 이름을 폭 width칸에 맞춰 줄로 나눈다. 넘치는 줄마다 넓은 쪽이 가장 좁아지는 띄어쓰기에서 둘로 나누고, 한 낱말(Vinous-throated)이면 붙임표 뒤에서 나눈다.
static func name_lines(name: String, width: int) -> PackedStringArray:
	var out := PackedStringArray([name])
	var i := 0
	while i < out.size():
		var words := out[i].split(" ")
		var cut := out[i].find("-") + 1
		if ink_width("b11", out[i]) <= width or words.size() < 2 and cut in [0, out[i].length()]:
			i += 1
			continue
		if words.size() < 2:
			out.insert(i + 1, out[i].substr(cut))
			out[i] = out[i].left(cut)
			continue
		var halves := []   # [넓은 쪽의 폭, 앞, 뒤]
		for k in range(1, words.size()):
			var a := " ".join(words.slice(0, k))
			var b := " ".join(words.slice(k))
			halves.append([maxi(ink_width("b11", a), ink_width("b11", b)), a, b])
		halves.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
		out[i] = halves[0][1]
		out.insert(i + 1, halves[0][2])
	return out


## 가방 도구 이름표(가방 메뉴 원본과 같은 틀: 여백 좌우 5, 위 2·아래 3).
static func bag_tag(name: String) -> Image:
	var nm := text("b11", name, COL["ink"])
	var fw: int = int(nm["w"]) + 2 * (1 + TAG_PAD_X)
	var fh: int = 1 + 2 + int(nm["h"]) + 3 + 1 + 1
	var img := Image.create_empty(fw, fh, false, Image.FORMAT_RGBA8)
	tag_frame(img, Rect2i(0, 0, fw, fh))
	put_text(img, nm, 1 + TAG_PAD_X, 3)
	return img


## 여러 줄 안내 이름표(가운데 맞춤, 9).
static func note(lines: Array, key := "g9", color: Color = COL["ink"]) -> Image:
	var ts := []
	var w := 0
	var h := 0
	for l in lines:
		var t := text(key, String(l), color)
		ts.append(t)
		w = maxi(w, int(t["w"]))
		h += int(t["h"])
	h += NOTE_LINE_GAP * maxi(0, lines.size() - 1)
	var fw := w + 2 * (1 + NOTE_PAD_X)
	var fh := 1 + NOTE_PAD_Y + h + NOTE_PAD_Y + 1 + 1
	var img := Image.create_empty(fw, fh, false, Image.FORMAT_RGBA8)
	tag_frame(img, Rect2i(0, 0, fw, fh))
	var y := 1 + NOTE_PAD_Y
	for t: Dictionary in ts:
		put_text(img, t, (fw - int(t["w"])) / 2, y)
		y += int(t["h"]) + NOTE_LINE_GAP
	return img

const NOTE_PAD_X := 5
const NOTE_PAD_Y := 3
const NOTE_LINE_GAP := 4
const SIDE_GAP := 4   # 안내가 화면 끝에서 떨어지는 칸


## 안내 글을 폭 W칸 화면에 맞춰 줄로 나눈다(note의 lines). 다 들어가면 한 줄이고, 안 들어가면(폴더블 바깥 화면) 고르게 나눈다.
static func note_lines(s: String, W: int) -> Array:
	return Array(even_lines("g9", s, W - 2 * (SIDE_GAP + 1 + NOTE_PAD_X)))


## 도판 출처의 줄. 폭 width칸에 안 들어가면(폴더블 바깥 화면) 이름이 끊기지 않게 가운뎃점에서 나눈다.
static func credit_lines(s: String, width: int) -> Array:
	return [s] if ink_width("g9", s) <= width else Array(s.split(" · "))


const PAGE_MAX := 300   # 도감과 설정의 쪽이 쓰는 폭 (칸)

## 쪽의 왼쪽 여백 (칸). W: 화면 폭. 넓은 화면(태블릿, 펼친 폴더블)에서는 PAGE_MAX칸만 쓰고 가운데에 둔다. 글줄이 너무 길어지지 않는다.
static func margin(W: int) -> int:
	return 12 + maxi(0, (W - PAGE_MAX) / 2)


const SPREAD_MIN := 440   # 화면이 이만큼(칸) 넓으면 도감을 두 쪽으로 펼친다: 펼친 폴더블, 가로 태블릿

## 두 쪽으로 펼칠 때 한 쪽의 폭 (칸, 여백까지). 한 쪽만 보이는 화면이면 0. 두 쪽은 화면 가운데(폴더블의 접는 선)에서 만난다.
static func half(W: int) -> int:
	return mini(W / 2, PAGE_MAX) if W >= SPREAD_MIN else 0


## 한 쪽짜리 쪽에서 글과 그림을 놓는 자리 [왼쪽 x, 폭].
static func page(W: int) -> Vector2i:
	return Vector2i(margin(W), W - 2 * margin(W))


## 글과 그림을 놓는 자리들: 한 쪽이면 하나, 펼치면 둘.
static func pages(W: int) -> Array[Vector2i]:
	var p := half(W)
	if p == 0:
		return [page(W)]
	return [Vector2i(W / 2 - p + 12, p - 24), Vector2i(W / 2 + 12, p - 24)]


## 가운데가 cx인 폭 w칸 그림이나 글의 왼쪽 자리. 폭 W칸 쪽의 끝에서 side칸 안으로 민다.
static func centered_x(cx: int, w: int, W: int, side: int) -> int:
	return clampi(cx - w / 2, side, maxi(side, W - side - w))


## 공원 위에 그리는 선(카메라 괄호, 쌍안경 고리)의 색. light: 0 = 먹색(낮), 1 = 이름표 색(어두울 때, TimeOfDay.is_dark).
## 디자인 원본이 어두운 띠 위의 가방 화살표를 이름표 색으로 바꾸는 것과 같은 방식이다.
static func line_color(light: float) -> Color:
	return (COL["ink"] as Color).lerp(COL["tag"], light)


## 그 선 바로 안쪽에 나란히 긋는 반대 밝기의 줄: 선이 묻히는 데(낮의 나무줄기)에서는 이 줄이 보인다.
static func edge_color(light: float) -> Color:
	return COL["tag" if light < 0.5 else "dark"]


## 고리가 차오르는 색. light는 line_color와 같다.
static func ring_color(light: float) -> Color:
	return (COL["seal"] as Color).lerp(RING_LIT, light)


## 겨눈 곳 고리(36×36칸): 평소 ink 60%(어두울 때는 이름표 색), 12시부터 시계 방향으로 progress만큼 ring_color로 찬다(배치값 '고리').
## 고리 안쪽에 edge_color 한 줄이 붙어 있다.
static func ring(progress: float, light := 0.0) -> Image:
	var mask := image("ring")
	var img := Image.create_empty(mask.get_width(), mask.get_height(), false, Image.FORMAT_RGBA8)
	var idle := Color(line_color(light), 0.6)
	var full := ring_color(light)
	var c := Vector2(RING_R, RING_R)
	for y in mask.get_height():
		for x in mask.get_width():
			if mask.get_pixel(x, y).a <= 0.0:
				continue
			var d := Vector2(x + 0.5, y + 0.5) - c
			var ang := fposmod(atan2(d.x, -d.y), TAU) / TAU
			img.set_pixel(x, y, full if ang < progress else idle)
	var edge := Color(edge_color(light), 0.6)
	for y in mask.get_height():
		for x in mask.get_width():
			if mask.get_pixel(x, y).a > 0.0 or Vector2(x + 0.5, y + 0.5).distance_to(c) > RING_R - 0.5:
				continue
			for n: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if mask.get_pixel(clampi(x + n.x, 0, mask.get_width() - 1), clampi(y + n.y, 0, mask.get_height() - 1)).a > 0.0:
					img.set_pixel(x, y, edge)
					break
	return img


## 구별할 곳을 짚는 화살표. tip: 화살촉의 끝 칸, from: 꼬리가 있는 쪽. 붓은 2×2칸이고, 밤이나 눈 위에서도 보이게 둘레에 이름표 색 한 칸을 두른다.
## box 밖에는 그리지 않는다.
static func arrow(img: Image, tip: Vector2i, from: Vector2i, box: Rect2i) -> void:
	var slant := from.x != 0 and from.y != 0
	var spots := []
	for i in roundi(ARROW_LEN / sqrt(2.0)) if slant else ARROW_LEN:   # 줄기
		spots.append(tip + from * i)
	for i in range(1, 5):   # 화살촉의 두 날
		if slant:
			spots.append_array([tip + Vector2i(from.x * i, 0), tip + Vector2i(0, from.y * i)])
		else:
			spots.append_array([tip + (from + Vector2i(from.y, from.x)) * i, tip + (from - Vector2i(from.y, from.x)) * i])
	var brush := Vector2i(mini(from.x, 0), mini(from.y, 0))   # 붓의 왼쪽 위: 어느 쪽에서 와도 끝이 tip에 온다
	for pass_i in 2:
		for s: Vector2i in spots:
			var r := Rect2i(s + brush, Vector2i(2, 2))
			img.fill_rect((r if pass_i == 1 else r.grow(1)).intersection(box), COL["seal" if pass_i == 1 else "tag"])


## 구별 포인트 글 앞에 붙는 작은 화살표 (8×8칸).
static func _small_arrow(img: Image, at: Vector2i) -> void:
	img.fill_rect(Rect2i(at + Vector2i(0, 3), Vector2i(8, 2)), COL["seal"])
	for i in 3:
		img.fill_rect(Rect2i(at + Vector2i(6 - i, 2 - i), Vector2i(2, 1)), COL["seal"])
		img.fill_rect(Rect2i(at + Vector2i(6 - i, 5 + i), Vector2i(2, 1)), COL["seal"])


## 도장 그림. kind: "seen"(관찰, 쌍안경) / "photo"(사진, 카메라).
## style: "stamp"(받은 도장), "slot"(아직 없는 도장의 빈 칸), "mini"(도감 칸), "mini_off"(도감 칸, 아직 없음).
## 영어 화면은 영어 도장(SEEN·PHOTO, assets/ui/en/).
static func stamp(kind: String, style := "stamp") -> Image:
	var base: String = {"seen": "dongjeong", "photo": "photo"}[kind]
	var file := "%s_%s" % [style, base]
	if style == "mini_off":
		file = "mini_%s_off" % base
	return image(file if Texts.ko() else "en/" + file)


## 돌아가기 이름표('‹ 가방'처럼 왼쪽 위에 놓는 것)를 at에 그린다. 결과: 틀의 자리. 틀 좌우 여백은 4칸 (시안).
static func back_tag(img: Image, at: Vector2i, s: String) -> Rect2i:
	var t := text("g9", s, COL["ink"])
	var r := Rect2i(at, Vector2i(int(t["w"]) + 10, 18))
	tag_frame(img, r)
	lip(img, r)
	put_text(img, t, at.x + 5, at.y + 4)
	return r


## 한 줄 글을 폭 width(칸) 안에서 띄어쓰기마다 나눈 줄들 (한국어는 어절, 영어는 낱말).
static func wrap_lines(key: String, s: String, width: int, most := 1 << 20) -> PackedStringArray:
	var out := PackedStringArray()
	var cur := ""
	for word in s.split(" ", false):
		var trial := word if cur == "" else cur + " " + word
		if cur != "" and ink_width(key, trial) > width:
			out.append(cur)
			cur = word
		else:
			cur = trial
		var cut := cur.find("-") + 1
		if cut > 0 and ink_width(key, cur) > most:   # 한 줄에 못 들어가는 낱말(Vinous-throated)은 붙임표 뒤에서 나눈다
			out.append(cur.left(cut))
			cur = cur.substr(cut)
	if cur != "":
		out.append(cur)
	return out


## wrap_lines와 같되, 마지막 줄에 한 낱말만 남지 않게 줄 수가 늘지 않는 데까지 폭을 줄여 고르게 나눈다.
static func even_lines(key: String, s: String, width: int) -> PackedStringArray:
	var lines := wrap_lines(key, s, width)
	while lines.size() > 1 and width > 8:
		width -= 8
		var tighter := wrap_lines(key, s, width)
		if tighter.size() > lines.size():
			break
		lines = tighter
	return lines


## 새 그림(Image)을 칸마다 k칸으로 dst에 찍는다. silhouette이면 모양만 그 색으로.
static func put_bird(dst: Image, tex: Texture2D, at: Vector2i, k: int, silhouette := Color(0, 0, 0, 0)) -> void:
	var img := tex.get_image()
	img.convert(Image.FORMAT_RGBA8)
	if silhouette.a > 0.0:
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x, y).a > 0.0:
					img.set_pixel(x, y, silhouette)
	put(dst, scaled(img, k), at)


## 그림판에 새를 세울 자리: x = 배율(새 한 칸이 3칸, 판에 안 들어가면 2칸), y = 발끝 줄(판 아래에서 18칸 위).
## 꼬리가 길면 꼬리 끝이 아래 테두리에서 새 한 칸만큼 떨어지게 올려 세운다. 줄기에 매달린 새는 꼬리 끝을 18칸 위에 둔다.
static func board_stand(sp: Dictionary, board: Rect2i) -> Vector2i:
	var at := Vector2i.ZERO
	for k: int in [3, 2]:
		var tail := SpeciesDB.below_feet(sp) * k
		at = Vector2i(k, board.end.y - (18 + tail if on_trunk(sp) else maxi(18, tail + k + 1)))
		if sp["tex"]["stand"].get_width() * k <= board.size.x - 20 and (SpeciesDB.feet_row(sp) + 1) * k <= at.y - board.position.y - 8 and board_spot(sp, at, board).x >= board.position.x + 8:
			break
	return at


## 그림판에 놓는 새 그림의 왼쪽 위. 판의 가운데인데, 키가 큰 새(수리부엉이의 귀깃)는 '수채 도판' 이름표에서 PLATE_GAP칸 떨어지게 왼쪽으로 비켜 세운다.
static func board_spot(sp: Dictionary, stand: Vector2i, board: Rect2i) -> Vector2i:
	var tex: Texture2D = sp["tex"]["stand"]
	var k := stand.x
	var at := Vector2i(board.get_center().x - tex.get_width() * k / 2, stand.y - (SpeciesDB.feet_row(sp) + 1) * k)
	if sp["plate"] == "":
		return at
	var near := plate_tag_rect(board).grow(PLATE_GAP)
	var img := SpeciesDB.picture(tex)
	var aside := 0
	for y in mini(img.get_height(), ceili(float(near.end.y - at.y) / k)):   # 이름표보다 아래에 있는 줄은 보지 않는다
		for x in range(img.get_width() - 1, -1, -1):
			if img.get_pixel(x, y).a > 0.0:
				aside = maxi(aside, at.x + (x + 1) * k - near.position.x)
				break
	return at - Vector2i(aside, 0)


## 나무줄기에만 앉는 새인지 (딱다구리). 매달린 자세로 그려서, 발밑에 가로줄을 그으면 허공에 뜬 것처럼 보인다.
static func on_trunk(sp: Dictionary) -> bool:
	return sp["perches"] == ["trunk"]


## 그림판에서 새가 앉은 줄의 자리: 발밑의 가로줄, 줄기에 매달린 새는 발가락이 닿는 세로줄. 그림보다 앞뒤로 14칸씩 길되 판의 테두리에서 8칸은 떨어진다.
static func board_line(sp: Dictionary, stand: Vector2i, board: Rect2i) -> Rect2i:
	var size := Vector2i(sp["tex"]["stand"].get_size()) * stand.x
	var cx := board.get_center().x
	if on_trunk(sp):
		return Rect2i(cx - size.x / 2 - 1, stand.y + SpeciesDB.below_feet(sp) * stand.x - size.y - 14, 1, size.y + 28)
	var half := mini(size.x / 2 + 14, board.size.x / 2 - 8)
	return Rect2i(cx - half, stand.y, half * 2, 1)


## 그림판 오른쪽 위의 '수채 도판' 이름표가 놓이는 자리. 아래 그림자 한 줄까지다.
static func plate_tag_rect(board: Rect2i) -> Rect2i:
	var w := 5 + image("plate_mark").get_width() + 4 + int(text("g9", String(Texts.get_text("plate_open")), COL["ink"])["w"]) + 5
	return Rect2i(board.end.x - 5 - w, board.position.y + 5, w, 19)


## 그림판 오른쪽 위의 '수채 도판' 이름표: 누르면 도판이 붙는다는 표시.
static func _plate_tag(img: Image, board: Rect2i) -> void:
	var mark := image("plate_mark")
	var t := text("g9", String(Texts.get_text("plate_open")), COL["ink"])
	var r := plate_tag_rect(board).grow_side(SIDE_BOTTOM, -1)
	tag_frame(img, r)
	lip(img, r)
	put(img, mark, r.position + Vector2i(5, (18 - mark.get_height()) / 2))
	put_text(img, t, r.position.x + 9 + mark.get_width(), r.position.y + 4)


## 도감 쪽 (배치값 '도감_쪽', 폰 270×600칸). W: 쪽 폭(칸), min_h: 쪽 높이 최소(칸, 화면 높이).
## sp: 종, e: 기록(Collection.entry), number/total: 번호, pending: 아직 찍지 않을 도장(찍는 움직임을 따로 그린다).
## 수채 도판이 있는 종은 그림판 오른쪽 위에 표시(plate_mark)를 그린다: 그림판을 누르면 도판이 붙는다.
## 새 둘레의 화살표가 구별할 곳을 짚고, 그것이 무엇인지는 그림판 아래에 이어 붙인 띠에 적는다.
## 결과: img, back(돌아가기 이름표 자리), board(그림판, 띠까지), stamps({seen, photo}: 도장 자리), done(한 쪽 완성 글 자리).
static func dex_page(sp: Dictionary, e: Dictionary, number: int, total: int, W: int, min_h: int, pending: Array = [], back_to := "back_dex") -> Dictionary:
	var M := margin(W)
	var img := Image.create_empty(W, 1200, false, Image.FORMAT_RGBA8)
	img.fill(COL["paper"])
	# 위 띠: 0~34칸 paper_lo, 34칸에 crease 한 줄. 왼쪽 돌아가기 이름표, 오른쪽 번호
	img.fill_rect(Rect2i(0, 0, W, 34), COL["paper_lo"])
	img.fill_rect(Rect2i(0, 34, W, 1), COL["crease"])
	var back := back_tag(img, Vector2i(M, 8), Texts.get_text(back_to))
	var num := text("g9", "%d / %d" % [number, total], COL["ink_soft"])
	put_text(img, num, W - M - int(num["w"]), 13)
	# 그림판: x M~W-M, y 46~236, 그 아래 구별 포인트 띠 15칸
	var board := Rect2i(M, 46, W - 2 * M, 190)
	var clue := Texts.mark(sp)
	var whole := board.grow_side(SIDE_BOTTOM, CLUE_H if clue != "" else 0)
	var tap: bool = sp["plate"] != ""
	img.fill_rect(whole, COL["crease"] if tap else COL["rule"])
	img.fill_rect(whole.grow(-1), COL["paper_lo"])
	if tap:
		lip(img, whole)
	var tex: Texture2D = sp["tex"]["stand"]
	var stand := board_stand(sp, board)
	var spot := board_spot(sp, stand, board)
	var cx := W / 2
	var foothold := board_line(sp, stand, board)
	foothold.position.x += spot.x + tex.get_width() * stand.x / 2 - cx   # 새가 비켜 서면 앉은 줄도 같이 간다
	img.fill_rect(foothold.intersection(board.grow_individual(-8, -1, -8, -1)), COL["crease"])
	put_bird(img, tex, spot, stand.x)
	if tap:
		_plate_tag(img, board)
	if clue != "":
		for p: Array in SpeciesDB.points(sp):
			arrow(img, _beside(spot, Vector2i(p[0], p[1]), stand.x, FROM[p[2]]), FROM[p[2]], board.grow(-2))
		_clue_line(img, clue, Rect2i(whole.position.x, board.end.y - 1, whole.size.x, CLUE_H))
	# 글: 국명(굵게 2배, 두 줄이면 28칸 간격), 7칸 아래부터 14칸 간격으로 '영명 · 학명', '몸길이 · 상태', 상태의 괄호 설명
	var tx := M
	var tw := W - 2 * M
	var y := whole.end.y + (12 if clue == "" else 8)
	for line in wrap_lines("b11", Texts.name(sp), tw / 2, (tw + 8) / 2):   # 긴 낱말은 오른쪽 여백을 8칸까지 넘어도 된다. 더 길면 화면에서 잘린다
		put_text(img, text("b11", line, COL["ink"]), tx, y, 2)
		y += 28
	y += 1
	var d := Texts.dex(sp)
	var rows := []
	for l in wrap_lines("g9", Texts.names_line(sp), tw):
		rows.append([l, "ink_soft"])
	var facts := []
	if String(d.get("length", "")) != "":
		facts.append(String(d["length"]))
	if String(d.get("status", "")) != "":
		facts.append(String(d["status"]))
	if not facts.is_empty():
		for l in wrap_lines("g9", " · ".join(facts), tw):
			rows.append([l, "ink"])
	if String(d.get("note", "")) != "":
		for l in wrap_lines("g9", String(d["note"]), tw):
			rows.append([l, "ink_soft"])
	for r in rows:
		put_text(img, text("g9", r[0], COL[r[1]]), tx, y)
		y += LINE
	# 6칸 띄고 점선(rule, 2칸 긋고 2칸 비움), 9칸 띄고 설명(폭 안에서 띄어쓰기마다 줄바꿈)
	y += 6
	var x := tx
	while x < tx + tw:
		img.fill_rect(Rect2i(x, y, mini(2, tx + tw - x), 1), COL["rule"])
		x += 4
	y += 1 + 8
	for l in wrap_lines("g9", String(d.get("desc", "")), tw):
		put_text(img, text("g9", l, COL["ink"]), tx, y)
		y += LINE
	# 도장: 위끝 = max(글 끝 + 24, 420). 가운데 x = 쪽 가운데 ∓ 66(좁은 쪽은 가운데로 모은다), 아래끝을 위끝 + 48에 맞춘다(도장 1칸 = 2칸)
	var apart := mini(66, W / 2 - 57)
	var top := maxi(y + 24, mini(420, min_h - 134))   # 낮은 화면에서는 도장이 화면 안에 들어오게 올린다
	var stamps := {}
	for i in 2:
		var kind: String = ["seen", "photo"][i]
		var have := int(e.get(kind, 0)) > 0
		var st := stamp(kind, "stamp" if have and not kind in pending else "slot")
		var big := scaled(st, 2)
		var bw2 := big.get_width() / 2
		var sx := cx + maxi(apart, bw2 + 4) * (-1 if i == 0 else 1)
		sx = centered_x(sx, bw2 * 2, W, mini(M, W / 2 - bw2 * 2 - 4)) + bw2   # 아주 좁은 창에서는 넓은 영어 도장 둘이 겹치지 않게 본문 여백을 조금 넘는다
		var r := Rect2i(sx - big.get_width() / 2, top + 48 - big.get_height(), big.get_width(), big.get_height())
		stamps[kind] = r
		put(img, big, r.position)
		var cap_y := top + 48 + 8
		var half := W / 2 - M - 3   # 좁은 화면에서는 작은 글자로: 긴 영어 글이 옆 도장의 것과 붙거나 겹친다
		if have:
			var many := Texts.fmt("seen_caption" if kind == "seen" else "photo_caption", int(e[kind]))
			var c1 := text("g9" if ink_width("g9", many) <= half else "g7", many, COL["ink"])
			put_text(img, c1, centered_x(sx, int(c1["w"]), W, M), cap_y)
			var first := String(e.get(kind + "_first", e.get("first", "")))
			if first != "":
				var says := Texts.fmt("first", Texts.date(first))
				var c2 := text("g9" if ink_width("g9", says) <= half else "g7", says, COL["ink_soft"])
				put_text(img, c2, centered_x(sx, int(c2["w"]), W, M), cap_y + LINE)
		else:
			var how := String(Texts.get_text("seen_empty" if kind == "seen" else "photo_empty"))
			var c0 := text("g9" if ink_width("g9", how) <= half else "g7", how, COL["ink"])
			put_text(img, c0, centered_x(sx, int(c0["w"]), W, M), cap_y)
	var done_rect := Rect2i()
	if int(e.get("seen", 0)) > 0 and int(e.get("photo", 0)) > 0:
		var dn := text("g9", String(Texts.get_text("complete")), COL["seal"])
		done_rect = Rect2i(cx - int(dn["w"]) / 2, top + 96, int(dn["w"]), int(dn["h"]))
		if pending.is_empty():
			put_text(img, dn, done_rect.position.x, done_rect.position.y)
	var h := maxi(min_h, top + 96 + 9 + 14)
	return {"img": img.get_region(Rect2i(0, 0, W, h)), "back": back, "board": whole, "stamps": stamps, "done": done_rect}

const LINE := 14
const CLUE_H := 15              # 그림판 아래의 구별 포인트 띠


## 화살촉의 끝이 놓일 칸: 그림(왼쪽 위 at, 한 칸 = k칸)의 칸 p에 from 쪽에서 맞닿은 데.
static func _beside(at: Vector2i, p: Vector2i, k: int, from: Vector2i) -> Vector2i:
	var tip := at + p * k
	for i in 2:
		tip[i] += [-1, (k - 1) / 2, k][from[i] + 1]
	return tip


## 그림판의 맨 아래 띠: 점선 아래 가운데에 작은 화살표와 구별 포인트.
static func _clue_line(img: Image, clue: String, r: Rect2i) -> void:
	for x in range(r.position.x + 8, r.end.x - 8, 4):
		img.fill_rect(Rect2i(x, r.position.y, 2, 1), COL["rule"])
	var t := text("g9" if 12 + ink_width("g9", clue) <= r.size.x - 8 else "g7", clue, COL["ink"])
	var x := r.get_center().x - (12 + int(t["w"])) / 2
	_small_arrow(img, Vector2i(x, r.position.y + 4))
	put_text(img, t, x + 12, r.position.y + 3 + (9 - int(t["h"])) / 2)


## 도감 쪽의 그림판 자리에 수채 도판을 붙이는 종이 (배치값 art/plates/design_layout.json '수채 도판').
## W: 쪽 폭(칸), size: 도판 그림 크기. 종이는 도판 자리만 뚫려 있고(도판은 이 그림 아래에 그린다) 네 귀의 끼우개가 도판을 덮는다.
## h: 종이 높이 (디자인 원본은 구별 포인트 띠가 없던 때의 197칸이다).
## 결과: img(그림자 포함), pos(쪽에서 종이의 왼쪽 위), pic(종이 안 도판 자리).
static func plate_card(W: int, size: Vector2i, h := PLATE_CARD_H) -> Dictionary:
	var pw := mini(PLATE_W, W - 28)
	var ph := roundi(pw * float(size.y) / size.x)
	var credit := credit_lines(String(Texts.get_text("plate_credit")), pw)
	var credit_h := 9 + PLATE_CREDIT_LINE * (credit.size() - 1)
	var spare := (h - (PLATE_SIDE + ph + 10 + credit_h + 11)) / 3   # 남는 높이는 도판 위, 도판과 출처 사이, 출처 아래에 고루
	var pic := Rect2i(PLATE_SIDE, PLATE_SIDE + spare, pw, ph)
	var cw := pw + 2 * PLATE_SIDE
	var img := Image.create_empty(cw + 2, h + 3, false, Image.FORMAT_RGBA8)
	img.fill_rect(Rect2i(2, 3, cw, h), COL["tag_lo"])   # 그림자
	img.fill_rect(Rect2i(0, 0, cw, h), COL["crease"])
	img.fill_rect(Rect2i(1, 1, cw - 2, h - 2), COL["paper"])
	img.fill_rect(Rect2i(1, h - 2, cw - 2, 1), COL["rule"])
	img.fill_rect(pic.grow(1), COL["crease"])
	img.fill_rect(pic, Color(0, 0, 0, 0))
	for i in credit.size():
		var t := text("g9", credit[i], COL["ink_soft"])
		put_text(img, t, (cw - int(t["w"])) / 2, pic.end.y + 10 + spare + PLATE_CREDIT_LINE * i)
	var box := pic.grow(2)   # 끼우개: 도판 밖으로 2칸 나간 네 귀의 직각삼각형, 빗변은 진한 칸
	for y in PLATE_CORNER:
		for x in PLATE_CORNER - y:
			var c: Color = COL["ink_soft"] if x + y == PLATE_CORNER - 1 else COL["crease"]
			for px in [box.position.x + x, box.end.x - 1 - x]:
				for py in [box.position.y + y, box.end.y - 1 - y]:
					img.set_pixel(px, py, c)
	return {"img": img, "pos": Vector2i((W - cw) / 2, 43), "pic": pic}

const PLATE_W := 242            # 도판 폭 (좁은 화면은 쪽 폭 - 28)
const PLATE_SIDE := 6           # 도판 옆과 위의 종이
const PLATE_CARD_H := 208       # 종이 높이: 그림판과 그 아래 띠(46~251칸)를 덮고 아래 이름에 닿지 않는다
const PLATE_CREDIT_LINE := 12   # 출처가 두 줄일 때 줄 간격
const PLATE_CORNER := 13        # 끼우개 크기


## 그림을 k배(가장 가까운 화소)로 키운 사본.
static func scaled(img: Image, k: int) -> Image:
	var out := img.duplicate()
	if k != 1:
		out.resize(img.get_width() * k, img.get_height() * k, Image.INTERPOLATE_NEAREST)
	return out


static func texture(img: Image) -> ImageTexture:
	return ImageTexture.create_from_image(img)
