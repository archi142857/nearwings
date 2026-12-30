class_name SoundBank
extends RefCounted
## 소리 목록과 값: 사운드 세션이 넘긴 assets/audio/sounds.json을 읽는다(tools/sound_import.py가 옮긴다).
## 소리마다 파일·버스·무작위 음높이와 음량, 환경음의 시간대별 세기, 횃대·비행 유형과 소리의 짝, 음악을 섞는 규칙이
## 모두 그 파일에서 나온다. 값을 바꿀 때는 그 파일을 다시 받아 옮긴다.
##
## 파일은 뒤에서(스레드) 읽는다. 켤 때 다 읽고 시작하면 로딩 화면이 그만큼 늦게 움직인다(102개, PC에서 0.2초).

const DIR := "res://assets/audio/"

var sounds := {}              # id → 그 소리의 값
var wing := {}                # 비행 유형 → 날갯짓 (small, direct, slow)
var land := {}                # 횃대 종류 → 내려앉는 소리 (branch, reed, hard, ground, water)
var land_at := {}             # 장소 → 그곳에서만 다른 내려앉는 소리 (숲의 땅은 낙엽)
var muffle := Vector2.ZERO    # 가방을 다 열었을 때 World 버스 (저역 통과 Hz, 음량 dB)
var bird_db := 0.0            # 새가 있을 때 시간대 층의 음량과 바꾸는 시간
var bird_sec := 1.0
var tool_off_sec := 1.0       # 도구를 들면 시간대 층을 끄고, 넣으면 다시 켠다
var tool_on_sec := 1.0
var duck_db := 0.0            # 징글이 울리는 동안 음악을 내린다
var duck_in := 1.0
var duck_out := 1.0
var duck_hold := {}           # 징글 id → 내려 두는 시간 (0이면 내리지 않는다)
var start_after := 0.0        # 로딩 화면이 걷히기 시작하고 이만큼 뒤에 공원 곡이 첫 박부터 들어온다 (징글의 센 박에서 두 박 뒤)
var start_fade := 1.0         # 공원 곡을 틀 때 커지는 시간 (첫 음이 묻히지 않게 짧다)
var dex_sec := 1.0            # 도감 곡과 바꾸는 시간, 도감 곡을 트는 자리, 도감을 보는 동안의 환경음
var dex_start := 0.0
var dex_ambience_db := 0.0
var stay_sec := 0.0           # 공원에 이만큼 머물면 음악을 쉰다
var rest_sec := Vector2.ZERO  # 쉬는 시간 (짧게, 길게)
var rest_fade := Vector2.ONE  # 쉴 때 끄고 켜는 시간 (짧게, 길게)
var part_beats := 32          # 공원 곡의 한 부분 (박)

var _streams := {}            # id → 꺼내 둔 소리
var _pending: Array[String] = []   # 뒤에서 읽으라고 하고 아직 꺼내지 않은 소리


func _init() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "sounds.json"))
	for s: Dictionary in d["sounds"]:
		sounds[s["id"]] = s
	wing = d["flight_to_wing"]
	land = d["perch_to_land"]
	land_at = d.get("perch_to_land_at", {})
	muffle = Vector2(d["world_muffle"]["cutoff_hz"], d["world_muffle"]["volume_db"])
	var r: Dictionary = d["music_rules"]
	bird_db = r["bird_present"]["colour_stems_db"]
	bird_sec = r["bird_present"]["fade_sec"]
	tool_off_sec = r["tool_in_hand"]["fade_out_sec"]
	tool_on_sec = r["tool_in_hand"]["fade_in_sec"]
	duck_db = r["stinger_duck"]["music_db"]
	duck_in = r["stinger_duck"]["attack_sec"]
	duck_out = r["stinger_duck"]["release_sec"]
	duck_hold = r["stinger_duck"]["hold_sec"]
	start_after = r["start"]["after_splash_sec"]
	start_fade = r["start"]["fade_sec"]
	dex_sec = r["dex"]["crossfade_sec"]
	dex_start = r["dex"]["start_sec"]
	dex_ambience_db = r["dex"]["ambience_db"]
	stay_sec = float(r["long_stay"]["after_min"]) * 60.0
	part_beats = int(r["long_stay"]["part_beats"])
	rest_sec = Vector2(r["long_stay"]["rest_min"][0], r["long_stay"]["rest_min"][1]) * 60.0
	rest_fade = Vector2(r["long_stay"]["fade_sec"][0], r["long_stay"]["fade_sec"][1])


## 이 낱말로 시작하는 소리들.
func ids(prefix: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in sounds:
		if id.begins_with(prefix):
			out.append(id)
	return out


## 그 장소의 횃대에 내려앉는 소리.
func land_sound(place: String, kind: String) -> String:
	return "sfx_land_" + String(land_at.get(place, {}).get(kind, land.get(kind, "branch")))


## 아직 읽지 않은 소리를 모두 뒤에서 읽기 시작한다.
func request() -> void:
	for id: String in sounds:
		if not _streams.has(id) and not id in _pending:
			_pending.append(id)
			for f: String in sounds[id]["files"]:
				ResourceLoader.load_threaded_request(DIR + f)


## 다 읽은 소리를 하나 꺼내 둔다 (프레임마다 부른다). 그래야 처음 틀 때 멈칫하지 않는다.
func collect() -> void:
	for id in _pending:
		if is_ready(id):
			stream(id)
			return


## 남은 것을 모두 꺼낸다 (앱을 끝낼 때). 꺼내지 않은 것은 엔진이 놓지 못하고 경고를 낸다.
func finish() -> void:
	while not _pending.is_empty():
		stream(_pending[0])


## 기다리지 않고 바로 꺼낼 수 있는지.
func is_ready(id: String) -> bool:
	return _streams.has(id) or (id in _pending and sounds[id]["files"].all(func(f: String) -> bool:
		return ResourceLoader.load_threaded_get_status(DIR + f) != ResourceLoader.THREAD_LOAD_IN_PROGRESS))


## 틀 수 있는 소리. 파일이 여럿이면 같은 것이 이어서 나오지 않게 무작위로 고르고 음높이와 음량을 조금씩 바꾼다.
func stream(id: String) -> AudioStream:
	if not _streams.has(id):
		var s: Dictionary = sounds[id]
		var pitch := float(s.get("random_pitch_semitones", 0.0))
		var volume := float(s.get("random_volume_db", 0.0))
		if s["files"].size() == 1 and pitch == 0.0 and volume == 0.0:
			_streams[id] = _file(id, s["files"][0])
		else:
			var r := AudioStreamRandomizer.new()
			r.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
			r.random_pitch_semitones = pitch
			r.random_volume_offset_db = volume
			for f: String in s["files"]:
				r.add_stream(-1, _file(id, f))
			_streams[id] = r
		_pending.erase(id)
	return _streams[id]


func _file(id: String, f: String) -> AudioStream:
	return ResourceLoader.load_threaded_get(DIR + f) if id in _pending else load(DIR + f)
