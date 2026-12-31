class_name Binoculars
extends RefCounted
## 쌍안경 0단계(결정 기록 2026-11-04, `02_MVP 범위.md` '가방 도구별 기능'): 화면이 쌍안경 시야(두 원이 겹친 테두리)로
## 바뀌고 장면을 2배로 키운다. 끌어서 시야를 옮기고, 새를 시야 가운데에 1초쯤 두면 이름표가 뜨며 처음 본 새면 도감에
## '관찰'이 찍힌다(0.1.7까지 '봄', 0.2.5까지 '동정'). 상태가 없는 함수만 둔다 (단위 시험 대상). 좌표는 배경 칸, 화면 값은 화면 화소.
##
## 겨눈 곳(aim)은 늘 화면 가운데이고 고리도 거기 있다. 끌면 풍경이 손가락을 따라온다(결정 기록 2026-12-26). 휙 밀고 놓으면
## 조금 더 미끄러진다. 새가 앉는 가장자리까지 겨눌 수 있어서 그때는 장면 밖도 보인다: 배경 그림이 없는 위와 옆은 시야 테두리와
## 같은 색으로 어둡고, 아래는 발밑 바닥이 이어진다 (디자인 원본 1227 점검 고침, 셰이더의 world).

const ZOOM := 2.0             # 들었을 때의 배율 (정수배라 칸이 깨끗하다)
const ZOOMS := [2.0, 3.0, 4.0]   # 고를 수 있는 배율. 손가락을 벌리는 동안만 사이 값을 지난다
const NUDGE := 1.12           # 두 손가락 사이가 이만큼(배) 벌어지거나 좁아지면 한 단 간다. 이보다 작은 떨림에는 그대로다
const ZOOM_RATE := 10.0       # 설 배율로 가는 빠르기 (배/초)
const HOLD_SEC := 1.0         # 겨눈 곳에 이만큼 두면 알아본다
const EDGE := 10.0            # 맨눈 장면의 가장자리에서 이만큼(배경 칸) 안쪽까지 겨눈다: 고리가 어두운 단에 걸리지 않는다
const SLOW := 5.0             # 놓은 뒤 느려지는 정도 (Glide의 k): 놓은 빠르기의 0.2초만큼 더 간다. 새를 지나치지 않게 목록보다 짧다
const GO_DP := 160.0          # 이보다 느리게 놓으면 그 자리에 선다 (dp/초)
const REST := 6.0             # 미끄러지다가 이보다 느려지면 선다 (배경 칸/초, 폰에서 한 프레임에 1화소)
const CENTER_MARGIN := 2.0    # 새 그림 둘레로 이만큼(배경 칸) 넉넉하게 '겨눈 곳에 있다'고 본다
const RING_CELLS := 7.0       # 겨눈 곳 고리 반지름 (배경 칸)
const RADIUS_SHARE := 0.44    # 시야 원 반지름 = 화면 높이 × 이 값 (세로로 긴 화면은 좌우가 잘린다)
const GAP_SHARE := 0.56       # 두 원 가운데 사이의 반 = 반지름 × 이 값
const RAISE_SEC := 0.2        # 쌍안경을 들고 내리는 시간
const SWITCH_SEC := 0.1       # 들기·내리기 가운데: 이때 2배와 맨눈이 바뀐다(가운데 그대로)
const RAISE_FROM := 1.6       # 들기: 테두리가 원 크기 1.6배에서 1배로 닫힌다
const LOWER_MID := 1.3        # 내리기: 1배 → 1.3배(맨눈으로 바뀜) → 1.6배
const RING_DRAIN_SEC := 0.15  # 다 차기 전에 새가 벗어나면 고리가 이만큼 동안 빠진다
const RING_RESUME_SEC := 0.25 # 그 안에 돌아오면 이어서 찬다


## 겨눌 수 있는 곳으로 맞춘다. view: 맨눈으로 보이는 장면 (배경 칸).
static func clamp_aim(a: Vector2, view: Rect2) -> Vector2:
	var v := view.grow(-EDGE)
	return a.clamp(v.position, v.end)


## 손가락을 rel(화면 화소)만큼 끌었을 때의 새 겨눈 곳: 풍경이 손가락을 따라오므로 겨눈 곳은 반대쪽으로 간다.
## zoom_px: 쌍안경 시야에서 배경 한 칸이 화면 몇 화소인지.
static func look(a: Vector2, rel: Vector2, zoom_px: float, view: Rect2) -> Vector2:
	return clamp_aim(a - rel / maxf(zoom_px, 0.001), view)


## 겨눈 곳에 있는 새: 그림(둘레 margin칸 넉넉하게)이 겨눈 점을 덮는 새 가운데, 그림 가운데가 가장 가까운 것.
## rects: 새 그림 사각형들 (배경 칸). 없으면 -1.
static func pick_centered(aim: Vector2, rects: Array, margin := CENTER_MARGIN) -> int:
	var best := -1
	var best_d := INF
	for i in rects.size():
		var r: Rect2 = rects[i]
		if not covers(aim, r, margin):
			continue
		var d := r.get_center().distance_squared_to(aim)
		if d < best_d:
			best_d = d
			best = i
	return best


## 새 그림 r(둘레 margin칸 넉넉하게)이 겨눈 점을 덮는지.
static func covers(aim: Vector2, r: Rect2, margin := CENTER_MARGIN) -> bool:
	return r.size.x > 0.0 and r.grow(margin).has_point(aim)


## 화면에 그릴 두 원: {"left": 왼쪽 원 가운데, "right": 오른쪽 원 가운데, "radius": 반지름} (화면 화소).
## 화면 가운데를 두고 좌우 대칭이다. 세로로 긴 폰에서는 두 원이 화면보다 넓어 좌우가 잘리고 위아래 가운데가 오목하다.
static func circles(view_px: Vector2) -> Dictionary:
	var r := RADIUS_SHARE * view_px.y
	var gap := GAP_SHARE * r
	var c := view_px * 0.5
	return {"left": c - Vector2(gap, 0.0), "right": c + Vector2(gap, 0.0), "radius": r}


## 화면 점 p가 시야 안인지 (두 원 가운데 하나라도 안이면).
static func in_view(p: Vector2, view_px: Vector2) -> bool:
	var cc := circles(view_px)
	var r: float = cc["radius"]
	return p.distance_to(cc["left"]) <= r or p.distance_to(cc["right"]) <= r


## 손을 뗐을 때 설 배율. from: 벌리기 시작했을 때의 배율. 조금만 벌려도 그쪽으로 한 단 간다.
static func settle(z: float, from: float) -> float:
	if z >= from:
		var up: float = ZOOMS[0]
		for i in range(1, ZOOMS.size()):
			if z >= ZOOMS[i - 1] * NUDGE:
				up = ZOOMS[i]
		return up
	var down: float = ZOOMS[-1]
	for i in range(ZOOMS.size() - 2, -1, -1):
		if z <= ZOOMS[i + 1] / NUDGE:
			down = ZOOMS[i]
	return down


## 단추를 눌렀을 때: 다음 배율, 끝이면 처음으로.
static func next_zoom(z: float) -> float:
	for v: float in ZOOMS:
		if v > z + 0.01:
			return v
	return ZOOMS[0]


## 장면 점 at 이 화면 점 p 에 머물게 하는 겨눈 곳. zoom_px: 배경 한 칸이 화면 몇 화소인지.
static func aim_for(at: Vector2, p: Vector2, view_px: Vector2, zoom_px: float, view: Rect2) -> Vector2:
	return clamp_aim(at - (p - view_px * 0.5) / maxf(zoom_px, 0.001), view)


static func ease_out_cubic(x: float) -> float:
	var v := 1.0 - clampf(x, 0.0, 1.0)
	return 1.0 - v * v * v


## 들기(raising)·내리기를 시작하고 t초 지났을 때 (배치값 '움직임_s'):
##   scale: 테두리 원 크기 배율, alpha: 어둠 알파, zoom: 장면 배율(1 또는 2), blur: 초점 흐림(가방 흐림과 같은 것, 0~1).
## 들기: 0~0.10 맨눈 화면에 테두리가 닫힌다(1.6배 → 1배, 알파 0 → 1, ease-out cubic). 0.10에 2배로 바뀌고 0.10~0.20 초점이 맞는다.
## 내리기: 0~0.10 테두리가 열린다(1배 → 1.3배, 알파 1 → 0.5). 0.10에 맨눈으로. 0.10~0.20 1.3 → 1.6배, 알파 0.5 → 0.
static func raise_state(t: float, raising: bool, zoom := ZOOM) -> Dictionary:
	var second := clampf((t - SWITCH_SEC) / (RAISE_SEC - SWITCH_SEC), 0.0, 1.0)
	if raising:
		if t < SWITCH_SEC:
			var u := ease_out_cubic(t / SWITCH_SEC)
			return {"scale": lerpf(RAISE_FROM, 1.0, u), "alpha": u, "zoom": 1.0, "blur": 0.0}
		return {"scale": 1.0, "alpha": 1.0, "zoom": zoom, "blur": 1.0 - ease_out_cubic(second)}
	if t < SWITCH_SEC:
		var w := clampf(t / SWITCH_SEC, 0.0, 1.0)
		return {"scale": lerpf(1.0, LOWER_MID, w), "alpha": lerpf(1.0, 0.5, w), "zoom": zoom, "blur": 0.0}
	return {"scale": lerpf(LOWER_MID, RAISE_FROM, second), "alpha": lerpf(0.5, 0.0, second), "zoom": 1.0, "blur": 0.0}
