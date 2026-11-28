class_name SpeciesDB
extends RefCounted
## 종 목록(data/species.json)과 종마다의 그림.
## 그림 이름 규칙: <종ID>.png(기본 자세), <종ID>_fly1.png·_fly2.png(날개), <종ID>_swim.png(헤엄).
## 날개 그림이 없으면 비행 중에도 기본 자세를 쓴다(임시).

const BIRD_DIR := "res://assets/birds/"
const FLIGHT_TYPES := ["undulating", "direct", "slow"]

var list: Array[Dictionary] = []
var by_id := {}


func load_file(path: String) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for s: Dictionary in data["species"]:
		var id: String = s["id"]
		var tex := {"stand": load(BIRD_DIR + id + ".png"), "fly": [], "swim": null}
		for n in ["_fly1", "_fly2"]:
			if ResourceLoader.exists(BIRD_DIR + id + n + ".png"):
				tex["fly"].append(load(BIRD_DIR + id + n + ".png"))
		if ResourceLoader.exists(BIRD_DIR + id + "_swim.png"):
			tex["swim"] = load(BIRD_DIR + id + "_swim.png")
		s["tex"] = tex
		list.append(s)
		by_id[id] = s


## 도감 글을 종마다 sp["text"][언어]에 붙인다: length(몸길이), status(상태), note(상태의 괄호 설명), desc(설명).
## 한국어 data/dex_ko.json = `05_도감 글.md`(상태는 '텃새(…)'처럼 괄호 설명이 붙어 있어 나눈다),
## 영어 data/dex_en.json(임시, 코드 세션이 옮긴 것). 없는 종은 빈 글.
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


## 발끝 줄 아래로 내려가는 줄 수(꼬리). 앉은 새·나는 새는 그림을 이만큼 내려 그린다(헤엄 자세는 0).
static func below_feet(sp: Dictionary, pose := "stand") -> int:
	if pose == "swim" and sp["tex"]["swim"] != null:
		return 0
	var t: Texture2D = sp["tex"]["stand"]
	return t.get_height() - 1 - feet_row(sp)


## 그림 크기(새 칸). pose: stand, swim, fly
static func sprite_size(sp: Dictionary, pose: String) -> Vector2:
	var t: Texture2D = sp["tex"]["stand"]
	if pose == "swim" and sp["tex"]["swim"] != null:
		t = sp["tex"]["swim"]
	elif pose == "fly" and not sp["tex"]["fly"].is_empty():
		t = sp["tex"]["fly"][0]
	return Vector2(t.get_size())
