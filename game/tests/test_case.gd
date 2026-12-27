extends RefCounted
## 단위 시험의 바탕. 실패를 모아 두었다가 실행기(run_tests.gd)가 보고한다.

const ART := "res://../art/"

var failures: Array[String] = []
var current := ""


## 시험이 적은 파일과 곁의 것(SafeFile)을 지운다.
func wipe(path: String) -> void:
	for tail: String in ["", ".tmp", ".bak", ".broken", ".tmp.broken", ".bak.broken"]:
		if FileAccess.file_exists(path + tail):
			DirAccess.remove_absolute(path + tail)


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append("%s: %s" % [current, msg])


func eq(a: Variant, b: Variant, msg := "") -> void:
	check(a == b, "%s (값 %s, 기대 %s)" % [msg, str(a), str(b)])


func near(a: float, b: float, eps: float, msg := "") -> void:
	check(absf(a - b) <= eps, "%s (값 %s, 기대 %s ± %s)" % [msg, str(a), str(b), str(eps)])


## 디자인 세션이 준 기준 그림.
func _ref(name: String, dir := "binoculars/") -> Image:
	var img := Image.load_from_file(ProjectSettings.globalize_path(ART + dir + name))
	img.convert(Image.FORMAT_RGBA8)
	return img


## 크기와 칸마다 색이 같은지(투명한 칸은 색을 보지 않는다). 다르면 처음 몇 곳을 알린다.
func same(got: Image, want: Image, what: String) -> void:
	if got.get_size() != want.get_size():
		check(false, "%s: 크기 %s, 원본 %s" % [what, str(got.get_size()), str(want.get_size())])
		return
	var bad := 0
	var first := ""
	for y in want.get_height():
		for x in want.get_width():
			var a := got.get_pixel(x, y)
			var b := want.get_pixel(x, y)
			var differ := (a.a8 != b.a8) or (b.a8 > 0 and (a.r8 != b.r8 or a.g8 != b.g8 or a.b8 != b.b8))
			if differ:
				bad += 1
				if bad <= 3:
					first += " (%d,%d) %s≠%s" % [x, y, a.to_html(), b.to_html()]
	check(bad == 0, "%s: %d칸 다르다%s" % [what, bad, first])
