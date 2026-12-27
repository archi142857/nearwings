class_name PrintCard
extends Control
## 찍자마자 나오는 인화지: 뷰파인더에서 먼 쪽 위에서 미끄러져 들어와 진짜 찍힌 장면을 보여 주고, 받은 별이 하나씩 찍힌 뒤
## 아래(가방)로 내려가 사라진다. 다시 찍으면 바로 새 인화지로 바뀐다. 떠 있는 동안 누르면 그 사진이 도감에서 크게 펼쳐진다(main._open_print).

signal star_landed(n: int)     # n번째로 받은 별이 붙었다 (1부터)
signal stamped                 # '사진' 도장이 닿았다
signal finished

const IN_SEC := 0.18
const STAR_AT := 0.34          # 첫 별이 붙는 때
const STAR_GAP := 0.16
const STAMP_GAP := 0.14        # 마지막 별 뒤 도장까지
const STAY := 1.7              # 다 붙고 나서 머무는 시간
const OUT_SEC := 0.28
const TOP := 34                # 화면 위에서 (UI 칸)
const SIDE := 7

var u := 4
var info := {}
var got: Array[int] = []       # 받은 별의 번호 (0 또렷, 1 크게, 2 가운데)
var stay := STAY
var t := 0.0
var t0 := 0.0
var stamp_img: Image = null
var pic: TextureRect
var photo: TextureRect
var stars: Array[TextureRect] = []
var stamp: TextureRect
var home := Vector2.ZERO
var from_left := false
var landed := 0
var stamp_done := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	photo = _rect()
	photo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pic = _rect()
	for i in 3:
		stars.append(_rect())
	stamp = _rect()


func _rect() -> TextureRect:
	var r := TextureRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(r)
	return r


## shot: {"photo": Image, "small": 작은 줄, "name": 새 이름, "slot": 모습 이름, "stars": [참/거짓 셋], "stamp": 도장 그림 또는 null}
## view: 화면 크기(화소), left: 왼쪽에 둘지, top: 위 여백(화소)
func start(shot: Dictionary, cell: int, view: Vector2, left: bool, top: float, mat: Material, start_at: float) -> void:
	u = cell
	t = 0.0
	t0 = start_at
	stay = STAY
	from_left = left
	info = FieldArt.print_card(shot["small"], shot["name"], shot["slot"])
	pic.texture = PixelArt.texture(info["img"])
	pic.size = Vector2(info["img"].get_size()) * u
	var r: Rect2i = info["photo"]
	photo.material = mat
	photo.texture = PixelArt.texture(shot["photo"])
	photo.position = Vector2(r.position) * u
	photo.size = Vector2(r.size) * u
	got.clear()
	for i in 3:
		if shot["stars"][i]:
			got.append(i)
		stars[i].texture = PixelArt.texture(FieldArt.star(true))
		stars[i].visible = false
	stamp_img = shot["stamp"]
	stamp.visible = false
	if stamp_img != null:
		stamp.texture = PixelArt.texture(stamp_img)
	landed = 0
	stamp_done = false
	var w: float = info["size"].x * u
	home = Vector2(SIDE * u if left else view.x - w - SIDE * u, top + TOP * u)
	visible = true
	_layout()


## 마지막 별이 붙는 때 (찍고 나서부터, 초).
func last_star() -> float:
	return t0 + STAR_AT + STAR_GAP * maxi(0, got.size() - 1)


func all_landed() -> float:
	return last_star() + (STAMP_GAP if stamp_img != null else 0.0)


## 찍고 나서 적어도 sec초까지 떠 있게 한다 (누르면 크게 볼 수 있다는 안내를 읽고 바로 눌러 보게).
func stay_until(sec: float) -> void:
	stay = maxf(stay, sec - all_landed())


## 누를 수 있는지. 들어오는 동안에도 누를 수 있고, 내려가는 중에는 못 누른다.
func can_tap() -> bool:
	return not info.is_empty() and t >= t0 and t < all_landed() + stay


## 바로 치운다.
func dismiss() -> void:
	info = {}
	visible = false


func _process(delta: float) -> void:
	if info.is_empty():
		return
	t += delta
	while landed < got.size() and t >= t0 + STAR_AT + STAR_GAP * landed:
		landed += 1
		star_landed.emit(landed)
	if stamp_img != null and not stamp_done and t >= all_landed():
		stamp_done = true
		stamped.emit()
	if t >= all_landed() + stay + OUT_SEC:
		info = {}
		visible = false
		finished.emit()
		return
	_layout()


func _layout() -> void:
	var x := Binoculars.ease_out_cubic((t - t0) / IN_SEC)
	var w: float = info["size"].x * u
	var off := -(w + SIDE * u) if from_left else w + SIDE * u
	position = (home + Vector2(off * (1.0 - x), 0.0)).round()
	var out := clampf((t - all_landed() - stay) / OUT_SEC, 0.0, 1.0)
	position.y += round(out * out * 60.0) * u
	modulate.a = (0.0 if t < t0 else 1.0) * (1.0 - out)
	for i in got.size():
		var s := stars[got[i]]
		var lt := t - (t0 + STAR_AT + STAR_GAP * i)
		s.visible = lt >= -0.07
		var k := 2.0 if lt < -0.03 else (1.5 if lt < 0.0 else 1.0)
		var r: Rect2i = info["stars"][got[i]]
		s.size = Vector2(r.size) * roundf(u * k)
		s.position = ((Vector2(r.position) + Vector2(r.size) * 0.5) * u - s.size * 0.5).round()
	if stamp_img != null:
		var lt := t - all_landed()
		stamp.visible = lt >= -0.1
		var k := 2.0 if lt < -0.05 else (1.5 if lt < 0.0 else 1.0)
		var sz := Vector2(stamp_img.get_size())
		var centre := (Vector2(info["stamp"]) - sz * 0.5) * u
		stamp.size = sz * roundf(u * k)
		stamp.position = (centre - stamp.size * 0.5).round()
