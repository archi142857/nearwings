class_name FoldGrid
extends GridContainer
## 도감 격자. 두 쪽으로 펼친 화면에서는 가운데가 fold화소만큼 더 벌어진다(접는 선과 쪽 사이의 여백).

var fold := 0.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN and fold > 0.0:   # 엔진이 놓은 다음에 온다
		for i in get_child_count():
			if i % columns >= columns / 2:
				(get_child(i) as Control).position.x += fold
