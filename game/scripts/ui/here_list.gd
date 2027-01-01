class_name HereList
extends Node2D
## 가방을 열면 윗땅에 놓여 있는 '지금 오는 새' 종이 (그림은 HereSheet). 땅에 놓인 것이라 땅과 함께 올라오고 내려간다.
## 아래끝을 가방 윗단 바로 위에 맞춘다: 장소나 시간대를 바꿔 종이의 길이가 달라져도 단추는 그 자리에 있다.
## 다른 장소의 단추를 누르면 그곳의 목록이 보이고 그 단추가 '산과 숲으로 가기'로 바뀐다. 한 번 더 누르면 간다(main.go_to).
## 새가 많으면 여러 쪽이다. 넘기는 단추를 누르거나 종이를 옆으로 밀면 종이는 그대로 있고 새 칸만 옆으로 밀려나며 옆 쪽의 새 칸이 따라 들어온다.
## 누르기와 밀기는 main이 넘겨준다(_touch_down). 자리가 모자란 낮은 창에는 두지 않는다.

const GAP := 6               # 가방 윗단과 종이 사이 (칸)
const GO_WAIT := 400         # 장소를 고르고 이만큼은 가지 않는다: 잇따라 두 번 눌러도 목록부터 본다 (밀리초)
const TURN_SEC := 0.24       # 한 쪽이 넘어가는 동안
const TURN_STEP := 0.02      # 한 장면에 이만큼만 나아간다 (초): 새 쪽을 그리느라 늦은 장면에서 움직임을 건너뛰지 않는다
const TURN_END := 0.3        # 더 넘길 쪽이 없으면 손가락의 이만큼만 따라온다 (도감 쪽과 같다)

var main: Node
var u := 4
var pick := ""               # 고른 시간대. ""이면 지금이고, 가방을 닫으면 지금으로 돌아온다
var pick_place := ""         # 고른 장소. ""이면 지금 있는 곳이고, 역시 가방을 닫으면 돌아온다
var picked_at := 0           # 그 장소를 고른 때 (밀리초)
var page := 0                # 보고 있는 쪽(0부터). 장소나 시간대를 바꾸거나 가방을 닫으면 첫 쪽이다
var page_of := []            # 그것이 어느 장소, 어느 시간대의 쪽인지
var sheet := {}              # 보고 있는 쪽의 HereSheet.sheet 결과. 둘 자리가 없으면 {}
var pages := {}              # 그려 둔 쪽들: 몇째 쪽인지 → sheet와 거기에 더한 "paper_tex"(종이), "cells_tex"(새 칸만. 한 쪽뿐이면 종이에 같이 있어서 없다)
var drawn := []              # 지금 그림을 정한 것들
var shape := {}              # HereSheet.fit 결과와 그것을 정한 것들
var fitted := []
var shade: Sprite2D          # 땅의 그림자
var pic: Sprite2D            # 종이
var windows: Array[Control] = []   # 새 칸이 지나가는 창 둘(HereSheet.sheet의 "windows"). 창마다 이웃한 두 쪽의 새 칸이 들어 있다
var sunk: Sprite2D           # 누르고 있는 것이 한 칸 내려앉은 모양
var slid := 0.0              # 몇째 쪽의 새 칸이 제자리에 있는지. 넘기는 동안은 두 쪽의 사이고, 더 넘길 쪽이 없는 데로 끌면 그 밖이다
var slid_from := 0.0         # 손을 뗀 때의 slid
var turn_t := 1.0            # 1이면 손을 뗀 뒤의 움직임이 끝났다
var hold := 0.0              # 화면 캡처용: 쪽을 이만큼 넘기다 만 모습에 멈춘다
var open_at := Vector2.ZERO  # 가방이 다 열렸을 때의 자리 (화면 화소)
var ready_for := 0           # 그림을 다 읽어 둔 달
var readied := 0             # 이번 달 것으로 읽어 둔 그림의 수


func setup(main_node: Node) -> void:
	main = main_node
	shade = _sprite(self)
	shade.texture = PixelArt.texture(HereSheet.shadow())
	pic = _sprite(self)
	for i in 2:
		var w := Control.new()
		w.clip_contents = true
		w.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(w)
		_sprite(w)
		_sprite(w)
		windows.append(w)
	sunk = _sprite(self)
	pick = String(App.args.get("here", ""))   # 화면 캡처용: 그 시간대 단추와 장소 단추를 누르고 그 쪽으로 넘긴 모습
	pick_place = String(App.args.get("here_place", ""))
	page = int(App.args.get("here_page", 1)) - 1
	hold = float(App.args.get("here_slid", 0.0))


func _sprite(where: Node) -> Sprite2D:
	var s := Sprite2D.new()
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	where.add_child(s)
	return s


## 가방이 보이는 동안과, 손에 든 것 없이 공원을 보는 동안 살핀다. 미리 그려 두면 가방을 밀기 시작할 때 멈칫하지 않는다.
func _process(delta: float) -> void:
	if main.bag.is_busy() or (main.plain_view() and _read_ahead()):
		refresh()
	if turn_t < 1.0:
		_move_turn(delta)
	elif main.bag.is_open() and has_room() and is_still():   # 옆 쪽도 미리 그려 둔다
		for i: int in [page + 1, page - 1]:
			if i >= 0 and i < sheet["pages"] and not i in pages:
				_page(i)
				return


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


## 지금 여기 목록의 첫 쪽으로 돌아온다 (가방을 닫으면).
func reset() -> void:
	pick = ""
	pick_place = ""
	if has_room() and (page > 0 or not is_still()):
		page = 0
		sheet = _page(0)
		_settle()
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
	pages.clear()
	u = main.ui_cell()
	var view := Vector2i(main.view_px) / u
	var bottom := int(main.bag.open_top_px()) / u - GAP
	var room := [main.month, Texts.current(), main.view_px, main.bag.open_top_px(), gear]
	if room != fitted:   # 장소와 시간대만 바꿔 볼 때는 모양을 다시 고르지 않는다
		fitted = room
		shape = HereSheet.fit(main.db.list, main.month, view, ceili(UiStyle.insets().y / u), bottom, Rect2i((gear.position / u).round(), (gear.size / u).round()), Places.open())
	var list := [shown_place(), shown()]
	if list != page_of and not page_of.is_empty():
		page = 0
	page_of = list
	sheet = {} if shape.is_empty() else _page(page)
	if has_room():
		page = sheet["page"]
		open_at = Vector2(HereSheet.spot(sheet["paper"].size, shape, view, bottom)) * u
	_settle()


## i째 쪽. 한 번 그린 것은 목록이 달라질 때까지 둔다.
func _page(i: int) -> Dictionary:
	if not i in pages:
		var s := HereSheet.sheet(shown_place(), main.db.list, main.collection, main.month, shown(), TimeOfDay.phase(main.sky_hour), main.sun, shape, main.place, i)
		s["paper_tex"] = PixelArt.texture(s.get("bare", s["img"]))
		if s["pages"] > 1:
			s["cells_tex"] = PixelArt.texture(s["cells"])
		pages[i] = s
	return pages[i]


func has_room() -> bool:
	return not sheet.is_empty()


## look: 가방을 민 정도 (bag_menu.look).
func place(look: float) -> void:
	visible = look > 0.0 and has_room()
	position = open_at + Vector2(0.0, roundf((1.0 - look) * main.view_px.y))


# ---- 쪽 넘기기 ----

## 지금 쪽에서 step만큼 옆에 쪽이 있는지.
func has_page(step: int) -> bool:
	return has_room() and page + step >= 0 and page + step < sheet["pages"]


## 옆으로 밀어 넘길 수 있는지.
func has_pages() -> bool:
	return has_room() and sheet["pages"] > 1


## 새 칸이 제자리에 멈춰 있는지.
func is_still() -> bool:
	return turn_t >= 1.0 and slid == page + hold


## step만큼 옆의 쪽을 편다 (1 다음, -1 앞). 없으면 그대로다. 몇째 쪽인지는 바로 바뀌고 새 칸은 밀려 들어온다.
func flip(step: int) -> void:
	if not has_page(step):
		return
	page += step
	sheet = _page(page)
	release()
	main.sound.play("sfx_dex_card")
	_glide()


## 종이를 옆으로 d화소 끌고 있다. 새 칸이 손가락을 따라온다.
func pull(d: float) -> void:
	var step := 1 if d < 0.0 else -1
	var far := maxf(0.0, absf(d) - UiStyle.dp(UiStyle.SLIP_DP, App.density())) / (_apart() * u)   # 끌기로 치기까지 간 만큼은 빼서 튀지 않게
	turn_t = 1.0
	slid = page + step * (minf(far, 1.0) if has_page(step) else far * TURN_END)
	_lay()


## 끌던 종이를 놓았다: 넉넉히 끌었거나 휙 밀었으면(v: 1초에 몇 dp) 넘기고, 아니면 제자리로 돌아간다.
func let_go(d: float, v: float, canceled: bool) -> void:
	var step := 1 if d < 0.0 else -1
	var fast: bool = absf(v) > main.dex_ui.FLIP_FAST and signf(v) == signf(d)
	if not canceled and has_page(step) and (fast or absf(d) > UiStyle.dp(main.dex_ui.FLIP_DP, App.density())):
		flip(step)
	else:
		_glide()


## 새 칸이 지금 자리에서 보고 있는 쪽의 제자리까지 간다.
func _glide() -> void:
	slid_from = slid
	turn_t = 0.0
	_lay()


func _move_turn(delta: float) -> void:
	turn_t = minf(1.0, turn_t + minf(delta, TURN_STEP) / TURN_SEC)
	slid = lerpf(slid_from, page, BagLayout.ease_in_out_cubic(turn_t) if slid_from == roundf(slid_from) else Binoculars.ease_out_cubic(turn_t))   # 단추로 넘기면 천천히 떠난다
	if turn_t >= 1.0:
		_settle()
	else:
		_lay()


## 넘기던 것을 끝낸다.
func _settle() -> void:
	slid = page + hold
	turn_t = 1.0
	_lay()


## 이웃한 두 쪽의 새 칸이 떨어져 있는 거리 (칸).
func _apart() -> int:
	return sheet["windows"][0].size.x


## 종이와 새 칸을 제자리에 놓는다. 새 칸은 두 쪽 것이 나란히 밀려가고, 창 밖으로 나간 것은 보이지 않는다.
func _lay() -> void:
	shade.visible = has_room()
	pic.texture = sheet.get("paper_tex")
	for w in windows:
		w.visible = has_pages()
	if not has_room():
		return
	pic.scale = Vector2(u, u)
	shade.position = Vector2(HereSheet.SHADOW) * u
	shade.scale = Vector2(sheet["paper"].size) * u
	for k in windows.size() if has_pages() else 0:
		var r: Rect2i = sheet["windows"][k]
		windows[k].position = Vector2(r.position) * u
		windows[k].size = Vector2(r.size) * u
		for side in 2:
			var i := floori(slid) + side
			var s: Sprite2D = windows[k].get_child(side)
			s.visible = i >= 0 and i < sheet["pages"] and absf(i - slid) < 1.0
			if s.visible:
				s.texture = _page(i)["cells_tex"]
				s.position = Vector2(roundf((i - slid) * _apart() * u), 0.0) - windows[k].position
				s.scale = Vector2(u, u)


## 화면 점 p에 있는 것: ["bird", 목록의 몇째 새], ["phase", 시간대], ["place", 장소], ["page", 1 다음 쪽, -1 앞 쪽], ["paper"](종이의 빈 자리). 종이 밖이면 [].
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
	var out := range(sheet["birds"].size()).map(func(i: int) -> Array: return ["bird", sheet["first"] + i])
	out.append_array(Here.PHASES.slice(0, sheet["phases"].size()).map(func(p: String) -> Array: return ["phase", p]))
	out.append_array(shape["places"].slice(0, sheet["places"].size()).map(func(p: String) -> Array: return ["place", p]))
	out.append_array([["page", -1], ["page", 1]].slice(0, sheet["knobs"].size()))
	return out


func _rect_of(spot: Array) -> Rect2i:
	match spot[0]:
		"bird":
			return sheet["birds"][spot[1] - sheet["first"]]
		"phase":
			return sheet["phases"][Here.PHASES.find(spot[1])]
		"page":
			return sheet["knobs"][maxi(0, spot[1])]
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


## 누른 것에서 손을 뗐다: 새면 그 새의 쪽을 펴고, 시간대나 장소 단추면 그 목록을 보이고, 넘기는 단추면 옆 쪽을 편다. 보고 있는 다른 장소를 한 번 더 누르면 그곳으로 간다.
func choose(spot: Array) -> void:
	match spot[0]:
		"bird":
			main.dex_ui.open_bird(sheet["list"][spot[1]])
		"page":
			flip(spot[1])
		"place":
			for p: String in Places.open():   # 장소 단추는 나란히 있으니 하나를 누르면 다 본 것이다
				if Places.TIPS.has(p):
					main.collection.take_tip(Places.TIPS[p])
			if spot[1] != shown_place():
				pick_place = "" if spot[1] == main.place else spot[1]
				picked_at = Time.get_ticks_msec()
				main.background.read_ahead("" if pick_place == "" else Places.dir(pick_place))
				_change()
			elif pick_place != "" and Time.get_ticks_msec() - picked_at > GO_WAIT:
				main.go_to(spot[1])
		"phase":
			if spot[1] != shown():
				pick = "" if spot[1] == TimeOfDay.phase(main.sky_hour) else spot[1]
				_change()


func _change() -> void:
	main.sound.play("sfx_dex_card")
	refresh()


## 화면 캡처·자체 시험용: 그것의 화면 가운데.
func spot_center(spot: Array) -> Vector2:
	return position + Vector2(_rect_of(spot).position * 2 + _rect_of(spot).size) * 0.5 * u
