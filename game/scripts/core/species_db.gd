class_name SpeciesDB
extends RefCounted
## 종 목록(data/species.json)과 종마다의 그림.
## 그림 이름 규칙: <종ID>.png(앉은 자세), <종ID>_fly1.png·_fly2.png(날개 올림·내림, 크기가 같다), <종ID>_swim.png(헤엄, 있는 종만).
## 수채 도판(assets/plates/<종ID>.webp)은 크기가 커서 경로만 적어 두고(sp["plate"], 없으면 "") 도감이 붙일 때 읽는다.

const BIRD_DIR := "res://assets/birds/"
const PLATE_DIR := "res://assets/plates/"
const FLIGHT_TYPES := ["undulating", "direct", "slow"]

var list: Array[Dictionary] = []
var by_id := {}


func load_file(path: String) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for s: Dictionary in data["species"]:
		var id: String = s["id"]
		var tex := {"stand": load(BIRD_DIR + id + ".png"), "swim": null,
				"fly": [load(BIRD_DIR + id + "_fly1.png"), load(BIRD_DIR + id + "_fly2.png")]}
		if ResourceLoader.exists(BIRD_DIR + id + "_swim.png"):
			tex["swim"] = load(BIRD_DIR + id + "_swim.png")
		s["tex"] = tex
		var plate := PLATE_DIR + id + ".webp"
		s["plate"] = plate if ResourceLoader.exists(plate) else ""
		list.append(s)
		by_id[id] = s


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
