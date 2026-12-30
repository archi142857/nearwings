class_name HereList
extends Node2D
## 가방을 열면 윗땅에 놓여 있는 '지금 오는 새' 종이 (그림은 HereSheet). 땅에 놓인 것이라 땅과 함께 올라오고 내려간다.
## 아래끝을 가방 윗단 바로 위에 맞춘다: 장소나 시간대를 바꿔 종이의 길이가 달라져도 단추는 그 자리에 있다.
## 다른 장소의 단추를 누르면 그곳의 목록이 보이고 그 단추가 '산과 숲으로 가기'로 바뀐다. 한 번 더 누르면 간다(main.go_to).
## 누르기는 main이 넘겨준다(_touch_down). 자리가 모자란 낮은 창에는 두지 않는다.

const GAP := 6               # 가방 윗단과 종이 사이 (칸)
const GO_WAIT := 400         # 장소를 고르고 이만큼은 가지 않는다: 잇따라 두 번 눌러도 목록부터 본다 (밀리초)

var main: Node
var u := 4
var pick := ""               # 고른 시간대. ""이면 지금이고, 가방을 닫으면 지금으로 돌아온다
var pick_place := ""         # 고른 장소. ""이면 지금 있는 곳이고, 역시 가방을 닫으면 돌아온다
var picked_at := 0           # 그 장소를 고른 때 (밀리초)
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
	pick = String(App.args.get("here", ""))   # 화면 캡처용: 그 시간대 단추와 장소 단추를 누른 모습
	pick_place = String(App.args.get("here_place", ""))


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


## 보이는 장소.
func shown_place() -> String:
	return main.place if pick_place == "" else pick_place


## 지금 여기의 목록으로 돌아온다 (가방을 닫으면).
func reset() -> void:
	pick = ""
	pick_place = ""
	main.background.read_ahead("")


## 달라진 것이 있으면 다시 그린다.
func refresh() -> void:
	var now := TimeOfDay.phase(main.sky_hour)
	var c: Collection = main.collection
	var gear: Rect2 = main.settings_ui.gear_tag()
	var key := [main.month, main.sun, now, pick, main.place, pick_place, Texts.current(), main.view_px, main.bag.open_top_px(), gear, c.found_count()]
	if key == drawn:
		return
	drawn = key
	release()
	u = main.ui_cell()
	var view := Vector2i(main.view_px) / u
	var bottom := int(main.bag.open_top_px()) / u - GAP
	var room := [main.month, Texts.current(), main.view_px, main.bag.open_top_px(), gear]
	if room != fitted:   # 장소와 시간대만 바꿔 볼 때는 모양을 다시 고르지 않는다
		fitted = room
		shape = HereSheet.fit(main.db.list, main.month, view, ceili(UiStyle.insets().y / u), bottom, Rect2i((gear.position / u).round(), (gear.size / u).round()), Places.open())
	sheet = {}
	pic.texture = null
	if shape.is_empty():
		return
	sheet = HereSheet.sheet(shown_place(), main.db.list, c, main.month, shown(), now, main.sun, shape, main.place)
	pic.texture = PixelArt.texture(sheet["img"])
	pic.scale = Vector2(u, u)
	open_at = Vector2(HereSheet.spot(sheet["paper"].size, shape, view, bottom)) * u


func has_room() -> bool:
	return not sheet.is_empty()


## look: 가방을 민 정도 (bag_menu.look).
func place(look: float) -> void:
	visible = look > 0.0 and has_room()
	position = open_at + Vector2(0.0, roundf((1.0 - look) * main.view_px.y))


## 화면 점 p에 있는 것: ["bird", 몇째 새], ["phase", 시간대], ["place", 장소], ["paper"](종이의 빈 자리). 종이 밖이면 [].
func spot_at(p: Vector2) -> Array:
	if not has_room():
		return []
	var at := (p - position) / u
	var spots := _spots()
	var i := UiStyle.touched(spots.map(func(s: Array) -> Rect2: return Rect2(_rect_of(s)).grow_individual(0.5, 1.5, 0.5, 1.5) if s[0] == "bird" else Rect2(_rect_of(s))), at, u, App.density())   # 칸 사이의 틈을 눌러도 가까운 새다
	if i >= 0:
		return spots[i]
	return ["paper"] if Rect2(sheet["paper"]).has_point(at) else []


## 종이에서 누를 수 있는 것들.
func _spots() -> Array:
	var out := range(sheet["birds"].size()).map(func(i: int) -> Array: return ["bird", i])
	out.append_array(Here.PHASES.slice(0, sheet["phases"].size()).map(func(p: String) -> Array: return ["phase", p]))
	out.append_array(shape["places"].slice(0, sheet["places"].size()).map(func(p: String) -> Array: return ["place", p]))
	return out


func _rect_of(spot: Array) -> Rect2i:
	match spot[0]:
		"bird":
			return sheet["birds"][spot[1]]
		"phase":
			return sheet["phases"][Here.PHASES.find(spot[1])]
	return sheet["places"][shape["places"].find(spot[1])]


## 그것을 누르고 있는 모양. 떼거나 끌기 시작하면 release로 걷는다.
func press(spot: Array) -> void:
	if spot.size() < 2 or spot in [["phase", shown()], ["place", main.place if pick_place == "" else ""]]:   # 벌써 고른 것. 고른 다른 장소는 '…으로 가기'다
		return
	var r := _rect_of(spot)
	sunk.texture = PixelArt.texture(PixelArt.pressed(sheet["img"], r))
	sunk.position = Vector2(r.position) * u
	sunk.scale = Vector2(u, u)


func release() -> void:
	sunk.texture = null


## 누른 것에서 손을 뗐다: 새면 그 새의 쪽을 펴고, 시간대나 장소 단추면 그 목록을 보인다. 보고 있는 다른 장소를 한 번 더 누르면 그곳으로 간다.
func choose(spot: Array) -> void:
	match spot[0]:
		"bird":
			main.dex_ui.open_bird(sheet["list"][spot[1]])
		"place":
			main.collection.take_tip("places")
			if spot[1] != shown_place():
				pick_place = "" if spot[1] == main.place else spot[1]
				picked_at = Time.get_ticks_msec()
				main.background.read_ahead("" if pick_place == "" else Places.dir(pick_place))
				_turn()
			elif pick_place != "" and Time.get_ticks_msec() - picked_at > GO_WAIT:
				main.go_to(spot[1])
		"phase":
			if spot[1] != shown():
				pick = "" if spot[1] == TimeOfDay.phase(main.sky_hour) else spot[1]
				_turn()


func _turn() -> void:
	main.sound.play("sfx_dex_card")
	refresh()


## 화면 캡처·자체 시험용: 그것의 화면 가운데.
func spot_center(spot: Array) -> Vector2:
	return position + Vector2(_rect_of(spot).position * 2 + _rect_of(spot).size) * 0.5 * u
