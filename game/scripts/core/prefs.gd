class_name Prefs
extends RefCounted
## 사용자가 고르는 설정: 소리 크기 셋(0~1, 열 단계), 진동, 언어(Texts.LANGUAGES), 시험용 표시. 설정 화면(ui/settings_ui.gd)에서 바꾸고 App.pref()로 읽는다.
## 도감 기록(save.json)과 다른 파일에 둬서, 이 파일이 깨져도 도감은 그대로다.

const PATH := "user://prefs.json"
const STEPS := 10   # 소리 크기의 단계
const DEFAULTS := {"music": 1.0, "ambience": 1.0, "sfx": 1.0, "haptics": true, "language": "", "debug": false}

var path := PATH
var values := DEFAULTS.duplicate()


## 파일을 읽는다. 파일이 없거나 깨졌거나 값이 이상하면 처음 값을 쓴다.
func load_file(p: String = path) -> void:
	path = p
	values = DEFAULTS.duplicate()
	var data := SafeFile.read_json(p, func(_d: Dictionary) -> bool: return true)
	for key: String in DEFAULTS:
		put(key, data.get(key))


## 값을 바꾼다. 바뀌었으면 true. 종류가 다른 값은 받지 않는다.
func put(key: String, value: Variant) -> bool:
	if DEFAULTS[key] is bool:
		if not value is bool:
			return false
	elif DEFAULTS[key] is String:
		if not (value is String and Texts.LANGUAGES.has(value)):
			return false
	elif value is float or value is int:
		value = snappedf(clampf(value, 0.0, 1.0), 1.0 / STEPS)
	else:
		return false
	if values[key] == value:
		return false
	values[key] = value
	return true


func save() -> bool:
	return SafeFile.write_json(path, values)
