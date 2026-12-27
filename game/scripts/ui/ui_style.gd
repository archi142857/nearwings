class_name UiStyle
extends RefCounted
## 화면 요소의 공통 모양: 색, 글꼴, 상자, 테마. 크기는 dp로 받아 화소로 바꾼다(1dp = density 화소).
## 색은 배경의 베이지 단계에서 가져왔다(디자인 캔버스 Pg_Tint, 시안의 뷰파인더·셔터).
## 글꼴은 임시로 갈무리11(OFL 1.1, KS X 1001 한글만 남긴 부분 글꼴)을 쓴다.

const INK := Color("2e2922")
const PAPER := Color("f6f1e6")
const SAND := Color("e8dfcc")
const LINE := Color("c9b896")
const BEIGE := [Color("f6f0e3"), Color("efe6d2"), Color("e2d5ba"), Color("d2c19f"), Color("bca985"), Color("a08d6c"), Color("6f6250")]
const FONT_PATH := "res://assets/fonts/Galmuri11-ksx1001.ttf"
const SLIP_DP := 10.0   # 손가락이 이만큼 넘게 미끄러지면 누른 것이 아니라 끈 것이다. 목록도 이만큼 끌면 넘어가기 시작한다
const TOUCH_DP := 48.0  # 누르는 자리의 가장 작은 크기 (안드로이드 권장). 보이는 것이 이보다 작아도 이만큼은 받는다
const SIDE_DP := 40.0   # 화면 양옆 이 안에서 옆으로 미는 것은 안드로이드의 '뒤로' 손짓이다 (기본 30dp, 폰 설정에 따라 40dp까지)

static var desk_insets := Vector4.ZERO   # 데스크톱에서 흉내 낼 노치와 홈 막대 (App --safe)


static func dp(v: float, density: float) -> int:
	return maxi(1, int(round(v * density)))


## 화면의 가로 자리 x(화소)가 '뒤로' 손짓이 시작되는 양옆 자리인지. 옆으로 끄는 것을 받는 화면은 여기서 시작한 것을 뺀다:
## 전체 화면에서 숨은 상단바를 불러내는 첫 번째 손짓은 취소되지 않고 앱에도 그대로 온다(canceled는 두 번째부터).
static func at_side(x: float, width: float, density: float) -> bool:
	return minf(x, width - x) < dp(SIDE_DP, density)


## p에서 누른 것의 번호, 없으면 -1. rects는 보이는 자리들이고 cell은 그 자리의 한 칸이 몇 화소인지.
## 보이는 자리가 TOUCH_DP보다 작으면 둘레까지 친다. 둘에 걸치면 가까운 쪽이다. 빈 사각형은 건너뛴다.
static func touched(rects: Array, p: Vector2, cell: float, density: float) -> int:
	var best := -1
	var best_d := INF
	for i in rects.size():
		var r := Rect2(rects[i])
		var more := (Vector2.ONE * TOUCH_DP * density / cell - r.size).max(Vector2.ZERO) * 0.5
		var d := p.distance_to(p.clamp(r.position, r.end))
		if r.has_area() and d < best_d and r.grow_individual(more.x, more.y, more.x, more.y).has_point(p):
			best = i
			best_d = d
	return best


static func box(color: Color, radius: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	return sb


static func label(text: String, size_px := 0, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	if size_px > 0:
		l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	return l


static func theme(density: float) -> Theme:
	var th := Theme.new()
	th.default_font = load(FONT_PATH)
	th.default_font_size = dp(13, density)
	th.set_color("font_color", "Label", INK)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
		th.set_color(c, "Button", INK)
	var r := dp(10, density)
	var p := dp(8, density)
	th.set_stylebox("normal", "Button", box(SAND, r, p))
	th.set_stylebox("hover", "Button", box(Color("efe6d2"), r, p))
	th.set_stylebox("pressed", "Button", box(LINE, r, p))
	th.set_stylebox("hover_pressed", "Button", box(LINE, r, p))
	th.set_stylebox("disabled", "Button", box(Color(SAND, 0.6), r, p))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	# 밀대: 굵은 줄과 손가락 크기의 손잡이
	var track := box(LINE, dp(4, density), 0)
	track.content_margin_top = dp(4, density)
	track.content_margin_bottom = dp(4, density)
	th.set_stylebox("slider", "HSlider", track)
	th.set_stylebox("grabber_area", "HSlider", box(Color("8a7a5c"), dp(4, density), 0))
	th.set_stylebox("grabber_area_highlight", "HSlider", box(Color("8a7a5c"), dp(4, density), 0))
	var knob := knob_texture(dp(26, density))
	th.set_icon("grabber", "HSlider", knob)
	th.set_icon("grabber_highlight", "HSlider", knob)
	# 스크롤 막대는 얇게
	th.set_stylebox("scroll", "VScrollBar", box(Color(LINE, 0.4), dp(3, density), 0))
	th.set_stylebox("grabber", "VScrollBar", box(BEIGE[5], dp(3, density), 0))
	return th


static func knob_texture(d: int) -> ImageTexture:
	var img := Image.create_empty(d, d, false, Image.FORMAT_RGBA8)
	var r := d * 0.5
	for y in d:
		for x in d:
			var dist := Vector2(x + 0.5 - r, y + 0.5 - r).length()
			if dist <= r - 0.5:
				img.set_pixel(x, y, INK if dist > r - maxf(2.0, d * 0.12) else PAPER)
	return ImageTexture.create_from_image(img)


## 화면 가장자리에서 시스템 영역(노치, 제스처 막대)을 뺀 여백: x=왼쪽, y=위, z=오른쪽, w=아래.
static func insets() -> Vector4:
	if not OS.has_feature("mobile"):
		return desk_insets
	var safe := DisplayServer.get_display_safe_area()
	var screen := DisplayServer.screen_get_size()
	# 창 크기가 바뀌는 동안에는 둘 가운데 하나가 먼저 바뀌어 0보다 작게 나올 때가 있다
	return Vector4(safe.position.x, safe.position.y, screen.x - safe.end.x, screen.y - safe.end.y).max(Vector4.ZERO)


## 칸 느낌의 동그란 셔터 그림 (22×22칸): 바깥 테 가장 어두운 베이지, 안쪽 테, 가운데 밝은 베이지.
static func shutter_texture(pressed: bool) -> ImageTexture:
	var n := 22
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	var c := (n - 1) * 0.5
	for y in n:
		for x in n:
			var d := Vector2(x - c, y - c).length()
			if d <= c + 0.35:
				var col: Color = BEIGE[6]
				if d <= c - 0.9:
					col = BEIGE[5]
				if d <= c - 1.9:
					col = BEIGE[2] if pressed else BEIGE[0]
				img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)
