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
const STEMS := ["bed", "dawn", "day", "evening", "night"]
const FLOOR := 0.0001          # linear_to_db(0)은 -inf라 모든 소리가 꺼진다(Godot 이슈 #88133). −80dB에서 막는다
const OPEN_HZ := 20000.0       # 가방을 닫았을 때 저역 통과(사실상 끔)


## 배율 → 음량(dB). −80dB 아래로 가지 않는다.
static func to_db(gain: float) -> float:
	return linear_to_db(maxf(gain, FLOOR))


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
