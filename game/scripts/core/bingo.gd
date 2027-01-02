class_name Bingo
extends RefCounted
## 탐조 빙고: 아홉 칸 목표판. 사진을 찍을 때마다 맞는 칸이 모두 채워진다. 한 줄을 채우면 다음 판으로 넘어갈 수 있다.
## 날짜와 상관없고 사라지지 않는다(결정 기록 2026-11-28: 하루 장치는 넣지 않는다). 상은 야장에 남는 기록뿐이고
## 새가 오는 확률은 바뀌지 않는다. 상태가 없는 값과 함수만 둔다 (단위 시험 대상). 기록은 Collection.bingo.

## 목표: 난이도(0 쉬움 ~ 2 어려움). 글은 data/bingo.json (Texts.bingo).
const TASKS := {
	"branch": 0, "ground": 0, "fly": 0, "water": 0, "common": 0, "small": 0, "id": 0, "star2": 0, "new": 0,
	"lamp": 1, "bench": 1, "reed": 1, "special": 1, "star3": 1, "big": 1, "black": 1, "feed": 1, "nap": 1,
	"evening": 1, "night": 1, "calm": 1,
	"tele3": 2, "fly3": 2, "dawn": 2, "two": 2, "special3": 2,
	"bush": 1, "rock": 1, "log": 1, "wire": 1, "mud": 1, "breakwater": 1,   # 그 횃대가 있는 장소에 갈 수 있을 때만 나온다 (Perches.FIRST_IN)
}
const TIMES := ["dawn", "evening", "night"]   # 한 판에 하나만: 하루 중 정해진 때에만 채울 수 있다
const FIRST := ["branch", "common", "small", "fly", "star2", "water", "ground", "id", "lamp"]   # 첫 판은 정해 둔다
const LINES := [[0, 1, 2], [3, 4, 5], [6, 7, 8], [0, 3, 6], [1, 4, 7], [2, 5, 8], [0, 4, 8], [2, 4, 6]]
const BLACK := ["corvus_macrorhynchos", "corvus_frugilegus", "phalacrocorax_carbo", "urile_pelagicus", "fulica_atra"]
const FEEDING := ["peck", "berry", "crack", "cache", "upend", "strike", "gulp", "catch", "weed", "skim", "hang", "rake", "seed", "husk", "acorn",
		"sift", "tap", "lick", "kaki", "toss", "impale", "wedge", "elm",
		"stir", "leap", "maple", "larva", "wing", "glean", "bundle",
		"nook", "cone", "dandelion", "alder", "dip", "probe", "graze", "dig", "under", "crush", "worm", "bud", "peel", "catkin", "pluck",
		"sweep", "pry", "rinse", "poke", "crab", "stitch", "swoop", "paddle", "shell", "bash", "stoop",
		"flip", "sally", "rustle", "stroll", "lift", "drill", "jab", "pick", "screw", "lunge",
		"dab", "ice", "quill", "plunge", "wingdive", "spring", "surf"]   # 새 행동이 생기면 여기나 SLEEPY에 넣을지 정한다 (test_field.gd test_every_act_is_sorted)
const SLEEPY := ["nap", "hunch", "fluff", "sun", "tuck", "huddle"]


## n번째 판(0부터)의 아홉 목표. 누구에게나 같다. 뒤로 갈수록 어려운 칸이 늘어난다.
## places: 갈 수 있는 장소들. 장소가 늘면 칸도 늘어 그때부터 새로 받는 판이 달라진다. 받아 둔 판은 목표를 적어 두어 그대로다(Collection).
## 어느 판에나 하천 공원에서 아무 때나 채울 수 있는 줄이 하나는 있다: 없으면 칸은 그대로 두고 자리만 다시 섞는다.
static func card(n: int, places := Places.open()) -> Array:
	if n <= 0:
		return FIRST.duplicate()
	var r := RandomNumberGenerator.new()
	r.seed = 7919 * (n + 1)
	var pools := [[], [], []]
	for t: String in TASKS:
		if Perches.open_in(t, places):
			pools[int(TASKS[t])].append(t)
	for p: Array in pools:
		_shuffle(p, r)
	var hard := mini(1 + n / 2, 3)
	var easy := maxi(4 - n / 2, 2)
	var want := [easy, 9 - easy - hard, hard]
	var out := []
	var timed := false
	for level in 3:
		for t: String in pools[level]:
			if want[level] <= 0:
				break
			if t in TIMES:
				if timed:
					continue
				timed = true
			out.append(t)
			want[level] -= 1
	_shuffle(out, r)
	while not has_free_line(out):   # 때가 정해진 칸과 다른 장소의 칸은 많아야 다섯이라 늘 자리가 난다
		_shuffle(out, r)
	return out


## 때가 정해진 칸(TIMES)과 다른 장소에만 있는 횃대(Perches.FIRST_IN)가 하나도 없는 줄이 있는지.
## 그런 줄이 없으면 공원에만 있거나 늘 같은 때에 켜는 사람은 그 판에서 넘어가지 못한다.
static func has_free_line(tasks: Array) -> bool:
	return LINES.any(func(l: Array) -> bool: return l.all(func(i: int) -> bool: return not tasks[i] in TIMES and not Perches.FIRST_IN.has(tasks[i])))


static func _shuffle(a: Array, r: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var t: Variant = a[i]
		a[i] = a[j]
		a[j] = t


## 이 사진이 그 목표에 맞는지. shot: {id, length_cm, slot, flying, act, stars, lens, perch, phase, present(와 있는 새), new_slot,
##   seen(쌍안경으로 알아본 적 있음), calm(놀라게 하지 않고 이 새를 찍은 장수)}
## flying: 날고 있는지. 하늘에서 행동하는 새(정지비행, 맴돌기, 물 스치기)는 '나는 모습'이 아니라 그 행동의 칸에 들어간다.
static func matches(task: String, shot: Dictionary) -> bool:
	var slot := String(shot.get("slot", ""))
	var flying := bool(shot.get("flying", false))
	var stars := int(shot.get("stars", 0))
	var act := String(shot.get("act", ""))
	match task:
		"branch", "lamp", "bench", "reed", "bush", "rock", "log", "wire", "mud", "breakwater":
			return not flying and shot.get("perch", "") == task
		"ground":
			return not flying and shot.get("perch", "") in Perches.LAND
		"water":
			return not flying and shot.get("perch", "") in ["water", "shallow"]
		"fly":
			return flying
		"common", "special":
			return slot == task
		"dawn", "evening", "night":
			return shot.get("phase", "") == task
		"small":
			return float(shot.get("length_cm", 99.0)) <= 13.0
		"big":
			return float(shot.get("length_cm", 0.0)) >= 80.0
		"black":
			return shot.get("id", "") in BLACK
		"feed":
			return act in FEEDING
		"nap":
			return act in SLEEPY
		"star2":
			return stars >= 2
		"star3":
			return stars >= 3
		"tele3":
			return stars >= 3 and int(shot.get("lens", 0)) == Shot.LENSES.size() - 1
		"fly3":
			return stars >= 3 and flying
		"special3":
			return stars >= 3 and slot == "special"
		"two":
			return int(shot.get("present", 1)) >= 2
		"new":
			return bool(shot.get("new_slot", false))
		"id":
			return bool(shot.get("seen", false))
		"calm":
			return int(shot.get("calm", 0)) >= 3
	return false


## 다 채운 줄의 수. done: 아홉 칸 참/거짓.
static func line_count(done: Array) -> int:
	var n := 0
	for l: Array in LINES:
		if l.all(func(i: int) -> bool: return i < done.size() and bool(done[i])):
			n += 1
	return n
