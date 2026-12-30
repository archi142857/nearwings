class_name FieldArt
extends RefCounted
## 0.2.0에서 더한 칸 그림: 별, 단추, 인화지, 도감의 사진 쪽과 단서 쪽, 빙고판. PixelArt처럼 UI 칸(1칸 = 1화소) Image로 그린다.
## 그림 파일은 assets/ui/field/<이름>.png. 색과 글자, 이름표 틀은 PixelArt를 그대로 쓴다.

const DIR := "res://assets/ui/field/"

static var _cache := {}


static func file(name: String) -> Image:
	if not _cache.has(name):
		var img := (load(DIR + name + ".png") as Texture2D).get_image()
		img.convert(Image.FORMAT_RGBA8)
		_cache[name] = img
	return _cache[name]


## 별 하나. small이면 7×7, 아니면 11×11.
static func star(on: bool, small := false) -> Image:
	return file("star%s_%s" % ["_small" if small else "", "on" if on else "off"])


## 별 셋을 나란히 (작은 별, 사이 1칸).
static func star_row(n: int, total := 3) -> Image:
	var img := Image.create_empty(total * 8 - 1, 7, false, Image.FORMAT_RGBA8)
	for i in total:
		PixelArt.put(img, star(i < n, true), Vector2i(i * 8, 0))
	return img


## 단추 그림: camera, binoculars.
static func icon(name: String) -> Image:
	return file(name)


const SHADE := 0.35   # 단추 아래 그림자 줄의 진하기

## 손가락이 누르기 좋은 크기(W×H칸)의 단추: 가운데에 이름표 틀을 두고 그림이나 글을 넣는다. pressed면 한 칸 눌린다. flat이면 누를 수 없는 것이라 그림자 줄이 없다.
static func button(content: Image, W: int, H := 34, pressed := false, flat := false) -> Image:
	var img := Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
	var fw := maxi(28, content.get_width() + 10)
	var fh := maxi(24, content.get_height() + 9)
	var dy := 1 if pressed else 0
	var r := Rect2i((W - fw) / 2, (H - fh) / 2 + dy, fw, fh)
	if flat:
		img.fill_rect(r, PixelArt.COL["rule"])
		img.fill_rect(r.grow(-1), PixelArt.COL["paper_lo"])
		PixelArt.put(img, content, r.position + (r.size - content.get_size()) / 2)
		return img
	if not pressed:   # 그림자
		img.fill_rect(Rect2i(r.position + Vector2i(1, fh), Vector2i(fw - 2, 1)), Color(PixelArt.COL["ink"], SHADE))
	PixelArt.tag_frame(img, r)
	PixelArt.put(img, content, r.position + (r.size - content.get_size()) / 2)
	return img


## 야장 표지에 붙는 스티커. on이 아니면 아직 못 받은 옅은 자리 (크기는 같다).
static func sticker(id: String, on := true) -> Image:
	return file("sticker_" + id + ("" if on else "_off"))


## 새 소식이 있다는 점 (7×7): 붉은 동그라미에 종이색 테.
static func news_dot() -> Image:
	var img := Image.create_empty(7, 7, false, Image.FORMAT_RGBA8)
	for y in 7:
		for x in 7:
			var d := Vector2(x - 3, y - 3).length()
			if d < 3.7:
				img.set_pixel(x, y, PixelArt.COL["seal"] if d < 2.4 else PixelArt.COL["tag"])
	return img


const COVER_SIZE := Vector2i(22, 28)

## 작은 야장: 그 표지 색과 테두리 선, 제목 두 줄, 해 도장. 아직 안 열린 색이면 모양만 옅게.
static func cover(id: String, locked := false) -> Image:
	var key := "cover_%s_%s" % [id, locked]
	if _cache.has(key):
		return _cache[key]
	var img := Image.create_empty(COVER_SIZE.x, COVER_SIZE.y, false, Image.FORMAT_RGBA8)
	var W := COVER_SIZE.x - 2
	var H := COVER_SIZE.y - 2
	if locked:
		img.fill_rect(Rect2i(2, 2, W, H), PixelArt.COL["slot"])
		img.fill_rect(Rect2i(0, 0, W, H), PixelArt.COL["rule"])
		img.fill_rect(Rect2i(1, 1, W - 2, H - 2), PixelArt.COL["paper_lo"])
	else:
		img.fill_rect(Rect2i(2, 2, W, H), Color("cfc5ac"))
		img.fill_rect(Rect2i(0, 0, W, H), Color("ebe3cd"))
		img.fill_rect(Rect2i(0, 0, W - 1, H - 1), Color("fcfbf5"))
		for r: Rect2i in [Rect2i(2, 2, W - 5, 1), Rect2i(2, H - 4, W - 5, 1), Rect2i(2, 2, 1, H - 5), Rect2i(W - 4, 2, 1, H - 5)]:
			img.fill_rect(r, Color("c3c4b9"))
		img.fill_rect(Rect2i(6, 6, 8, 1), Color("8da74d"))
		img.fill_rect(Rect2i(5, 9, 10, 2), Color("29302d"))
		img.fill_rect(Rect2i(6, 16, 4, 4), Color("d94d42"))
		Covers.paint(img, id)
	_cache[key] = img
	return img


## 글 한 줄을 그림으로. 영어의 g, y처럼 글자 줄 밑으로 내려가는 획이 있으면 위아래를 똑같이 늘려서, 단추 가운데에 놓아도 글자 몸통이 가운데에 온다.
static func text_image(key: String, s: String, color: Color) -> Image:
	var t := PixelArt.text(key, s, color)
	var h := int(t["h"])
	var img := Image.create_empty(maxi(1, int(t["w"])), h + 6, false, Image.FORMAT_RGBA8)
	PixelArt.put_text(img, t, 0, 3)
	return img if img.get_used_rect().end.y > h + 3 else img.get_region(Rect2i(0, 3, img.get_width(), h))


## 렌즈 단추의 초점거리: 굵은 숫자 아래에 작은 mm. 한 줄로 쓰면 단추보다 넓다.
static func focal(mm: int) -> Image:
	var rows: Array = [text_image("b11", str(mm), PixelArt.COL["ink"]), text_image("g7", "mm", PixelArt.COL["ink_soft"])].map(
			func(t: Image) -> Image: return t.get_region(t.get_used_rect()))
	var w: int = maxi(rows[0].get_width(), rows[1].get_width())
	var img := Image.create_empty(w, rows[0].get_height() + 2 + rows[1].get_height(), false, Image.FORMAT_RGBA8)
	PixelArt.put(img, rows[0], Vector2i((w - rows[0].get_width()) / 2, 0))
	PixelArt.put(img, rows[1], Vector2i((w - rows[1].get_width()) / 2, rows[0].get_height() + 2))
	return img


## 폭 width칸에 들어가는 이름 줄들: 굵은 글자로 안 들어가면 줄을 나누고, 낱말 하나가 넘치면 작은 글자로 바꾼다.
## 결과: [[글꼴, 글], ...]
static func fit_lines(s: String, width: int, key := "b11") -> Array:
	var out := []
	for l in PixelArt.wrap_lines(key, s, width):
		if PixelArt.ink_width(key, l) > width and key == "b11":
			return fit_lines(s, width, "g9")
		out.append([key, l])
	return out


const PRINT_PHOTO := 80      # 인화지의 사진 한 변 (UI 칸, 폰 320화소)
const PRINT_EDGE := 5
const PRINT_LINE := 13

## 인화지: 흰 테두리 안의 사진 자리(뚫림), 작은 줄(새로 찾았다! 등), 이름, 모습 이름, 별 자리.
## 결과: img, photo(사진 자리), stars([별 자리 셋]), stamp(도장 자리의 오른쪽 아래)
static func print_card(small: String, name: String, slot_name: String) -> Dictionary:
	var W := PRINT_PHOTO + 2 * PRINT_EDGE
	var lines := fit_lines(name, W - 10)
	var H := PRINT_EDGE + PRINT_PHOTO + 5 + (12 if small != "" else 0) + lines.size() * PRINT_LINE + 12 + 5 + 11 + 11 + 4
	var img := Image.create_empty(W + 2, H + 3, false, Image.FORMAT_RGBA8)
	img.fill_rect(Rect2i(2, 3, W, H), Color(PixelArt.COL["ink"], 0.28))
	img.fill_rect(Rect2i(0, 0, W, H), PixelArt.COL["crease"])
	img.fill_rect(Rect2i(1, 1, W - 2, H - 2), PixelArt.COL["paper"])
	var photo := Rect2i(PRINT_EDGE, PRINT_EDGE, PRINT_PHOTO, PRINT_PHOTO)
	img.fill_rect(photo.grow(1), PixelArt.COL["crease"])
	img.fill_rect(photo, Color(0, 0, 0, 0))
	var y := photo.end.y + 5
	if small != "":
		var s := PixelArt.text("g9" if PixelArt.ink_width("g9", small) <= W - 6 else "g7", small, PixelArt.COL["seal"])
		PixelArt.put_text(img, s, (W - int(s["w"])) / 2, y)
		y += 12
	for l: Array in lines:
		var t := PixelArt.text(l[0], l[1], PixelArt.COL["ink"])
		PixelArt.put_text(img, t, (W - int(t["w"])) / 2, y)
		y += PRINT_LINE
	var sn := PixelArt.text("g9", slot_name, PixelArt.COL["ink_soft"])
	if int(sn["w"]) > W - 6:
		sn = PixelArt.text("g7", slot_name, PixelArt.COL["ink_soft"])
	PixelArt.put_text(img, sn, (W - int(sn["w"])) / 2, y)
	y += 12 + 5
	var stars: Array[Rect2i] = []
	var caps := Shot.STARS.map(func(k: String) -> Dictionary: return PixelArt.text("g7", String(Texts.get_text("star_" + k)), PixelArt.COL["ink_soft"]))
	var first := int(caps[0]["w"])
	var last := int(caps[2]["w"])
	var mid := W / 2 if W / 2 + 27 + last / 2 <= W - 5 else W / 2 + (first - last) / 4   # 영어는 끝 낱말이 길어서, 양옆 여백이 같게 조금 당긴다
	for i in 3:
		var cx := mid + (i - 1) * 27
		var r := Rect2i(cx - 5, y, 11, 11)
		PixelArt.put(img, star(false), r.position)
		PixelArt.put_text(img, caps[i], cx - int(caps[i]["w"]) / 2, y + 13)
		stars.append(r)
	return {"img": img, "photo": photo, "stars": stars, "stamp": Vector2i(W + 3, photo.end.y - 1), "size": Vector2i(W, H)}
