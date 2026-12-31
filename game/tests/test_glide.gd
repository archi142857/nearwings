extends "res://tests/test_case.gd"
## 손을 뗀 뒤 미끄러지는 움직임(Glide): 놓은 빠르기 재기, 느려지기

const K := 2.4


func test_speed_of_last_moments() -> void:
	var t: Array[Vector3] = []
	for i in 11:   # 0.2초 동안 천천히 가다가 마지막 0.1초에 빨라진다
		t.append(Vector3(i * 20.0, 0.0, 100.0 + i * 2.0))
	for i in 5:
		t.append(Vector3(220.0 + i * 20.0, i * 5.0, 140.0 + i * 40.0))
	var v := Glide.speed(t, 300.0)
	near(v.y, 2000.0, 1.0, "마지막 동안만 잰다: 0.02초에 40화소")
	near(v.x, 250.0, 1.0, "가로도 잰다")


func test_rest_before_lifting_is_no_speed() -> void:
	var t: Array[Vector3] = [Vector3(0, 0, 0), Vector3(20, 0, 60), Vector3(40, 0, 120)]
	eq(Glide.speed(t, 200.0), Vector2.ZERO, "멈췄다가 떼면 0")
	eq(Glide.speed([Vector3(0, 5, 5)] as Array[Vector3], 10.0), Vector2.ZERO, "움직이지 않았으면 0")


func test_slow_screen_still_measures() -> void:
	var t: Array[Vector3] = [Vector3(0, 0, 0), Vector3(120, 0, -240)]   # 1초에 여덟 번 그리는 느린 화면
	near(Glide.speed(t, 240.0, 0.12).y, -2000.0, 1.0, "자리가 띄엄띄엄 와도 바로 앞의 자리와 견준다")
	near(Glide.speed(t, 240.0, 0.12, 1).y, -2000.0, 1.0, "움직인 다음 장면에 뗐으면 휙 민 것이다")


## 떼는 순간에 화면이 막히면 그 장면만 길다. 움직이지 않은 채 몇 장을 그렸으면 멈춘 손가락이고, 바로 뗐으면 휙 민 것이다.
func test_a_stall_while_lifting() -> void:
	var t: Array[Vector3] = [Vector3(0, 0, 0), Vector3(16, 20, 0), Vector3(32, 40, 0), Vector3(48, 60, 0)]
	eq(Glide.speed(t, 280.0, 0.15, 6), Vector2.ZERO, "멈춰 있다가 막힌 장면에서 떼면 0")
	near(Glide.speed(t, 200.0, 0.15, 1).x, 1250.0, 1.0, "휙 밀고 막힌 장면에서 떼면 그 빠르기다")
	near(Glide.speed(t, 100.0, 0.016, 3).x, 1250.0, 1.0, "빠른 화면에서는 몇 장이 지나도 잠깐이다")


func test_distance_does_not_depend_on_frame_rate() -> void:
	for hz: float in [120.0, 60.0, 24.0]:
		var v := 3000.0
		var gone := 0.0
		for i in int(5.0 * hz):
			gone += Glide.travel(v, 1.0 / hz, K)
			v = Glide.slowed(v, 1.0 / hz, K)
		near(gone, 3000.0 / K, 0.01, "%d Hz에서도 놓은 빠르기 ÷ k만큼 간다" % int(hz))
	near(Glide.travel(-900.0, 0.1, K), -Glide.travel(900.0, 0.1, K), 1e-6, "반대쪽도 같다")
