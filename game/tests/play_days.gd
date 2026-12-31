extends SceneTree
## 며칠을 하면 무엇이 얼마나 모이는지 재는 스크립트 (스티커, 표지 색, 빙고의 조건을 정할 때 본다).
## 누가 언제 오는지(BirdRules, Arrivals), 새의 마음과 행동(BirdMind, life.json), 별(Shot), 기록(Collection, Bingo, Stickers)은 앱의 것을 그대로 쓴다.
## 새의 움직임은 오고 머물고 가는 때만 센다. 사람이 하는 일(PEOPLE)은 흉내다. 저장 파일은 쓰지 않는다. 표로 모으는 것은 tools/play_days.py가 한다.
## 실행: godot --headless --path game -s res://tests/play_days.gd -- <seed> <plan.json> <out.json>
##   plan: [{"person": PEOPLE의 이름, "players": 몇 명, "days": 며칠, "minutes": 하루에 하는 분, "start": [시작하는 달, 날],
##           "hours": [하루 중 켜는 때의 처음, 끝] (이 사이 아무 때나 한 번 켠다),
##           "whole": true면 빙고판의 아홉 칸을 다 채워야 다음 판으로 넘긴다 (없으면 한 줄만 채워도 그날 끝에 넘긴다),
##           "places": 하루에 하나씩 차례로 가는 장소들 (없으면 하천 공원만)}, ...]

const STEP := 0.5                            # 한 번에 넘기는 시간 (초). 행동 하나는 2.6초부터, 새는 16초부터 머문다
const PARK := 0.8                            # 앱을 켠 시간 가운데 공원을 보는 몫. 나머지는 도감과 가방을 본다
const CELL := 0.8                            # 새 한 칸 = 배경 0.8칸
const VIEW_W := 216.0                        # 1080×2400 폰에 보이는 장면의 너비 (배경 칸)
const PLAY := Rect2(15.0, 53.0, 210.0, 340.0) # 그 폰에서 새가 앉는 범위: 위 이름표 줄과 셔터 줄 사이
const SPEED := {"undulating": 58.0, "direct": 72.0, "slow": 40.0}   # Bird.SPEED
const HOVER_SEC := [4.5, 7.5]                # BirdSpawner.HOVER_SEC
const WHEEL_SEC := [7.5, 9.0]                # BirdSpawner.WHEEL_SEC × Bird.WHEEL_TURNS
const DAYS_IN := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
## 사람마다의 버릇. 확률은 0~1, 시간은 초, 어긋남은 배경 칸.
##   look: 앉은 새를 따라가 보는 확률 (다 모은 새는 그 0.6배)   react: 새를 알아채고 괄호를 갖다 대기까지
##   miss: 앉은 새의 가운데에서 괄호가 어긋나는 정도(표준편차)    fly_miss: 나는 새
##   focus, fly_focus: 초점이 맞은 뒤에 누르는 확률              lens: 새 크기에 맞는 렌즈로 바꾸는 확률 (아니면 가장 짧은 렌즈)
##   first: 앉은 모습을 찍는 확률   again: 별을 덜 받았을 때 한 번 더 찍는 확률
##   act: 아직 별 셋이 아닌 행동을 보면 찍는 확률, act_old: 별 셋인 행동   fly, fly_old: 지나가는 새를 찍어 보는 확률
##   bino: 아직 쌍안경으로 안 본 새면 쌍안경을 드는 확률          stay: 한 마리를 지켜보는 시간
const PEOPLE := {
	"slow": {"look": 0.55, "react": [2.0, 5.0], "miss": 7.0, "fly_miss": 22.0, "focus": 0.75, "fly_focus": 0.3, "lens": 0.25,
			"first": 0.8, "again": 0.15, "act": 0.5, "act_old": 0.1, "fly": 0.25, "fly_old": 0.05, "bino": 0.25, "stay": [5.0, 18.0]},
	"normal": {"look": 0.8, "react": [1.2, 3.5], "miss": 5.0, "fly_miss": 15.0, "focus": 0.88, "fly_focus": 0.5, "lens": 0.6,
			"first": 0.9, "again": 0.35, "act": 0.75, "act_old": 0.25, "fly": 0.5, "fly_old": 0.15, "bino": 0.5, "stay": [8.0, 30.0]},
	"keen": {"look": 0.95, "react": [0.8, 2.0], "miss": 3.5, "fly_miss": 10.0, "focus": 0.96, "fly_focus": 0.7, "lens": 0.9,
			"first": 1.0, "again": 0.7, "act": 0.95, "act_old": 0.4, "fly": 0.8, "fly_old": 0.3, "bino": 0.8, "stay": [15.0, 40.0]},
}

enum Hand { FREE, AIMING, ON, FLYING, BINO }


## 와 있는 새 한 마리 (Bird에서 때와 상태만).
class Visitor:
	var sp: Dictionary
	var mind: BirdMind
	var kind := ""        # 앉은 횃대 종류
	var perch := {}       # 앉은 횃대
	var act := {}         # 지금 하는 행동
	var act_tail := 0.0   # 그만하기로 한 뒤 한 바퀴를 마저 하는 시간
	var coming := 0.0     # 내려앉기까지
	var stay := 0.0
	var passing := false
	var leaving := false
	var fly_left := 0.0   # 지나가거나 떠나는 새가 화면에 있을 시간
	var air := {}         # 지나가면서 하는 행동 {"act", "from", "to": fly_left가 이 사이일 때 한다}
	var met := false      # 사람이 따라갈지 정했다
	var shots := 0        # 놀라지 않은 채 찍힌 장수 (빙고 calm)

	func flies() -> bool:
		return passing or leaving or coming > 0.0

	func hovers() -> bool:   # 한자리에 떠 있는지. 맴도는 새는 나는 새처럼 따라가며 겨눈다
		return not act.is_empty() and act.get("hover", false) and not act.get("circle", false)

	func slot() -> String:
		return act["slot"] if not act.is_empty() else "fly" if flies() else "perch"

	func size() -> Vector2:
		var tex: Texture2D = sp["tex"]["stand"]
		if not act.is_empty():
			tex = act["tex"][0]
		elif flies():
			tex = sp["tex"]["fly"][0]
		elif kind == "water" and sp["tex"]["swim"] != null:
			tex = sp["tex"]["swim"]
		return SpeciesDB.used_rect(tex).size * CELL


var rng := RandomNumberGenerator.new()
var db := SpeciesDB.new()
var place := Places.HOME
var perches := {}              # 장소 → 그 폰에서 보이는 세로형의 횃대
var plan := {}
var who := {}
var c: Collection
var here: Array[Visitor] = []
var month := 1
var sky := 12.0
var phase := "day"
var hand := Hand.FREE
var bird: Visitor              # 보고 있는 새
var left := 0.0                # 지금 하는 일이 끝날 때까지
var shoot_in := -1.0           # 셔터를 누를 때까지 (-1이면 안 누른다)
var stay := 0.0                # 이 새를 더 지켜볼 시간
var had_act := ""              # 찍을지 정한 행동
var tried_again := false
var lens := 0
var shots := 0                 # 지금까지 찍은 사진
var day := 0
var played := 0.0              # 오늘 공원을 본 시간 (초)
var date := ""
var season := ""
var got := {}                  # 스티커 → [며칠째, 그날 켠 뒤 몇 분]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	rng.seed = int(args[0])
	db.load_file("res://data/species.json")
	db.load_life("res://data/life.json")
	for p: String in Places.open():
		perches[p] = Perches.new()
		perches[p].load_file(Places.dir(p) + "/portrait/perches.json")
	var out := []
	for p: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(args[1])):
		plan = p
		who = PEOPLE[p["person"]]
		var people := []
		for n in int(p["players"]):
			people.append(_one_player())
		out.append(people)
	var f := FileAccess.open(args[2], FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	quit()


## 한 사람이 처음부터 days일 동안 한다. 돌려주는 값: {"stickers": {스티커: [며칠째, 몇 분]}, "days": [그날까지 모인 것]}
func _one_player() -> Dictionary:
	c = Collection.new()
	got = {}
	shots = 0
	month = int(plan["start"][0])
	var d := int(plan["start"][1])
	var log := []
	for i in int(plan["days"]):
		day = i + 1
		var places: Array = plan.get("places", [Places.HOME])
		place = places[i % places.size()]
		db.dress(month)
		season = Seasons.of_month(month)
		date = "%02d-%02d" % [month, d]
		_one_day(_between(plan["hours"]), TimeOfDay.sun_times(month, d), float(plan["minutes"]) * 60.0 * PARK)
		log.append({"found": c.found_count(), "seen": c.seen_count(), "full": c.full_count(), "stars": c.total_stars(), "lines": int(c.bingo["lines"]),
				"boards": int(c.bingo["card"]), "whole": int(c.bingo["full"]), "night": c.met_count("night"), "season": c.met_count(season),
				"shots": shots, "most": c.species.values().reduce(func(n: int, e: Dictionary) -> int: return maxi(n, int(e["photo"])), 0)})
		if Bingo.line_count(c.bingo["done"]) >= (Bingo.LINES.size() if plan.get("whole", false) else 1):   # next_bingo는 지난 판을 파일에 적으므로 쓰지 않는다
			c.bingo = Collection.new_bingo(int(c.bingo["card"]) + 1, int(c.bingo["lines"]), int(c.bingo["full"]))
		d += 1
		if d > int(DAYS_IN[month - 1]):
			d = 1
			month = month % 12 + 1
	return {"stickers": got, "days": log}


func _one_day(clock: float, sun: Vector2, seconds: float) -> void:
	here = []
	_let_go()
	played = 0.0
	_set_sky(clock, sun)
	var first_in := -1.0
	if rng.randf() < BirdRules.OPEN_PERCHED:   # 앱을 켜니 새가 벌써 와 있다 (BirdSpawner.open_scene). 아무도 없을 때이니 늘 고를 새가 있다
		_land(_next(), true)
	else:
		first_in = rng.randf_range(1.0, BirdRules.OPEN_WAIT)
	var look_at := 60.0
	while played < seconds:
		played += STEP
		if played >= look_at:
			look_at += 60.0
			_set_sky(clock + played / PARK / 3600.0, sun)
		for i in range(here.size() - 1, -1, -1):
			_live(here[i])
			if (here[i].passing or here[i].leaving) and here[i].fly_left <= 0.0:
				here.remove_at(i)
		if first_in >= 0.0:
			first_in -= STEP
			if first_in < 0.0:
				_land(_next(), false)
		elif rng.randf() < BirdRules.arrival_rate(_present()) * STEP:
			var sp := _next()
			if sp.is_empty():   # 올 수 있는 새가 다 와 있다
				pass
			elif rng.randf() < float(sp.get("pass", BirdRules.PASS_CHANCE)):
				_pass_by(sp)
			else:
				_land(sp, false)
		_play(STEP)


func _set_sky(clock: float, sun: Vector2) -> void:
	sky = TimeOfDay.sky_hour(clock, sun)
	phase = TimeOfDay.phase(sky)


func _present() -> int:
	var n := 0
	for b in here:
		n += int(not b.leaving)
	return n


# ---- 새 (BirdSpawner와 Bird가 하는 일) ----

func _next() -> Dictionary:
	var can := Arrivals.free_to_come(db.list, month, here.map(func(b: Visitor) -> String: return b.sp["id"]))
	var i := Arrivals.pick(can, month, sky, rng.randf(), place)
	return can[i] if i >= 0 else {}


func _new(sp: Dictionary) -> Visitor:
	var b := Visitor.new()
	b.sp = sp
	b.mind = BirdMind.new(float(sp.get("wary", 0.4)))
	here.append(b)
	return b


func _land(sp: Dictionary, now: bool) -> void:
	var only: Array = sp.get("night_on", []) if phase == "night" else []
	var can := (perches[place] as Perches).for_species(sp, SpeciesDB.sprite_size(sp, "stand").x, season).filter(func(p: Dictionary) -> bool:
		return PLAY.intersects(Perches.bounds(p).grow(1.0)) and not (p["kind"] == "water" and sp["tex"]["swim"] == null) and (only.is_empty() or p["kind"] in only))
	if can.is_empty():
		return
	var b := _new(sp)
	b.perch = can[rng.randi_range(0, can.size() - 1)]
	b.kind = b.perch["kind"]
	b.coming = 0.0 if now else rng.randf_range(60.0, 180.0) / _speed(sp)
	b.stay = rng.randf_range(BirdRules.STAY_MIN, BirdRules.STAY_MAX)
	b.mind.settle(rng)


func _pass_by(sp: Dictionary) -> void:
	var b := _new(sp)
	var t := (VIEW_W + 80.0) / _speed(sp)
	b.passing = true
	b.fly_left = t
	for a: Dictionary in sp["acts"]:
		if a["air"] and SpeciesDB.does_at(a, phase, month, place):   # Bird.pass_with_act: 가운데에서 멈춰 있거나 스쳐 지나간다
			var hold := _between(WHEEL_SEC if a.get("circle", false) else HOVER_SEC) if a.get("hover", false) else 0.0
			b.fly_left = t + hold
			var half := 0.0 if hold > 0.0 else SpeciesDB.loop_sec(a) * 0.5 if a.has("drop") else t * 0.09
			b.air = {"act": a, "from": t * 0.5 + half + hold, "to": t * 0.5 - half}


func _speed(sp: Dictionary) -> float:
	return float(sp.get("speed", SPEED.get(sp["flight"], 60.0)))


func _live(b: Visitor) -> void:
	if b.passing or b.leaving:
		b.fly_left -= STEP
		if not b.air.is_empty():
			b.act = b.air["act"] if b.fly_left <= b.air["from"] and b.fly_left >= b.air["to"] else {}
		return
	if b.coming > 0.0:
		b.coming -= STEP
		return
	b.stay -= STEP
	b.mind.tick(STEP, rng, _options(b))
	if b.mind.mood == BirdMind.Mood.ALERT:
		b.act = {}
		if b.mind.flushed():
			_leave(b)
		return
	if b.mind.act != "":
		if b.act.get("id", "") != b.mind.act:
			for a: Dictionary in b.sp["acts"]:
				if a["id"] == b.mind.act:
					b.act = a["wet"] if b.kind == "water" and a.has("wet") else a
			var loop := 0.0
			for s: Array in b.act["seq"]:
				loop += float(s[1]) / 1000.0
			b.act_tail = rng.randf() * minf(1.5, loop)
	elif not b.act.is_empty():
		b.act_tail -= STEP
		if b.act_tail <= 0.0:
			b.act = {}
	if b.stay <= 0.0 and b.act.is_empty():
		_leave(b)


func _leave(b: Visitor) -> void:
	b.leaving = true
	b.act = {}
	b.fly_left = 0.5 + rng.randf_range(80.0, 200.0) / _speed(b.sp)


func _options(b: Visitor) -> Array:
	var out := []
	if b.mind.act == "" and b.mind.rest <= STEP:   # 고를 때가 아니면 셈하지 않는다
		for a: Dictionary in b.sp["acts"]:
			if not a["air"] and SpeciesDB.does_on(a, b.perch) and SpeciesDB.does_at(a, phase, month, place):
				out.append({"id": a["id"], "special": a["slot"] == "special"})
	return out


# ---- 사람 ----

func _between(r: Array) -> float:
	return rng.randf_range(r[0], r[1])


func _maybe(p: float) -> bool:
	return rng.randf() < p


## 도감의 그 칸을 더 채울 것이 있는지.
func _wants(id: String, slot: String) -> bool:
	return int(c.slot(id, slot).get("stars", -1)) < Shot.STARS.size()


func _let_go() -> void:
	hand = Hand.FREE
	bird = null
	shoot_in = -1.0


func _play(delta: float) -> void:
	if hand != Hand.FREE and not bird in here:
		_let_go()
	match hand:
		Hand.FREE:
			_look_around()
		Hand.AIMING:
			left -= delta
			if left <= 0.0:
				bird.mind.see_jump()
				hand = Hand.ON
				stay = _between(who["stay"])
				had_act = ""
				tried_again = false
				shoot_in = rng.randf_range(0.3, 1.5) if _maybe(who["first"]) else -1.0
		Hand.ON:
			_follow(delta)
		Hand.FLYING:
			left -= delta
			if left <= 0.0:
				if bird.hovers():   # 공중에 멈춰 있는 새는 앉은 새처럼 겨눈다
					_shutter(who["miss"], who["focus"])
				else:
					_shutter(who["fly_miss"], who["fly_focus"])
				if not bird.air.is_empty() and bird.fly_left > bird.air["from"] and _wants(bird.sp["id"], "special"):   # 공중에서 하는 행동을 기다린다
					left = bird.fly_left - float(bird.air["from"]) + rng.randf_range(0.2, 1.0)
				else:
					_let_go()
		Hand.BINO:
			left -= delta
			if left <= 0.0:
				c.see(bird.sp["id"], date)
				_stick()
				_let_go()


## 손이 비었다: 아직 안 본 새가 와 있으면 따라갈지 정한다. 새마다 한 번만 정한다.
func _look_around() -> void:
	for b in here:
		if b.met or b.leaving or b.coming > 0.0:
			continue
		b.met = true
		var id: String = b.sp["id"]
		if b.passing:
			var new := _wants(id, "fly") or not b.air.is_empty() and _wants(id, "special")
			if _maybe(who["fly"] if new else who["fly_old"]):
				bird = b
				hand = Hand.FLYING
				left = minf(rng.randf_range(0.8, 2.0), maxf(0.3, b.fly_left * 0.7))
				_pick_lens()
				return
		else:
			var more := Shot.SLOTS.any(func(s: String) -> bool: return _wants(id, s)) or not c.has_seen(id)
			if _maybe(float(who["look"]) * (1.0 if more else 0.6)):
				bird = b
				hand = Hand.AIMING
				left = _between(who["react"])
				_pick_lens()
				return


func _pick_lens() -> void:
	lens = Shot.best_lens(bird.size()) if shots >= 3 and _maybe(who["lens"]) else 0


## 앉은 새에 괄호를 대고 있다: 행동을 하면 찍고, 볼 만큼 봤으면 쌍안경을 들거나 다른 새를 찾는다.
func _follow(delta: float) -> void:
	var id: String = bird.sp["id"]
	if bird.leaving:   # 날아갔다: 나는 모습이 없으면 얼른 찍어 보기도 한다
		if _wants(id, "fly") and _maybe(float(who["fly"]) * 0.5):
			hand = Hand.FLYING
			left = rng.randf_range(0.3, 0.9)
		else:
			_let_go()
		return
	stay -= delta
	var doing := String(bird.act.get("id", ""))
	if doing != had_act:
		had_act = doing
		if doing != "" and _maybe(who["act"] if _wants(id, bird.act["slot"]) else who["act_old"]):
			shoot_in = rng.randf_range(0.4, 1.6)
	if shoot_in >= 0.0:
		shoot_in -= delta
		if shoot_in < 0.0:
			var slot := bird.slot()
			_shutter(who["miss"], who["focus"])
			if not tried_again and _wants(id, slot) and _maybe(who["again"]):
				tried_again = true
				shoot_in = rng.randf_range(1.0, 3.0)
	elif stay <= 0.0:
		if not c.has_seen(id) and _maybe(who["bino"]):
			hand = Hand.BINO
			left = 1.5 + rng.randf_range(1.0, 2.5) + Binoculars.HOLD_SEC   # 바꿔 들고, 겨누고, 고리가 찬다
		else:
			_let_go()


# ---- 셔터 (main._on_shutter와 _record가 하는 일) ----

func _shutter(miss: float, focus: float) -> void:
	var size := bird.size()
	var side: float = Shot.LENSES[lens]
	var off := Vector2(rng.randfn(0.0, miss), rng.randfn(0.0, miss))
	var grade := Shot.grade(Rect2(-size * 0.5, size), Rect2(off - Vector2(side, side) * 0.5, Vector2(side, side)), _maybe(focus))
	if grade["hit"]:
		shots += 1
		_record(int(grade["stars"]))
		_stick()
	if not bird.flies():
		bird.mind.hear_shutter()


func _record(stars: int) -> void:
	var id: String = bird.sp["id"]
	var slot := bird.slot()
	var seen_before := c.has_seen(id)
	c.photo(id, date)
	var put := c.add_shot(id, slot, stars, {"date": date, "lens": lens, "phase": phase, "season": season})
	if not bird.mind.spooked:
		bird.shots += 1
	c.mark_bingo({"id": id, "length_cm": bird.sp["length_cm"], "slot": slot, "flying": bird.flies(), "act": bird.act.get("id", ""), "stars": stars, "lens": lens,
			"perch": bird.kind, "phase": phase, "present": _present(), "new_slot": put["new"] or c.full_count() >= db.list.size(),
			"seen": seen_before, "calm": bird.shots})


func _stick() -> void:
	for id in Stickers.earned(c):
		c.add_sticker(id, date)
		got[id] = [day, snappedf(played / PARK / 60.0, 0.1)]
