class_name BirdSpawner
extends Node
## 새가 오고 가는 것을 맡는다. 몇 마리가 얼마나 자주 오는지는 BirdRules(한 화면 0~2마리, 2마리는 드물게)를 따르고,
## 누가 오는지는 출현표(Arrivals: 장소, 달, 시간대)를 따른다.
## 어떤 새가 언제 오는지는 화면과 상관없이 정한다. 그래야 기기마다 새가 오는 확률이 같다(결정 기록 2026-10-22).
## 온 새는 지금 보이는 횃대 가운데 그 새가 앉을 수 있는 곳에 앉고, 자리가 없으면 다른 새로 바꾸지 않고 기다린다.
## 그래서 배경 세 벌 모두 화면에 늘 보이는 곳(안전 영역)에 그 서식지 새들이 앉을 횃대가 다 있어야 한다(tools/perch_check.py).

const MARGIN := 3.0             # 화면 가장자리에서 띄울 칸
const OFFSCREEN_LIMIT := 8.0    # 앉은 새가 화면 밖에 이만큼 있으면 치운다 (초)
const RETRY := 1.0              # 오기로 정한 새가 앉을 자리를 다시 찾는 간격 (초)
const WAIT_LIMIT := 20.0        # 앉을 자리를 이만큼 못 찾으면 그 새는 안 온 것으로 친다 (초, 자료가 틀렸을 때만)
const HOVER_SEC := [4.5, 7.5]   # 정지비행으로 멈춰 있는 시간
const WHEEL_SEC := [5.0, 6.0]   # 맴도는 새가 한 바퀴 도는 시간 (Bird.WHEEL_TURNS바퀴를 돈다)
const WHEEL_WIDE := 0.75        # 그 타원의 가로 반지름: 그림 폭의 몇 배인지. 세로는 이것의 3분의 1

var main: Node                  # view_rect(), play_rect(), bird_cell(), pixel_step() 제공
var layer: Node2D
var db: SpeciesDB
var perches: Perches
var mat: ShaderMaterial
var waiting: Dictionary = {}    # 오기로 정했지만 아직 앉을 자리를 못 찾은 새 (종)
var waited := 0.0
var retry := 0.0
var first_in := -1.0            # 앱을 켜고 첫 새가 올 때까지 남은 시간 (정해지지 않았으면 -1)


func setup(main_node: Node, bird_layer: Node2D, species_db: SpeciesDB, sharp_material: ShaderMaterial) -> void:
	main = main_node
	layer = bird_layer
	db = species_db
	mat = sharp_material


## 지금 장면(벌)의 횃대.
func use_perches(p: Perches) -> void:
	perches = p


func active_birds() -> Array[Bird]:
	var out: Array[Bird] = []
	for c in layer.get_children():
		if c is Bird and not c.is_queued_for_deletion():
			out.append(c)
	return out


## 새가 와 있는지 (떠나는 새는 뺀다). 음악의 시간대 층이 물러날 때를 정한다.
func bird_present() -> bool:
	return active_birds().any(func(b: Bird) -> bool: return not b.is_leaving())


## 다음에 올 새: 화면과 상관없이 그 장소의 그 달 그 시간대 출현표(Arrivals)에서 고른다. 혼자 지내는 새가 와 있으면(지나가거나 떠나는 중이어도) 그 종만 뺀다.
## 올 수 있는 새가 다 와 있으면 빈 사전.
func next_species() -> Dictionary:
	var can := Arrivals.free_to_come(db.list, main.month, active_birds().map(func(b: Bird) -> String: return b.sp["id"]))
	var i := Arrivals.pick(can, main.month, main.sky_hour, App.rng.randf(), main.place)
	return can[i] if i >= 0 else {}


## 앱을 켰을 때: 새가 이미 와 있거나, 곧 첫 새가 온다. 텅 빈 공원을 오래 보게 하지 않는다. 기기와 상관없이 같다.
func open_scene() -> void:
	if App.rng.randf() < BirdRules.OPEN_PERCHED:
		for tries in 20:
			if _spawn(main.view_rect(), true) != null:
				return
	first_in = App.rng.randf_range(1.0, BirdRules.OPEN_WAIT)


## 다른 장소로 간다: 와 있던 새와 오기로 한 새는 두고 간다. 그곳의 첫 새도 평소 간격으로 온다. open_scene처럼 맞이하면
## 장소를 오가는 것이 새를 빨리 부르는 법이 된다.
func leave_place() -> void:
	for c in layer.get_children():   # 새와 물결
		c.queue_free()
	waiting = {}
	first_in = -1.0


## 이 새가 지금 앉을 수 있는 자리 하나: {at: 발끝, perch: 횃대, rect: 그림 자리}. 없으면 빈 사전. only: 이 횃대 종류만(빈 칸은 다).
func find_spot(sp: Dictionary, inner: Rect2, only: Array = [], tries := 40) -> Dictionary:
	if not inner.has_area():   # 창이 아주 작을 때
		return {}
	var cands: Array[Dictionary] = []
	for p in perches.for_species(sp, SpeciesDB.sprite_size(sp, "stand").x, main.season):
		if (p["kind"] == "water" and sp["tex"]["swim"] == null) or not (only.is_empty() or p["kind"] in only):
			continue
		if _room(p, inner).intersects(Perches.bounds(p).grow(1.0)):
			cands.append(p)
	if cands.is_empty():
		return {}
	var cell: float = main.bird_cell()
	var downward: bool = sp.get("acts", []).any(func(a: Dictionary) -> bool: return a["step"] < 0.0)
	# 땅과 물 자리는 그림 가운데를 놓아도 앞에 선 나무나 가로등과 안 겹치게 잡은 것이라, 발이 벗어난 만큼 양 끝을 줄인다
	var inset := absf(SpeciesDB.feet_ahead(sp)) * cell
	var home := cands.filter(func(p: Dictionary) -> bool: return SpeciesDB.feels_home_on(sp, p))
	for i in tries:
		var from := home if i < tries / 2 and not home.is_empty() else cands   # 할 일이 있는 자리부터 보고, 거기가 찼으면 다른 데도 본다
		var p: Dictionary = from[App.rng.randi_range(0, from.size() - 1)]
		var at := Perches.point_on(p, App.rng, inset)
		for more in 8:   # 바위에서는 부리가 바위에 닿을 자리에 앉는다. 방파제 끝처럼 그런 자리가 없으면 아무 데나 앉아 쉰다
			if not SpeciesDB.pecks_only_air(sp, p, at.x, cell):
				break
			at = Perches.point_on(p, App.rng, inset)
		if not p.has("face"):
			at.y += 0.6   # 발이 가지 윗면에 살짝 걸치게
		elif downward:   # 머리를 아래로 두고 내려가는 새는 줄기 위쪽에 앉는다. 위쪽이 가렸거나 차 있으면 점점 아래도 본다
			at.y = lerpf(minf(p["a"][1], p["b"][1]), at.y, maxf(0.3, float(i + 1) / tries))
		var r := Bird.spot_on(sp, p, at, cell)
		if _room(p, inner).encloses(r) and not _occupied(r):
			return {"at": at, "perch": p, "rect": r}
	return {}


## 이 종이 지금 앉을 횃대 종류. 밤에 쉬러 오는 어떤 새는 정해 둔 곳에만 앉는다. 빈 칸은 어디든.
func _only_now(sp: Dictionary) -> Array:
	return sp.get("night_on", []) if TimeOfDay.phase(main.sky_hour) == "night" else []


## 이 횃대에 앉은 새가 있어도 되는 범위. 줄기에 붙은 새는 줄기 쪽으로 화면 끝까지 가도 된다(그쪽에는 줄기만 있다).
func _room(p: Dictionary, inner: Rect2) -> Rect2:
	return inner.grow_side(SIDE_LEFT if p["face"] == "left" else SIDE_RIGHT, MARGIN) if p.has("face") else inner


## 화면 캡처·자체 시험용: 한 마리는 앉혀 두고(오래 머물게) 한 마리는 지나가게 한다. 두 마리가 함께 있는 드문 때다.
func prewarm() -> void:
	var view: Rect2 = main.view_rect()
	if App.args.has("birds") or App.args.has("pass"):   # 화면 캡처용: 정한 종만 앉혀 두고(--birds, --act) 지나가게 한다(--pass)
		for id in String(App.args.get("birds", "")).split(",", false):
			var act := {}
			for a: Dictionary in db.by_id[id]["acts"]:
				if a["id"] == String(App.args.get("act", "")) and not a["air"]:
					act = a
			for tries in 40:
				waiting = db.by_id[id]
				var bb := _spawn(view, true, act.get("on", []))
				if bb == null:
					continue
				if not act.is_empty() and (not SpeciesDB.does_on(act, bb.perch) or bb._pecks_air(act, true) and bb._pecks_air(act, false)):   # 포장된 길이나, 부리가 허공에 뜨는 자리에 앉았다
					bb.free()
					continue
				bb.stay = 600.0
				if not act.is_empty():
					bb.keep_doing(act["id"])
				break
		waiting = {}
		for id in String(App.args.get("pass", "")).split(",", false):
			_pass_midway(_spawn_passer(view, db.by_id[id]))
		return
	for tries in 40:
		var b := _spawn(view, true)
		if b != null:
			b.stay = 60.0
			break
	var sp := next_species()
	if not sp.is_empty():
		_pass_midway(_spawn_passer(view, sp))


## 지나가는 새를 화면 가운데쯤 와 있게 한다.
func _pass_midway(b: Bird) -> void:
	b.t = b.dur * 0.45
	b._process(0.0)


## 화면이 바뀌었을 때(회전·접기·창 크기). 벌도 바뀌었으면(new_set) 앉아 있던 새는 새 장면에서 자리를 다시 찾아 앉히고, 날던 새는 치운다.
## 벌이 그대로면 앉은 자리나 앉으러 오던 자리가 셔터 줄 같은 화면 요소에 가리게 된 새만 옮긴다.
func reseat(new_set: bool) -> void:
	var inner: Rect2 = main.play_rect().grow(-MARGIN)
	var move: Array[Bird] = []
	for c in layer.get_children():
		if new_set and c is Ripple:
			c.queue_free()
	for b in active_birds():
		if new_set and b.state != Bird.State.PERCHED:
			b.queue_free()
		elif b.state == Bird.State.PERCHED or b.state == Bird.State.ARRIVING:
			b.limits = _room(b.perch, inner)
			if new_set or not b.limits.encloses(b.spot):
				b.spot = Rect2()
				move.append(b)
	for b in move:
		var s := find_spot(b.sp, inner, _only_now(b.sp))
		if s.is_empty():
			b.queue_free()
			continue
		var stay := b.stay if b.state == Bird.State.PERCHED else -1.0
		b.spot = s["rect"]
		b.limits = _room(s["perch"], inner)
		b.perch_now(s["at"], s["perch"])
		if stay >= 0.0:
			b.stay = stay


## 앱으로 돌아왔다: 그사이 달이나 시간대가 바뀌어 지금은 올 수 없는 새와, 앉은 자리가 없어진 새(논에 물을 댔다)를 치운다. 아무도 안 남으면 앱을 켰을 때처럼 새로 맞는다.
func come_back() -> void:
	var now := TimeOfDay.phase(main.sky_hour)
	var gone := active_birds().filter(func(b: Bird) -> bool: return not Arrivals.can_come(b.sp, main.month, now, main.place) or not Perches.in_season(b.perch, main.season))
	for b: Bird in gone:
		b.queue_free()
	if not waiting.is_empty() and not Arrivals.can_come(waiting, main.month, now, main.place):
		waiting = {}
	if not gone.is_empty() and active_birds().is_empty():
		open_scene()


func _process(delta: float) -> void:
	var view: Rect2 = main.view_rect()
	var present := 0
	for b in active_birds():
		if not b.is_leaving():
			present += 1
	var excess := present - BirdRules.MAX_BIRDS
	for b in active_birds():
		b.bird_cell = main.bird_cell()
		b.step = main.pixel_step()
		b.snap_cells = bool(App.settings["snap_motion"])
		b.phase = TimeOfDay.phase(main.sky_hour)
		b.month = main.month
		if b.state == Bird.State.PERCHED:
			b.spot = Bird.spot_on(b.sp, b.perch, b.feet, b.bird_cell)
			if view.intersects(b.spot):
				b.offscreen = 0.0
			else:
				b.offscreen += delta
				if b.offscreen > OFFSCREEN_LIMIT:
					b.queue_free()
					continue
			if b.mind.flushed():
				b.leave(_exit_point(view, b.feet), true)
			elif (b.stay <= 0.0 and b.act.is_empty()) or excess > 0:   # 하던 행동은 마치고 떠난다
				excess -= 1
				if b.go_t < 0.0:
					b.leave(_exit_point(view, b.feet))
	if not waiting.is_empty():
		waited += delta
		retry -= delta
		if waited > WAIT_LIMIT:
			if _only_now(waiting).is_empty():   # 밤에 앉는 곳이 하나뿐인 새는 다른 새가 먼저 앉아 있을 수 있다
				push_warning("%s: 앉을 자리를 %d초 동안 못 찾았다 (횃대 자료 확인)" % [waiting["id"], int(WAIT_LIMIT)])
			waiting = {}
		elif retry <= 0.0 and present < BirdRules.MAX_BIRDS:
			retry = RETRY
			_spawn(view, false)
	elif first_in >= 0.0:
		first_in -= delta
		if first_in < 0.0:
			retry = RETRY
			_spawn(view, false)
	elif App.rng.randf() < BirdRules.arrival_rate(present) * delta:
		var sp := next_species()
		if sp.is_empty():
			return
		if App.rng.randf() < float(sp.get("pass", BirdRules.PASS_CHANCE)):
			_spawn_passer(view, sp)
		else:
			waiting = sp
			waited = 0.0
			retry = RETRY
			_spawn(view, false)


## 오기로 정한 새를 앉힌다. 정한 새가 없으면 새로 고르고, 자리가 없으면 그 새를 그대로 기다리게 둔다.
func _spawn(view: Rect2, instant: bool, only: Array = []) -> Bird:
	if waiting.is_empty():
		waiting = next_species()
		waited = 0.0
		if waiting.is_empty():
			return null
	var inner: Rect2 = main.play_rect().grow(-MARGIN)
	var s := find_spot(waiting, inner, _only_now(waiting) if only.is_empty() else only)   # 화면 요소에 가리지 않는 곳에만 앉는다
	if s.is_empty():
		return null
	var b := _make(waiting)
	waiting = {}
	b.spot = s["rect"]
	b.limits = _room(s["perch"], inner)
	if instant:
		b.perch_now(s["at"], s["perch"])
	else:
		b.arrive(_entry_point(view, s["at"]), s["at"], s["perch"])
	return b


## 지나가는 새가 날 수 있는 맨 위: 카메라 괄호의 가운데가 올라가는 데까지. 더 위로 날면 찍을 수 없다.
func _high() -> float:
	return main.play_rect().position.y + Shot.LENSES[0] * 0.5


func _spawn_passer(view: Rect2, sp: Dictionary) -> Bird:
	var from_left := App.rng.randf() < 0.5
	var high := _high()
	var y := App.rng.randf_range(high, maxf(high, view.position.y + view.size.y * 0.6))
	var a := Vector2(view.position.x - 40.0 if from_left else view.end.x + 40.0, y)
	var b := Vector2(view.end.x + 40.0 if from_left else view.position.x - 40.0, maxf(high, y + App.rng.randf_range(-40.0, 40.0)))
	var bird := _make(sp)
	for act: Dictionary in sp.get("acts", []):
		if act["air"] and SpeciesDB.does_at(act, TimeOfDay.phase(main.sky_hour), main.month, main.place):
			var wheel := _wheel(act)
			var drop := view.size.y * float(act.get("drop", 0.0))
			var at := _air_point(sp, act, view, wheel)
			if at != Vector2.INF:
				if act.has("rise"):   # at은 다 내려가 닿는 곳이다
					drop = minf(drop, at.y - high)
					at.y -= drop
				a.y = at.y if drop > 0.0 else maxf(high, at.y - App.rng.randf_range(10.0, 60.0))
				b.y = at.y if drop > 0.0 else maxf(high, at.y - App.rng.randf_range(20.0, 90.0))
				var hold := 0.0
				if wheel != Vector2.ZERO:
					hold = App.rng.randf_range(WHEEL_SEC[0], WHEEL_SEC[1]) * Bird.WHEEL_TURNS
				elif act.get("hover", false):
					hold = App.rng.randf_range(HOVER_SEC[0], HOVER_SEC[1])
				bird.pass_with_act(a, at, b, act, hold, wheel, drop)
				return bird
	bird.pass_through(a, b)
	return bird


## 맴도는 새가 도는 타원의 반지름 (월드 칸). 좁은 화면에서는 새가 다 보이게 줄인다. 맴돌지 않는 행동이면 0.
func _wheel(act: Dictionary) -> Vector2:
	if not act.get("circle", false):
		return Vector2.ZERO
	var w: float = act["tex"][0].get_width() * main.bird_cell()
	var x := clampf((main.play_rect().size.x - MARGIN * 2.0 - w) * 0.5, 0.0, w * WHEEL_WIDE)
	return Vector2(x, x / 3.0)


## 공중 행동을 할 곳: 정지비행은 하늘 가운데쯤, 맴돌기도 거기(타원의 맨 아래), 떨어지기는 내려간 뒤에도 지나가는 새가 나는 높이인 데(떨어지기 전),
## 물 스치기는 물 위, 내리꽂혔다 다시 오르기(rise)는 그 행동의 횃대 위(그림의 발끝 점이 거기 닿게). 화면에 보이는 자리에서 고르고, 없으면 INF.
func _air_point(sp: Dictionary, act: Dictionary, view: Rect2, wheel: Vector2) -> Vector2:
	var inner: Rect2 = main.play_rect().grow(-MARGIN)
	if not inner.has_area():
		return Vector2.INF
	if act.get("hover", false):
		var w: float = SpeciesDB.sprite_size(sp, "fly").x * main.bird_cell()
		if wheel != Vector2.ZERO:
			w = act["tex"][0].get_width() * main.bird_cell() * 0.5 + wheel.x
		var x := App.rng.randf_range(inner.position.x + w, inner.end.x - w)
		var rise: float = (float(act["feet"][1]) - SpeciesDB.used_rect(act["tex"][0]).get_center().y) * main.bird_cell()   # 그림의 가운데가 발끝 점보다 이만큼 위다
		return Vector2(x, maxf(view.position.y + view.size.y * App.rng.randf_range(0.24, 0.42), _high() + rise + wheel.y * 2.0))
	if act.has("drop") and not act.has("rise"):
		return Vector2(view.get_center().x, App.rng.randf_range(_high(), maxf(_high(), view.position.y + view.size.y * (0.6 - float(act["drop"])))))
	var over: Array = act["on"] if act.has("rise") else ["water"]
	for p in perches.items:
		if p["kind"] in over and Perches.in_season(p, main.season) and inner.intersects(Perches.bounds(p)):
			var r := inner.intersection(Perches.bounds(p))
			return Vector2(App.rng.randf_range(r.position.x, r.end.x), App.rng.randf_range(r.position.y, r.end.y))
	return Vector2.INF


func _make(sp: Dictionary) -> Bird:
	var b := Bird.new()
	b.setup(sp, mat)
	b.bird_cell = main.bird_cell()
	b.step = main.pixel_step()
	b.snap_cells = bool(App.settings["snap_motion"])
	b.phase = TimeOfDay.phase(main.sky_hour)
	b.month = main.month
	b.place = main.place
	b.sounded.connect(func(what: String) -> void:
		main.sound.play_bird(b, what)
		if what in ["flush", "dive"]:
			App.buzz("flush"))
	layer.add_child(b)
	return b


func _occupied(r: Rect2) -> bool:
	for b in active_birds():
		if b.state == Bird.State.LEAVING or b.state == Bird.State.PASSING or not b.spot.has_area():
			continue   # 날아가는 새와 아직 자리가 없는 새(다시 앉히는 중)는 자리를 막지 않는다
		if b.spot.grow(-0.5).intersects(r):
			return true
	return false


## 들어오는 곳: 화면 밖 옆이나 위. 가까운 쪽에서 오는 일이 많다.
func _entry_point(view: Rect2, target: Vector2) -> Vector2:
	if App.rng.randf() < 0.2:
		return Vector2(target.x + App.rng.randf_range(-80.0, 80.0), view.position.y - 30.0)
	var near_left := target.x < view.get_center().x
	var from_left := near_left if App.rng.randf() < 0.7 else not near_left
	var x := view.position.x - 40.0 if from_left else view.end.x + 40.0
	var y := clampf(target.y - App.rng.randf_range(30.0, 120.0), view.position.y - 30.0, target.y - 8.0)
	return Vector2(x, y)


## 나가는 곳: 화면 밖 옆 위쪽.
func _exit_point(view: Rect2, from: Vector2) -> Vector2:
	var to_left := App.rng.randf() < 0.5
	var x := view.position.x - 60.0 if to_left else view.end.x + 60.0
	return Vector2(x, from.y - App.rng.randf_range(40.0, 140.0))
