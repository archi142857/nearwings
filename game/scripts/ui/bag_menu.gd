extends CanvasLayer
## 가방 메뉴 (결정 기록 2026-10-22: 위로 밀면 시선이 내려가며 가방 속을 들여다본다. 이 화면이 메뉴다).
## 기본 화면 맨 아래에는 가방 윗단과 화살표 둘만 보인다(누르는 곳이 아니라 '아래에 가방이 있다'는 표시).
## 위로 밀면 손가락을 따라 공원과 발밑 바닥이 올라가고(main이 look만큼 카메라를 내린다), 가방은 조금 늦게 따라온다.
## 1/4 넘게 밀고 놓으면 0.45초 동안 끝까지 열리고, 덜 밀면 되돌아간다. 열리면 도구가 차례로 떴다 앉고 이름표가 뜬다.
## 닫기: 아래로 밀기, 뒤로 가기, 위쪽 흐린 바닥 누르기. 닫을 때는 이름표가 먼저 사라진다.
## 열린 가방 위의 땅에는 '지금 오는 새' 종이가 놓여 있다 (here_list.gd).
## 움직임 값은 디자인 세션 배치값(art/bag/design_layout.json 'motion')을 따른다. 그림은 assets/bag(tools/bag_import.py), 배치는 BagLayout.

signal chosen(id: String)   # 도구를 눌렀다 (dogam, binoculars, camera)
signal closed               # 끝까지 닫혔다

enum Phase { CLOSED, DRAG, OPENING, OPEN, CLOSING }

const DIR := "res://assets/bag"
const OPEN_SHARE := 0.25          # 이만큼 넘게 밀고 놓으면 끝까지 넘어간다
const OPEN_SEC := 0.45            # 손을 뗀 뒤 끝까지 열기 (ease-out cubic)
const CLOSE_SEC := 0.45           # 닫기 (ease-in-out cubic)
const STEP := 0.05                # 여닫는 동안 한 장에 이보다 많이 나아가지 않는다. 한 장이 길어져도 건너뛰지 않게 (초)
const TAG_OUT_SEC := 0.12         # 닫을 때 이름표가 먼저 사라진다
const SETTLE_GAP := 0.06          # 도구가 차례로(도감, 쌍안경, 카메라) 떴다 앉는 간격
const SETTLE_SEC := 0.26
const SETTLE_CELLS := 3.0         # 떴다 앉는 높이 (도구 칸, 반 칸 단위로 맞춘다)
const TAG_IN_SEC := 0.32          # 이름표가 나타나는 시간
const PRESS_CELLS := 1.0          # 누르면 도구가 한 칸(도구 칸) 떠오른다
const TAKE_SEC := 0.1             # 도구를 꺼내는 소리는 누르고 이만큼 뒤에 난다
const ARROW_LIT := 0.7           # 어두운 곳에서 화살표의 알파
const UI_FADE := 0.15             # 화살표·뷰파인더·셔터는 밀기 첫 15% 동안 사라진다

var main: Node
var data := {}
var lay := {}                     # BagLayout.compute 결과
var base_img: Image
var sharp_mat: ShaderMaterial
var shadow_mat: ShaderMaterial
var root: Node2D                  # 화면 화소 좌표
var bag_root: Node2D              # 가방 왼쪽 위, 가방 칸 단위 (scale = 가방 한 칸 화소)
var shade: Node2D                 # 가방 둘레 바닥 그림자
var here: HereList                # 윗땅의 '지금 오는 새'
var bag_sprite: Sprite2D
var arrows: Sprite2D
var arrows_lit: Sprite2D          # 어두운 곳(쌍안경 띠, 밤 공원) 위에서는 화살표를 tag 색 알파 0.7로 그린다 (디자인 원본 1104는 0.55인데, 계절 배경에서는 흐려서 올렸다)
var dark_band := 0.0
var news: Sprite2D                # 도감 이름표의 작은 점: 아직 안 본 사진·도장·목표가 있다
var items := {}                   # id → {shadow, art, tag, rect}
var order: Array[String] = []
var tool_k := 0.8                 # 도구 한 칸 = 가방 몇 칸

var phase := Phase.CLOSED
var look := 0.0                   # 밀기 정도 s: 0 = 공원을 본다, 1 = 발밑을 본다
var lift := 0.0                   # 가방 자리: 0 = 닫힘(윗단만), 1 = 열림 (BagLayout.bag_progress(look))
var tags_a := 0.0
var tags_from := 0.0
var anim_t := 0.0
var from_look := 0.0
var settle_t := -1.0              # 열린 뒤 도구가 떴다 앉는 시간 (끝나면 -1)
var pressed := ""
var press_t := 0.0                # 누르고 지난 시간
var was_open := false             # 마지막에 멈춘 자리가 열린 가방인지 (밀다가 되돌아온 것은 여닫는 소리가 없다)
var frozen := false               # --bag=<0~1>: 화면 캡처용으로 그 자리에 멈춘다


func setup(main_node: Node, mat: ShaderMaterial) -> void:
	main = main_node
	layer = 3
	sharp_mat = mat
	shadow_mat = mat.duplicate()
	shadow_mat.set_shader_parameter("silhouette", 1.0)
	data = JSON.parse_string(FileAccess.get_file_as_string(DIR + "/bag.json"))
	shadow_mat.set_shader_parameter("silhouette_color", Color(String(data["tool_shadow"]["color"])))
	tool_k = float(data["tool_cell_px"]) / BagLayout.DESIGN_PX

	root = Node2D.new()
	add_child(root)
	here = HereList.new()
	root.add_child(here)
	here.setup(main)
	bag_root = Node2D.new()
	root.add_child(bag_root)
	shade = preload("res://scripts/ui/bag_shade.gd").new()
	shade.setup(data)
	bag_root.add_child(shade)
	bag_sprite = _sprite(null, sharp_mat)
	bag_root.add_child(bag_sprite)
	for t in data["tools"]:
		var id := String(t["id"])
		var it := {
			"shadow": _sprite(null, shadow_mat),
			"art": _sprite(null, sharp_mat),
			"tag": _sprite(null, sharp_mat),
			"art_k": _cell_k(t["art"]),
		}
		for key in ["shadow", "art", "tag"]:
			bag_root.add_child(it[key])
		items[id] = it
		order.append(id)
	arrows = _sprite(_tex("arrows"), sharp_mat)
	root.add_child(arrows)
	var lit_mat: ShaderMaterial = shadow_mat.duplicate()
	lit_mat.set_shader_parameter("silhouette_color", PixelArt.COL["tag"])
	arrows_lit = _sprite(_tex("arrows"), lit_mat)
	root.add_child(arrows_lit)
	news = _sprite(PixelArt.texture(FieldArt.news_dot()), sharp_mat)
	items["dogam"]["tag"].add_child(news)
	dress()
	refresh_news()

	if App.args.has("bag"):
		frozen = true
		look = clampf(float(App.args["bag"]), 0.0, 1.0)
		lift = BagLayout.bag_progress(look)
		phase = Phase.OPEN if look >= 1.0 else (Phase.CLOSED if look <= 0.0 else Phase.DRAG)
		tags_a = 1.0 if phase == Phase.OPEN else 0.0


## 글자가 든 그림을 지금 언어로 입힌다: 가방 라벨, 도감 표지, 이름표. 설정에서 언어를 바꾸면 다시 부르고 on_resized로 자리를 다시 셈한다.
func dress() -> void:
	base_img = _load(data["bag"]).get_image()
	for t in data["tools"]:
		var id := String(t["id"])
		var art := _tex(t["art"])
		items[id]["shadow"].texture = art
		items[id]["art"].texture = art
		items[id]["tag"].texture = _tex(t["tag"]) if Texts.ko() else PixelArt.texture(PixelArt.bag_tag(Texts.BAG_TAGS_EN[id]))   # 영어 화면: 같은 틀에 영어 이름
	news.position = Vector2(items["dogam"]["tag"].texture.get_width() - 4, -3)
	refresh_cover(main.collection)


func _tex(key: String) -> Texture2D:
	return _load(data["pieces"][key])


## 그림 하나. 글자가 들어 있는 그림은 영어 화면에서 file_en을 쓴다 (가방 라벨, 도감 표지).
func _load(piece: Dictionary) -> Texture2D:
	var file := String(piece["file"])
	return load(DIR + "/" + (file if Texts.ko() else String(piece.get("file_en", file))))


## 이 그림 한 칸이 가방 몇 칸인지 (도구 0.8).
func _cell_k(key: String) -> float:
	return float(data["pieces"][key]["px_per_cell"]) / BagLayout.DESIGN_PX


func _sprite(tex: Texture2D, mat: Material) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	s.material = mat
	return s


## 화면 크기가 바뀌면 배치를 다시 셈하고 가방 그림을 다시 만든다.
func on_resized() -> void:
	var view: Vector2 = main.view_cells
	var tags := {}
	for id in order:
		tags[id] = items[id]["tag"].texture.get_size()
	lay = BagLayout.compute(view, data, tags)
	if float(lay["tag_k"]) * cell_px() < main.CELL_DP * App.density():   # 화면을 나눈 창처럼 작은 곳: 이름표는 다른 화면의 글과 같은 칸으로 그린다
		lay = BagLayout.compute(view, data, tags, main.ui_cell() / float(main.bg_px))
	var img := BagLayout.build_image(base_img, lay, data)
	bag_sprite.texture = ImageTexture.create_from_image(img)
	shade.set_size(Vector2(img.get_size()))
	for it in lay["items"]:
		var n: Dictionary = items[it["id"]]
		n["rect"] = it["art"].merge(it["tag"])
		n["art_pos"] = it["art"].position
		n["tag_pos"] = it["tag"].position
		for key in ["shadow", "art"]:
			n[key].scale = Vector2.ONE * float(n["art_k"])
		n["tag"].scale = Vector2.ONE * float(lay["tag_k"])
	_place()


## 가방 한 칸이 화면 몇 화소인지.
func cell_px() -> float:
	return float(main.bg_px) * float(lay.get("s", 1.0))


## 지금 흐림 정도 (BagLayout.focus): 바닥 흐림, 채도 빼기, 어둡게 하기, 가방 그림자 세기.
func focus() -> float:
	return BagLayout.focus(look)


## 화살표·뷰파인더·셔터의 알파.
func ui_alpha() -> float:
	return clampf(1.0 - look / UI_FADE, 0.0, 1.0)


func _place() -> void:
	if lay.is_empty():
		return
	var px: float = main.bg_px
	var c := cell_px()
	var open_pos: Vector2 = lay["open_pos"]
	var closed_pos: Vector2 = lay["closed_pos"]
	var y := lerpf(closed_pos.y, open_pos.y, lift)
	bag_root.position = (Vector2(open_pos.x, y) * px).round()
	bag_root.scale = Vector2.ONE * c
	shade.set_strength(float(data["bag_shadow"]["strength"]) * maxf(focus(), float(data["bag_shadow"]["min_focus"])))
	var sh: Array = data["tool_shadow"]["offset_cells"]
	var sh_off := Vector2(float(sh[0]), float(sh[1])) * tool_k   # 도구 칸 → 가방 칸
	for i in order.size():
		var id := order[i]
		var n: Dictionary = items[id]
		var up := 0.0                 # 도구 칸
		var a := tags_a
		if settle_t >= 0.0:           # 열린 뒤 이름표가 도구 차례대로 나타난다 (닫기 시작해도 그 알파에서 사라진다)
			a = minf(a, clampf((settle_t - SETTLE_GAP * i) / TAG_IN_SEC, 0.0, 1.0))
		if id == pressed:
			up = PRESS_CELLS
		elif settle_t >= 0.0 and phase == Phase.OPEN:
			var u := (settle_t - SETTLE_GAP * i) / SETTLE_SEC
			if u > 0.0 and u < 1.0:
				up = snappedf(SETTLE_CELLS * pow(sin(PI * u), 1.2), 0.5)
		n["shadow"].position = n["art_pos"] + sh_off
		n["art"].position = n["art_pos"] - Vector2(0.0, up * tool_k)
		n["tag"].position = n["tag_pos"] - Vector2(0.0, up * tool_k)
		n["tag"].modulate.a = a
	var asz: Vector2 = lay["arrows_size"]
	arrows.position = (Vector2(lay["arrows_pos"]) * px + Vector2(0.0, (open_pos.y - closed_pos.y) * px * lift)).round()   # 가방과 함께 올라간다
	arrows.scale = Vector2.ONE * (asz.x * px / float(arrows.texture.get_width()))
	arrows.modulate.a = ui_alpha() * (1.0 - dark_band)
	arrows_lit.position = arrows.position
	arrows_lit.scale = arrows.scale
	arrows_lit.modulate.a = ui_alpha() * dark_band * ARROW_LIT
	arrows_lit.visible = dark_band > 0.0
	here.place(look)


func _process(delta: float) -> void:
	press_t += delta
	if frozen:
		_place()
		return
	match phase:
		Phase.OPENING:
			anim_t += minf(delta, STEP)
			var u := clampf(anim_t / OPEN_SEC, 0.0, 1.0)
			look = lerpf(from_look, 1.0, _ease_out_cubic(u))
			if u >= 1.0:
				look = 1.0
				phase = Phase.OPEN
				settle_t = 0.0
				tags_a = 1.0
				if here.has_room():
					main.collection.take_tip("here")
				if not was_open:
					main.sound.play("sfx_bag_open")
				main.sound.play("sfx_tool_settle")
				was_open = true
		Phase.OPEN:
			if settle_t >= 0.0:
				settle_t += delta
				if settle_t > SETTLE_GAP * (order.size() - 1) + maxf(SETTLE_SEC, TAG_IN_SEC):
					settle_t = -1.0
		Phase.CLOSING:
			anim_t += minf(delta, STEP)
			var wait := TAG_OUT_SEC if tags_from > 0.0 else 0.0   # 이름표가 보이면 먼저 사라지게 한다
			tags_a = tags_from * clampf(1.0 - anim_t / TAG_OUT_SEC, 0.0, 1.0)
			var u := clampf((anim_t - wait) / CLOSE_SEC, 0.0, 1.0)
			look = lerpf(from_look, 0.0, BagLayout.ease_in_out_cubic(u))
			if u >= 1.0:
				look = 0.0
				phase = Phase.CLOSED
				settle_t = -1.0
				if was_open:
					main.sound.play("sfx_bag_close")
				was_open = false
				here.reset()
				closed.emit()
	lift = BagLayout.bag_progress(look)
	_place()


static func _ease_out_cubic(u: float) -> float:
	return 1.0 - pow(1.0 - u, 3.0)


# ---- main이 부르는 것 ----

## 화살표가 어두운 곳 위에 있는 정도 (쌍안경 테두리의 어둠 알파, 밤 공원이면 1).
func set_dark_band(a: float) -> void:
	dark_band = a


func is_closed() -> bool:
	return phase == Phase.CLOSED


## 완전히 열려 도구를 고를 수 있는지.
func is_open() -> bool:
	return phase == Phase.OPEN


## 공원이 조금이라도 가려졌는지 (뷰파인더와 셔터를 누를 수 없다).
func is_busy() -> bool:
	return phase != Phase.CLOSED


## 열린 뒤 도구가 떴다 앉는 중인지 (자체 시험용).
func is_settling() -> bool:
	return settle_t >= 0.0


func begin_drag() -> void:
	refresh_news()
	phase = Phase.DRAG
	settle_t = -1.0
	tags_a = 0.0
	pressed = ""
	main.sound.play("sfx_bag_drag")


## p: 밀기 정도 (0 = 닫힘, 1 = 열림). 가방은 BagLayout.bag_progress대로 조금 늦게 따라온다.
func drag_to(p: float) -> void:
	look = clampf(p, 0.0, 1.0)
	lift = BagLayout.bag_progress(look)


## 손을 뗐다: opening이면 1/4 넘게 밀었을 때, 아니면(닫는 중) 1/4 넘게 내렸을 때 넘어간다.
## up: 손을 뗄 때 위로 민 빠르기(dp/초). 휙 밀었으면(main.FLICK_DP) 거리와 상관없이 그쪽으로 넘어간다.
func end_drag(opening: bool, up := 0.0) -> void:
	if phase != Phase.DRAG:   # 끄는 중에 뒤로 가기 등으로 이미 닫히는 중이면 그대로 둔다
		return
	var go_open := look > OPEN_SHARE if opening else look > 1.0 - OPEN_SHARE
	if absf(up) > main.FLICK_DP:
		go_open = up > 0.0
	if go_open:
		open()
	else:
		close()


func open() -> void:
	if phase == Phase.OPEN or phase == Phase.OPENING:
		return
	from_look = look
	anim_t = 0.0
	tags_a = 0.0
	phase = Phase.OPENING


func close() -> void:
	if phase == Phase.CLOSED or phase == Phase.CLOSING:
		return
	from_look = look
	tags_from = tags_a
	anim_t = 0.0
	pressed = ""
	phase = Phase.CLOSING


## 뒤로 가기: 열려 있거나 움직이는 중이면 닫는다. 닫은 것이 있으면 true.
func back() -> bool:
	if phase == Phase.CLOSED or phase == Phase.CLOSING:
		return false
	close()
	return true


## 열린 가방에서 이 화면 점에 있는 도구 (그림이나 이름표). 없으면 "".
func tool_at(p: Vector2) -> String:
	if phase != Phase.OPEN:
		return ""
	var pad: float = UiStyle.dp(6, App.density())
	for id in order:
		var r: Rect2 = items[id]["rect"]
		var screen := Rect2(bag_root.position + r.position * cell_px(), r.size * cell_px()).grow(pad)
		if screen.has_point(p):
			return id
	return ""


## 가방 윗단(화면 화소). 이보다 위는 흐린 바닥이다.
func top_px() -> float:
	return bag_root.position.y


## 다 열렸을 때의 가방 윗단(화면 화소).
func open_top_px() -> float:
	return roundf(float(lay["open_pos"].y) * float(main.bg_px))


## 닫힌 가방 위 화살표의 윗변(화면 화소): 셔터를 이보다 위에 둔다.
func hint_top_px() -> float:
	if lay.is_empty():
		return float(main.view_px.y)
	return float(lay["arrows_pos"].y) * float(main.bg_px)


func press(id: String) -> void:
	pressed = id
	press_t = 0.0
	main.sound.play("sfx_tool_press")


## 누른 도구에서 손을 뗐다. on_item이면 고른 것으로 친다.
func release(on_item: bool) -> void:
	var id := pressed
	pressed = ""
	if on_item and id != "":
		main.sound.play("sfx_take_" + id, TAKE_SEC - press_t)
		chosen.emit(id)


## 화면 캡처·자체 시험용: 이 도구의 화면 가운데.
func item_center(id: String) -> Vector2:
	var r: Rect2 = items[id]["rect"]
	return bag_root.position + r.get_center() * cell_px()


## 화면 캡처·자체 시험용: 가방이 화면에서 차지하는 곳 (화소).
func bag_rect_px() -> Rect2:
	return Rect2(bag_root.position, Vector2(lay["size"]) * cell_px())


## 도감에 아직 안 본 것이 있으면 이름표에 점을 찍는다.
func refresh_news() -> void:
	news.visible = main.collection.has_news()


## 도감 표지를 고른 색으로 칠하고 스티커를 붙인다 (Covers, Stickers).
func refresh_cover(c: Collection) -> void:
	if not items.has("dogam"):
		return
	var img := _tex("dogam").get_image()
	img.convert(Image.FORMAT_RGBA8)
	Covers.paint(img, c.cover)
	for id: String in Stickers.AT:
		if c.stickers.has(id):
			PixelArt.put(img, FieldArt.sticker(id), Stickers.AT[id])
	items["dogam"]["art"].texture = ImageTexture.create_from_image(img)
