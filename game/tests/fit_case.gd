extends "res://tests/test_case.gd"
## test_fit.gd 와 test_fit_open.gd 가 같이 쓰는 것: 글이 종이나 칸 밖으로 나가거나 서로 겹치지 않는지. 모든 새 × 모습 × 한국어·영어 × 화면 폭으로 인화지, 도감의 쪽, 엽서, 목표 쪽을 그려 본다.
## 화면 캡처에는 안 나오는 드문 글(네 모습을 다 모았을 때, 백 번째 사진, 다 채운 빙고판)까지 본다.

const WIDTHS := [226, 270, 640]   # 폴더블 바깥 화면, 폰, 한 쪽을 넓게 그릴 때 (UI 칸)
const LONG := {"date": "2019-12-24", "lens": 2, "phase": "evening", "season": "autumn", "stars": 3}

var db: SpeciesDB


func _init() -> void:
	db = SpeciesDB.new()
	db.load_file("res://data/species.json")
	db.load_text("res://data/dex_ko.json", "ko")
	db.load_text("res://data/dex_en.json", "en")
	db.load_life("res://data/life.json", Places.ORDER)
	check(db.list.all(func(sp: Dictionary) -> bool: return Texts.hint(sp) != "" and Texts.mark(sp) != "" and Texts.dex(sp).get("desc", "") != ""), "자료를 다 읽었다")


## draw가 찍은 글이 모두 limit(그림마다 같다) 안에 있고, 칸(boxes: 결과에서 뽑는다) 안의 글은 그 칸 안에 있으며, 서로 겹치지 않는지.
func _fits(what: String, draw: Callable, limit: Rect2i, boxes := Callable()) -> void:
	PixelArt.drawn = []
	var res: Variant = draw.call()
	var rows: Array = PixelArt.drawn
	PixelArt.drawn = null
	check(not rows.is_empty(), what + ": 찍은 글이 없다")
	var cells: Array = boxes.call(res) if boxes.is_valid() else []
	for i in rows.size():
		var r: Rect2i = rows[i][1]
		if r.size.x == 0:
			continue
		var box := limit
		for c: Rect2i in cells:
			if c.has_point(r.get_center()):
				box = c.grow(-2)
		check(r.position.x >= box.position.x and r.end.x <= box.end.x, "%s: '%s' %d~%d가 %d~%d 밖으로 나간다" % [what, rows[i][0], r.position.x, r.end.x, box.position.x, box.end.x])
		for j in i:
			var o: Rect2i = rows[j][1]
			if rows[j][2] == rows[i][2] and o.size.x > 0 and r.intersects(o):
				check(false, "%s: '%s'와 '%s'가 겹친다" % [what, rows[j][0], rows[i][0]])


func _each_lang(f: Callable) -> void:
	for lang in ["ko", "en"]:
		Texts.lang = lang
		f.call(lang)
	Texts.lang = ""


func _slot_names(sp: Dictionary) -> Array:
	return [String(Texts.get_text("slot_swim"))] + Shot.SLOTS.map(func(s: String) -> String: return Texts.slot_name(sp, s))


func _full(sp: Dictionary, swim: bool) -> Collection:
	var c := Collection.new()
	c.photo(sp["id"], LONG["date"])
	for s in Shot.SLOTS:
		c.add_shot(sp["id"], s, 3, LONG.merged({"swim": swim}))
	return c
