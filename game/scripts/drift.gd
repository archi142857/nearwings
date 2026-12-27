class_name Drift
extends Node2D
## 공원에 흩날리는 것: 봄 벚꽃 잎, 늦봄 솜털, 가을 낙엽, 겨울 눈 (Seasons.drift). 배경 한 칸짜리 조각 몇십 개를 그린다.
## 장면 좌표(배경 칸)에 있어서 쌍안경으로 보면 함께 커지고, 사진에도 찍힌다(specks).

const KINDS := {   # 조각 수(배경 1000칸 넓이마다 0.35개 기준의 배율), 떨어지는 빠르기, 옆으로 흔들리는 폭과 빠르기, 바람, 색
	"petal": {"n": 0.7, "fall": [7.0, 12.0], "sway": 5.0, "hz": 0.35, "wind": 6.0, "colors": ["fbe3e6", "f6d0d6", "fdf1f0"]},
	"fluff": {"n": 0.35, "fall": [2.0, 4.0], "sway": 7.0, "hz": 0.2, "wind": 5.0, "colors": ["fbfaf3", "f3f0e4"]},
	"leaf": {"n": 0.35, "fall": [9.0, 15.0], "sway": 7.0, "hz": 0.45, "wind": 5.0, "colors": ["d9a45c", "c98350", "e3c06e"]},
	"snow": {"n": 1.25, "fall": [10.0, 18.0], "sway": 3.0, "hz": 0.3, "wind": 3.0, "colors": ["ffffff", "f4f7fa"]},
}

const BESIDE := 10.0   # 양옆으로 이만큼 넓게 뿌린다 (칸)

var wanted := ""       # 지금 날씨 (Seasons.drift). 그쳤으면 ""
var kind := ""         # 그리고 있는 것. 그친 뒤에도 내리던 것이 다 땅에 닿을 때까지 남는다
var area := Rect2()
var bits: Array[Dictionary] = []
var clock := 0.0


## 앱을 켤 때나 화면이 바뀔 때는 벌써 내리던 것처럼 온 화면에 뿌린다. 보는 동안 날씨가 바뀌면 위에서부터 내려오기 시작하고, 그치면 내리던
## 것만 마저 떨어진다.
func set_kind(k: String, view: Rect2) -> void:
	var moved := view.grow(4.0) != area
	if k == wanted and not moved:
		return   # 달력은 30초마다 다시 본다: 그때마다 새로 뿌리면 내리던 눈이 한꺼번에 튄다
	wanted = k
	area = view.grow(4.0)
	if k == "" and not moved:
		return
	kind = k
	bits.clear()
	if KINDS.has(k):
		var d: Dictionary = KINDS[k]
		var from := area.position.y - (0.0 if moved else area.size.y)
		for i in int(area.get_area() / 1000.0 * 0.35 * float(d["n"])):
			var b := _new_bit(d)
			b["y"] = randf_range(from, from + area.size.y)
			bits.append(b)
	set_process(not bits.is_empty())
	queue_redraw()


func _new_bit(d: Dictionary) -> Dictionary:
	return {"x": randf_range(area.position.x - BESIDE, area.end.x + BESIDE), "y": area.position.y - randf() * 12.0,
			"fall": randf_range(d["fall"][0], d["fall"][1]), "phase": randf() * TAU, "hz": float(d["hz"]) * randf_range(0.7, 1.3),
			"color": Color(d["colors"][randi() % d["colors"].size()]), "near": randf() < 0.35}


func _process(delta: float) -> void:
	clock += delta
	var d: Dictionary = KINDS[kind]
	for i in bits.size():
		var b := bits[i]
		b["y"] += float(b["fall"]) * (1.35 if b["near"] else 1.0) * delta
		b["x"] += float(d["wind"]) * delta
		if b["x"] > area.end.x + BESIDE:   # 바람에 밀려 나간 것은 반대쪽에서 들어온다. 위에서만 새로 내리면 바람이 불어오는 쪽 아래가 빈다
			b["x"] -= area.size.x + 2.0 * BESIDE
		if b["y"] > area.end.y and wanted == kind:
			bits[i] = _new_bit(d)
	if wanted != kind:   # 그쳤다
		bits = bits.filter(func(b: Dictionary) -> bool: return b["y"] <= area.end.y)
		if bits.is_empty():
			kind = ""
			set_process(false)
	queue_redraw()


func _rect_of(b: Dictionary) -> Rect2:
	var d: Dictionary = KINDS[kind]
	var x: float = b["x"] + sin(clock * TAU * float(b["hz"]) + float(b["phase"])) * float(d["sway"])
	var turn := sin(clock * TAU * float(b["hz"]) * 2.0 + float(b["phase"])) > 0.2
	var size := Vector2(1.0, 1.0)
	if b["near"] and kind != "snow":
		size = Vector2(2.0, 1.0) if turn else Vector2(1.0, 2.0)
	elif b["near"]:
		size = Vector2(1.6, 1.6)
	return Rect2(Vector2(snappedf(x, 0.2), snappedf(b["y"], 0.2)), size)


func _draw() -> void:
	for b in bits:
		draw_rect(_rect_of(b), b["color"])


## 사진에 찍힐 조각들 (PhotoStore.compose). tint: 시간대 빛깔
func specks(frame: Rect2, tint: Color) -> Array:
	var out := []
	for b in bits:
		var r := _rect_of(b)
		if frame.intersects(r):
			out.append({"rect": r, "color": (b["color"] as Color) * tint})
	return out
