class_name Shot
extends RefCounted
## 사진 한 장의 셈: 렌즈, 초점, 별 셋, 도감의 어느 칸에 들어가는지. 상태가 없는 값과 함수만 둔다 (단위 시험 대상).
## 좌표는 배경 칸. 사각형은 그림의 빈 둘레를 뺀, 눈에 보이는 새다(SpeciesDB.used_rect).
##
## 도감에 오르는 것은 너그럽게(새의 70%가 괄호 안), 별은 또렷하게 갈리게 한다. 별이 몇 개일지는 누르기 전에
## 괄호 아래에 미리 보인다. 그래야 못 받은 까닭을 스스로 알 수 있다.

const LENSES := [64.0, 42.0, 28.0]      # 괄호 한 변 (배경 칸). 좁을수록 크게 찍힌다
const LENS_MM := [260, 400, 600]        # 그 렌즈의 초점거리 (35mm 판). 실제 렌즈처럼 배율이 아니라 이것을 적는다.
                                        # 괄호 한 변에 반비례한다: 28칸이 600mm면 42칸은 400mm, 64칸은 262.5mm
const SLOTS := ["perch", "fly", "common", "special"]   # 도감 사진 네 칸: 앉은 모습, 나는 모습, 흔한 행동, 대표 행동
const STARS := ["sharp", "big", "center"]              # 또렷하게, 크게, 가운데
const HIT_SHARE := 0.7        # 새의 이만큼이 괄호 안이면 찍힌 것
const PART_SHARE := 0.2       # 못 미쳐도 이만큼 들어와 있으면 '밖에 있다'고 하지 않는다
const NEAR := 20.0            # 괄호 밖 이 칸 안에 있으면 '바로 밖'이다
const BIG_SHARE := 0.48       # 새의 긴 변이 괄호 한 변의 절반쯤이면 '크게'. 가장 작은 행동 그림(17칸)까지 가장 긴 렌즈에서 든다: 한 장이라도 빠지면 행동하는 내내 별이 깜빡인다
const CENTER_SHARE := 0.16    # 새 가운데가 괄호 가운데에서 한 변의 이만큼 안이면 '가운데'
const EDGE := 0.6             # 잘리지 않았는지 볼 때 봐주는 칸
const FOCUS_SEC := 0.45       # 괄호 안에 새를 이만큼 두면 초점이 맞는다
const FOCUS_FLY_SEC := 0.22   # 나는 새는 빨리 (따라가는 것이 어려우니)
const FOCUS_LOSE_SEC := 0.25  # 새가 벗어나도 이만큼은 초점을 붙잡고 있는다


## 화면에 적는 렌즈 이름 ("400mm").
static func lens_name(i: int) -> String:
	return "%dmm" % LENS_MM[i]


## 새(bird)를 괄호(frame) 안에서 찍은 결과: {"hit", "share", "sharp", "big", "center", "stars", "whole"}.
## whole: 새가 다 보이는지. 물속으로 들어가는 새는 꼬리만 크게 찍혀도 '크게'가 아니다. 별 셋이면 그 꼬리 사진이 도감에 남아 버린다.
static func grade(bird: Rect2, frame: Rect2, focused: bool, whole := true) -> Dictionary:
	var out := {"hit": false, "share": 0.0, "sharp": false, "big": false, "center": false, "stars": 0, "whole": whole}
	if bird.get_area() <= 0.0 or frame.get_area() <= 0.0:
		return out
	out["share"] = bird.intersection(frame).get_area() / bird.get_area()
	out["hit"] = out["share"] >= HIT_SHARE
	if not out["hit"]:
		return out
	out["sharp"] = focused
	out["big"] = whole and maxf(bird.size.x, bird.size.y) >= frame.size.x * BIG_SHARE
	var off := (bird.get_center() - frame.get_center()).abs()
	out["center"] = maxf(off.x, off.y) <= frame.size.x * CENTER_SHARE and frame.grow(EDGE).encloses(bird)
	for k in STARS:
		out["stars"] += int(out[k])
	return out


## 안 찍힌 까닭 (Texts의 이름): 새가 괄호보다 큼, 일부만 들어옴, 바로 밖에 있음, 없음.
## 큰 새는 긴 렌즈로 괄호를 꽉 채워도 안 찍힌다. 그때 '밖에 있다'고 하면 무엇을 고쳐야 할지 모른다.
static func why_missed(rects: Array, frame: Rect2) -> String:
	var why := "no_bird"
	var most := PART_SHARE
	for r: Rect2 in rects:
		if r.get_area() <= 0.0:
			continue
		var share := r.intersection(frame).get_area() / r.get_area()
		if share >= most:
			most = share
			var best := minf(r.size.x, frame.size.x) * minf(r.size.y, frame.size.y) / r.get_area()   # 가운데에 맞췄을 때 들어오는 몫
			why = "bird_big" if best < HIT_SHARE else "bird_part"
		elif why == "no_bird" and frame.grow(NEAR).intersects(r):
			why = "no_bird_near"
	return why


## 괄호 안의 새들 가운데 주인공: 별이 많은 것, 같으면 더 많이 들어온 것, 그래도 같으면 가운데에 가까운 것. 없으면 -1.
static func main_subject(grades: Array, rects: Array, frame: Rect2) -> int:
	var best := -1
	var best_key := []
	for i in grades.size():
		if not grades[i]["hit"]:
			continue
		var d: float = (rects[i] as Rect2).get_center().distance_to(frame.get_center())
		var key := [grades[i]["stars"], snappedf(grades[i]["share"], 0.01), -d]
		if best < 0 or key > best_key:
			best = i
			best_key = key
	return best


## 이 새를 별 셋으로 찍을 수 있는 가장 짧은 렌즈 (크게 나오면서 잘리지 않는 것). 없으면 가장 긴 렌즈.
static func best_lens(size: Vector2) -> int:
	var side := maxf(size.x, size.y)
	for i in LENSES.size():
		if side >= LENSES[i] * BIG_SHARE and side <= LENSES[i] + EDGE:
			return i
	return LENSES.size() - 1 if side < LENSES[-1] * BIG_SHARE else 0


static func focus_sec(flying: bool) -> float:
	return FOCUS_FLY_SEC if flying else FOCUS_SEC
