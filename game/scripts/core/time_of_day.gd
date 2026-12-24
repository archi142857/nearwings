class_name TimeOfDay
extends RefCounted
## 하루 시간대. 배경은 시간대에 따라 바뀐다(결정 기록 2026-10-22). 게임 시간은 기기 시계다(2026-10-23).
## 시각(0~24시)마다 섞을 색표 두 장과 섞는 정도, 새 빛깔을 정한다. 상태가 없는 함수만 둔다 (단위 시험 대상).

## [시각, 색표]. 이웃한 두 점 사이는 부드럽게 섞는다. 새벽 5:45, 낮 7:00~17:00, 해 질 녘 18:30, 밤 20:00~4:30.
const KEYS := [
	[0.0, "night"], [4.5, "night"], [5.75, "dawn"], [7.0, "day"],
	[17.0, "day"], [18.5, "evening"], [20.0, "night"], [24.0, "night"],
]
## 새도 배경처럼 조금 물들인다: 새 그림에 곱하는 색 (디자인 세션, 2026-12-24)
const BIRD_TINT := {
	"day": Color(1.0, 1.0, 1.0),
	"dawn": Color(0.94, 0.90, 0.95),
	"evening": Color(0.96, 0.86, 0.80),
	"night": Color(0.66, 0.70, 0.86),
}
const LABELS := {"night": "밤", "dawn": "새벽", "day": "낮", "evening": "저녁"}
## 밤이 이만큼 섞이면(18:59쯤~5:15쯤) 공원 위의 선을 밝은 색으로 그린다. 먹색과 밝은 색이 똑같이 잘 보이는 때다 (is_dark).
## 계절마다 배경이 달라서 네 계절 세 벌 가운데 가장 안 보이는 경우가 가장 잘 보이게 골랐다 (tests/test_time.gd)
const DARK_FROM := {"dawn": 0.36, "evening": 0.24}


## [색표 a, 색표 b, 섞는 정도 0~1].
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


## 지금 시각에 더 가까운 시간대 이름 (night, dawn, day, evening).
static func phase(hour: float) -> String:
	var b := blend(hour)
	return b[0] if b[2] < 0.5 else b[1]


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
