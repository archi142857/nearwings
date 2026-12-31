class_name Glide
extends RefCounted
## 손가락을 떼고 나서 미끄러지는 움직임. 목록 넘기기(TouchScroll)와 쌍안경 시야(main)가 함께 쓴다.
## 빠르기는 1초에 e^-k배로 준다. 그래서 놓은 빠르기 ÷ k만큼 더 가고, 화면이 느려도 가는 거리는 같다.
## 상태가 없는 함수만 둔다 (단위 시험 대상).

const SPAN_MS := 90.0   # 놓을 때의 빠르기를 재는 마지막 동안
const STILL := 3        # 손가락이 움직이지 않은 채 장면을 이만큼 그렸으면 멈춘 것이다


## 손가락이 지나온 자리들(닿은 뒤 지난 밀리초, x, y)에서 잰 마지막 빠르기 (화소/초). 멈췄다가 떼면 0이다.
## 화면이 느리면(frame_sec) 손가락 자리가 띄엄띄엄 온다. 그만큼 더 앞까지 보고, 적어도 바로 앞의 자리와는 견준다.
## still은 마지막 자리 뒤로 그린 장면 수다. 떼는 순간에만 화면이 막혔을 때, 벌써 멈춰 있던 손가락을 휙 민 것으로 치지 않게 한다.
static func speed(trail: Array[Vector3], now_ms: float, frame_sec := 0.0, still := 0) -> Vector2:
	var span := maxf(SPAN_MS, frame_sec * 2500.0)
	if trail.size() < 2 or now_ms - trail[-1].x > (SPAN_MS if still >= STILL else span):
		return Vector2.ZERO
	var i := trail.size() - 2
	while i > 0 and now_ms - trail[i - 1].x <= span:
		i -= 1
	var d := trail[-1] - trail[i]
	return Vector2(d.y, d.z) / maxf(d.x, 8.0) * 1000.0


## 빠르기 v가 t초 뒤에 얼마로 주는지.
static func slowed(v: float, t: float, k: float) -> float:
	return v * exp(-k * t)


## 빠르기 v로 시작해 t초 동안 가는 거리.
static func travel(v: float, t: float, k: float) -> float:
	return (v - slowed(v, t, k)) / k
