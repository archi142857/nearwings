class_name Collection
extends RefCounted
## 도감 기록: 종마다 처음 본 날(날짜만), 쌍안경으로 알아본 횟수('동정', 0.1.7까지 '봄'), 카메라로 찍은 횟수('사진').
## 둘 중 하나만 있어도 도감에 오르고, 둘 다 모이면 그 종 페이지가 완성된다(결정 기록 2026-11-04).
## 기기 안의 JSON 파일 하나에 저장한다. 위치 관련 값은 넣지 않는다(결정 기록 권장).
## 2단계 위젯도 같은 파일을 읽고 쓸 수 있게 단순한 JSON으로 둔다.
## 형식(2판): {"schema": 2, "species": {"pica_serica": {"first": "2026-11-04", "seen": 2, "photo": 3,
##   "seen_first": "2026-11-04", "photo_first": "2026-11-05", "shown": ["seen"]}}}
##   seen_first·photo_first: 그 도장을 처음 받은 날(도감 쪽 '처음 11월 4일'), shown: 도감 쪽에서 찍는 움직임을 이미 본 도장.
##   셋은 0.1.8에 더했고 없어도 읽는다(그 전 기록은 도장을 처음 받은 날 = 처음 본 날로 친다).
## 1판(0.1.6까지, 카메라만): {"schema": 1, "species": {id: {"first": 날짜, "count": 찍은 횟수}}} → 읽을 때 2판으로 옮긴다.

const SCHEMA := 2
const DEFAULT_PATH := "user://save.json"
## 바뀐 종 ID (옛 ID → 새 ID). 박새: 국가생물종목록 2025·IOC 14.2부터 Parus cinereus(일본박새를 합침, 05_도감 글).
const ALIASES := {"parus_minor": "parus_cinereus"}

var path := DEFAULT_PATH
var species := {}


func load_file(p: String = DEFAULT_PATH) -> void:
	path = p
	species = {}
	if not FileAccess.file_exists(p):
		return
	var json := JSON.new()   # 깨진 파일이어도 오류를 띄우지 않고 빈 도감으로 시작한다
	if json.parse(FileAccess.get_file_as_string(p)) != OK:
		return
	var parsed: Variant = json.data
	if not (parsed is Dictionary and parsed.get("species") is Dictionary):
		return
	var schema := int(parsed.get("schema", 0))
	if schema != 1 and schema != SCHEMA:
		return
	for id: String in parsed["species"]:
		var e: Variant = parsed["species"][id]
		if not e is Dictionary:
			continue
		var first := String(e.get("first", ""))
		var rec := {"first": first, "seen": 0, "photo": 0, "seen_first": "", "photo_first": "", "shown": []}
		if schema == 1:
			rec["photo"] = maxi(1, int(e.get("count", 1)))
		else:
			rec["seen"] = maxi(0, int(e.get("seen", 0)))
			rec["photo"] = maxi(0, int(e.get("photo", 0)))
			if e.get("shown") is Array:
				for st in e["shown"]:
					if String(st) in ["seen", "photo"] and not String(st) in rec["shown"]:
						rec["shown"].append(String(st))
		if rec["seen"] + rec["photo"] == 0:
			continue
		for key in ["seen", "photo"]:
			if int(rec[key]) > 0:
				rec[key + "_first"] = String(e.get(key + "_first", first))
		_merge(String(ALIASES.get(id, id)), rec)


## 같은 종이 옛 ID와 새 ID로 둘 다 있으면 합친다(처음 본 날은 이른 쪽).
func _merge(id: String, rec: Dictionary) -> void:
	if not species.has(id):
		species[id] = rec
		return
	var cur: Dictionary = species[id]
	cur["seen"] = int(cur["seen"]) + int(rec["seen"])
	cur["photo"] = int(cur["photo"]) + int(rec["photo"])
	for key in ["first", "seen_first", "photo_first"]:
		if rec[key] != "" and (cur[key] == "" or String(rec[key]) < String(cur[key])):
			cur[key] = rec[key]
	for st in rec["shown"]:
		if not st in cur["shown"]:
			cur["shown"].append(st)


## 임시 파일에 쓴 뒤 바꿔치기해서, 쓰다가 꺼져도 이전 기록이 남게 한다.
func save() -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"schema": SCHEMA, "species": species}, " ", true))
	f.close()
	return DirAccess.rename_absolute(tmp, path) == OK


## 쌍안경으로 알아봤다('동정').
## 돌려주는 값: {"new": 도감에 처음 오름, "stamp": 이 도장이 처음, "complete": 이번에 페이지가 완성됨, "count": 본 횟수}
func see(id: String, date: String) -> Dictionary:
	return _add(id, "seen", date)


## 카메라로 찍었다('사진'). 돌려주는 값은 see와 같고 count는 찍은 횟수.
func photo(id: String, date: String) -> Dictionary:
	return _add(id, "photo", date)


func _add(id: String, key: String, date: String) -> Dictionary:
	var is_new := not species.has(id)
	if is_new:
		species[id] = {"first": date, "seen": 0, "photo": 0, "seen_first": "", "photo_first": "", "shown": []}
	var e: Dictionary = species[id]
	var first_stamp := int(e[key]) == 0
	e[key] = int(e[key]) + 1
	if first_stamp:
		e[key + "_first"] = date
	var complete := first_stamp and int(e["seen"]) > 0 and int(e["photo"]) > 0
	return {"new": is_new, "stamp": first_stamp, "complete": complete, "count": e[key]}


func is_found(id: String) -> bool:
	return species.has(id)


func has_seen(id: String) -> bool:
	return int(entry(id).get("seen", 0)) > 0


func has_photo(id: String) -> bool:
	return int(entry(id).get("photo", 0)) > 0


## '동정'과 '사진'이 다 모였다.
func is_complete(id: String) -> bool:
	return has_seen(id) and has_photo(id)


func found_count() -> int:
	return species.size()


func complete_count() -> int:
	var n := 0
	for id in species:
		if is_complete(id):
			n += 1
	return n


func entry(id: String) -> Dictionary:
	return species.get(id, {})


## 도감 쪽에서 아직 찍는 움직임을 보여 주지 않은 도장 (seen, photo 차례).
func unshown(id: String) -> Array[String]:
	var out: Array[String] = []
	var e := entry(id)
	for key in ["seen", "photo"]:
		if int(e.get(key, 0)) > 0 and not key in e.get("shown", []):
			out.append(key)
	return out


## 도감 쪽에서 그 도장을 찍는 움직임을 보여 줬다.
func mark_shown(id: String, key: String) -> void:
	var e := entry(id)
	if e.is_empty():
		return
	if not e.has("shown"):
		e["shown"] = []
	if not key in e["shown"]:
		e["shown"].append(key)


static func today() -> String:
	return Time.get_date_string_from_system()
