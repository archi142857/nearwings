extends Node
## 게임 소리: 버스, 효과음·징글·새 소리(play), 공원 음악과 도감 곡(park_music.gd), 환경음(ambience.gd).
## 소리와 값은 사운드 세션의 '1224 공원 소리 한 벌'이고 sounds.json에서 읽는다(SoundBank). 언제 트는지도 그 문서를 따른다.
##
## 버스: Master(HardLimiter −1dB) ← World(저역 통과) ← Music, Ambience, Birds / Master ← SFX, Stinger.
## 가방을 들여다보면 World만 먹먹해지고, 가방·도감 소리와 징글은 그대로 앞에 들린다.
## 소리는 기본으로 켜고(M6 재미 시험, 결정 기록 2026-10-23), 시험용 설정 '소리'나 --sound=0으로 모두 끈다.
## 음악·환경음·효과음의 크기는 사용자가 설정 화면에서 정한다(App.pref, SoundMix.BUS_PREF). 그 화면을 보는 동안에는 먹먹함을 걷는다.

const MINOR := ["sfx_photo_again", "sfx_photo_empty"]   # 앞 징글이 울리는 동안에는 겹쳐 내지 않는다
const SAME_SEC := 0.03     # 이 안에 겹친 같은 소리는 하나만 낸다 (두 마리를 찍어 도장이 같이 닿을 때)
const POLYPHONY := 3
const HUSH_SEC := 0.12     # 새가 놀라면 하던 행동의 소리를 이만큼에 걸쳐 줄인다
const OTHERS := "OTHER_MUSIC"   # 앱을 켜거나 돌아온 때에 다른 앱의 음악이 나오고 있으면 "1"인 값의 이름 (_others_playing)

var main: Node
var bank: SoundBank
var music: Node
var ambience: Node
var enabled := false
var park_open := false     # 로딩 화면이 걷히기 시작했다 (그때부터 음악과 환경음이 커진다)
var players := {}          # id(와 빠르기) → AudioStreamPlayer
var waiting: Array[Dictionary] = []   # 조금 뒤에 틀 소리 {id, left, speed}
var others := false        # 다른 앱의 음악을 들으며 켰다: 환경음과 효과음만 내고 우리 음악은 틀지 않는다. 음악 크기를 만지면 튼다(wake_music)
var listen := 0.0          # 설정 화면을 열어 소리를 또렷하게 들려주는 정도
var clock := 0.0
var last_at := {}          # id → 마지막으로 튼 때
var played := {}           # id → 튼 횟수 (자체 시험용)


static func ensure_buses() -> void:
	var master := 0
	var has_limiter := false
	for i in AudioServer.get_bus_effect_count(master):
		has_limiter = has_limiter or AudioServer.get_bus_effect(master, i) is AudioEffectHardLimiter
	if not has_limiter:
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -1.0
		AudioServer.add_bus_effect(master, lim)
	if _add_bus("World", "Master"):
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = SoundMix.OPEN_HZ
		lp.db = AudioEffectFilter.FILTER_12DB
		AudioServer.add_bus_effect(AudioServer.get_bus_index("World"), lp)
	for b: String in SoundMix.WORLD_BUSES:
		_add_bus(b, "World")
	for b: String in SoundMix.DIRECT_BUSES:
		_add_bus(b, "Master")


static func _add_bus(bus: String, send: String) -> bool:
	if AudioServer.get_bus_index(bus) >= 0:
		return false
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, bus)
	AudioServer.set_bus_send(i, send)
	return true


func setup(main_node: Node) -> void:
	main = main_node
	others = _others_playing()
	add_to_group("sound_players")   # App.quit()이 끝내기 전에 stop_now()를 부른다
	ensure_buses()
	bank = SoundBank.new()
	music = preload("res://scripts/audio/park_music.gd").new()
	add_child(music)
	music.setup(main, bank)
	ambience = preload("res://scripts/audio/ambience.gd").new()
	add_child(ambience)
	ambience.setup(main, self)
	App.pref_changed.connect(_on_pref)


func set_enabled(on: bool) -> void:
	enabled = on
	if on:
		if main.splash and not park_open:
			bank.stream("jingle_launch")   # 로딩 화면이 움직이자마자 울린다: 이것만 먼저 읽는다
		bank.request()
	else:
		waiting.clear()
		for id: String in players:
			players[id].stop()
	_refresh()


## 로딩 화면이 걷히고 공원이 보이기 시작한다.
func open_park(after_jingle := false) -> void:
	park_open = true
	music.wait = bank.start_after if after_jingle else 0.0
	_refresh()


func _refresh() -> void:
	music.on = enabled and park_open and App.pref("music") > 0.0 and not others
	ambience.on = enabled and park_open and App.pref("ambience") > 0.0


func _on_pref(_key: String) -> void:
	_refresh()


## 설정에서 음악 막대를 눌렀다: 다른 앱의 음악 때문이든 오래 머물러서든, 쉬던 음악을 크기를 맞추는 동안 들리게 다시 튼다.
## 막대가 이미 그 크기여서 값이 그대로여도 튼다.
func wake_music() -> void:
	others = false
	music.end_rest()
	_refresh()


## 소리 하나를 튼다 (after초 뒤에). speed: 몇 배 빠르기로 트는지.
func play(id: String, after := 0.0, speed := 1.0) -> void:
	if not enabled or not bank.sounds.has(id) or (others and id == "jingle_launch"):
		return
	if after > 0.0:
		waiting.append({"id": id, "left": after, "speed": speed})
		return
	if clock - float(last_at.get(id, -1.0)) < SAME_SEC or (id in MINOR and music.duck_left > 0.0):
		return
	if App.pref(SoundMix.BUS_PREF[bank.sounds[id]["bus"]]) <= 0.0:   # 크기를 0으로 둔 소리: 징글이 음악을 내리지도 않는다
		return
	last_at[id] = clock
	played[id] = int(played.get(id, 0)) + 1
	_player(id, speed).play()
	music.duck_for(float(bank.duck_hold.get(id, 0.0)))


## 새가 내는 소리: in(앉기 1초 전), land(앉음), out(날아감), pass(지나감), alert(경계), flush(놀라 날아감), dive(놀라 잠수함), act:<행동>:<그림>.
## 행동 소리는 부리로 쪼거나 물이 튀는 소리이고 울음이 아니다(결정 기록 2026-10-23). 소리 없이 나는 새(silent, 올빼미 무리)는 날개 소리를 내지 않는다.
func play_bird(b: Bird, what: String) -> void:
	if what in ["alert", "flush", "dive"] and b.act_sound != "":   # 놀라면 하던 행동의 소리도 멎는다
		fade_out(b.act_sound, HUSH_SEC)
		b.act_sound = ""
	if what == "land":
		play(bank.land_sound(main.place, b.kind))
	elif what == "alert":
		play("sfx_rustle")
	elif what == "dive":
		# 뿔논병아리는 튀지 않고 미끄러지듯 든다. 검은목논병아리(31cm)는 논병아리처럼 작게 든다
		play("sfx_dive_smooth" if b.sp["id"] == "podiceps_cristatus" else "sfx_dive_big" if float(b.sp.get("length_cm", 0.0)) >= 32.0 else "sfx_dive_small")
	elif b.sp.get("silent", false) and not what.begins_with("act:"):
		return
	elif what == "flush":
		var big: bool = float(b.sp.get("length_cm", 0.0)) >= 30.0 and b.sp["id"] != "cyanopica_cyanus"   # 멧비둘기(33cm)부터 날개 부딪는 소리가 뚜렷하다. 물까치(37cm)는 반 넘게 꼬리라 몸이 작다
		if big and b.sp["flight"] == "slow":   # 왜가리, 말똥가리: 한 번 한 번이 느리고 무겁다
			play("sfx_flush_slow", 0.0, b.flap_speed())
			if b.kind in ["water", "shallow"]:
				play("act_splash_small")
		else:
			play("sfx_flush_water" if big and b.kind in ["water", "shallow"] else "sfx_flush_big" if big else "sfx_flush_small")
	elif what.begins_with("act:"):
		var part := what.split(":")
		var id := SoundMix.act_sound(part[1], int(part[2]), b.act_first, b.act_loop)
		if b.kind in ["water", "shallow"] and bank.sounds.has(id + "_water"):   # 물에서 몸을 털거나 부리를 박으면 물이 튄다
			id += "_water"
		elif b.kind == "mud" and bank.sounds.has(id + "_mud"):   # 펄에서 뽑는 갯지렁이는 풀밭의 지렁이와 소리가 다르다
			id += "_mud"
		if id != "":
			b.act_sound = id
		play(id)
	else:
		play("sfx_wing_%s_%s" % [bank.wing[b.sp["flight"]], what], 0.0, b.flap_speed())


## 울리고 있는 소리를 sec초에 걸쳐 줄여 멈춘다.
func fade_out(id: String, sec: float) -> void:
	if not players.has(id):
		return
	var p: AudioStreamPlayer = players[id]
	var full := float(bank.sounds[id]["volume_db"])   # p의 크기는 앞서 줄어들던 도중의 값일 수 있다
	var tw := create_tween()
	tw.tween_property(p, "volume_linear", SoundMix.FLOOR, sec)
	tw.tween_callback(func() -> void:
		p.stop()
		p.volume_db = full)


func _player(id: String, speed := 1.0) -> AudioStreamPlayer:
	var key := id if speed == 1.0 else "%s×%.2f" % [id, speed]   # 빠르기를 나눠 쓰면 앞서 울리던 것까지 바뀐다
	if not players.has(key):
		var p := AudioStreamPlayer.new()
		p.stream = bank.stream(id)
		p.bus = bank.sounds[id]["bus"]
		p.volume_db = float(bank.sounds[id]["volume_db"])
		p.pitch_scale = speed
		p.max_polyphony = POLYPHONY
		add_child(p)
		players[key] = p
	return players[key]


func _process(delta: float) -> void:
	bank.collect()
	clock += delta
	for w in waiting.duplicate():
		w["left"] -= delta
		if w["left"] <= 0.0:
			waiting.erase(w)
			play(w["id"], 0.0, w["speed"])
	# 가방을 열면 먹먹해진다. 도감은 가방 위에 펼치지만 도감 곡은 또렷해야 해서, 도감으로 넘어간 만큼 걷는다
	listen = move_toward(listen, float(main.settings_ui.is_open()), delta / bank.dex_sec)
	var f := SoundMix.world_filter(main.bag.focus() * (1.0 - maxf(music.book, listen)), bank.muffle)
	var world := AudioServer.get_bus_index("World")
	(AudioServer.get_bus_effect(world, 0) as AudioEffectLowPassFilter).cutoff_hz = f.x
	AudioServer.set_bus_volume_db(world, f.y)
	# 대신 도감을 보는 동안에는 공원의 환경음과 새가 오가는 소리를 작게 물린다
	var aside := lerpf(1.0, db_to_linear(bank.dex_ambience_db), music.book)
	for b: String in SoundMix.BUS_PREF:
		var gain := SoundMix.user_gain(App.pref(SoundMix.BUS_PREF[b]))
		if b in ["Ambience", "Birds"]:
			gain *= aside
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(b), SoundMix.to_db(gain))


## 앱이 뒤로 가면(홈 버튼, 다른 앱) 멈추고, 돌아오면 그 자리부터 잇는다 (안드로이드·iOS).
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_RESUMED:
		for p: AudioStreamPlayer in find_children("*", "AudioStreamPlayer", true, false):
			p.stream_paused = what == NOTIFICATION_APPLICATION_PAUSED
	if what == NOTIFICATION_APPLICATION_RESUMED:
		if not main.ads.back_from_ad():   # 방금 본 광고의 소리를 다른 앱의 음악으로 알지 않게
			others = _others_playing()
		_refresh()


## 안드로이드는 앱 클래스가 자바 속성에 적어 둔다(tools/android_source.py). 환경 변수로는 넘기지 못할 때가 있다
## (폰용 앱을 번역해 돌리는 에뮬레이터와 PC는 자바와 엔진의 환경 변수가 따로다). 환경 변수에 적힌 것이 있으면 그것이 먼저다: 자체 시험이 어느 기기에서나 이것으로 흉내 낸다.
func _others_playing() -> bool:
	if OS.has_environment(OTHERS):
		return OS.get_environment(OTHERS) == "1"
	if OS.get_name() == "Android":
		return JavaClassWrapper.wrap("java.lang.System").getProperty(OTHERS) == "1"
	if ClassDB.class_exists(Share.IOS):
		return ClassDB.class_call_static(Share.IOS, "others_playing")
	return false


## 바로 멈춘다 (앱을 끝낼 때).
func stop_now() -> void:
	set_enabled(false)
	music.stop_now()
	ambience.stop_now()
	bank.finish()


func _exit_tree() -> void:
	# 재생을 멈추고 소리를 놓는다. 앱은 App.quit()으로 끝내야 오디오 서버가 재생을 치운 뒤 끝난다.
	# 무비 메이커(--quit-after)처럼 엔진이 바로 끝나면 '자원이 남았다' 알림이 뜬다(tools/audio_check.py가 거른다).
	for p: AudioStreamPlayer in find_children("*", "AudioStreamPlayer", true, false):
		p.stop()
		p.stream = null
