extends Node
## 공원 환경음: 강물과 먼 도시(늘), 나뭇잎과 갈대에 부는 바람, 겨울바람, 여름 매미, 밤의 풀벌레. 루프는 길이가 서로 달라 따로 돌린다.
## 시간대와 달마다 세기가 다르다(sounds.json의 time_of_day_db, month_db). 15~45초마다 먼 소리 하나가 무작위로 난다.
## 새소리는 넣지 않는다.

const LOOPS := "amb_urban_river_park_"
const SHOTS := "amb_shot_"
const FADE_IN := 1.5
const FADE_OUT := 0.5
const GAP := Vector2(15.0, 45.0)   # 먼 소리 사이 (초)

var main: Node
var sound: Node
var rng := RandomNumberGenerator.new()
var loops := {}                    # id → AudioStreamPlayer
var on := false
var level := 0.0
var next_shot := 0.0
var last_shot := ""


func setup(main_node: Node, sound_node: Node) -> void:
	main = main_node
	sound = sound_node
	next_shot = rng.randf_range(GAP.x, GAP.y)


## 지금 낼 수 있는 먼 소리들: 밤에는 밤에도 나는 것만, 그 달에 없는 것과 앞에 난 것은 뺀다.
static func shot_choices(bank: SoundBank, night: bool, month: int, last: String) -> Array[String]:
	return bank.ids(SHOTS).filter(func(id: String) -> bool:
		return id != last and (not night or bank.sounds[id]["night"]) and SoundMix.month_gain(month, bank.sounds[id].get("month_db", [])) > 0.0)


func _build() -> bool:
	var bank: SoundBank = sound.bank
	var ids := bank.ids(LOOPS)
	if not ids.all(bank.is_ready):
		return false
	for id in ids:
		var p := AudioStreamPlayer.new()
		p.stream = bank.stream(id)
		p.bus = bank.sounds[id]["bus"]
		add_child(p)
		loops[id] = p
	return true


func _process(delta: float) -> void:
	if loops.is_empty() and not (on and _build()):
		return
	level = move_toward(level, 1.0 if on else 0.0, delta / (FADE_IN if on else FADE_OUT))
	for id: String in loops:
		var s: Dictionary = sound.bank.sounds[id]
		var gain := level * SoundMix.month_gain(main.month, s.get("month_db", []))
		if s.has("time_of_day_db"):
			gain *= SoundMix.phase_gain(main.clock_hour, s["time_of_day_db"])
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
			var ids := shot_choices(sound.bank, TimeOfDay.phase(main.clock_hour) == "night", main.month, last_shot)
			last_shot = ids[rng.randi_range(0, ids.size() - 1)]
			sound.play(last_shot)


func stop_now() -> void:
	level = 0.0
	for id: String in loops:
		loops[id].stop()
