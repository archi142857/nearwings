extends RefCounted
## 단위 시험의 바탕. 실패를 모아 두었다가 실행기(run_tests.gd)가 보고한다.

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
