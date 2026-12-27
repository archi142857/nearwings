class_name Unveil
extends TextureRect
## 단서 쪽의 그림자가 제 색으로 드러나는 움직임: 새의 몸 가운데에서 밝은 고리가 퍼지고, 고리가 지나간 칸이 제 색이 된다.
## 앱을 켤 때 까치가 원으로 드러나는 것과 같은 방식이다. 새 그림 한 칸씩 바뀐다 (디자인 원본 1227 광고·아이폰).

signal finished

const WAIT := 0.4          # 광고가 닫힌 뒤 기다리는 시간
const SEC := 0.5
const RING := 1.5          # 고리의 두께 (새 칸)
const RING_COLOR := Color("fffdf6")
const STEP := 0.034        # 한 장면에 이만큼만 나아간다 (초): 광고를 닫고 돌아온 첫 장면은 몇 초가 지난 것으로 온다

var t := 0.0
var far := 0.0             # 가운데에서 가장 먼 칸까지 (새 칸)
var spots: Array[Vector3i] = []   # 그림의 칸들, 가까운 것부터 (거리의 1000배, x, y)
var lit := 0               # 고리가 닿은 칸의 수와, 지나간 칸의 수
var passed := 0
var colours: Image
var now: Image


## 그림자(shade) 위에서 tex가 드러나기 시작한다. 자리와 크기는 부른 쪽이 정한다.
func begin(tex: Texture2D, shade: Color) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	colours = SpeciesDB.picture(tex).duplicate()
	colours.convert(Image.FORMAT_RGBA8)
	now = Image.create_empty(colours.get_width(), colours.get_height(), false, Image.FORMAT_RGBA8)
	var mid := SpeciesDB.used_rect(tex).get_center()
	for y in colours.get_height():
		for x in colours.get_width():
			if colours.get_pixel(x, y).a > 0.0:
				now.set_pixel(x, y, shade)
				spots.append(Vector3i(roundi((Vector2(x + 0.5, y + 0.5) - mid).length() * 1000.0), x, y))
	spots.sort()
	far = spots[-1].x / 1000.0 if not spots.is_empty() else 0.0
	texture = ImageTexture.create_from_image(now)


func _process(delta: float) -> void:
	t += minf(delta, STEP)
	if t <= WAIT:
		return
	var r := (t - WAIT) / SEC * (far + RING) * 1000.0
	while lit < spots.size() and spots[lit].x <= r:
		now.set_pixel(spots[lit].y, spots[lit].z, RING_COLOR)
		lit += 1
	while passed < lit and spots[passed].x <= r - RING * 1000.0:
		var s := spots[passed]
		now.set_pixel(s.y, s.z, colours.get_pixel(s.y, s.z))
		passed += 1
	(texture as ImageTexture).update(now)
	if t >= WAIT + SEC:
		set_process(false)
		finished.emit()
