extends Control
## 뷰파인더: 네 귀퉁이 괄호(디자인 시안과 같은 모양). 선 굵기와 팔 길이는 배경 칸 기준이다.
## 새를 넣고 있으면 초점이 맞아 가며 팔이 길어지고, 맞으면 빨강으로 바뀌며 한 칸 조여든다(색과 모양을 함께 바꾼다).
## 선은 배경 칸으로 두 줄이다: 바깥은 color, 안쪽은 그 반대로 밝거나 어두운 줄. 나무줄기 앞에서도 하늘 앞에서도 하나는 보인다.
## 괄호 아래의 작은 별 셋은 지금 누르면 받을 별이다: 또렷하게, 크게, 가운데. 아래에 자리가 없으면 괄호 위에 둔다.

var cell_px := 5.0
var ui_px := 4                          # UI 칸 (화면 화소)
var color := PixelArt.line_color(0.0)   # 어두울 때는 밝은 색 (capture_ui.set_line)
var light := 0.0
var focus := 0.0                        # 초점이 맞아 가는 정도 (0~1, 1 = 맞았다)
var stars: Array = []                   # 지금 누르면 받을 별 [또렷, 크게, 가운데] (참/거짓). 새가 없으면 빈 배열
var above := false                      # 별을 괄호 위에 둔다: 아래는 셔터에 가린다 (capture_ui._place_finder)
var pulse := 0.0                        # 초점이 막 맞았을 때 조여드는 움직임 (1 → 0)
var _star := {}


func set_state(f: float, s: Array) -> void:
	if f >= 1.0 and focus < 1.0:
		pulse = 1.0
	if is_equal_approx(f, focus) and s == stars:
		return
	focus = f
	stars = s
	queue_redraw()


func _process(delta: float) -> void:
	if pulse > 0.0:
		pulse = maxf(0.0, pulse - delta / 0.16)
		queue_redraw()


func _draw() -> void:
	var t := maxf(2.0, roundf(cell_px))        # 선 굵기 = 배경 1칸
	var arm := roundf(cell_px * (7.0 + 3.0 * focus))   # 팔 길이 = 배경 7칸, 초점이 맞으면 10칸
	arm = minf(arm, size.x * 0.36)
	var c := PixelArt.ring_color(light) if focus >= 1.0 else color
	var g := roundf(cell_px * (-1.0 + 3.0 * pulse)) if focus >= 1.0 else 0.0   # 바깥으로 벌어졌다가 한 칸 안으로 조인다
	var edge := PixelArt.edge_color(light)
	var a := Vector2(-g, -g)
	var b := size + Vector2(g, g)
	for x in 2:
		for y in 2:
			var corner := Vector2(a.x if x == 0 else b.x, a.y if y == 0 else b.y)
			var sx := 1.0 if x == 0 else -1.0
			var sy := 1.0 if y == 0 else -1.0
			var way := Vector2(sx, sy)
			draw_rect(Rect2(corner + way * t, way * Vector2(arm - t, t)).abs(), edge)
			draw_rect(Rect2(corner + way * t, way * Vector2(t, arm - t)).abs(), edge)
			draw_rect(Rect2(corner, way * Vector2(arm, t)).abs(), c)
			draw_rect(Rect2(corner, way * Vector2(t, arm)).abs(), c)
	if stars.is_empty():
		return
	var r := stars_rect()
	draw_rect(r, Color(PixelArt.COL["tag"], 0.82))
	for i in 3:
		draw_texture_rect(_tex(stars[i]), Rect2(r.position + Vector2(3 + i * 9, 2) * ui_px, Vector2(7, 7) * ui_px), false)


## 별 셋의 바탕 (괄호 그림 안의 자리). 괄호가 화면 옆에 걸쳐도 별은 다 보인다.
func stars_rect() -> Rect2:
	var u := float(ui_px)
	var x := clampf((size.x - 25.0 * u) * 0.5, 4.0 * u - position.x, get_viewport_rect().size.x - position.x - 28.0 * u)
	return Rect2(roundf(x) - 3.0 * u, -14.0 * u if above else size.y + u, 30.0 * u, 11.0 * u)


func _tex(on: bool) -> Texture2D:
	if not _star.has(on):
		_star[on] = PixelArt.texture(FieldArt.star(on, true))
	return _star[on]
