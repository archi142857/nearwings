class_name SpeciesDB
extends RefCounted
## 종 목록(data/species.json)과 종마다의 그림.
## 그림 이름 규칙: <종ID>.png(앉은 자세), <종ID>_fly1.png·_fly2.png(날개 올림·내림, 크기가 같다), <종ID>_swim.png(헤엄, 있는 종만).
## 행동 그림은 <종ID>_<행동>1.png·2.png(두 장은 크기와 발 자리가 같다)이고 때와 차례는 data/life.json에 있다(load_life).
## 물 위와 뭍에서 모습이 다른 행동은 물 위 그림(<종ID>_<행동>_water1.png·2.png)이 따로 있다.
## 놀라면 잠수하는 새는 잠수하는 그림(<종ID>_dive1.png·2.png)이 따로 있고 발끝 점은 life.json의 dive에 있다.
## 철마다 모습이 다른 새는 그림을 한 벌 더 둔다. 종ID 뒤에 '-모습'을 붙인다(<종ID>-winter.png, <종ID>-winter_fly1.png, <종ID>-winter_<행동>1.png).
## 어느 달에 그 모습인지는 data/life.json의 looks에 있고 dress()가 그달의 그림을 입힌다. 이름을 붙이지 않은 그림이 나머지 달의 모습이다.
## 수채 도판(assets/plates/<종ID>.webp)은 크기가 커서 경로만 적어 두고(sp["plate"], 없으면 "") 도감이 붙일 때 읽는다.

const BIRD_DIR := "res://assets/birds/"
const PLATE_DIR := "res://assets/plates/"
const FLIGHT_TYPES := ["undulating", "direct", "slow"]
const SMALL_CM := 20.0          # 이보다 작은 새는 폴짝폴짝 뛰고, 큰 새는 걷는다. 다르게 다니는 새는 species.json의 gait
const FEET_KEYS := ["feet_row", "feet_x", "fly_feet_row"]   # 모습마다 다를 수 있는 발 자리 (species.json, life.json의 looks)

var list: Array[Dictionary] = []
var by_id := {}


func load_file(path: String) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for s: Dictionary in data["species"]:
		var id: String = s["id"]
		s["tex"] = _poses(BIRD_DIR + id)
		var plate := PLATE_DIR + id + ".webp"
		s["plate"] = plate if ResourceLoader.exists(plate) else ""
		list.append(s)
		by_id[id] = s


## 앉고 날고 헤엄치는 그림. base: 그림 경로에서 종ID(와 모습)까지.
static func _poses(base: String) -> Dictionary:
	var swim := base + "_swim.png"
	return {"stand": load(base + ".png"), "swim": load(swim) if ResourceLoader.exists(swim) else null,
			"fly": [load(base + "_fly1.png"), load(base + "_fly2.png")]}


## 행동 한 바퀴의 길이 (초).
static func loop_sec(act: Dictionary) -> float:
	return act["seq"].reduce(func(ms: float, s: Array) -> float: return ms + float(s[1]), 0.0) / 1000.0


static func _pair(base: String) -> Array:
	return [load(base + "1.png"), load(base + "2.png")]


## 도감 글을 종마다 sp["text"][언어]에 붙인다: length(몸길이), status(상태), note(상태의 괄호 설명), desc(설명).
## 한국어 data/dex_ko.json = `05_도감 글.md`(상태는 '텃새(…)'처럼 괄호 설명이 붙어 있어 나눈다),
## 영어 data/dex_en.json. 없는 종은 빈 글.
func load_text(path: String, lang := "ko") -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var all: Dictionary = data.get("species", {})
	for sp in list:
		var t: Dictionary = all.get(sp["id"], {})
		var status := String(t.get("status", ""))
		var note := String(t.get("note", ""))
		var i := status.find("(")
		if i > 0 and note == "":
			note = status.substr(i)
			status = status.substr(0, i)
		if not sp.has("text"):
			sp["text"] = {}
		sp["text"][lang] = {"length": String(t.get("length", "")), "status": status, "note": note, "desc": String(t.get("desc", ""))}


## 들판 자료(data/life.json)를 종마다 붙인다: months_at(장소마다, 달마다 볼 만한 정도 0~5), active(시간대마다 움직이는 정도 0~3),
## wary(예민한 정도), mark(구별 포인트), points(그것이 그림 어디에 있는지), hint(못 찾았을 때의 단서), pass(지나가기만 하는 비율), acts(행동).
## 그림이 아직 없는 행동은 뺀다. 그래도 도감 칸은 있어야 하니 sp["act_info"]에는 다 남긴다: {"common": ..., "special": ...}.
## 물 위 그림이 따로 있는 행동은 그림과 발끝 점만 바꾼 것을 act["wet"]에 넣는다.
## 행동의 when에는 그 행동을 하는 시간대 이름과 달(1~12)을 함께 적는다. 시간대가 없으면 아무 시간대나, 달이 없으면 아무 달이나 한다.
## 종의 night_on은 밤에 앉는 횃대 종류들(없으면 앉던 데 다), alone은 혼자 지내서 같은 종이 둘 오지 않는 달들, looks는 철마다 다른 모습이다: {모습: {months: 그 모습인 달들, 발 자리, acts: 행동마다의 발끝 점, mark: 그 모습일 때만 쓰는 구별 포인트}}.
## 물에서 놀라면 날지 않고 잠수하는 새는 dive에 그 그림의 발끝 점(행동의 feet와 같은 뜻)이 있다. 두 장의 맨 아랫줄은 물결이다.
## 누가 오는지는 그 장소의 달(months_in)로 정하고, 도감의 열두 달 막대와 달이 바뀐 알림은 갈 수 있는 장소(places) 가운데 가장 큰 값 sp["months"]를 쓴다.
## 아직 갈 수 없는 장소의 횃대는 앉는 곳(perches)과 행동이 나오는 횃대(on)에서 뺀다.
func load_life(path: String, places := Places.open()) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var all: Dictionary = data["species"]
	for sp in list:
		var d: Dictionary = all.get(sp["id"], {})
		for key in ["active", "wary", "mark", "points", "hint", "pass", "night_on", "looks"]:
			if d.has(key):
				sp[key] = d[key]
		put_months(sp, d.get("months", {}), places)
		sp["perches"] = sp["perches"].filter(func(k: String) -> bool: return Perches.open_in(k, places))
		sp["alone"] = d.get("alone", []).map(func(m: float) -> int: return int(m))
		var acts: Array[Dictionary] = []
		var info := {}
		for a: Dictionary in d.get("acts", []):
			var act := a.duplicate()
			var on: Array = a.get("on", [])
			act["on"] = on.filter(func(k: String) -> bool: return Perches.open_in(k, places))
			if act["on"].is_empty():   # 빈 칸은 '어디서나'라는 뜻이라, 못 가는 장소에서만 하는 행동은 그대로 둔다
				act["on"] = on
			act["soil"] = bool(a.get("soil", false))
			act["pecks"] = bool(a.get("pecks", false))
			var when: Array = a.get("when", [])
			act["phases"] = when.filter(func(w: Variant) -> bool: return w is String)
			act["places"] = a.get("places", [])
			act["months"] = when.filter(func(w: Variant) -> bool: return not w is String).map(func(m: float) -> int: return int(m))
			act["air"] = bool(a.get("air", false))
			act["step"] = float(a.get("step", 0.0))
			info[a["slot"]] = act
			var base: String = BIRD_DIR + sp["id"] + "_" + String(a["id"])
			if a.has("seq") and ResourceLoader.exists(base + "1.png") and ResourceLoader.exists(base + "2.png"):
				act["tex"] = _pair(base)
				if a.has("water"):
					var wet := act.duplicate()
					wet["feet"] = a["water"]["feet"]
					wet["tex"] = _pair(base + "_water")
					act["wet"] = wet
				acts.append(act)
		sp["acts"] = acts
		sp["act_info"] = info
		if d.has("dive"):
			sp["dive"] = {"feet": d["dive"]["feet"], "tex": _pair(BIRD_DIR + sp["id"] + "_dive")}


## 장소마다의 달을 붙인다. at: {장소: 열두 달}. 적지 않은 장소에는 오지 않는다.
static func put_months(sp: Dictionary, at: Dictionary, places: Array) -> void:
	sp["months_at"] = {}
	for p: String in places:
		sp["months_at"][p] = at.get(p, [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]).map(func(v: float) -> int: return int(v))
	sp["months"] = range(12).map(func(m: int) -> int: return sp["months_at"].values().map(func(a: Array) -> int: return a[m]).max())


## 그 장소에서 달마다 볼 만한 정도. 장소를 안 정하면("") 갈 수 있는 장소 가운데 가장 큰 값이다.
static func months_in(sp: Dictionary, place: String) -> Array:
	return sp.get("months", []) if place == "" else sp["months_at"][place]


## 그 달 그 시간대에 그곳에서 하는 행동인지. 밤에 쉬러 온 새는 사냥하지 않고, 어떤 행동은 봄에만 하거나 어울리는 장소에서만 한다.
## place가 ""이면 장소는 보지 않는다.
static func does_at(act: Dictionary, phase: String, month: int, place := "") -> bool:
	return (act["phases"].is_empty() or phase in act["phases"]) and (act["months"].is_empty() or month in act["months"]) \
			and (place == "" or act.get("places", []).is_empty() or place in act["places"])


## 이 횃대에서 하는 행동인지. 흙이나 낙엽을 뒤지는 행동(soil)은 포장된 길에서 하지 않는다.
static func does_on(act: Dictionary, p: Dictionary) -> bool:
	return (act["on"].is_empty() or p["kind"] in act["on"]) and not (act["soil"] and p["id"] in Perches.PAVED)


## 바닥을 쪼는 행동(pecks)을 횃대 p의 x에 서서 이쪽을 보고 하면, 부리 끝이 횃대 밖의 허공에 있는지. 부리 끝은 발에서 feet[0]칸 앞이다.
## cell: 새 한 칸 = 배경 몇 칸.
static func pecks_air(act: Dictionary, p: Dictionary, x: float, facing_left: bool, cell: float) -> bool:
	return act["pecks"] and not Perches.holds(p, x + float(act["feet"][0]) * cell * (-1.0 if facing_left else 1.0))


## 횃대 p의 x에 서면 어느 쪽을 봐도 허공을 쪼게 되는 행동이 있는지.
static func pecks_only_air(sp: Dictionary, p: Dictionary, x: float, cell: float) -> bool:
	return sp.get("acts", []).any(func(a: Dictionary) -> bool: return does_on(a, p) and pecks_air(a, p, x, true, cell) and pecks_air(a, p, x, false, cell))


## 이 횃대에 앉아 흔한 행동을 할 수 있는지. 땅을 헤치는 꿩은 포장된 길에서는 서 있기만 한다.
static func feels_home_on(sp: Dictionary, p: Dictionary) -> bool:
	return sp.get("acts", []).any(func(a: Dictionary) -> bool: return a["slot"] == "common" and does_on(a, p))


## 옮겨 다닐 때 폴짝폴짝 뛰는 새인지 (아니면 걷는다).
static func hops(sp: Dictionary) -> bool:
	return sp["gait"] == "hop" if sp.has("gait") else float(sp["length_cm"]) < SMALL_CM


## 그달의 모습을 입힌다 (철마다 모습이 다른 새만). 켤 때와 달이 바뀔 때 부른다. 와 있는 새와 도감도 같은 사전을 보니 함께 바뀐다.
func dress(month: int) -> void:
	for sp in list:
		var look := look_of(sp, month)
		if look == String(sp.get("look", "")):
			continue
		if not sp.has("plain"):   # 처음 갈아입을 때 기본 모습의 발 자리를 적어 둔다
			sp["plain"] = _feet_of(sp)
		var at: Dictionary = sp["plain"] if look == "" else sp["looks"][look]
		var base: String = BIRD_DIR + sp["id"] + ("" if look == "" else "-" + look)
		sp["look"] = look
		sp["tex"] = _poses(base)
		for key: String in FEET_KEYS:
			sp[key] = at[key]
		for act: Dictionary in sp["acts"]:
			var a: Dictionary = at["acts"][act["id"]]
			act["feet"] = a["feet"]
			act["tex"] = _pair(base + "_" + act["id"])
			if act.has("wet"):
				act["wet"]["feet"] = a["water"]["feet"]
				act["wet"]["tex"] = _pair(base + "_" + act["id"] + "_water")
		if sp.has("dive"):
			sp["dive"]["feet"] = at["dive"]["feet"]
			sp["dive"]["tex"] = _pair(base + "_dive")


## 그달의 모습 이름 (기본 모습은 ""). 달만 정해지고 그림이 아직 없는 모습은 뺀다.
static func look_of(sp: Dictionary, month: int) -> String:
	var looks: Dictionary = sp.get("looks", {})
	for look: String in looks:
		if looks[look].has("acts") and looks[look]["months"].any(func(m: float) -> bool: return int(m) == month):
			return look
	return ""


## 그달의 모습으로 앉은 그림. 지금 입은 모습이 아니어도 된다.
static func stand_in(sp: Dictionary, month: int) -> Texture2D:
	var look := look_of(sp, month)
	if look == String(sp.get("look", "")):
		return sp["tex"]["stand"]
	return load(BIRD_DIR + sp["id"] + ("" if look == "" else "-" + look) + ".png")


## 지금 입은 모습의 그림에서 구별 포인트가 있는 칸들: [[x, y, 화살표가 오는 쪽(PixelArt.FROM)], …]. 그림은 왼쪽을 본다. pose: stand, swim
static func points(sp: Dictionary, pose := "stand") -> Array:
	var look := String(sp.get("look", ""))
	return sp.get("points", {}).get(("" if look == "" else "-" + look) + ("_swim" if pose == "swim" else ""), [])


static func _feet_of(sp: Dictionary) -> Dictionary:
	var out := {"feet_row": float(feet_row(sp)), "feet_x": sp["feet_x"], "fly_feet_row": sp["fly_feet_row"], "acts": {}}
	for act: Dictionary in sp["acts"]:
		out["acts"][act["id"]] = {"feet": act["feet"]}
		if act.has("wet"):
			out["acts"][act["id"]]["water"] = {"feet": act["wet"]["feet"]}
	if sp.has("dive"):
		out["dive"] = {"feet": sp["dive"]["feet"]}
	return out


## 행동이나 잠수하는 그림의 왼쪽 위에서 발끝 점까지 (새 칸). feet_point와 같은 뜻이다.
static func act_point(act: Dictionary, facing_left: bool) -> Vector2:
	var w: float = act["tex"][0].get_width()
	var x := float(act["feet"][0])
	return Vector2(x if facing_left else w - x, float(act["feet"][1]) + 1.0)


## 그림에서 눈에 보이는 부분이 at(그림 왼쪽 위에서, 이쪽을 볼 때)에서 어디 있는지 (새 칸).
static func seen_from(tex: Texture2D, at: Vector2, facing_left: bool) -> Rect2:
	var r := used_rect(tex)
	if not facing_left:
		r.position.x = tex.get_width() - r.end.x
	r.position -= at
	return r


## 행동 한 바퀴에서 나올 그림을 다 합친 자리 (발끝 점에서, 새 칸). 그림을 띄우는 높이와, 사이사이 나오는 본래 자세(pose: stand, swim, fly)도 넣는다.
## 행동이 없으면(빈 사전) 그 자세만이다.
static func act_rect(sp: Dictionary, act: Dictionary, pose: String, facing_left: bool) -> Rect2:
	var rest: Array = sp["tex"]["fly"] if pose == "fly" else [sp["tex"][pose]]
	var out := Rect2()
	for s: Array in act.get("seq", [[0, 0]]):
		var n := int(s[0])
		var at := act_point(act, facing_left) if n > 0 else feet_point(sp, pose, facing_left)
		at.y += float(s[2]) if s.size() > 2 else 0.0
		for tex: Texture2D in ([act["tex"][n - 1]] if n > 0 else rest):
			var r := seen_from(tex, at, facing_left)
			out = out.merge(r) if out.has_area() else r
	return out


## 발끝 줄: 그림에서 발이 닿는 가장 아래 줄(새 칸, 위에서부터). 꼬리가 발보다 아래로 내려가는 새는
## species.json의 feet_row, 없으면 그림 맨 아래 줄. 횃대와 도감 그림판의 발끝 줄은 이 줄 바로 아래에 닿는다.
static func feet_row(sp: Dictionary) -> int:
	var t: Texture2D = sp["tex"]["stand"]
	return int(sp.get("feet_row", t.get_height() - 1))


## 발끝 줄 아래로 내려가는 줄 수: 앉은 새는 꼬리, 나는 새는 내린 날개(species.json의 fly_feet_row), 헤엄 자세는 0.
## 그림을 이만큼 내려 그린다.
static func below_feet(sp: Dictionary, pose := "stand") -> int:
	if pose == "swim" and sp["tex"]["swim"] != null:
		return 0
	if pose == "fly":
		return int(sprite_size(sp, "fly").y) - 1 - int(sp["fly_feet_row"])
	var t: Texture2D = sp["tex"]["stand"]
	return t.get_height() - 1 - feet_row(sp)


## 두 발의 가운데가 그림 가운데보다 부리 쪽으로 나간 칸(새 칸, 꼬리 쪽이면 음수): 앉은 그림의 feet_x(species.json)로 셈한다.
## 나는 그림과 헤엄치는 그림은 앉은 그림과 몸 자리를 맞춰 그렸으니 같은 값을 쓴다. 그래야 내려앉을 때 옆으로 튀지 않는다.
static func feet_ahead(sp: Dictionary) -> float:
	return sprite_size(sp, "stand").x * 0.5 - float(sp["feet_x"])


## 그림 왼쪽 위에서 발끝 점까지 (새 칸). 이 점이 횃대의 앉을 점에 온다. 그림은 모두 왼쪽을 보니 오른쪽을 볼 때는 좌우를 바꾼다.
static func feet_point(sp: Dictionary, pose: String, facing_left: bool) -> Vector2:
	var size := sprite_size(sp, pose)
	var ahead := feet_ahead(sp)
	return Vector2(size.x * 0.5 - (ahead if facing_left else -ahead), size.y - below_feet(sp, pose))


## 그림 크기(새 칸). pose: stand, swim, fly
static func sprite_size(sp: Dictionary, pose: String) -> Vector2:
	var t: Texture2D = sp["tex"]["stand"]
	if pose == "swim" and sp["tex"]["swim"] != null:
		t = sp["tex"]["swim"]
	elif pose == "fly":
		t = sp["tex"]["fly"][0]
	return Vector2(t.get_size())


static var _pics := {}


## 그림의 칸들(Image). 그래픽 메모리에서 읽어 오는 일이 느려서 그림마다 한 번만 한다. 받은 쪽에서 고치지 않는다.
static func picture(tex: Texture2D) -> Image:
	if not _pics.has(tex):
		_pics[tex] = tex.get_image()
	return _pics[tex]


static var _used := {}   # 그림 → 눈에 보이는 칸들을 감싸는 사각형


## 그림에서 빈 둘레를 뺀, 눈에 보이는 부분 (새 칸). 사진의 크기와 구도는 이것으로 잰다.
static func used_rect(tex: Texture2D) -> Rect2:
	if not _used.has(tex):
		_used[tex] = Rect2(picture(tex).get_used_rect())
	return _used[tex]


static var _heads := {}


## 머리 꼭대기의 가로 자리: 보이는 부분의 맨 위 두 줄의 가운데 (0 = 왼쪽 끝, 1 = 오른쪽 끝, 왼쪽을 볼 때).
static func head_x(tex: Texture2D) -> float:
	if not _heads.has(tex):
		var img := picture(tex)
		var u := img.get_used_rect()
		var sum := 0.0
		var n := 0
		for y in mini(2, u.size.y):
			for x in u.size.x:
				if img.get_pixel(u.position.x + x, u.position.y + y).a > 0.0:
					sum += x + 0.5
					n += 1
		_heads[tex] = sum / n / u.size.x if n > 0 else 0.5
	return _heads[tex]
