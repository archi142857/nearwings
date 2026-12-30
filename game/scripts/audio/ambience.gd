extends Node
## 장소의 환경음. 하천 공원이면 강물과 먼 도시(늘), 나뭇잎과 갈대에 부는 바람, 겨울바람, 여름 매미, 밤의 풀벌레다. 루프는 길이가 서로 달라 따로 돌린다.
## 시간대와 달마다 세기가 다르다(sounds.json의 time_of_day_db, month_db). 15~45초마다 먼 소리 하나가 무작위로 난다.
## 장소마다 다르다: 루프는 이름이 amb_<장소>_로 시작하고, 먼 소리는 places에 적은 장소에서만 난다(적지 않은 것은 어디서나). 새소리는 넣지 않는다.

const LOOPS := "amb_%s_"
const SHOTS := "amb_shot_"
const MOVE_SEC := 1.2              # 다른 장소로 갈 때 앞 장소의 소리가 새 장소의 소리로 바뀌는 시간
const FADE_IN := 1.5
const FADE_OUT := 0.5
const GAP := Vector2(15.0, 45.0)   # 먼 소리 사이 (초)

var main: Node
var sound: Node
var rng := RandomNumberGenerator.new()
var loops := {}                    # id → AudioStreamPlayer
var near := {}                     # 장소 → 그 장소의 소리가 들리는 정도 (있는 곳만 1)
var on := false
var level := 0.0
var next_shot := 0.0
var last_shot := ""
var at := ""                       # 지금 소리를 내는 장소


func setup(main_node: Node, sound_node: Node) -> void:
	main = main_node
	sound = sound_node
	next_shot = rng.randf_range(GAP.x, GAP.y)


## 지금 낼 수 있는 먼 소리들: 그 장소에 있는 것 가운데 밤에는 밤에도 나는 것만, 그 달에 없는 것과 앞에 난 것은 뺀다.
static func shot_choices(bank: SoundBank, night: bool, month: int, last: String, place := Places.HOME) -> Array[String]:
	return bank.ids(SHOTS).filter(func(id: String) -> bool:
		return id != last and (not night or bank.sounds[id]["night"]) and place in bank.sounds[id].get("places", [place]) \
				and SoundMix.month_gain(month, bank.sounds[id].get("month_db", [])) > 0.0)


## 그 장소의 루프들을 붙인다. 아직 다 읽지 않았으면 다음에 다시 본다.
func _build(place: String) -> void:
	var bank: SoundBank = sound.bank
	var ids := bank.ids(LOOPS % place)
	if not ids.all(bank.is_ready):
		return
	for id in ids:
		var p := AudioStreamPlayer.new()
		p.stream = bank.stream(id)
		p.bus = bank.sounds[id]["bus"]
		p.set_meta("place", place)
		add_child(p)
		loops[id] = p
	near[place] = 1.0 if near.is_empty() else 0.0


func _process(delta: float) -> void:
	if on and not near.has(main.place):
		_build(main.place)
	if near.is_empty():
		return
	if at != main.place:
		at = main.place
		for id: String in sound.players:   # 자전거 소리를 숲까지 끌고 가지 않는다
			if id.begins_with(SHOTS) and sound.players[id].playing and not at in sound.bank.sounds[id].get("places", [at]):
				sound.fade_out(id, MOVE_SEC)
	level = move_toward(level, 1.0 if on else 0.0, delta / (FADE_IN if on else FADE_OUT))
	for place: String in near:
		near[place] = move_toward(near[place], float(place == main.place), delta / MOVE_SEC)
	for id: String in loops:
		var s: Dictionary = sound.bank.sounds[id]
		var gain: float = level * near[loops[id].get_meta("place")] * SoundMix.month_gain(main.month, s.get("month_db", []))
		if s.has("time_of_day_db"):
			gain *= SoundMix.phase_gain(main.sky_hour, s["time_of_day_db"])
		var p: AudioStreamPlayer = loops[id]
		p.volume_db = SoundMix.to_db(gain)
		if gain > SoundMix.FLOOR and not p.has_stream_playback():
			p.play(rng.randf_range(0.0, p.stream.get_length()))
		elif gain <= SoundMix.FLOOR and p.has_stream_playback():   # 낮의 풀벌레처럼 안 들리는 것은 돌리지 않는다
			p.stop()
	if on:
		next_shot -= delta
		if next_shot <= 0.0:
			next_shot = rng.randf_range(GAP.x, GAP.y)
			var ids := shot_choices(sound.bank, TimeOfDay.phase(main.sky_hour) == "night", main.month, last_shot, main.place)
			if not ids.is_empty():
				last_shot = ids[rng.randi_range(0, ids.size() - 1)]
				sound.play(last_shot)


func stop_now() -> void:
	level = 0.0
	for id: String in loops:
		loops[id].stop()
