class_name Bird
extends Node2D
## 새 한 마리. position은 발끝(가지·땅에 닿는 점)이고 단위는 배경 칸이다.
## 그림에서 두 발의 가운데와 발끝 줄이 만나는 점(SpeciesDB.feet_point)을 발끝에 맞춘다. 꼬리나 내린 날개는 그 아래로 내려간다.
## 날 때도 같은 기준점을 써서 내려앉을 때 튀지 않고, 돌아설 때는 발이 제자리에 남는다. 날 때는 날개 올림·내림 두 장을 번갈아 그린다.
## 그림은 모두 왼쪽을 본다고 가정한다.
##
## 앉은 새는 가만히 있지 않는다: 작은 새는 가지 위에서 종종 자리를 옮기고, 땅의 새는 걷고, 물새는 떠다닌다(_wander).
## 마음(BirdMind)이 편하면 그 종의 행동(data/life.json)을 하고, 놀라면 머리 위에 표시를 띄우며 멈춘다(경계). 떠나기 바로
## 전에는 갈 쪽을 보고 몸을 낮춘다(GO_SEC). 공중에서 볼 행동이 있는 새(정지비행, 맴돌기, 물 스치기)는 지나가면서 한다(pass_with_act).
## 물에 떠 있다 놀라면 날지 않고 잠수하는 새(sp["dive"]: 흰죽지, 논병아리 등)는 잠수하는 그림 두 장을 보이고 물결(Ripple)만 남긴다.

signal sounded(what: String)   # 소리 낼 때 (Sound.play_bird): in, land, out, pass, flush, dive, alert, act:<행동>:<그림 번호>
signal acted(id: String)       # 행동을 시작했다

enum State { ARRIVING, PERCHED, LEAVING, PASSING, DIVING }

const SPEED := {"undulating": 58.0, "direct": 72.0, "slow": 40.0}  # 배경 칸/초
const FLAP_HZ := {"undulating": 9.0, "direct": 6.0, "slow": 2.2}   # 1초에 날개를 치는 횟수. 잰 값이 따로 있는 새는 species.json의 flap_hz
const WING := {State.ARRIVING: "in", State.LEAVING: "out", State.PASSING: "pass"}
const WING_IN_SEC := 1.0        # 날아드는 소리는 1초이고 끝이 앉는 순간이다 (날갯짓이 다른 새는 그만큼 길거나 짧다: flap_speed)
const WING_PASS_MID := 1.1      # 지나가는 소리는 2.2초이고 가운데가 가장 크다. 화면 가운데를 지날 때에 맞춘다
const GO_SEC := 0.55            # 떠나기 전 몸을 낮추는 시간
const FLUSH_SPEED := 1.45       # 놀라서 날아갈 때 빠르기
const DIVE_SEC := [0.16, 0.24]  # 잠수하는 그림마다 보이는 시간 (몸을 꽂는 모습, 꼬리만 남은 모습)
const HOP_SEC := 0.15           # 한 번 폴짝
const HOP_UP := 2.4             # 그때 뜨는 높이 (배경 칸)
const HOP_FAR := [3.0, 5.0]     # 그때 가는 거리 (배경 칸)
const HOP_BIG := 1.6            # 어치처럼 큰 새는 몸길이만큼 더 멀리 뛴다. 많아야 이 배
const WALK := 7.0               # 걷는 빠르기 (배경 칸/초)
const SWIM := 2.6               # 떠다니는 빠르기
const TICK_SEC := 0.22          # 경계할 때 두리번거리는 간격의 최소
const LONG_ACT_MS := 3200.0     # 한 바퀴가 이보다 길면(졸기, 쉬기) 끝까지 기다리지 않고 멈춘다. 한 바퀴 내내 소리가 이어지는 행동(pry, roll, whirr)은 이보다 짧아서 소리만 남지 않는다
const RISE_SEC := 2.4           # 내리꽂힌 새가 날갯짓하며 처음 높이로 다시 오르는 시간
const WHEEL_TURNS := 1.5        # 맴도는 새가 도는 바퀴 수. 반 바퀴가 더 있어 온 쪽으로 돌아간다

var sp: Dictionary
var state := State.ARRIVING
var feet := Vector2.ZERO        # 실제 발끝 위치 (화면에 맞추기 전)
var p0 := Vector2.ZERO          # 비행 경로 (2차 베지어)
var p1 := Vector2.ZERO
var p2 := Vector2.ZERO
var dur := 1.0
var t := 0.0
var stay := 6.0                 # 앉아 있을 남은 시간 (초)
var idle_left := 2.0
var kind := ""                  # 앉은 횃대 종류
var perch := {}                 # 앉은 횃대 (Perches.items의 하나). 옮겨 다닐 수 있는 범위
var limits := Rect2()           # 화면 요소에 가리지 않는 범위 (배경 칸). 옮겨 다녀도 이 안에 있는다
var facing_left := true
var flap := 0.0
var wing_at := -1.0             # 이 비행에서 날갯짓 소리를 낼 때 (t, 냈으면 -1)
var offscreen := 0.0            # 앉은 채로 화면 밖에 있던 시간
var spot := Rect2()             # 앉을 자리 (겹침 검사용, 월드 칸)
var bird_cell := 0.8            # 새 한 칸 = 배경 몇 칸 (배경 칸 1.25배면 0.8)
var step := 0.2                 # 화면 한 화소 = 배경 몇 칸
var snap_cells := false         # 칸 단위로 끊어 움직이기 (비교용)
var phase := "day"              # 지금 시간대 (TimeOfDay.phase)와 달, 있는 장소. 어떤 행동은 정해진 때나 장소에서만 한다
var month := 1
var place := ""
var sprite: Sprite2D
var mind: BirdMind
var act := {}                   # 지금 하는 행동 (sp["acts"]의 하나, 없으면 빈 사전)
var act_ms := 0.0               # 그 행동의 한 바퀴에서 지난 밀리초
var act_step := -1              # 지금 보이는 seq 번호
var act_loop := 0               # 몇 바퀴째인지
var act_first := true           # 지금 그림이 이 바퀴에서 처음 나왔는지 (소리를 한 번만 낼 때)
var act_over := false           # 그만하려는 중: 한 바퀴를 마저 하고 멈춘다
var act_sound := ""             # 행동하며 마지막으로 낸 소리 (Sound.play_bird가 적는다. 놀라면 그 소리도 멎는다)
var lift := 0.0                 # 그림을 이만큼 띄워 그린다 (폴짝, 새 칸이 아니라 배경 칸)
var hops := 0                   # 이어서 폴짝할 남은 횟수
var hop_t := -1.0
var hop_big := 1.0              # 작은 새의 몇 배로 뛰는지
var hop_from := Vector2.ZERO
var hop_to := Vector2.ZERO
var walk_to := INF              # 걸어갈 x (INF면 서 있다)
var swim_dir := 0.0
var climb := 1.0                # 줄기를 오르는지(1), 뒷걸음으로 내려오는지(-1). 머리를 아래로 두고 내려가는 새는 늘 1
var go_t := -1.0                # 떠나기 전 몸을 낮춘 시간 (-1이면 아직)
var go_to := Vector2.ZERO
var fled := false               # 놀라서 날아갔거나 잠수했다
var air := {}                   # 지나가면서 할 행동: {"act", "from", "to"(경로 0~1), "hold"(거기서 멈춰 있을 남은 초), "sec"(처음의 hold), "wheel"(맴도는 타원의 반지름), "drop"(행동하는 동안 내려가는 높이)}
var visit_shots := 0            # 이번에 와서 놀라지 않은 채 찍힌 장수 (빙고 calm)
var glint := false              # 도감에 없는 모습을 보이는 중이라는 표시 (main이 정한다)
var mark_color := Color("6f6250")   # 표시 색 (main.line_light)
var clock := 0.0


func setup(species: Dictionary, mat: ShaderMaterial) -> void:
	sp = species
	mind = BirdMind.new(float(sp.get("wary", 0.4)))
	hop_big = clampf(float(sp["length_cm"]) / SpeciesDB.SMALL_CM, 1.0, HOP_BIG)
	sprite = Sprite2D.new()
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.material = mat
	add_child(sprite)


func speed() -> float:
	return float(sp.get("speed", SPEED.get(sp["flight"], 60.0)))


## 1초에 날개를 치는 횟수.
func flap_hz() -> float:
	return float(sp.get("flap_hz", FLAP_HZ[sp["flight"]]))


## 같은 비행 유형의 날갯짓 소리보다 몇 배 빠르게 치는지. 소리도 이 빠르기로 튼다.
func flap_speed() -> float:
	return flap_hz() / FLAP_HZ[sp["flight"]]


## 횃대 on의 at_feet에 앉은 새의 자리 (월드 칸). 앉아 있는 동안 발을 둔 채 돌아서기도 하니 왼쪽을 볼 때와 오른쪽을 볼 때를
## 다 덮는다. 줄기에 붙은 새는 돌아서지 않으니 줄기를 보는 쪽만이다.
static func spot_on(species: Dictionary, on: Dictionary, at_feet: Vector2, cell: float) -> Rect2:
	var pose := "swim" if on["kind"] == "water" else "stand"
	var size := SpeciesDB.sprite_size(species, pose) * cell
	var left := Rect2(at_feet - SpeciesDB.feet_point(species, pose, true) * cell, size)
	var right := Rect2(at_feet - SpeciesDB.feet_point(species, pose, false) * cell, size)
	if on.has("face"):
		return left if on["face"] == "left" else right
	return left.merge(right)


func arrive(from: Vector2, to: Vector2, on: Dictionary) -> void:
	perch = on
	kind = on["kind"]
	var rise := clampf(from.distance_to(to) * 0.18, 6.0, 40.0)
	_fly(State.ARRIVING, from, Vector2((from.x + to.x) * 0.5, minf(from.y, to.y) - rise), to)


## 떠난다. 놀라서면(scared) 바로 날거나 잠수하고, 아니면 갈 쪽을 보고 몸을 낮춘 뒤에 난다.
func leave(to: Vector2, scared := false) -> void:
	if state != State.PERCHED:
		return
	if not scared:
		if go_t < 0.0:
			go_t = 0.0
			go_to = to
			_stop()
			if not perch.has("face"):   # 줄기에 붙은 새는 날아오르면서 돈다
				facing_left = to.x < feet.x
		return
	fled = true
	if kind == "water" and sp.has("dive"):
		_stop()
		state = State.DIVING
		t = 0.0
		sounded.emit("dive")
	else:
		_take_off(to)


func _take_off(to: Vector2) -> void:
	_stop()
	var dir := signf(to.x - feet.x)
	_fly(State.LEAVING, feet, feet + Vector2(dir * 14.0, -20.0), to)
	if fled:
		dur /= FLUSH_SPEED
		sounded.emit("flush")


func pass_through(from: Vector2, to: Vector2) -> void:
	_fly(State.PASSING, from, (from + to) * 0.5 + Vector2(0.0, App.rng.randf_range(-10.0, 10.0)), to)


## 지나가면서 공중에서 행동을 보인다. at: 행동이 나오는 곳(경로 가운데). hold초 동안 거기 멈춰 있고, 0이면 스쳐 지나간다.
## wheel이 있으면 멈춰 있는 대신 at을 맨 아래로 하는 납작한 타원을 돈다(반지름, 월드 칸). drop이 있으면 행동을 한 바퀴 하는 동안
## 가던 빠르기 그대로 그만큼 내려간다(월드 칸). 행동에 rise가 있으면 at의 바로 아래에서 다 내려가고, 거기서 처음 높이로 다시 오른다.
func pass_with_act(from: Vector2, at: Vector2, to: Vector2, a: Dictionary, hold: float, wheel := Vector2.ZERO, drop := 0.0) -> void:
	air = {"act": a, "from": 0.5 if hold > 0.0 else 0.41, "to": 0.5 if hold > 0.0 else 0.59, "hold": hold, "sec": hold, "wheel": wheel, "drop": drop}
	_fly(State.PASSING, from, at * 2.0 - (from + to) * 0.5, to)
	if drop > 0.0:
		var span := (SpeciesDB.loop_sec(a) - 0.04) / dur   # 조금 짧게 잡아 두 바퀴째의 첫 그림이 비치지 않게 한다
		air["to"] = 0.5 if a.has("rise") else 0.5 + span * 0.5
		air["from"] = air["to"] - span


## 지금 그려진 그림이 차지하는 사각형 (월드 칸, 그림의 빈 둘레까지).
func drawn_rect() -> Rect2:
	if sprite.texture == null:
		return Rect2(position, Vector2.ZERO)
	var size := Vector2(sprite.texture.get_size()) * sprite.scale
	return Rect2(position + sprite.position, size)


## 눈에 보이는 새가 차지하는 사각형 (월드 칸). 쌍안경으로 겨눈 것은 이것으로 본다.
func seen_rect() -> Rect2:
	if sprite.texture == null:
		return Rect2(position, Vector2.ZERO)
	return _used_at(sprite.texture, sprite.flip_h, position + sprite.position)


## 쌍안경 이름표를 맞출 사각형 (월드 칸): 지금 보이는 새에, 하고 있는 행동에서 나올 그림을 다 합친 것이다. 고개를 숙이고 들거나
## 날개를 칠 때마다 이름표가 뛰거나 머리를 덮지 않게 한다. 걸으며 까딱이는 한 칸도 따라가지 않는다.
func tag_rect() -> Rect2:
	var r := SpeciesDB.act_rect(sp, act, _pose(), facing_left)
	r = Rect2(position + r.position * bird_cell, r.size * bird_cell)
	return r if walk_to != INF else r.merge(seen_rect())


## 왼쪽 위가 at에 오게 그린 그림에서 눈에 보이는 부분.
func _used_at(tex: Texture2D, flipped: bool, at: Vector2) -> Rect2:
	var r := SpeciesDB.seen_from(tex, Vector2.ZERO, not flipped)
	return Rect2(at + r.position * bird_cell, r.size * bird_cell)


## 지금 보이는 그림에서 구별할 곳들: [[그 칸에서 화살표가 오는 쪽의 가장자리(월드 칸), 오는 쪽], …]. 앉은 그림과 헤엄치는 그림에만 있다.
func points() -> Array:
	var tex := sprite.texture
	if tex != sp["tex"]["stand"] and tex != sp["tex"]["swim"]:
		return []
	return SpeciesDB.points(sp, "swim" if tex == sp["tex"]["swim"] else "stand").map(func(p: Array) -> Array:
		var x := float(p[0]) + 0.5
		var from: Vector2i = PixelArt.FROM[p[2]]
		if sprite.flip_h:
			x = tex.get_width() - x
			from.x = -from.x
		return [position + sprite.position + (Vector2(x, float(p[1]) + 0.5) + Vector2(from) * 0.5) * bird_cell, from])


## 지금 셔터를 누르면 찍힐 새의 사각형 (월드 칸). 사진의 판정과 구도는 이것으로 본다.
## 행동하는 사이사이 앉은 그림이 나와 있으면, 셔터를 누를 때 나올 다음 행동 그림의 자리다(show_act).
func shot_rect() -> Rect2:
	var i := _next_act_step()
	if i < 0:
		return seen_rect()
	return _used_at(act["tex"][int(act["seq"][i][0]) - 1], not facing_left,
			feet - SpeciesDB.act_point(act, facing_left) * bird_cell - Vector2(0.0, _lift_of(act["seq"][i])))


## 도감 사진 네 칸 가운데 지금 찍으면 들어갈 칸 (Shot.SLOTS). 행동을 시작해서 마칠 때까지는 사이사이 앉은 그림이 나와도 그 행동이다.
func slot() -> String:
	if not act.is_empty():
		return act["slot"]
	return "fly" if is_flying() else "perch"


## 셔터를 눌렀다: 행동하는 사이의 앉은 그림이면 다음 행동 그림으로 넘긴다. 그래야 화면과 사진, 도감의 칸이 다 같은 모습이다.
func show_act() -> void:
	var i := _next_act_step()
	if i < 0:
		return
	act_ms = 0.0
	for s: Array in act["seq"].slice(0, i):
		act_ms += float(s[1])
	if i < act_step:
		act_loop += 1
	_enter_step(i)
	_update()


## 행동하는 사이의 앉은 그림이 나와 있으면 다음 행동 그림의 차례. 행동 그림이 나와 있거나 행동하지 않으면 -1.
func _next_act_step() -> int:
	if act.is_empty() or act_picture() > 0:
		return -1
	var seq: Array = act["seq"]
	for k in range(1, seq.size()):
		var i := (maxi(act_step, 0) + k) % seq.size()
		if int(seq[i][0]) > 0:
			return i
	return -1


func perch_now(at_feet: Vector2, on: Dictionary) -> void:
	_stop()
	perch = on
	kind = on["kind"]
	feet = at_feet
	state = State.PERCHED
	facing_left = String(on["face"]) == "left" if on.has("face") else App.rng.randf() < 0.5
	stay = App.rng.randf_range(BirdRules.STAY_MIN, BirdRules.STAY_MAX)
	idle_left = App.rng.randf_range(1.0, 2.5)
	go_t = -1.0
	mind.settle(App.rng)
	_update()


func is_flying() -> bool:
	return state in [State.ARRIVING, State.LEAVING, State.PASSING]


## 떠나는 중인지: 날아가거나 잠수한다.
func is_leaving() -> bool:
	return state in [State.LEAVING, State.DIVING]


## 자리를 옮기는 중인지: 날거나, 잠수하거나, 폴짝 뛰거나, 걷거나, 나아가는 행동을 한다. 그림만 바뀌는 행동과 물에 떠서 느리게 가는 것은 아니다.
func is_moving() -> bool:
	return is_flying() or state == State.DIVING or hop_t >= 0.0 or walk_to != INF or float(act.get("step", 0.0)) != 0.0


## 지금 보이는 행동 그림의 번호 (0이면 앉거나 나는 그림).
func act_picture() -> int:
	return 0 if act.is_empty() else int(act["seq"][maxi(act_step, 0)][0])


## 놀랐는지: 경계 자세를 보이는 중.
func is_alert() -> bool:
	return state == State.PERCHED and mind.mood == BirdMind.Mood.ALERT


func _fly(s: State, a: Vector2, c: Vector2, b: Vector2) -> void:
	state = s
	p0 = a
	p1 = c
	p2 = b
	t = 0.0
	dur = maxf(1.0, _arc_length() / speed())
	match s:
		State.ARRIVING:
			var sec := WING_IN_SEC / flap_speed()
			dur = maxf(dur, sec)   # 가까이서 날아와도 소리가 앉은 뒤까지 이어지지 않는다
			wing_at = dur - sec
		State.PASSING:
			var mid := WING_PASS_MID / flap_speed()
			if air.get("wheel", Vector2.ZERO) != Vector2.ZERO:
				mid *= 2.0   # 맴돌 때는 날개를 펴고만 있으니 그 전에 소리가 끝나게 한다
			wing_at = -1.0 if air.get("drop", 0.0) > 0.0 else maxf(0.0, dur * 0.5 - mid)   # 뒤집히며 떨어질 때는 날개를 치지 않는다. 그 뒤의 날갯짓은 행동 소리에 들어 있다
		_:
			wing_at = -1.0 if fled else 0.0   # 놀라서 날 때는 따로 소리가 난다
	feet = a
	facing_left = b.x < a.x
	_update()


func _bezier(u: float) -> Vector2:
	var v := 1.0 - u
	return p0 * v * v + p1 * 2.0 * v * u + p2 * u * u


func _arc_length() -> float:
	var length := 0.0
	var prev := p0
	for i in range(1, 9):
		var q := _bezier(i / 8.0)
		length += prev.distance_to(q)
		prev = q
	return length


func _process(delta: float) -> void:
	clock += delta
	if state == State.PERCHED:
		_perched(delta)
	elif state == State.DIVING:
		t += delta
		if t >= DIVE_SEC[0] + DIVE_SEC[1]:
			_go_under()
			return
	elif not _flying(delta):
		queue_free()
		return
	_update()


# ---- 앉아 있을 때 ----

func _perched(delta: float) -> void:
	stay -= delta
	if go_t >= 0.0:   # 떠나려고 몸을 낮췄다
		go_t += delta
		if go_t >= GO_SEC:
			_take_off(go_to)
		return
	var was := mind.mood
	var had := mind.act
	mind.tick(delta, App.rng, act_options())
	if mind.mood == BirdMind.Mood.ALERT:
		if was != BirdMind.Mood.ALERT:
			_stop()
			idle_left = TICK_SEC
			sounded.emit("alert")
		idle_left -= delta
		if idle_left <= 0.0:   # 바삐 두리번거린다
			idle_left = App.rng.randf_range(TICK_SEC, TICK_SEC * 4.0)
			_turn()
		return
	if mind.act != had:
		if mind.act == "":
			act_over = true
		else:
			_begin_act(mind.act)
	if not act.is_empty():
		_play_act(delta)
	else:
		_wander(delta)


## 지금 자리에서 할 수 있는 행동들 (BirdMind.pick). 줄기를 내려가는 행동은 한 바퀴를 내려갈 데가 남아 있어야 하고,
## 바닥을 쪼는 행동은 어느 쪽을 봐도 허공이면 하지 않는다.
func act_options() -> Array:
	var out := []
	for a: Dictionary in sp.get("acts", []):
		if a["step"] < 0.0 and _along(a["step"] * bird_cell) == feet or _pecks_air(a, true) and _pecks_air(a, false):
			continue
		if not a["air"] and SpeciesDB.does_on(a, perch) and SpeciesDB.does_at(a, phase, month, place):
			out.append({"id": a["id"], "special": a["slot"] == "special"})
	return out


## 화면 캡처·시험용: 이 행동만 이어서 한다.
func keep_doing(id: String) -> void:
	mind.alarm = 0.0
	mind.mood = BirdMind.Mood.CALM
	mind.act = id
	mind.act_sec = 600.0
	_begin_act(id)


## 행동을 시작한다. 부리가 횃대 밖의 허공을 쪼거나 그림이 화면 밖으로 나가면 돌아선다.
func _begin_act(id: String) -> void:
	_stop()
	for a: Dictionary in sp.get("acts", []):
		if a["id"] == id:
			act = a["wet"] if kind == "water" and a.has("wet") else a
			act_ms = 0.0
			act_loop = 0
			if state == State.PERCHED and not perch.has("face"):
				var in_air := _pecks_air(act, facing_left)
				if in_air != _pecks_air(act, not facing_left):
					facing_left = facing_left != in_air
				elif _act_out(facing_left) > _act_out(not facing_left):
					facing_left = not facing_left
			_enter_step(0)
			acted.emit(id)
			return


## 지금 자리에서 이쪽을 보고 그 행동을 하면 허공을 쪼는지.
func _pecks_air(a: Dictionary, left: bool) -> bool:
	return SpeciesDB.pecks_air(a, perch, feet.x, left, bird_cell)


## 행동 그림이 가리지 않는 범위(limits) 밖으로 나가는 칸 수.
func _act_out(left: bool) -> float:
	if not limits.has_area():
		return 0.0
	var out := 0.0
	for tex: Texture2D in act["tex"]:
		var r := SpeciesDB.seen_from(tex, SpeciesDB.act_point(act, left), left)
		var x := feet.x + r.position.x * bird_cell
		out = maxf(out, maxf(limits.position.x - x, x + r.size.x * bird_cell - limits.end.x))
	return maxf(out, 0.0)


func _end_act() -> void:
	_stop()
	idle_left = App.rng.randf_range(0.8, 2.0)


## 하던 움직임을 멈춘다 (경계, 떠나기, 행동 시작).
func _stop() -> void:
	act = {}
	act_step = -1
	act_over = false
	lift = 0.0
	hops = 0
	hop_t = -1.0
	walk_to = INF
	swim_dir = 0.0


func _play_act(delta: float) -> void:
	var seq: Array = act["seq"]
	var total := SpeciesDB.loop_sec(act) * 1000.0
	act_ms += delta * 1000.0
	_advance(delta)
	var turned := act_ms >= total
	if turned:
		act_ms = fmod(act_ms, total)
	var at := 0.0
	for i in seq.size():
		at += float(seq[i][1])
		if act_ms < at:
			if i != act_step or turned:
				if act_over and (turned or total > LONG_ACT_MS):   # 하던 한 바퀴를 마저 하고 (느긋한 행동은 다음 그림에서) 멈춘다
					_end_act()
					return
				if turned:
					act_loop += 1
				_enter_step(i)
			return


## 행동 한 바퀴의 i번째 그림으로 넘어간다.
func _enter_step(i: int) -> void:
	var s: Array = act["seq"][i]
	act_step = i
	act_first = not act["seq"].slice(0, i).any(func(e: Array) -> bool: return e[0] == s[0])
	lift = _lift_of(s)
	if int(s[0]) > 0:
		sounded.emit("act:%s:%d" % [act["id"], int(s[0])])


## 행동의 한 차례(seq의 하나)에 그림을 띄워 그리는 높이 (배경 칸).
func _lift_of(s: Array) -> float:
	return float(s[2]) * bird_cell if s.size() > 2 else 0.0


## 앞으로 나아가는 행동(step칸)은 뛰어오른 그림(2번)이 나오는 동안 나아간다. 횃대 끝이면 돌아서고, 줄기를 다 오르면 뒷걸음으로 내려온다.
## step이 0보다 작으면 머리를 아래로 두고 줄기를 내려가는 새다. 끝에 닿으면 하던 한 바퀴를 마저 하고 거기 머문다.
func _advance(delta: float) -> void:
	if float(act["step"]) == 0.0 or act_step < 0 or int(act["seq"][act_step][0]) != 2:
		return
	var moving := 0.0
	for s: Array in act["seq"]:
		if int(s[0]) == 2:
			moving += float(s[1])
	var dx := float(act["step"]) * bird_cell * delta * 1000.0 / moving
	var trunk := perch.has("face")
	var to := _along(dx * (climb if trunk else -1.0 if facing_left else 1.0))
	if to != feet:
		feet = to
	elif dx < 0.0:
		act_over = true
	elif trunk:
		climb = -climb
	else:
		facing_left = not facing_left


## 행동하지 않을 때의 작은 움직임.
func _wander(delta: float) -> void:
	if hop_t >= 0.0:
		hop_t += delta
		var x := clampf(hop_t / (HOP_SEC * sqrt(hop_big)), 0.0, 1.0)   # 멀리 뛸수록 오래, 높이 뜬다
		feet = hop_from.lerp(hop_to, x)
		lift = sin(x * PI) * HOP_UP * sqrt(hop_big)
		if x >= 1.0:
			hop_t = -1.0
			lift = 0.0
			hops -= 1
			if hops > 0:
				idle_left = 0.06
		return
	if walk_to != INF:
		var next := _along(signf(walk_to - feet.x) * WALK * delta)
		var there := next == feet or signf(walk_to - next.x) != signf(walk_to - feet.x)
		feet = next
		lift = bird_cell if fmod(clock, 0.36) < 0.18 else 0.0   # 고개를 까딱이며 걷는다
		if there:
			walk_to = INF
			lift = 0.0
		return
	if kind == "water":
		_swim(delta)
	idle_left -= delta
	if idle_left > 0.0:
		return
	idle_left = App.rng.randf_range(1.4, 3.6)
	if hops > 0:
		_hop()
		return
	var r := App.rng.randf()
	if perch.has("face"):
		return   # 줄기에 붙은 새는 돌아서지 않는다
	if r < 0.35:
		_turn()
	elif r < 0.8 and mind.mood == BirdMind.Mood.CALM and kind != "water" and perch.get("shape", "") != "point":
		if App.rng.randf() < 0.4:
			_turn()
		var low := kind == "shallow" or kind in Perches.LAND
		if SpeciesDB.hops(sp):
			if low or float(sp["length_cm"]) < SpeciesDB.SMALL_CM:   # 큰 새는 가지에서 가만히 있는다
				hops = App.rng.randi_range(1, 3)
				_hop()
		elif low:
			walk_to = feet.x + App.rng.randf_range(6.0, 18.0) * (-1.0 if facing_left else 1.0)


func _turn() -> void:
	if not perch.has("face"):
		facing_left = not facing_left


func _hop() -> void:
	var to := _along(App.rng.randf_range(HOP_FAR[0], HOP_FAR[1]) * hop_big * (-1.0 if facing_left else 1.0))
	if to == feet:
		hops = 0
		_turn()
		return
	hop_from = feet
	hop_to = to
	hop_t = 0.0


func _swim(delta: float) -> void:
	if swim_dir == 0.0:
		swim_dir = -1.0 if facing_left else 1.0
	var to := _along(swim_dir * SWIM * delta)
	if to == feet:
		swim_dir = -swim_dir
		facing_left = swim_dir < 0.0
	feet = to
	if signf(swim_dir) != (-1.0 if facing_left else 1.0):
		swim_dir = 0.0   # 돌아섰다


## 횃대를 따라 dx칸 옮긴 자리. 횃대 끝이나 가려진 곳(limits)이면 제자리.
func _along(dx: float) -> Vector2:
	var to := Perches.along(perch, feet, dx, absf(SpeciesDB.feet_ahead(sp)) * bird_cell)
	if to == feet or not limits.has_area():
		return to
	return to if limits.encloses(spot_on(sp, perch, to, bird_cell)) else feet


# ---- 날 때 ----

## 날아가는 한 프레임. 끝났으면(사라질 때) false.
func _flying(delta: float) -> bool:
	var hold: float = air.get("hold", 0.0)
	var x := clampf(t / dur, 0.0, 1.0)
	var in_act := false
	if not air.is_empty():
		in_act = x >= air["from"] and (x <= air["to"] or hold > 0.0)
		if in_act and act.is_empty():
			_begin_act(air["act"]["id"])
		elif not in_act and not act.is_empty():
			act = {}
	if in_act and hold > 0.0:   # 공중에 멈춰 있다
		air["hold"] = maxf(0.0, hold - delta)
		if air["hold"] <= 0.0:
			air["to"] = x
			t += delta
		_play_act(delta)
		if air["wheel"] != Vector2.ZERO:
			_wheel(_bezier(x))
			return true
		var a := clock * 2.3
		feet = _bezier(x) + Vector2(sin(a) * 0.9, sin(a * 1.7) * 0.6)
		return true
	t += delta
	if in_act:
		_play_act(delta)
	if wing_at >= 0.0 and t >= wing_at:
		wing_at = -1.0
		sounded.emit(WING[state])
	x = clampf(t / dur, 0.0, 1.0)
	var u := x
	if state == State.ARRIVING:
		u = sin(x * PI * 0.5)          # 내려앉으며 느려진다
	elif state == State.LEAVING:
		u = 1.0 - cos(x * PI * 0.5)    # 날아오르며 빨라진다
	var pos := _bezier(u)
	if air.get("drop", 0.0) > 0.0:
		var down := smoothstep(air["from"], air["to"], x)
		if air["act"].has("rise"):
			down -= smoothstep(air["to"], minf(air["to"] + RISE_SEC / dur, 1.0), x)
		pos.y += air["drop"] * down
	if sp["flight"] == "undulating" and air.is_empty():   # 파도형: 날갯짓으로 오르고 날개를 접으며 내려온다
		var fade := 1.0 - x if state == State.ARRIVING else 1.0
		pos.y -= absf(sin(t * PI * 2.2)) * 2.5 * fade
	var dx := _bezier(minf(u + 0.02, 1.0)).x - _bezier(maxf(u - 0.02, 0.0)).x
	if absf(dx) > 0.01:
		facing_left = dx < 0.0
	feet = pos
	flap += delta * flap_hz()
	if x < 1.0:
		return true
	if state == State.ARRIVING:
		var from_x := p0.x
		perch_now(p2, perch)
		if not perch.has("face"):
			facing_left = p2.x < from_x
		sounded.emit("land")
		return true
	return false


## 맴돈다: 가던 쪽으로 at에서 돌기 시작해 떠올랐다 내려오고, 가는 쪽을 본다. 다 돌면 at 위에서 온 쪽을 보고 있으니 그리로 날아간다.
func _wheel(at: Vector2) -> void:
	var r: Vector2 = air["wheel"]
	var a := TAU * WHEEL_TURNS * (1.0 - float(air["hold"]) / float(air["sec"]))
	var ahead := signf(p2.x - p0.x)
	feet = at + Vector2(ahead * r.x * sin(a), r.y * (cos(a) - 1.0))
	facing_left = ahead * cos(a) < 0.0
	if air["hold"] <= 0.0:
		var from := p0
		p0 = p2
		p2 = from
		p1 = feet * 2.0 - (p0 + p2) * 0.5
		t = dur * 0.5
		air["to"] = 0.5


## 물속으로 사라지고 그 자리에 물결을 남긴다.
func _go_under() -> void:
	var r := Ripple.new()
	r.position = position
	r.cell = bird_cell
	r.wide = SpeciesDB.sprite_size(sp, "swim").x
	add_sibling(r)
	queue_free()


# ---- 그리기 ----

## 행동하지 않을 때의 자세: fly(날기), swim(물에 떠 있기), stand(앉기).
func _pose() -> String:
	if is_flying():
		return "fly"
	return "swim" if kind == "water" and sp["tex"]["swim"] != null else "stand"


func _update() -> void:
	var pose := _pose()
	var tex: Texture2D = sp["tex"]["fly"][int(flap * 2.0) % 2] if pose == "fly" else sp["tex"][pose]
	var origin := SpeciesDB.feet_point(sp, pose, facing_left)
	var n := act_picture()
	if n > 0:
		tex = act["tex"][n - 1]
		origin = SpeciesDB.act_point(act, facing_left)
	elif state == State.DIVING:
		tex = sp["dive"]["tex"][int(t >= DIVE_SEC[0])]
		origin = SpeciesDB.act_point(sp["dive"], facing_left)
	sprite.texture = tex
	sprite.scale = Vector2(bird_cell, bird_cell)
	sprite.flip_h = not facing_left
	sprite.position = -origin * bird_cell - Vector2(0.0, lift)
	if go_t >= 0.0 and state == State.PERCHED:
		sprite.position.y += bird_cell   # 몸을 낮춘다
	# 그릴 때는 그림 왼쪽 위를 화소 단위(또는 새 칸 단위)에 맞춘다
	var s := bird_cell if snap_cells else step
	var top_left := (feet + sprite.position).snapped(Vector2(s, s))
	position = top_left - sprite.position
	queue_redraw()


## 새 뒤의 물살과 머리 위 표시 (경계 = 세 줄, 새로운 모습 = 반짝임).
func _draw() -> void:
	if sprite.texture == null:
		return
	var c := bird_cell
	if kind == "water" and state == State.PERCHED:
		var w := SpeciesDB.sprite_size(sp, "swim").x * c
		var wave := sin(clock * 2.1) * c
		var foam := Color(1.0, 1.0, 1.0, 0.55)
		draw_rect(Rect2(-w * 0.42 + wave, 0.0, w * 0.84, c), foam)
		if swim_dir != 0.0:
			var back := -signf(swim_dir)
			for i in 2:
				var x := back * (w * 0.5 + (2.0 + i * 5.0) * c)
				draw_rect(Rect2(x - 2.0 * c + wave * back, (i + 1) * 1.5 * c, 4.0 * c, c), Color(foam, 0.45 - 0.18 * i))
	var r := seen_rect()
	r.position -= position
	var head := SpeciesDB.head_x(sprite.texture)
	var hx := r.position.x + (head if not sprite.flip_h else 1.0 - head) * r.size.x
	if is_alert():
		var up := c if fmod(clock, 0.3) < 0.15 else 0.0
		_tick_marks(Vector2(snappedf(hx, c), snappedf(r.position.y, c) - 3.0 * c - up), c)
	elif glint:
		_glint(Vector2(snappedf(hx, c), snappedf(r.position.y, c) - 5.0 * c), c)


func _tick_marks(at: Vector2, c: float) -> void:
	for i in 3:
		draw_rect(Rect2(at + Vector2(-0.5, -1.0 - i) * c, Vector2(c, c)), mark_color)
		draw_rect(Rect2(at + Vector2(-3.5 - i, 0.0 - i) * c, Vector2(c, c)), mark_color)
		draw_rect(Rect2(at + Vector2(2.5 + i, 0.0 - i) * c, Vector2(c, c)), mark_color)


func _glint(at: Vector2, c: float) -> void:
	var big := fmod(clock, 0.9) < 0.6
	var n := 2 if big else 1
	draw_rect(Rect2(at + Vector2(-0.5, -n - 0.5) * c, Vector2(1.0, n * 2.0 + 1.0) * c), mark_color)
	draw_rect(Rect2(at + Vector2(-n - 0.5, -0.5) * c, Vector2(n * 2.0 + 1.0, 1.0) * c), mark_color)
