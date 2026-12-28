class_name PhotoStore
extends RefCounted
## 찍은 사진: 뷰파인더 안의 장면을 그 자리에서 칸 그림으로 다시 그려(compose) PNG로 남긴다.
## 화면을 베껴 오지 않는 까닭: 괄호나 단추가 찍히지 않고, 기기 화소 크기와 상관없이 모두 같은 사진이 된다.
## 한 칸의 크기는 화면과 같다: 배경 한 칸 = 5화소, 새 한 칸 = 4화소 (1080×2400 폰).
## 파일은 저장 파일 곁의 폴더에 둔다: user://photos/<종>_<칸>.png. 종마다 네 장뿐이라 다 모아도 몇 MB다.
## 빙고 칸을 채운 사진(0.2.6)도 칸마다 따로 남긴다: bingo_<판 번호>_<칸>.png. 도감의 사진은 더 잘 찍은 것으로 바뀌지만 이것은 그때 그대로다.
##   줄이지 않고 적는다: 칸 그림이라 줄여서 색이 섞이면 파일이 오히려 네 배로 커진다 (한 장 2KB쯤이 10KB쯤으로).

const PX := 5                    # 배경 한 칸
const SOFT := 3                  # 초점이 안 맞은 사진을 흐리는 정도

static var writing := {}         # 아직 적고 있는 파일 → {"task": WorkerThreadPool 작업 번호, "job": {"img": 그림, "ok": 다 적었는지}}
static var unsaved := {}         # 저장 공간이 없어 못 적은 사진 (파일 → 그림). 앱이 켜져 있는 동안은 이것을 보인다


## 저장 파일에 딸린 사진 폴더 (시험용 저장 파일은 제 폴더를 따로 쓴다).
static func dir_for(save_path: String) -> String:
	if save_path == Collection.DEFAULT_PATH:
		return "user://photos"
	return save_path.get_basename() + "_photos"


static func file_for(save_path: String, id: String, slot: String) -> String:
	return "%s/%s_%s.png" % [dir_for(save_path), id, slot]


## 빙고 칸을 채운 사진에 종 대신 쓰는 이름. 모습 대신에는 칸 번호를 쓴다.
static func bingo_id(card: int) -> String:
	return "bingo_%d" % card


## 사진을 남긴다. PNG로 누르는 데 폰에서 0.1초가 넘게 걸려서 다른 스레드에서 적는다(셔터를 누른 순간 멈칫하지 않게).
static func save(save_path: String, id: String, slot: String, img: Image) -> void:
	DirAccess.make_dir_recursive_absolute(dir_for(save_path))
	_start(file_for(save_path, id, slot), img)


static func _start(path: String, img: Image) -> void:
	finish(path)
	unsaved.erase(path)
	var job := {"img": img, "ok": false}
	writing[path] = {"task": WorkerThreadPool.add_task(_write.bind(job, path), true, "photo"), "job": job}


static func _write(job: Dictionary, path: String) -> void:
	job["ok"] = SafeFile.write(path, (job["img"] as Image).save_png_to_buffer())


## 적고 있는 사진을 다 적을 때까지 기다린다. path를 주면 그 사진만 (읽기 전, 앱을 벗어날 때, 끝낼 때).
static func finish(path := "") -> void:
	for p: String in writing.keys():
		if path in ["", p]:
			_collect(p)


static func _collect(path: String) -> void:
	WorkerThreadPool.wait_for_task_completion(writing[path]["task"])
	var job: Dictionary = writing[path]["job"]
	writing.erase(path)
	if not job["ok"]:
		unsaved[path] = job["img"]


## 못 적은 사진이 있는지. 아직 적고 있는 것은 기다리지 않는다.
static func has_unsaved() -> bool:
	for p: String in writing.keys():
		if WorkerThreadPool.is_task_completed(writing[p]["task"]):
			_collect(p)
	return not unsaved.is_empty()


## 못 적은 사진을 다시 적어 본다.
static func retry() -> void:
	for p: String in unsaved.keys():
		_start(p, unsaved[p])


## 남긴 사진. 없으면 null.
static func load_photo(save_path: String, id: String, slot: String) -> Image:
	var p := file_for(save_path, id, slot)
	finish(p)
	if unsaved.has(p):
		return (unsaved[p] as Image).duplicate()
	if not FileAccess.file_exists(p):
		return null
	var img := Image.new()
	return img if img.load(p) == OK else null


## 사진 한 장을 그린다.
##   scene_a, scene_b, mix: 구운 배경 두 장과 섞는 정도 (TimeOfDay.blend와 같다)
##   frame: 뷰파인더 (배경 칸)
##   birds: 뒤에서 앞으로 [{"img": 새 그림(칸 그림), "at": 그림 왼쪽 위(배경 칸), "flip": 좌우 바꿈, "cell": 새 한 칸이 배경 몇 칸}]
##   tint: 시간대 새 빛깔, specks: 흩날리는 것 [{"rect": Rect2(배경 칸), "color"}], sharp: 초점이 맞았는지
static func compose(scene_a: Image, scene_b: Image, mix: float, frame: Rect2, birds: Array, tint: Color, specks: Array, sharp: bool) -> Image:
	var side := roundi(frame.size.x * PX)
	# 배경: 괄호가 걸친 칸들을 오려 섞고 다섯 배로 키운 뒤, 칸 사이에 걸친 만큼 밀어 오린다
	var from := Vector2i(frame.position.floor())
	var cells := Rect2i(from, Vector2i((frame.end + Vector2(0.99, 0.99)).floor()) - from)
	var bg := _crop(scene_a, cells)
	if mix > 0.004:
		var over := _crop(scene_b, cells)
		_mix(bg, over, mix)
	bg.resize(cells.size.x * PX, cells.size.y * PX, Image.INTERPOLATE_NEAREST)
	var off := Vector2i(((frame.position - Vector2(from)) * PX).round())
	var out := Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	out.blit_rect(bg, Rect2i(off, Vector2i(side, side)), Vector2i.ZERO)
	for b: Dictionary in birds:
		var s: Image = (b["img"] as Image).duplicate()
		s.convert(Image.FORMAT_RGBA8)
		if tint != Color.WHITE:
			_tint(s, tint)
		if b["flip"]:
			s.flip_x()
		var k := float(b["cell"]) * PX
		s.resize(maxi(1, roundi(s.get_width() * k)), maxi(1, roundi(s.get_height() * k)), Image.INTERPOLATE_NEAREST)
		out.blend_rect(s, Rect2i(Vector2i.ZERO, s.get_size()), Vector2i(((Vector2(b["at"]) - frame.position) * PX).round()))
	for p: Dictionary in specks:
		var r: Rect2 = p["rect"]
		out.fill_rect(Rect2i(Vector2i(((r.position - frame.position) * PX).round()), Vector2i((r.size * PX).round())), p["color"])
	if not sharp:   # 초점이 안 맞았다: 줄였다 키워서 흐린다
		out.resize(maxi(1, side / SOFT / 2), maxi(1, side / SOFT / 2), Image.INTERPOLATE_BILINEAR)
		out.resize(side, side, Image.INTERPOLATE_BILINEAR)
	out.convert(Image.FORMAT_RGB8)
	return out


## 그림에서 칸들을 오린다. 장면 밖은 가장자리 색으로 채운다.
static func _crop(src: Image, r: Rect2i) -> Image:
	var img := src.get_region(r.intersection(Rect2i(Vector2i.ZERO, src.get_size())))
	img.convert(Image.FORMAT_RGBA8)
	if img.get_size() == r.size:
		return img
	var out := Image.create_empty(r.size.x, r.size.y, false, Image.FORMAT_RGBA8)
	for y in r.size.y:
		for x in r.size.x:
			var p := Vector2i(x, y) + r.position
			out.set_pixel(x, y, src.get_pixel(clampi(p.x, 0, src.get_width() - 1), clampi(p.y, 0, src.get_height() - 1)))
	return out


static func _mix(a: Image, b: Image, t: float) -> void:
	for y in a.get_height():
		for x in a.get_width():
			a.set_pixel(x, y, a.get_pixel(x, y).lerp(b.get_pixel(x, y), t))


static func _tint(img: Image, tint: Color) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.0:
				img.set_pixel(x, y, Color(c.r * tint.r, c.g * tint.g, c.b * tint.b, c.a))
