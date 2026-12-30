class_name HereList
extends Node2D
## 가방을 열면 윗땅에 놓여 있는 '지금 오는 새' 종이 (그림은 HereSheet). 땅에 놓인 것이라 땅과 함께 올라오고 내려간다.
## 아래끝을 가방 윗단 바로 위에 맞춘다: 시간대를 바꿔 종이의 길이가 달라져도 단추는 그 자리에 있다.
## 누르기는 main이 넘겨준다(_touch_down). 자리가 모자란 낮은 창에는 두지 않는다.

const GAP := 6               # 가방 윗단과 종이 사이 (칸)
const PLACE := "urban_river_park"

var main: Node
var u := 4
var pick := ""               # 고른 시간대. ""이면 지금이고, 가방을 닫으면 지금으로 돌아온다
var sheet := {}              # HereSheet.sheet 결과. 둘 자리가 없으면 {}
var drawn := []              # 지금 그림을 정한 것들
var shape := {}              # HereSheet.fit 결과와 그것을 정한 것들
var fitted := []
var pic: Sprite2D
var sunk: Sprite2D           # 누르고 있는 것이 한 칸 내려앉은 모양
var open_at := Vector2.ZERO  # 가방이 다 열렸을 때의 자리 (화면 화소)
var ready_for := 0           # 그림을 다 읽어 둔 달
var readied := 0             # 이번 달 것으로 읽어 둔 그림의 수


func setup(main_node: Node) -> void:
	main = main_node
	pic = _sprite()
	sunk = _sprite()
	pick = String(App.args.get("here", ""))   # 화면 캡처용: 그 시간대 단추를 누른 모습


func _sprite() -> Sprite2D:
	var s := Sprite2D.new()
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(s)
	return s


## 가방이 보이는 동안과, 손에 든 것 없이 공원을 보는 동안 살핀다. 미리 그려 두면 가방을 밀기 시작할 때 멈칫하지 않는다.
func _process(_delta: float) -> void:
	if main.bag.is_busy() or (main.plain_view() and _read_ahead()):
		refresh()


## 그림을 처음 읽는 일이 느려서(그래픽 메모리에서 도로 읽어 온다: FieldArt.file, SpeciesDB.picture) 한 프레임에 하나씩 읽어 둔다.
## 다 읽었으면 true. 달이 바뀌면 깃이 다른 그림을 쓰는 새가 있어서 다시 본다.
func _read_ahead() -> bool:
	if ready_for == main.month:
		return true
	var files := HereSheet.files(main.month)
	if readied < files.size():
		FieldArt.file(files[readied])
	else:
		SpeciesDB.used_rect(main.db.list[readied - files.size()]["tex"]["stand"])
	readied += 1
	if readied == files.size() + main.db.list.size():
		ready_for = main.month
		readied = 0
	return ready_for == main.month


## 보이는 시간대.
func shown() -> String:
	return TimeOfDay.phase(main.sky_hour) if pick == "" else pick


## 달라진 것이 있으면 다시 그린다.
func refresh() -> void:
	var now := TimeOfDay.phase(main.sky_hour)
	var c: Collection = main.collection
	var gear: Rect2 = main.settings_ui.gear_tag()
	var key := [main.month, main.sun, now, pick, Texts.current(), main.view_px, main.bag.open_top_px(), gear, c.found_count(), c.peeked.size()]
	if key == drawn:
		return
	drawn = key
	release()
	u = main.ui_cell()
	var view := Vector2i(main.view_px) / u
	var bottom := int(main.bag.open_top_px()) / u - GAP
	var room := [main.month, Texts.current(), main.view_px, main.bag.open_top_px(), gear]
	if room != fitted:   # 시간대만 바꿔 볼 때는 모양을 다시 고르지 않는다
		fitted = room
		shape = HereSheet.fit(main.db.list, main.month, view, ceili(UiStyle.insets().y / u), bottom, Rect2i((gear.position / u).round(), (gear.size / u).round()))
	sheet = {}
	pic.texture = null
	if shape.is_empty():
		return
	sheet = HereSheet.sheet(PLACE, main.db.list, c, main.month, shown(), now, main.sun, shape)
	pic.texture = PixelArt.texture(sheet["img"])
	pic.scale = Vector2(u, u)
	open_at = Vector2(HereSheet.spot(sheet["paper"].size, shape, view, bottom)) * u


func has_room() -> bool:
	return not sheet.is_empty()


## look: 가방을 민 정도 (bag_menu.look).
func place(look: float) -> void:
	visible = look > 0.0 and has_room()
	position = open_at + Vector2(0.0, roundf((1.0 - look) * main.view_px.y))


## 화면 점 p에 있는 것: ["bird", 몇째 새], ["phase", 시간대], ["paper"](종이의 빈 자리). 종이 밖이면 [].
func spot_at(p: Vector2) -> Array:
	if not has_room():
		return []
	var at := (p - position) / u
	var rects: Array = sheet["birds"].map(func(r: Rect2i) -> Rect2: return Rect2(r).grow_individual(0.5, 1.5, 0.5, 1.5))   # 칸 사이의 틈을 눌러도 가까운 새다
	rects.append_array(sheet["phases"])
	var i := UiStyle.touched(rects, at, u, App.density())
	if i >= sheet["birds"].size():
		return ["phase", Here.PHASES[i - sheet["birds"].size()]]
	if i >= 0:
		return ["bird", i]
	return ["paper"] if Rect2(sheet["paper"]).has_point(at) else []


func _rect_of(spot: Array) -> Rect2i:
	return sheet["birds"][spot[1]] if spot[0] == "bird" else sheet["phases"][Here.PHASES.find(spot[1])]


## 그것을 누르고 있는 모양. 떼거나 끌기 시작하면 release로 걷는다.
func press(spot: Array) -> void:
	if spot.size() < 2 or spot == ["phase", shown()]:
		return
	var r := _rect_of(spot)
	sunk.texture = PixelArt.texture(PixelArt.pressed(sheet["img"], r))
	sunk.position = Vector2(r.position) * u
	sunk.scale = Vector2(u, u)


func release() -> void:
	sunk.texture = null


## 누른 것에서 손을 뗐다: 시간대 단추면 그때의 목록을, 새면 그 새의 쪽을 편다.
func choose(spot: Array) -> void:
	if spot[0] == "bird":
		main.dex_ui.open_bird(sheet["list"][spot[1]])
	elif spot[1] != shown():
		pick = "" if spot[1] == TimeOfDay.phase(main.sky_hour) else spot[1]
		main.sound.play("sfx_dex_card")
		refresh()


## 화면 캡처·자체 시험용: 그것의 화면 가운데.
func spot_center(spot: Array) -> Vector2:
	return position + Vector2(_rect_of(spot).position * 2 + _rect_of(spot).size) * 0.5 * u
