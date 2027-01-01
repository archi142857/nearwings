class_name Diary
extends RefCounted
## 관찰 일지의 기록: 쌍안경으로 알아보거나 사진을 찍은 새를 날마다, 시간대(새벽, 낮, 해 질 녘, 밤)마다 만난 차례로 적는다. 그날 새로 찾은 새와 처음 본 행동도 적는다.
## 장소는 적지 않는다. 위치는 물론이고 게임 속 장소도 그렇다(결정 기록 2026-11-04). 0.6.0 앞의 날은 비어 있다.
## 하루: {"date": "2027-01-14", "met": {시간대: [종, …]}, "new": [종, …], "acts": [[종, 행동], …]}
## 오늘 것은 도감 기록(save.json의 "days")에 있고, 지나간 날은 곁의 파일(save_days.json)에 둔다: {"days": [날짜 차례]}. 날이 쌓여도 셔터를 누를 때마다
## 적는 양과 켤 때 읽는 양이 늘지 않는다. 곁의 파일은 날이 바뀐 뒤 처음 저장할 때와 일지를 펼 때만 읽는다.

var days: Array[Dictionary] = []   # 아직 곁의 파일로 옮기지 않은 날들. 마지막에 적은 날이 맨 뒤다


## 그날 그 시간대에 만난 새를 적는다. 같은 새는 한 시간대에 한 번만. first: 그날 새로 찾은 새다. act: 처음 본 행동 (없으면 "").
func note(id: String, date: String, phase: String, first := false, act := "") -> void:
	if days.is_empty() or days[-1]["date"] != date:
		days.append(_new_day(date))
	_add(days[-1], {"met": {phase: [id]}, "new": [id] if first else [], "acts": [[id, act]] if act != "" else []})


## 지나간 날들을 곁의 파일(at)로 옮긴다. 적지 못하면 그대로 들고 있다가 다음에 다시 옮긴다.
func move(at: String) -> bool:
	if days.size() < 2:
		return true
	var old := _past(at)
	for d: Dictionary in days.slice(0, -1):
		_put(old, d)
	if not SafeFile.write_json(at, {"days": old}):
		return false
	days.assign([days[-1]])
	return true


## 적은 날들 모두, 앞날부터. at: 곁의 파일.
func all(at: String) -> Array[Dictionary]:
	var out := _past(at)
	for d in days:
		_put(out, d)
	return out


static func _past(at: String) -> Array[Dictionary]:
	return read(SafeFile.read_json(at, func(d: Dictionary) -> bool: return d.get("days") is Array).get("days"))


## 파일에 적힌 날들. 모양이 이상한 것은 뺀다.
static func read(v: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d: Variant in _items(v):
		if d is Dictionary and _is_date(d.get("date")):
			_put(out, d)
	return out


## 하루를 날짜 차례에 맞게 넣는다. 같은 날이 있으면 합친다: 시계를 되돌렸거나, 옮기던 사이에 꺼졌을 때.
static func _put(list: Array[Dictionary], day: Dictionary) -> void:
	var d := _new_day(day["date"])
	_add(d, day)
	if d["met"].is_empty():
		return
	var i := list.size()
	while i > 0 and list[i - 1]["date"] > d["date"]:
		i -= 1
	if i > 0 and list[i - 1]["date"] == d["date"]:
		_add(list[i - 1], d)
	else:
		list.insert(i, d)


static func _new_day(date: String) -> Dictionary:
	return {"date": date, "met": {}, "new": [], "acts": []}


## more에 적힌 것을 day에 더한다. 이미 있는 것은 두 번 적지 않는다.
static func _add(day: Dictionary, more: Dictionary) -> void:
	var met: Variant = more.get("met")
	for phase: String in Here.PHASES:
		for id: Variant in _items(met.get(phase) if met is Dictionary else null):
			if id is String:
				_once(day["met"].get_or_add(phase, []), _now(id))
	for id: Variant in _items(more.get("new")):
		if id is String:
			_once(day["new"], _now(id))
	for a: Variant in _items(more.get("acts")):
		if a is Array and a.size() == 2 and a[0] is String and a[1] is String:
			_once(day["acts"], [_now(a[0]), a[1]])


static func _once(list: Array, v: Variant) -> void:
	if not v in list:
		list.append(v)


static func _items(v: Variant) -> Array:
	return v if v is Array else []


## 바뀐 종 ID는 새 ID로 읽는다.
static func _now(id: String) -> String:
	return Collection.ALIASES.get(id, id)


static func _is_date(v: Variant) -> bool:
	if not v is String:
		return false
	var p: PackedStringArray = v.split("-")
	return p.size() == 3 and v == "%04d-%02d-%02d" % [int(p[0]), clampi(int(p[1]), 1, 12), clampi(int(p[2]), 1, 31)]
