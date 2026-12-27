class_name TimeOfDay
extends RefCounted
## 하루 시간대. 배경은 시간대에 따라 바뀐다(결정 기록 2026-10-22). 게임 시간은 기기 시계다(2026-10-23).
## 해 뜨고 지는 때는 날짜를 따른다(2026-12-25): 기기 시각을 그날의 해에 맞춰 색표의 시각으로 옮긴다(sky_hour).
## 색표의 시각(0~24시)마다 섞을 색표 두 장과 섞는 정도, 새 빛깔을 정한다. 상태가 없는 함수만 둔다 (단위 시험 대상).

const DAWN := 5.75       # 새벽 색이 가장 짙은 색표의 시각. 해 뜨는 때에 온다
const EVENING := 18.5    # 해 질 녘 색이 가장 짙은 색표의 시각. 해 지는 때에 온다
## [색표의 시각, 색표]. 이웃한 두 점 사이는 부드럽게 섞는다. 해 뜨기 75분 전까지 밤, 75분 뒤부터 낮, 해 지기 90분 전까지 낮, 90분 뒤부터 밤.
const KEYS := [
	[0.0, "night"], [4.5, "night"], [DAWN, "dawn"], [7.0, "day"],
	[17.0, "day"], [EVENING, "evening"], [20.0, "night"], [24.0, "night"],
]
const SEOUL := Vector2(126.98, 37.57)   # 해 뜨고 지는 때를 셈하는 자리 (경도, 위도). 사용자의 위치는 쓰지 않는다
const DAYS_BEFORE := [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334]   # 그달 앞의 날 수 (윤년의 하루는 1분 안쪽이라 보지 않는다)
## 새도 배경처럼 조금 물들인다: 새 그림에 곱하는 색 (디자인 세션, 2026-12-24)
const BIRD_TINT := {
	"day": Color(1.0, 1.0, 1.0),
	"dawn": Color(0.94, 0.90, 0.95),
	"evening": Color(0.96, 0.86, 0.80),
	"night": Color(0.66, 0.70, 0.86),
}
const LABELS := {"night": "밤", "dawn": "새벽", "day": "낮", "evening": "저녁"}
## 밤이 이만큼 섞이면(해 진 뒤 29분쯤~뜨기 30분쯤 앞) 공원 위의 선을 밝은 색으로 그린다. 먹색과 밝은 색이 똑같이 잘 보이는 때다 (is_dark).
## 계절마다 배경이 달라서 네 계절 세 벌 가운데 가장 안 보이는 경우가 가장 잘 보이게 골랐다 (tests/test_time.gd)
const DARK_FROM := {"dawn": 0.36, "evening": 0.24}


## 그날 서울에 해가 뜨는 때(x)와 지는 때(y), 한국 시각 0~24시. 미국 해양대기청(NOAA)의 근사식이고, 천문연구원 표와 2분 안에서 맞는다.
static func sun_times(month: int, day: int) -> Vector2:
	var g: float = TAU / 365.0 * (DAYS_BEFORE[month - 1] + day - 1)
	var late := 229.18 * (0.000075 + 0.001868 * cos(g) - 0.032077 * sin(g) - 0.014615 * cos(2.0 * g) - 0.040849 * sin(2.0 * g))   # 균시차 (분)
	var tilt := 0.006918 - 0.399912 * cos(g) + 0.070257 * sin(g) - 0.006758 * cos(2.0 * g) + 0.000907 * sin(2.0 * g) \
			- 0.002697 * cos(3.0 * g) + 0.00148 * sin(3.0 * g)   # 해의 적위
	var lat := deg_to_rad(SEOUL.y)
	var half := rad_to_deg(acos(cos(deg_to_rad(90.833)) / (cos(lat) * cos(tilt)) - tan(lat) * tan(tilt))) / 15.0   # 한낮에서 해가 질 때까지 (시간)
	var noon := 12.0 + 9.0 - SEOUL.x / 15.0 - late / 60.0
	return Vector2(noon - half, noon + half)


## 기기 시각을 색표의 시각으로 옮긴다. sun: 해 뜨는 때와 지는 때(sun_times). 해 뜨는 때가 DAWN, 지는 때가 EVENING이 된다.
## 색이 바뀌는 빠르기는 늘 같고, 그 사이의 낮과 밤이 늘고 준다.
static func sky_hour(clock: float, sun: Vector2) -> float:
	var up := sun.x - DAWN
	var down := sun.y - EVENING
	var marks := [[KEYS[6][0] + down - 24.0, KEYS[6][0] - 24.0], [KEYS[1][0] + up, KEYS[1][0]], [KEYS[3][0] + up, KEYS[3][0]],
			[KEYS[4][0] + down, KEYS[4][0]], [KEYS[6][0] + down, KEYS[6][0]]]   # [기기 시각, 색표의 시각]
	var h := fposmod(clock, 24.0)
	if h > float(marks[4][0]):   # 자정 앞의 밤은 이튿날 새벽까지 한 밤이다
		h -= 24.0
	var i := 0
	while i < 3 and h > float(marks[i + 1][0]):
		i += 1
	return fposmod(remap(h, marks[i][0], marks[i + 1][0], marks[i][1], marks[i + 1][1]), 24.0)


## [색표 a, 색표 b, 섞는 정도 0~1]. hour: 색표의 시각.
static func blend(hour: float) -> Array:
	var h := fposmod(hour, 24.0)
	for i in KEYS.size() - 1:
		var h0: float = KEYS[i][0]
		var h1: float = KEYS[i + 1][0]
		if h >= h0 and h < h1:
			var t := (h - h0) / (h1 - h0)
			return [KEYS[i][1], KEYS[i + 1][1], t * t * (3.0 - 2.0 * t)]
	return ["night", "night", 0.0]


static func bird_tint(hour: float) -> Color:
	var b := blend(hour)
	return (BIRD_TINT[b[0]] as Color).lerp(BIRD_TINT[b[1]], b[2])


## 더 가까운 시간대 이름 (night, dawn, day, evening).
static func phase(hour: float) -> String:
	var b := blend(hour)
	return b[0] if b[2] < 0.5 else b[1]


## 그날 그 시간대가 시작하고 끝나는 때 (기기 시각). phase()가 바뀌는 시각이고, 밤은 자정을 넘긴다. sun: sun_times.
static func phase_span(p: String, sun: Vector2) -> Vector2:
	var turns := []   # 새벽, 낮, 해 질 녘, 밤이 시작하는 때: 이웃한 두 색표가 반씩 섞이는 시각
	for i: int in [1, 2, 4, 5]:
		turns.append((float(KEYS[i][0]) + float(KEYS[i + 1][0])) * 0.5 + (sun.x - DAWN if i < 4 else sun.y - EVENING))
	var n := ["dawn", "day", "evening", "night"].find(p)
	return Vector2(turns[n], turns[(n + 1) % 4])


## 공원이 어두운 때인지. 먹색 선(가방 화살표, 카메라 괄호, 쌍안경 고리)은 밤 공원과 밝기가 같아서 안 보이므로
## 이때는 이름표 색으로 그린다 (main.line_light, PixelArt.line_color).
static func is_dark(hour: float) -> bool:
	var b := blend(hour)
	if b[0] == b[1]:
		return b[0] == "night"
	if b[0] == "night":
		return 1.0 - float(b[2]) >= float(DARK_FROM[b[1]])
	return b[1] == "night" and float(b[2]) >= float(DARK_FROM[b[0]])


## 기기 시계의 지금 시각 (0~24).
static func real_hour() -> float:
	var t := Time.get_time_dict_from_system()
	return float(t["hour"]) + float(t["minute"]) / 60.0 + float(t["second"]) / 3600.0


static func format(hour: float) -> String:
	var m := int(floor(fposmod(hour, 24.0) * 60.0))
	return "%02d:%02d" % [m / 60, m % 60]
