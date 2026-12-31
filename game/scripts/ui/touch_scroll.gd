class_name TouchScroll
extends ScrollContainer
## 손가락으로 끌어서 위아래로 넘기는 틀: 도감의 격자와 쪽, 설정, 출처. 막대는 그리지 않는다.
## 안에 든 것의 mouse_filter가 PASS여야 거기서 시작한 끌기가 여기까지 온다. 버튼도 PASS면 눌리면서 끌린다.
## 끌기를 엔진에 맡기지 않는 까닭은 둘이다. 엔진은 터치 화면에서만 끌기를 받아서 PC의 자체 시험이 고장을 못 잡았고(0.2.1에서
## 도감이 넘어가지 않았다), 손을 뗀 뒤에는 화소로 정한 만큼씩 느려져서 화소가 촘촘한 폰일수록 오래 미끄러진다.

const SLOW := 2.4        # 손을 뗀 뒤 느려지는 정도 (Glide의 k): 놓은 빠르기의 0.42초만큼 더 간다
const GO_DP := 80.0      # 이보다 느리게 놓으면 그 자리에 선다 (dp/초)
const REST_DP := 24.0    # 미끄러지다가 이보다 느려지면 선다

var held := false        # 손가락이 닿아 있다
var moving := false      # 그 손가락으로 넘기는 중이다
var slipped := false     # 그 손가락이 누른 자리를 벗어났다. 옆으로 끈 것도 친다
var sideways := false    # 옆으로 넘기는 손짓으로 정해졌다: 떼기 전에는 위아래로 넘기지 않는다 (밖에서 정한다)
var stopping := false    # 이번에 닿은 손가락은 미끄러지던 것을 세운 것이다. 그 자리에 있던 것을 누른 것으로 치지 않는다
var speed := 0.0         # 손을 뗀 뒤 넘어가는 빠르기 (화소/초)
var at := 0.0            # 넘긴 자리 (scroll_vertical의 소수까지)
var grip := Vector2.ZERO # 손가락이 닿은 자리
var last_y := 0.0
var touch_ms := 0
var touch_frame := 0     # 손가락이 마지막으로 움직인 장면
var trail: Array[Vector3] = []


func _init() -> void:
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	vertical_scroll_mode = SCROLL_MODE_SHOW_NEVER


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		held = false
		moving = false
		speed = 0.0


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_grab(ev.global_position)
		elif held:
			_let_go(ev.canceled)
		accept_event()   # 엔진의 끌기는 쓰지 않는다. 휠은 엔진 것 그대로다
	elif ev is InputEventMouseMotion and held:
		_pull(ev.global_position)
		accept_event()


func _grab(p: Vector2) -> void:
	held = true
	moving = false
	slipped = false
	sideways = false
	stopping = speed != 0.0
	speed = 0.0
	grip = p
	touch_ms = Time.get_ticks_msec()
	touch_frame = Engine.get_process_frames()
	trail.assign([Vector3(0.0, p.x, p.y)])


## 문턱(SLIP_DP)을 넘으면 넘기기 시작한다. 옆으로 더 많이 끌었으면 앞뒤 새로 넘기는 손짓이라 두고 본다.
func _pull(p: Vector2) -> void:
	touch_frame = Engine.get_process_frames()
	trail.append(Vector3(Time.get_ticks_msec() - touch_ms, p.x, p.y))
	if trail.size() > 32:
		trail.pop_front()
	if not moving:
		var d := p - grip
		if not slipped and d.length() > UiStyle.dp(UiStyle.SLIP_DP, App.density()):
			slipped = true
			propagate_notification(NOTIFICATION_SCROLL_BEGIN)   # 누르고 있던 버튼을 무른다. 화면 옆 끝에서 민 뒤로 가기가 칸을 누르지 않게
		if not slipped or sideways or absf(d.y) <= absf(d.x):
			return
		moving = true
		at = scroll_vertical
	else:
		_go(at + last_y - p.y)
	last_y = p.y


func _let_go(canceled: bool) -> void:
	held = false
	if moving and not canceled:
		speed = -flick().y
		if absf(speed) < GO_DP * App.density():
			speed = 0.0
	moving = false


## 손을 뗄 때의 빠르기 (화소/초). 멈췄다가 떼면 0이다.
func flick() -> Vector2:
	return Glide.speed(trail, Time.get_ticks_msec() - touch_ms, get_process_delta_time(), Engine.get_process_frames() - touch_frame)


func _go(to: float) -> void:
	var bar := get_v_scroll_bar()
	at = clampf(to, 0.0, maxf(0.0, bar.max_value - bar.page))
	scroll_vertical = roundi(at)


func _process(delta: float) -> void:
	if speed == 0.0:
		return
	if scroll_vertical != roundi(at):   # 다른 곳에서 자리를 옮겼다 (탭을 바꿨다)
		speed = 0.0
		return
	var to := at + Glide.travel(speed, delta, SLOW)
	_go(to)
	speed = Glide.slowed(speed, delta, SLOW)
	if not is_equal_approx(at, to) or absf(speed) < REST_DP * App.density():   # 끝에 닿았거나 다 느려졌다
		speed = 0.0
