class_name Collection
extends RefCounted
## 도감 기록: 종마다 처음 본 날(날짜만), 쌍안경으로 알아본 횟수('관찰', 0.1.7까지 '봄', 0.2.5까지 '동정'), 카메라로 찍은 횟수('사진').
## 둘 중 하나만 있어도 도감에 오르고, 둘 다 모이면 그 종 페이지가 완성된다(결정 기록 2026-11-04).
## 기기 안의 JSON 파일 하나에 저장한다. 위치 관련 값은 넣지 않는다(결정 기록 권장).
## 2단계 위젯도 같은 파일을 읽고 쓸 수 있게 단순한 JSON으로 둔다.
## 형식(2판): {"schema": 2, "species": {"pica_serica": {"first": "2026-11-04", "seen": 2, "photo": 3,
##   "seen_first": "2026-11-04", "photo_first": "2026-11-05", "shown": ["seen"]}}}
##   seen_first·photo_first: 그 도장을 처음 받은 날(도감 쪽 '처음 11월 4일'), shown: 도감 쪽에서 찍는 움직임을 이미 본 도장.
##   셋은 0.1.8에 더했고 없어도 읽는다(그 전 기록은 도장을 처음 받은 날 = 처음 본 날로 친다).
## 1판(0.1.6까지, 카메라만): {"schema": 1, "species": {id: {"first": 날짜, "count": 찍은 횟수}}} → 읽을 때 옮긴다.
## 3판(0.2.0)에서 더한 것. 없어도 읽는다:
##   종마다 "slots": {"perch"|"fly"|"common"|"special": {"stars": 0~3, "n": 찍은 횟수, "date", "lens", "phase", "season"}}
##     (칸마다 가장 잘 찍은 사진의 값. 사진 파일은 PhotoStore), "watched": 쌍안경으로 지켜본 행동 id들,
##     "met": 그 종을 찍은 적이 있는 시간대와 계절들(0.2.2). 칸의 사진이 바뀌어도 줄지 않는다. 없으면 칸에 남은 사진으로 채운다
##   맨 위 "bingo": {"card": 판 번호, "tasks": 그 판의 아홉 목표, "done": [아홉 칸], "marks": [칸마다 그 칸을 채운 사진], "lines": 지금까지 채운 줄, "full": 다 채운 판},
##     marks(0.2.6)의 하나는 {"id": 종, "slot": 모습, "date": 날}. 빈칸이거나 0.2.5까지 채워서 모르는 칸은 {}. 그 사진은 PhotoStore에 있다
##     tasks가 없으면 장소가 하천 공원뿐일 때 받은 판이다
##   "stickers": {스티커: 붙인 날}, "cover": 고른 표지 색(Covers), "tips": 이미 본 안내들,
##   "goals_new": 도감의 '목표'에 아직 안 본 것(채운 줄, 스티커, 표지 색)이 있다,
##   "peeked": 광고를 보고 색을 미리 본 새들(0.2.4). 아직 못 찾은 새의 단서 쪽에서 그림자 대신 제 색으로 보인다
##   "month": 마지막으로 공원을 본 달(0.2.6, 1~12). 달이 바뀌며 달라진 새를 알릴 때 견준다. 없으면 0
##   "place": 마지막에 간 장소(Places.ORDER의 하나). 다음에 켜면 거기서 시작한다. 고른 게임 속 장소이고 사용자가 있는 곳과는 상관없다
## 지나간 빙고판(0.2.6)은 곁의 파일(save_boards.json)에 둔다: {"boards": [{"card", "tasks": 그때의 아홉 목표, "done", "marks"}, ...]}.
##   판이 쌓여도 셔터를 누를 때마다 적는 양과 켤 때 읽는 양이 늘지 않게 따로 두고, 다음 판으로 넘길 때와 지난 판을 볼 때만 읽는다
## 관찰 일지(0.6.0)도 그렇다: 맨 위 "days"에 오늘, 곁의 save_days.json에 지나간 날들 (core/diary.gd)

const SCHEMA := 3
const DEFAULT_PATH := "user://save.json"
## 바뀐 종 ID (옛 ID → 새 ID). 박새: 국가생물종목록 2025·IOC 14.2부터 Parus cinereus(일본박새를 합침, 05_도감 글).
const ALIASES := {"parus_minor": "parus_cinereus"}

var path := DEFAULT_PATH
var species := {}
var bingo := {}
var stickers := {}
var cover := Covers.PLAIN
var tips: Array[String] = []
var goals_new := false
var peeked: Array[String] = []
var month := 0
var place := Places.HOME
var diary: Diary             # 관찰 일지
var unsaved := false         # 마지막 저장이 안 됐다 (저장 공간이 꽉 찼을 때)
var later := false           # 적을 것이 있지만 급하지 않다 (본 안내, 공원을 본 달, 간 장소). 다음에 저장할 때나 앱을 떠날 때 적는다 (main._save_again)


func _init() -> void:
	_clear()


func _clear() -> void:
	species = {}
	bingo = new_bingo(0)
	stickers = {}
	cover = Covers.PLAIN
	tips = []
	goals_new = false
	peeked = []
	month = 0
	place = Places.HOME
	diary = Diary.new()


static func new_bingo(card: int, lines := 0, full := 0) -> Dictionary:
	return {"card": card, "tasks": Bingo.card(card), "done": [false, false, false, false, false, false, false, false, false],
			"marks": [{}, {}, {}, {}, {}, {}, {}, {}, {}], "lines": lines, "full": full}


func load_file(p: String = DEFAULT_PATH) -> void:
	path = p
	unsaved = false
	later = false
	_clear()
	var parsed := SafeFile.read_json(p, _is_record)
	if parsed.is_empty():
		return
	var schema := int(parsed["schema"])
	_load_extras(parsed)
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
		rec["slots"] = _read_slots(e.get("slots"))
		rec["watched"] = []
		if e.get("watched") is Array:
			for a in e["watched"]:
				rec["watched"].append(String(a))
		rec["met"] = []
		if e.get("met") is Array:
			for t in e["met"]:
				if t is String:
					_meet(rec, t)
		for s: Dictionary in rec["slots"].values():
			_meet(rec, s["phase"])
			_meet(rec, s["season"])
		_merge(String(ALIASES.get(id, id)), rec)


## 읽은 내용이 도감 기록인지.
static func _is_record(data: Dictionary) -> bool:
	var schema: Variant = data.get("schema")
	return data.get("species") is Dictionary and schema is float and schema >= 1.0 and schema <= SCHEMA


## 빙고, 스티커, 표지 색, 본 안내. 모양이 이상하면 처음 값으로 둔다.
func _load_extras(parsed: Dictionary) -> void:
	var board := _read_board(parsed.get("bingo"))
	if not board.is_empty():
		bingo = new_bingo(board["card"], maxi(0, int(parsed["bingo"].get("lines", 0))), maxi(0, int(parsed["bingo"].get("full", 0))))
		bingo.merge({"tasks": board["tasks"], "done": board["done"], "marks": board["marks"]}, true)
	if parsed.get("stickers") is Dictionary:
		for id in parsed["stickers"]:
			stickers[String(id)] = String(parsed["stickers"][id])
	choose_cover(String(parsed.get("cover", Covers.PLAIN)))
	goals_new = parsed.get("goals_new", false) == true
	month = clampi(int(parsed["month"]), 0, 12) if parsed.get("month") is float else 0
	place = parsed["place"] if parsed.get("place") in Places.open() else Places.HOME
	if parsed.get("tips") is Array:
		for t in parsed["tips"]:
			tips.append(String(t))
	if parsed.get("peeked") is Array:
		for id in parsed["peeked"]:
			if id is String:
				peek(ALIASES.get(id, id))
	diary.days = Diary.read(parsed.get("days"))


## 적어 둔 빙고판 하나: {"card", "tasks", "done", "marks"}. 모양이 이상하면 빈 사전.
static func _read_board(v: Variant) -> Dictionary:
	if not (v is Dictionary and _nine(v.get("done"))):
		return {}
	var n := maxi(0, int(v.get("card", 0)))
	var empty := new_bingo(n)
	var kept: bool = _nine(v.get("tasks")) and v["tasks"].all(func(t: Variant) -> bool: return t is String and Bingo.TASKS.has(t))
	var out := {"card": n, "tasks": v["tasks"] if kept else Bingo.card(n, [Places.HOME]), "done": empty["done"], "marks": empty["marks"]}
	for i in 9:
		out["done"][i] = v["done"][i] is bool and v["done"][i]
		var m: Variant = v["marks"][i] if _nine(v.get("marks")) else {}
		if out["done"][i] and m is Dictionary and m.get("id") is String:
			out["marks"][i] = {"id": String(ALIASES.get(m["id"], m["id"])), "slot": String(m.get("slot", "")), "date": String(m.get("date", ""))}
	return out


static func _nine(v: Variant) -> bool:
	return v is Array and v.size() == 9


static func _read_slots(v: Variant) -> Dictionary:
	var out := {}
	if not v is Dictionary:
		return out
	for slot in Shot.SLOTS:
		var s: Variant = v.get(slot)
		if s is Dictionary:
			out[slot] = {"stars": clampi(int(s.get("stars", 0)), 0, 3), "n": maxi(1, int(s.get("n", 1))),
					"date": String(s.get("date", "")), "lens": clampi(int(s.get("lens", 0)), 0, Shot.LENSES.size() - 1),
					"phase": String(s.get("phase", "")), "season": String(s.get("season", "")),
					"swim": s.get("swim", false) == true, "fresh": s.get("fresh", false) == true}
	return out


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
	for key in ["shown", "watched", "met"]:
		for st in rec[key]:
			if not st in cur[key]:
				cur[key].append(st)
	for slot in rec["slots"]:
		if not cur["slots"].has(slot) or int(rec["slots"][slot]["stars"]) > int(cur["slots"][slot]["stars"]):
			cur["slots"][slot] = rec["slots"][slot]


## 적지 못했으면 false이고 앞의 기록은 그대로다. 늘 전부를 적으므로, 다음에 적히면 그사이의 것도 다 남는다.
func save() -> bool:
	var moved := diary.move(_days_path())
	unsaved = not SafeFile.write_json(path, {"schema": SCHEMA, "species": species, "bingo": bingo, "stickers": stickers, "cover": cover, "tips": tips,
			"goals_new": goals_new, "peeked": peeked, "month": month, "place": place, "days": diary.days}) or not moved
	later = false
	return not unsaved


## 쌍안경으로 알아봤다('관찰'). phase: 그때의 시간대. 안 주면 관찰 일지에는 적지 않는다.
## 돌려주는 값: {"new": 도감에 처음 오름, "stamp": 이 도장이 처음, "complete": 이번에 페이지가 완성됨, "count": 본 횟수}
func see(id: String, date: String, phase := "") -> Dictionary:
	return _add(id, "seen", date, phase)


## 카메라로 찍었다('사진'). 돌려주는 값은 see와 같고 count는 찍은 횟수.
func photo(id: String, date: String, phase := "") -> Dictionary:
	return _add(id, "photo", date, phase)


func _add(id: String, key: String, date: String, phase: String) -> Dictionary:
	var is_new := not species.has(id)
	if phase != "":
		diary.note(id, date, phase, is_new)
	if is_new:
		species[id] = {"first": date, "seen": 0, "photo": 0, "seen_first": "", "photo_first": "", "shown": [], "slots": {}, "watched": [], "met": []}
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


## '관찰'과 '사진'이 다 모였다.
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


# ---- 사진 네 칸 ----

## 찍은 사진을 그 종의 칸(slot)에 넣는다. photo()로 도감에 올린 뒤에 부른다. 칸에는 별이 더 많은 사진이 남는다.
## 별이 같으면 먼저 찍은 것을 두고, 바꿀지는 크게 본 화면에서 고른다(swap_shot).
## 돌려주는 값: {"new": 이 칸이 처음, "keep": 이 사진을 칸에 남긴다, "gain": 늘어난 별, "full": 이번에 네 칸이 다 찼다, "rec": 이 사진의 기록}
func add_shot(id: String, slot: String, stars: int, info: Dictionary) -> Dictionary:
	var slots: Dictionary = species[id]["slots"]
	var first := not slots.has(slot)
	var old := 0 if first else int(slots[slot]["stars"])
	var n := 0 if first else int(slots[slot]["n"])
	var keep := first or stars > old
	_meet(species[id], info.get("phase", ""))
	_meet(species[id], info.get("season", ""))
	var rec := {"stars": stars, "n": n + 1, "date": info.get("date", ""), "lens": info.get("lens", 0),
			"phase": info.get("phase", ""), "season": info.get("season", ""), "swim": info.get("swim", false), "fresh": true}
	if keep:
		slots[slot] = rec
	else:
		slots[slot]["n"] = n + 1
	return {"new": first, "keep": keep, "gain": maxi(0, stars - old), "full": first and slots.size() == Shot.SLOTS.size(), "rec": rec}


## 칸의 사진을 방금 찍은 사진으로 바꾼다 (별이 같을 때 고를 수 있다). rec: add_shot이 돌려준 기록.
func swap_shot(id: String, slot: String, rec: Dictionary) -> void:
	species[id]["slots"][slot] = rec.merged({"fresh": false}, true)   # 크게 보면서 바꾸니 벌써 본 사진이다


func slot(id: String, name: String) -> Dictionary:
	return entry(id).get("slots", {}).get(name, {})


func has_slot(id: String, name: String) -> bool:
	return not slot(id, name).is_empty()


## 도감에서 아직 안 본 새 사진이 있는지.
func has_fresh(id: String) -> bool:
	return entry(id).get("slots", {}).values().any(func(s: Dictionary) -> bool: return s.get("fresh", false))


## 도감에 아직 안 본 것이 있는지: 새 사진, 새 도장, 목표.
func has_news() -> bool:
	return goals_new or species.keys().any(func(id: String) -> bool: return has_fresh(id) or not unshown(id).is_empty())


## 스티커를 붙인다.
func add_sticker(id: String, date: String) -> void:
	stickers[id] = date
	goals_new = true


## 그 종의 사진 쪽을 봤다. 새로 본 사진이 있었으면 true.
func see_photos(id: String) -> bool:
	var had := has_fresh(id)
	for s: Dictionary in entry(id).get("slots", {}).values():
		s["fresh"] = false
	return had


## 네 칸이 다 찼다.
func is_full(id: String) -> bool:
	return entry(id).get("slots", {}).size() == Shot.SLOTS.size()


func stars_of(id: String) -> int:
	var n := 0
	for s: Dictionary in entry(id).get("slots", {}).values():
		n += int(s["stars"])
	return n


func total_stars() -> int:
	var n := 0
	for id in species:
		n += stars_of(id)
	return n


func full_count() -> int:
	var n := 0
	for id in species:
		n += int(is_full(id))
	return n


func seen_count() -> int:
	var n := 0
	for id in species:
		n += int(has_seen(id))
	return n


## 그때(시간대나 계절) 찍은 적이 있다고 적는다.
static func _meet(rec: Dictionary, when: String) -> void:
	if (when in Arrivals.PHASES or when in Seasons.ORDER) and not when in rec["met"]:
		rec["met"].append(when)


## 그때(시간대나 계절) 찍은 적이 있는 종의 수. 칸에 남은 사진이 바뀌어도 줄지 않는다.
func met_count(when: String) -> int:
	var n := 0
	for id in species:
		n += int(when in species[id].get("met", []))
	return n


## 쌍안경으로 그 행동을 지켜봤다: 도감의 빈칸에 이름이 적힌다. 처음이면 true이고 관찰 일지에도 적는다 (date와 phase를 줄 때).
func watch(id: String, act: String, date := "", phase := "") -> bool:
	if not species.has(id) or act in species[id]["watched"]:
		return false
	species[id]["watched"].append(act)
	if phase != "":
		diary.note(id, date, phase, false, act)
	return true


func has_watched(id: String, act: String) -> bool:
	return act in entry(id).get("watched", [])


# ---- 빙고, 안내 ----

## 지금 하는 빙고판. past_boards의 하나와 같은 모양이다.
func board() -> Dictionary:
	return {"card": int(bingo["card"]), "tasks": bingo["tasks"], "done": bingo["done"], "marks": bingo["marks"]}


## 이 사진으로 채운 빙고 칸들을 적는다. shot: Bingo.matches가 보는 것과 date(찍은 날).
## 돌려주는 값: {"cells": [이번에 채운 칸], "lines": 이번에 는 줄, "full": 이번에 다 찼다, "covers": 이번에 열린 표지 색}
func mark_bingo(shot: Dictionary) -> Dictionary:
	var done: Array = bingo["done"]
	var tasks: Array = bingo["tasks"]
	var before := Bingo.line_count(done)
	var cells: Array[int] = []
	for i in 9:
		if not done[i] and Bingo.matches(tasks[i], shot):
			done[i] = true
			bingo["marks"][i] = {"id": shot.get("id", ""), "slot": shot.get("slot", ""), "date": shot.get("date", "")}
			cells.append(i)
	var lines := Bingo.line_count(done) - before
	var full := not cells.is_empty() and not false in done
	var covers := Covers.opened(int(bingo["lines"]), int(bingo["lines"]) + lines)
	bingo["lines"] = int(bingo["lines"]) + lines
	bingo["full"] = int(bingo["full"]) + int(full)
	goals_new = goals_new or lines > 0
	return {"cells": cells, "lines": lines, "full": full, "covers": covers}


## 다음 판으로 넘어간다 (한 줄이라도 채운 뒤에). 이 판은 지난 판으로 남긴다. 저장 공간이 꽉 차서 남기지 못하면 넘어가지 않고 false.
func next_bingo() -> bool:
	var boards := past_boards()
	boards.append(board())
	if not SafeFile.write_json(_boards_path(), {"boards": boards}):
		return false
	bingo = new_bingo(int(bingo["card"]) + 1, int(bingo["lines"]), int(bingo["full"]))
	return true


## 지나간 빙고판들, 앞의 것부터 (_read_board). 0.2.5까지 지나간 판은 남아 있지 않다.
func past_boards() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for b: Variant in SafeFile.read_json(_boards_path(), func(d: Dictionary) -> bool: return d.get("boards") is Array).get("boards", []):
		var board := _read_board(b)
		if not board.is_empty() and int(board["card"]) < int(bingo["card"]):   # 지금 판을 남기고 도감을 적기 전에 꺼졌으면 지금 판도 들어 있다
			out.append(board)
	return out


func _boards_path() -> String:
	return path.get_basename() + "_boards.json"


## 관찰 일지에 적은 날들 모두, 앞날부터 (Diary).
func diary_days() -> Array[Dictionary]:
	return diary.all(_days_path())


func _days_path() -> String:
	return path.get_basename() + "_days.json"


## 지금까지 채운 빙고 줄로 그 표지 색이 열렸는지.
func cover_open(id: String) -> bool:
	return Covers.has(id) and int(bingo["lines"]) >= Covers.need(id)


## 표지 색을 고른다. 아직 안 열린 색이면 그대로 두고 false.
func choose_cover(id: String) -> bool:
	if not cover_open(id):
		return false
	cover = id
	return true


## 아직 못 찾은 새의 색을 미리 봤다. 찾은 것으로 치지 않는다.
func peek(id: String) -> void:
	if not id in peeked:
		peeked.append(id)


func has_peeked(id: String) -> bool:
	return id in peeked


## 그 안내를 아직 안 봤으면 본 것으로 적고 true.
func take_tip(id: String) -> bool:
	if id in tips:
		return false
	tips.append(id)
	later = true
	return true


static func today() -> String:
	return Time.get_date_string_from_system()
