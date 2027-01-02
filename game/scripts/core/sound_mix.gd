class_name SoundMix
extends RefCounted
## 소리 섞기 계산. 상태가 없는 함수만 둔다 (단위 시험 대상). 방식은 `04_사운드 계획.md` '넘겨주기'와 사운드 세션의
## 섞는 규칙(1224 공원 소리 한 벌)을 따르고, 값은 sounds.json에서 읽어(SoundBank) 넘겨준다.
##
## 공원 음악은 한 곡을 다섯 줄기로 만든다: 0 바탕(늘 0dB), 1 새벽, 2 낮, 3 해 질 녘, 4 밤(시간대 층).
## 시간대 층의 무게 w는 배경 색표를 섞는 TimeOfDay.blend와 같다(색표 a에 1 − t, b에 t, 나머지 0).
## 음량은 같은 힘 곡선 g = sin(w·π/2)로 바꾼다. 두 층이 섞이는 동안 g² 합이 1이라 전체 세기가 그대로다.
## 가방을 들여다보면(흐림 정도 a) 공원 소리가 World 버스에서 먹먹해진다: 저역 통과 cutoff = 20000 × (끝값/20000)^a,
## 음량 a × 끝 음량.

const WORLD_BUSES := ["Music", "Ambience", "Birds"]   # World로 간다: 가방을 열면 먹먹해진다
const DIRECT_BUSES := ["SFX", "Stinger"]              # Master로 바로 간다: 늘 또렷하다
## 버스 → 그 크기를 정하는 사용자 설정 (Prefs). 날갯짓과 징글도 효과음이다.
const BUS_PREF := {"Music": "music", "Ambience": "ambience", "Birds": "sfx", "SFX": "sfx", "Stinger": "sfx"}
const STEMS := ["bed", "dawn", "day", "evening", "night"]
## 행동이 내는 소리: [소리, 그 그림이 나올 때(번호), 얼마나 자주]. each 나올 때마다, loop 한 바퀴에 한 번, once 그 행동에 한 번.
## 없는 행동은 조용하다. 부리로 쪼거나 물이 튀는 소리이고 울음은 없다(결정 기록 2026-10-23).
const ACT_SOUND := {
	"peck": ["act_peck", 1, "each"], "cache": ["act_peck", 2, "each"], "crack": ["act_crack", 2, "each"], "catch": ["act_slap", 2, "each"],
	"drum": ["act_drum", 1, "loop"], "climb": ["act_claw", 1, "each"], "wipe": ["act_wipe", 2, "each"], "hop": ["act_hop", 1, "each"],
	"dust": ["act_dust", 2, "loop"], "flap": ["act_flap", 2, "each"], "fluff": ["act_shake", 1, "once"], "split": ["sfx_land_reed", 1, "once"],
	"upend": ["act_dip", 1, "once"], "strike": ["act_splash_big", 1, "loop"], "weed": ["act_splash_small", 1, "once"], "skim": ["act_splash_small", 1, "once"],
	"husk": ["act_husk", 2, "each"], "seed": ["act_seed", 2, "each"], "rake": ["act_rake", 2, "each"], "whirr": ["act_whirr", 1, "loop"],
	"pellet": ["act_pellet", 2, "loop"], "acorn": [["act_bury", 1, "loop"], ["act_leaf", 2, "each"]],   # 그림마다 소리가 다르면 줄을 여럿 적는다
	"sift": ["act_sift", 2, "each"], "peer": [["act_dunk", 1, "each"], ["act_drip", 2, "each"]], "tap": ["act_tap", 1, "each"],
	"hide": ["act_claw", 1, "loop"], "kaki": ["act_fruit", 1, "each"], "toss": ["act_leaf", 2, "each"],
	"shake": ["act_ruffle", 1, "loop"], "down": ["act_claw", 2, "each"], "wedge": ["act_crack", 2, "each"], "impale": ["act_thorn", 1, "each"],
	"elm": ["act_seed", 2, "each"], "dash": [["act_wade", 1, "each"], ["act_wade", 2, "each"]], "stir": ["act_stir", 2, "each"],
	"maple": ["act_samara", 2, "each"], "bundle": ["act_rummage", 1, "each"],
	"nook": ["act_nook", 2, "each"], "flutter": ["act_flutter", 1, "loop"], "cone": ["act_cone", 1, "each"], "dip": ["act_dab", 1, "each"],
	"probe": ["act_probe", 1, "each"], "dandelion": [["act_pluck", 1, "each"], ["act_seed", 2, "each"]],
	"alder": [["act_alder", 1, "each"], ["act_seed", 2, "each"]],
	"graze": ["act_graze", 1, "each"], "dig": ["act_dig", 1, "each"], "prance": ["act_prance", 1, "loop"], "whiffle": ["act_whiffle", 1, "loop"],
	"roll": ["act_roll", 1, "loop"], "peel": ["act_peel", 1, "each"], "crush": ["act_crush", 2, "each"], "worm": ["act_worm", 2, "each"],
	"under": [["act_under", 1, "each"], ["act_under_out", 2, "each"]], "bud": ["act_bud", 2, "each"], "catkin": ["act_catkin", 2, "each"], "pluck": ["act_quill", 2, "each"],
	"sweep": [["act_sweep", 1, "each"], ["act_sweep", 2, "each"]], "pry": ["act_pry", 1, "loop"], "rinse": ["act_rinse", 1, "each"],
	"poke": [["act_poke", 1, "each"], ["act_poke_deep", 2, "each"]], "crab": ["act_crab", 2, "each"], "stitch": ["act_stitch", 1, "each"],
	"paddle": ["act_paddle", 1, "loop"], "swoop": ["act_swoop", 1, "loop"],
	"shell": ["act_shell", 2, "loop"], "bash": ["act_bash", 2, "each"], "stoop": ["act_stoop", 1, "loop"],
	"curtsy": ["act_curtsy", 2, "each"], "side": ["act_side", 2, "each"],
	"flip": ["act_flip", 2, "loop"], "tremble": ["act_tremble", 1, "loop"], "feign": [["act_feign", 1, "each"], ["act_feign_wing", 2, "each"]],
	"sally": ["act_sally", 2, "loop"], "leap": ["act_leap", 2, "loop"], "rustle": ["act_litter", 1, "loop"], "stroll": ["act_stroll", 2, "loop"],
	"lift": ["act_lift", 2, "each"], "drill": ["act_drill", 1, "loop"], "jab": ["act_jab", 1, "loop"], "scurry": ["act_scurry", 1, "loop"], "pick": ["act_pick", 1, "each"],
	"screw": [["act_poke_deep", 1, "each"], ["act_screw", 2, "each"]], "lunge": ["act_lunge", 2, "each"],
	"dab": ["act_pick", 1, "each"], "bathe": ["act_bathe", 1, "loop"], "ice": [["act_ice", 1, "each"], ["act_ice_gulp", 2, "each"]], "plunge": ["act_plunge", 2, "loop"],
	"wingdive": ["act_wingdive", 1, "loop"], "quill": ["act_nibble", 1, "each"], "spring": ["act_spring", 1, "loop"], "skip": ["act_skip", 1, "loop"], "surf": ["act_surf", 1, "loop"],
}
const FLOOR := 0.0001          # linear_to_db(0)은 -inf라 모든 소리가 꺼진다(Godot 이슈 #88133). −80dB에서 막는다
const OPEN_HZ := 20000.0       # 가방을 닫았을 때 저역 통과(사실상 끔)


## 배율 → 음량(dB). −80dB 아래로 가지 않는다.
static func to_db(gain: float) -> float:
	return linear_to_db(maxf(gain, FLOOR))


## 설정의 소리 크기(0~1) → 배율. 반이면 −10dB로, 귀에 반쯤으로 들린다.
static func user_gain(level: float) -> float:
	return pow(level, 5.0 / 3.0)


## 줄기마다 무게 (바탕은 1).
static func stem_weights(hour: float) -> PackedFloat32Array:
	var b := TimeOfDay.blend(hour)
	var w := PackedFloat32Array([1.0, 0.0, 0.0, 0.0, 0.0])
	var t: float = b[2]
	w[STEMS.find(b[0])] += 1.0 - t
	w[STEMS.find(b[1])] += t
	w[0] = 1.0
	return w


## 무게 → 음량 배율 (같은 힘 곡선).
static func stem_gain(weight: float) -> float:
	return sin(clampf(weight, 0.0, 1.0) * PI * 0.5)


## 줄기마다 음량(dB). 바탕은 늘 0dB이고, 시간대 층에는 colour(0~1)를 곱한다.
static func stem_db(hour: float, colour := 1.0) -> PackedFloat32Array:
	var w := stem_weights(hour)
	var out := PackedFloat32Array()
	for i in STEMS.size():
		out.append(0.0 if i == 0 else to_db(stem_gain(w[i]) * colour))
	return out


## 시간대 층에 곱하는 배율: 새가 있으면(bird 0~1) bird_db만큼 물러나고, 도구를 들면(tool 0~1) 꺼진다.
static func colour_gain(bird: float, tool: float, bird_db: float) -> float:
	return db_to_linear(bird_db * bird) * (1.0 - tool)


## 환경음의 배율: 시간대마다 정한 세기(dB, null이면 끔)를 배경과 같은 무게로 섞는다.
static func phase_gain(hour: float, phase_db: Dictionary) -> float:
	var b := TimeOfDay.blend(hour)
	return lerpf(_gain_of(phase_db[b[0]]), _gain_of(phase_db[b[1]]), b[2])


## 환경음의 그 달 배율. month_db: 1~12월의 세기(dB, null이면 그 달에는 끔). 적지 않은 소리는 늘 1.
static func month_gain(month: int, month_db: Array) -> float:
	return 1.0 if month_db.size() < 12 else _gain_of(month_db[month - 1])


static func _gain_of(db: Variant) -> float:
	return 0.0 if db == null else db_to_linear(float(db))


## 가방 흐림 정도 a(0~1) → World 버스 (저역 통과 Hz, 음량 dB). end: 다 열었을 때의 두 값.
static func world_filter(a: float, end: Vector2) -> Vector2:
	a = clampf(a, 0.0, 1.0)
	return Vector2(OPEN_HZ * pow(end.x / OPEN_HZ, a), end.y * a)


## 셔터 뒤 이름표가 닿을 때 낼 소리 하나: 한 쪽 완성 > 새로 찾음 > 이미 찾음 > 빈 사진.
## results: 찍힌 새마다 Collection.photo의 결과.
static func shot_sound(results: Array) -> String:
	var out := "sfx_photo_empty"
	for r: Dictionary in results:
		if r["complete"]:
			return "jingle_page"
		if r["new"]:
			out = "jingle_new"
		elif out != "jingle_new":
			out = "sfx_photo_again"
	return out


## 행동의 그림이 바뀔 때 낼 소리. first: 이 바퀴에서 처음 나온 그림인지, loop: 몇 바퀴째인지. 없으면 빈 글.
static func act_sound(act: String, picture: int, first: bool, loop: int) -> String:
	var e: Array = ACT_SOUND.get(act, [])
	if not e.is_empty() and e[0] is Array:   # 그림마다 소리가 다른 행동
		var own := e.filter(func(x: Array) -> bool: return x[1] == picture)
		e = own[0] if not own.is_empty() else []
	if e.is_empty() or picture != e[1]:
		return ""
	match e[2]:
		"each":
			return e[0]
		"loop":
			return e[0] if first else ""
	return e[0] if first and loop == 0 else ""
