class_name AdBand
extends Control
## 도감의 광고 띠와 단서 쪽 광고 단추의 그림 (디자인 원본 1227 광고·아이폰).
## 띠: 광고 바로 위에 가방 천 색 열두 줄을 두고, 같은 색을 광고 뒤와 화면 맨 아래까지 깐다. 광고는 폰이 이 위에 따로 얹는다(Ads).
##   도감의 종이색과 달라서 광고가 도감에 이어져 보이지 않는다. 눌러도 아무 일이 없고, 닿은 손가락이 뒤의 도감으로 가지 않는다.
##   적을 수 있는 말은 '광고'와 'Advertisements'뿐이고 화살표나 그림도 두지 않는다(support.google.com/admob/answer/48182).

const ROWS := 12                   # 광고 바로 위까지의 줄 (칸, 폰에서 18dp). 누를 수 있는 것과 광고를 떼어 놓기도 한다
const LOW_DP := 16.0               # 홈 막대가 없어도 광고 아래를 이만큼 비운다: 홈 손짓 자리와 둥근 모서리
const ROOM_DP := 400.0             # 창이 이보다 낮으면 띠를 두지 않는다 (화면 나누기)
const CLOTH := Color("bfb18b")
const EDGE: Array[Color] = [Color("a89a72"), Color("d3c7a3")]   # 띠의 맨 위 두 줄
const NAME_INK := Color("4a3c2c")
const SEAM := Color("e5dabb")      # 바느질 줄: 두 칸 긋고 두 칸 띄운다

var strip: TextureRect
var fill: ColorRect


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	fill = ColorRect.new()
	fill.color = CLOTH
	fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fill)
	strip = TextureRect.new()
	strip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	strip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	strip.stretch_mode = TextureRect.STRETCH_SCALE
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(strip)
	visible = false


## 높이가 ad_h화소인 광고의 위끝 (화소). home: 홈 막대 자리 (화소).
static func ad_top(view: Vector2, ad_h: float, home: float, density: float) -> float:
	return view.y - maxf(home, ceilf(LOW_DP * density)) - ad_h


## 위끝이 ad_y인 광고 위에 놓을 띠의 위끝 (화소). UI 칸에 맞춘다.
static func strip_top(ad_y: float, u: int) -> float:
	return floorf(ad_y / u - ROWS) * u


## 띠를 top화소부터 화면 맨 아래까지 놓는다.
func lay(view: Vector2, u: int, top: float) -> void:
	position = Vector2(0.0, top)
	size = view - position
	var img := strip_image(ceili(view.x / u))
	strip.texture = PixelArt.texture(img)
	strip.size = Vector2(img.get_size()) * u


## 광고 위의 띠. W: 화면 폭 (칸)
static func strip_image(W: int) -> Image:
	var img := Image.create_empty(W, ROWS, false, Image.FORMAT_RGBA8)
	img.fill(CLOTH)
	for i in EDGE.size():
		img.fill_rect(Rect2i(0, i, W, 1), EDGE[i])
	var M := PixelArt.pages(W)[0].x
	var t := PixelArt.text("g7", Texts.get_text("ad_band"), NAME_INK)
	PixelArt.put_text(img, t, M, 3)
	for x in range(M - 6, -2, -4):   # 바느질 줄: 화면 폭 끝까지, 이름 둘레만 비운다
		img.fill_rect(Rect2i(x, 6, 2, 1), SEAM)
	for x in range(M + int(t["w"]) + 4, W, 4):
		img.fill_rect(Rect2i(x, 6, 2, 1), SEAM)
	return img


# ---- 단서 쪽의 광고 단추 ----

## '광고 보고 새의 색 미리 보기'. 그림 옆에 글을 두고, width칸에 안 들어가면 두 줄로 쓴다. 그래도 안 들어가면 null.
## failed: 광고를 못 띄웠다. 글을 바꾸고 못 누르는 모양으로 둔다. 결과의 맨 아랫줄은 그림자다.
static func button(width: int, failed := false) -> Image:
	var mark: Image = null if failed else FieldArt.file("ad_play")
	var left := 0 if failed else mark.get_width() + 6
	var ink: Color = PixelArt.COL["ink_soft" if failed else "ink"]
	for key: String in (["ad_failed"] if failed else ["ad_watch", "ad_watch_two"]):
		var lines := Array(String(Texts.get_text(key)).split("\n")).map(func(l: String) -> Dictionary: return PixelArt.text("g9", l, ink))
		var w := 0
		for t: Dictionary in lines:
			w = maxi(w, int(t["w"]))
		if left + w + 12 > width:
			continue
		var text_h := lines.size() * 12 - 3
		var r := Rect2i(0, 0, left + w + 10, maxi(24, text_h + 9))
		var img := Image.create_empty(r.size.x, r.size.y + 1, false, Image.FORMAT_RGBA8)
		if failed:
			img.fill_rect(r, PixelArt.COL["rule"])
			img.fill_rect(r.grow(-1), PixelArt.COL["paper_lo"])
		else:
			PixelArt.tag_frame(img, r)
			img.fill_rect(Rect2i(1, r.size.y, r.size.x - 2, 1), Color(PixelArt.COL["ink"], FieldArt.SHADE))
			PixelArt.put(img, mark, Vector2i(5, (r.size.y - mark.get_height()) / 2))
		for i in lines.size():
			PixelArt.put_text(img, lines[i], 5 + left, (r.size.y - text_h) / 2 + i * 12)
		return img
	return null
