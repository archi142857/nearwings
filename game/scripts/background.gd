extends Sprite2D
## 서식지 배경 한 벌. 1칸 = 장면 좌표 1.
## 서식지마다 세로형·정사각형·가로형 세 벌(portrait, square, landscape 폴더)이 있고 색표(palettes.json)는 하나다.
## 원본은 벌마다 index.png(칸마다 색 번호, 계절마다 다르면 index_<계절>.png)이고, tools/bake_palettes.py가 계절과 시간대마다
## baked_<계절>_<시간대>.png로 구워 둔다.
## 화면에는 구운 그림을 그리고, 시간대가 바뀌는 사이는 이웃한 두 시간대 그림을 섞는다(TimeOfDay).
## 장면 바로 아래에는 발밑 바닥(ground_<색표>.png)이 이어진다. 가방 메뉴를 열면 시선이 내려가 이 바닥이 보이고,
## 장면과 바닥 위에 흐린 그림(baked_blur_…·ground_blur_….png)이 흐림 정도만큼 겹치고 채도가 빠진다(set_focus).
## (SubViewport로 실행 중에 굽는 방법은 Compatibility 렌더러에서 색이 어두워져 쓰지 않는다.)

const BLURRED := ["scene_blur", "ground_blur"]
const FILES := {"scene": "baked_%s.png", "scene_blur": "baked_blur_%s.png", "ground": "ground_%s.png", "ground_blur": "ground_blur_%s.png"}
const FADE_STEP := 0.05   # 땅이 바뀌는 동안 한 장에 이보다 많이 나아가지 않는다. 한 장이 길어져도 건너뛰지 않게 (초)

var habitat_dir := ""
var palette_order: Array = []
var layers := {}          # 이름 → {sprite, mat, textures: {색표: 그림}, shown: [a, b]}  (scene, scene_blur, ground, ground_blur)
var set_id := ""
var season := "summer"    # 지금 그리는 계절 (Seasons.ORDER)
var _images := {}         # 색표 → 장면 Image (사진을 그릴 때 쓴다)
var _ahead := ""          # 미리 읽는 서식지 (갈지도 모르는 곳)
var _reading: Array[String] = []     # 뒤에서 읽는 중인 그림
var _read: Array[Resource] = []      # 미리 읽은 그림. 잡고 있는 동안 load가 바로 돌려준다
var _old_ground: Array[Sprite2D] = []   # 걷히는 중인 앞 장소의 땅
var _old_sec := 1.0


func setup() -> void:
	centered = false
	z_index = -10
	_add_layer("scene", self)
	for name in ["scene_blur", "ground", "ground_blur"]:   # 그리는 차례: 장면 → 흐린 장면 → 바닥 → 흐린 바닥
		var s := Sprite2D.new()
		s.centered = false
		add_child(s)
		_add_layer(name, s)
	for name in BLURRED:
		layers[name]["sprite"].modulate.a = 0.0


func _add_layer(name: String, s: Sprite2D) -> void:
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/bg_mix.gdshader")
	s.material = mat
	layers[name] = {"sprite": s, "mat": mat, "textures": {}, "shown": ["", ""]}


func _process(delta: float) -> void:
	for path: String in _reading.duplicate():
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_take(path)
	for s: Sprite2D in _old_ground.duplicate():
		s.modulate.a -= minf(delta, FADE_STEP) / _old_sec
		if s.modulate.a <= 0.0:
			_old_ground.erase(s)
			s.queue_free()


## 갈지도 모르는 서식지의 그림을 뒤에서 미리 읽는다 ('지금 오는 새'에서 그곳의 목록을 볼 때). 열여덟 장을 갈 때 읽으면 폰에서 0.3초쯤 멈칫한다.
## ""이면 잡고 있던 것을 놓는다.
func read_ahead(dir: String) -> void:
	if dir == _ahead:
		return
	_ahead = dir
	_read.clear()
	if dir == "" or set_id == "":
		return
	var paths := Layout.SET_NAMES.map(func(s: String) -> String: return _path(s, FILES["scene"], palette_order[0], dir))   # 크기를 볼 세 벌(set_sizes)
	for name: String in FILES:
		paths.append_array(palette_order.map(func(p: String) -> String: return _path(set_id, FILES[name], p, dir)))
	for path: String in paths:
		if not path in _reading and ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path) == OK:
			_reading.append(path)


## 뒤에서 읽던 그림을 받는다. 아직이면 기다린다. 받지 않으면 메모리에 남는다.
func _take(path: String) -> void:
	var tex := ResourceLoader.load_threaded_get(path)
	_reading.erase(path)
	if _ahead != "" and path.begins_with(_ahead + "/"):
		_read.append(tex)


## 이 서식지의 그림을 쓴다. 이어서 use_set으로 벌을 고른다.
func use_habitat(dir: String) -> void:
	for path: String in _reading.duplicate():
		_take(path)
	habitat_dir = dir
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/palettes.json"))
	palette_order = data["order"]


## 다른 서식지로 바꾸기 바로 전에 부른다: 지금 발밑 땅을 위에 한 장 남겨 두고 sec초 동안 걷는다. 장면은 가방을 여느라 화면 밖에 있다.
func fade_ground(sec: float) -> void:
	for name in ["ground", "ground_blur"]:
		var now: Sprite2D = layers[name]["sprite"]
		var old := now.duplicate() as Sprite2D
		old.material = now.material.duplicate()
		add_child(old)
		_old_ground.append(old)
	_old_sec = sec


## 이 서식지에 있는 벌과 장면 크기(칸): {벌 이름: Vector2}.
func set_sizes() -> Dictionary:
	var out := {}
	for s in Layout.SET_NAMES:
		var path := _path(s, FILES["scene"], palette_order[0])
		if ResourceLoader.exists(path):
			out[s] = Vector2((load(path) as Texture2D).get_size())
	return out


## 계절을 바꾼다 (Seasons.ORDER).
func set_season(s: String) -> void:
	if s == season:
		return
	season = s
	if set_id != "":
		var top: float = layers["ground"]["sprite"].position.y
		var now: Array = layers["scene"]["shown"]
		var mix_ab := float(layers["scene"]["mat"].get_shader_parameter("mix_ab"))
		use_set(set_id)
		_show(now[0], now[1], mix_ab)
		set_ground_top(top)


## 구운 그림의 경로. pattern은 "baked_%s.png"처럼 <계절>_<시간대> 자리가 하나다.
func _path(id: String, pattern: String, palette: String, dir := habitat_dir) -> String:
	return "%s/%s/%s" % [dir, id, pattern % (season + "_" + palette)]


## 그 색표로 구운 장면 (사진용).
func scene_image(palette: String) -> Image:
	if not _images.has(palette):
		var tex: Dictionary = layers["scene"]["textures"]
		_images[palette] = (tex.get(palette, tex[palette_order[0]]) as Texture2D).get_image()
	return _images[palette]


func use_set(id: String) -> void:
	set_id = id
	_images.clear()
	for name in layers:
		var L: Dictionary = layers[name]
		L["textures"] = {}
		for p in palette_order:
			var path := _path(id, FILES[name], p)
			if ResourceLoader.exists(path):
				L["textures"][p] = load(path)
		L["shown"] = ["", ""]
		L["sprite"].visible = not L["textures"].is_empty()
	_show(palette_order[0], palette_order[0], 0.0)
	set_ground_top(scene_size().y)


## 발밑 바닥이 시작하는 줄(장면 좌표). 화면이 장면보다 낮아 아래가 잘리는 기기에서는 보이는 공원 바로 아래에서 시작해,
## 시선이 화면 높이만큼 내려가면 바닥만 보이게 한다 (main이 정한다).
func set_ground_top(y: float) -> void:
	for name in ["ground", "ground_blur"]:
		layers[name]["sprite"].position = Vector2(0.0, y)


func scene_size() -> Vector2:
	return Vector2(texture.get_size())


## 시각(0~24시)에 맞는 색으로 그린다. 없는 색표는 낮 색표로 대신한다.
func set_time(hour: float) -> void:
	var b := TimeOfDay.blend(hour)
	_show(b[0], b[1], b[2])


## 가방 메뉴의 흐림 정도(0~1, BagMenu.focus): 흐린 그림을 그만큼 겹치고 채도를 뺀다. 어두워지는 것은 main이 modulate로 한다.
func set_focus(a: float, desat: float) -> void:
	for name in BLURRED:
		layers[name]["sprite"].modulate.a = clampf(a, 0.0, 1.0)
	for name in layers:
		layers[name]["mat"].set_shader_parameter("desat", desat)


func _show(a: String, b: String, t: float) -> void:
	for name in layers:
		var L: Dictionary = layers[name]
		var tex: Dictionary = L["textures"]
		if tex.is_empty():
			continue
		var la := a if tex.has(a) else String(palette_order[0])
		var lb := b if tex.has(b) else String(palette_order[0])
		var shown: Array = L["shown"]
		if la != shown[0]:
			L["sprite"].texture = tex[la]
		if lb != shown[1]:
			L["mat"].set_shader_parameter("tex_b", tex[lb])
		L["shown"] = [la, lb]
		L["mat"].set_shader_parameter("mix_ab", clampf(t, 0.0, 1.0))


## 지금 그리고 있는 장면 색표 두 장 (자체 시험용).
func shown() -> Array:
	return layers["scene"]["shown"]


func set_smooth(on: bool) -> void:
	for name in layers:
		layers[name]["mat"].set_shader_parameter("smooth_edges", on)
