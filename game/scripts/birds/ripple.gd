class_name Ripple
extends Node2D
## 잠수한 새가 들어간 자리에서 번지는 물결 (Bird._go_under). position은 새가 떠 있던 물낯의 점이고 단위는 배경 칸이다.
## 둥근 물결이 차례로 넓어지며 옅어진다. 비스듬히 내려다본 물이라 납작하다.

const RINGS := 3
const GAP_SEC := 0.2            # 물결과 물결 사이
const RING_SEC := 0.85          # 물결 하나가 번지다 사라질 때까지
const FROM := 0.14              # 처음과 끝의 반지름 (새의 너비에 견준 값)
const TO := 0.56
const FLAT := 0.2               # 세로 ÷ 가로
const FOAM := Color(1.0, 1.0, 1.0, 0.75)
const SHADE := Color(0.13, 0.27, 0.4, 0.3)

var cell := 0.8                 # 새 한 칸 = 배경 몇 칸
var wide := 40.0                # 새의 너비 (새 칸)
var t := 0.0


## 물결이 다 사라질 때까지.
static func sec() -> float:
	return GAP_SEC * (RINGS - 1) + RING_SEC


func _process(delta: float) -> void:
	t += delta
	if t >= sec():
		queue_free()
	queue_redraw()


func _draw() -> void:
	for i in RINGS:
		var x := (t - i * GAP_SEC) / RING_SEC
		if x > 0.0 and x < 1.0:
			_ring(wide * lerpf(FROM, TO, sqrt(x)), 1.0 - x)


## 반지름 rx(새 칸)의 납작한 고리를 가로줄로 그린다. 가까운 아래쪽이 더 밝고, 밝은 물에서도 보이게 그 밑에 그늘이 한 줄 진다.
func _ring(rx: float, strength: float) -> void:
	var ry := maxi(1, roundi(rx * FLAT))
	for k in ry + 1:
		var out := roundf(rx * sqrt(1.0 - pow(float(k) / (ry + 1), 2.0)))        # 이 줄에서 고리의 바깥과 안
		var into := minf(out - 1.0, roundf(rx * sqrt(1.0 - pow(float(k + 1) / (ry + 1), 2.0))))
		if k == ry:
			into = 0.0
		_line(out, into, k + 1, Color(SHADE, SHADE.a * strength))
		_line(out, into, k, Color(FOAM, FOAM.a * strength))
		if k > 0:
			_line(out, into, -k, Color(FOAM, FOAM.a * strength * 0.6))


## 가운데에서 왼쪽과 오른쪽으로 into칸부터 out칸까지, 아래로 row칸 되는 줄. into가 0이면 한 줄로 이어진다.
func _line(out: float, into: float, row: int, c: Color) -> void:
	if into <= 0.0:
		draw_rect(Rect2(-out * cell, row * cell, out * 2.0 * cell, cell), c)
		return
	for x: float in [-out, into]:
		draw_rect(Rect2(x * cell, row * cell, (out - into) * cell, cell), c)
