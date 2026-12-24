extends Node
## 공원 음악과 도감 곡. 공원 곡은 다섯 줄기를 AudioStreamSynchronized 하나로 함께 돌리며 섞는다(SoundMix).
##   새가 없을 때: 바탕 + 시간대 층. 새가 있으면 시간대 층만 조금 물러난다.
##   쌍안경이나 카메라를 들면 시간대 층을 끄고 바탕만 둔다.
##   징글이 울리는 동안 음악 전체를 내린다. 도감을 펴면 도감 곡으로 바꾸고 덮으면 공원 곡으로 돌아온다.
##   오래 머물면 음악을 잠깐 쉬고, 곡의 다른 부분에서 다시 들어온다.
## 얼마나, 몇 초에 걸쳐 바꾸는지는 모두 sounds.json 값이다(SoundBank).

const FADE_OUT := 0.5      # 끌 때 (초)

var main: Node
var bank: SoundBank
var rng := RandomNumberGenerator.new()   # 새 움직임(App.rng)과 따로 둔다
var park: AudioStreamPlayer
var sync: AudioStreamSynchronized
var dex: AudioStreamPlayer
var on := false
var wait := 0.0            # 켠 뒤 이만큼 기다렸다 튼다 (초)
var level := 0.0           # 켜고 끄기 (0~1)
var bird := 0.0            # 새가 있는 정도
var tool := 0.0            # 도구를 든 정도
var book := 0.0            # 도감 곡으로 넘어간 정도
var duck := 0.0            # 징글 때문에 내린 정도
var duck_left := 0.0       # 앞으로 더 내려 둘 시간
var rest := 0.0            # 오래 머물러 쉬는 정도 (1 = 음악 없음)
var rest_left := 0.0       # 앞으로 더 쉴 시간
var rest_fade := 8.0
var stay := 0.0            # 쉬지 않고 머문 시간
var start_at := 0.0        # 공원 곡을 다시 틀 때 시작할 자리 (초)


func setup(main_node: Node, sound_bank: SoundBank) -> void:
	main = main_node
	bank = sound_bank


## 파일을 다 읽었으면 재생 노드를 만든다. 아직이면 다음 프레임에 다시 본다.
func _build() -> bool:
	var ids := SoundMix.STEMS.map(func(s: String) -> String: return "bgm_park_" + s)
	if not (ids + ["bgm_dex"]).all(bank.is_ready):
		return false
	sync = AudioStreamSynchronized.new()
	sync.stream_count = ids.size()
	for i in ids.size():
		sync.set_sync_stream(i, bank.stream(ids[i]))
	park = _player(sync)
	dex = _player(bank.stream("bgm_dex"))
	return true


func _player(stream: AudioStream) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = "Music"
	add_child(p)
	return p


## 징글이 울린다: sec초 동안 음악을 내려 둔다.
func duck_for(sec: float) -> void:
	duck_left = maxf(duck_left, sec)


func _process(delta: float) -> void:
	if on:
		wait = maxf(0.0, wait - delta)
	if not park and not (on and _build()):
		return
	level = move_toward(level, 1.0 if on and wait <= 0.0 else 0.0, delta / (bank.start_fade if on else FADE_OUT))
	bird = move_toward(bird, 1.0 if main.spawner.bird_present() else 0.0, delta / bank.bird_sec)
	var held: bool = main.tool != ""
	tool = move_toward(tool, 1.0 if held else 0.0, delta / (bank.tool_off_sec if held else bank.tool_on_sec))
	book = move_toward(book, 1.0 if main.dex_ui.is_open() else 0.0, delta / bank.dex_sec)
	tick_duck(delta)
	tick_rest(delta)

	var db := SoundMix.stem_db(main.clock_hour, SoundMix.colour_gain(bird, tool, bank.bird_db))
	for i in db.size():
		sync.set_sync_stream_volume(i, db[i])
	var gain := level * db_to_linear(bank.duck_db * duck)
	_run(park, level > 0.0 and rest < 1.0, gain * (1.0 - rest) * cos(book * PI * 0.5), start_at)
	park.stream_paused = book >= 1.0   # 도감을 보는 동안 멈춰 두었다가 그 자리부터 잇는다
	_run(dex, level > 0.0 and book > 0.0, gain * sin(book * PI * 0.5), bank.dex_start)   # 다 바뀌는 순간에 첫 박이 온다


func _run(p: AudioStreamPlayer, wanted: bool, gain: float, from: float) -> void:
	p.volume_db = SoundMix.to_db(gain)
	if wanted and not p.has_stream_playback():
		p.play(from)
	elif not wanted and p.has_stream_playback():
		p.stop()


func tick_duck(delta: float) -> void:
	var down := duck_left > 0.0
	duck = move_toward(duck, 1.0 if down else 0.0, delta / (bank.duck_in if down else bank.duck_out))
	duck_left = maxf(0.0, duck_left - delta)


## 공원에 오래 머물면 음악을 천천히 끄고 1~3분 쉬었다가 다시 켠다. 도감을 보는 시간은 세지 않는다.
func tick_rest(delta: float) -> void:
	if rest_left > 0.0:
		rest = move_toward(rest, 1.0, delta / rest_fade)
		if rest >= 1.0:
			rest_left -= delta
		return
	rest = move_toward(rest, 0.0, delta / rest_fade)
	if book <= 0.0:
		stay += delta
	if stay >= bank.stay_sec:
		stay = 0.0
		rest_left = rng.randf_range(bank.rest_sec.x, bank.rest_sec.y)
		rest_fade = rng.randf_range(bank.rest_fade.x, bank.rest_fade.y)
		var s: Dictionary = bank.sounds["bgm_park_bed"]
		var beats := int(s["beat_count"])
		var part := rng.randi_range(0, beats / bank.part_beats - 1) * bank.part_beats
		start_at = fposmod(part * 60.0 / float(s["bpm"]) - rest_fade, beats * 60.0 / float(s["bpm"]))   # 다 커졌을 때 그 부분이 시작한다


## 쉬는 중이면 바로 다시 튼다.
func end_rest() -> void:
	if rest_left > 0.0 or rest > 0.0:
		rest_left = 0.0
		rest_fade = 1.0


func stop_now() -> void:
	level = 0.0
	for p in [park, dex]:
		if p:
			p.stop()
