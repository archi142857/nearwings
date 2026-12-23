class_name Texts
extends RefCounted
## 화면 글. 기기 언어가 한국어면 한국어, 그 밖은 영어(로딩 화면 이름과 같은 규칙, 실행 인자 --lang=ko|en).
## 영어 글은 컨셉 세션이 정한 것이다(`05_도감 글.md` '영어 화면 글', 2026-12-24). 영어 도장과 가방 이름표는 아직 임시다.

const T := {
	"new": ["새로 찾았다!", "New bird!"],
	"complete_line": ["한 쪽 완성!", "Page complete!"],
	"bino_hint": [["새를 가운데 고리에 잠깐 두면 이름이 떠요", "끌어서 둘러보기"], ["Hold a bird in the ring to see its name", "Drag to look around"]],
	"camera_hint": ["괄호를 끌어 새를 넣고 셔터로 찍기", "Drag to frame a bird, then tap the shutter"],
	"no_bird": ["괄호 안에 새가 없어요", "No bird in the frame"],
	"dex": ["도감", "Field guide"],
	"back_bag": ["‹ 가방", "‹ Bag"],
	"back_dex": ["‹ 도감", "‹ Guide"],
	"done_count": ["완성 %d", "%d complete"],
	"unknown": ["???", "???"],
	"seen_caption": ["동정 · %d번", "Identified × %d"],
	"photo_caption": ["사진 · %d번", "Photographed × %d"],
	"first": ["처음 %s", "First on %s"],
	"seen_empty": ["쌍안경으로 동정하기", "Use the binoculars"],
	"photo_empty": ["카메라로 찍기", "Use the camera"],
	"complete": ["한 쪽 완성", "Page complete"],
	"plate_credit": ["수채 도판: Aves (Korea) 조류 도감 · 생성형 AI 그림", "Watercolour: Aves (Korea) · AI-generated"],
	"close": ["닫기", "Close"],
}
const MONTHS_EN := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
const BAG_TAGS_EN := {"dogam": "Field guide", "binoculars": "Binoculars", "camera": "Camera"}

static var lang := ""


static func current() -> String:
	if lang == "":
		var want := OS.get_locale_language()
		for a in OS.get_cmdline_user_args():   # App.args와 같은 --lang (단위 시험에서도 쓰게 직접 읽는다)
			if a.begins_with("--lang="):
				want = a.substr(7)
		lang = SplashPlan.name_lang(want)
	return lang


static func ko() -> bool:
	return current() == "ko"


static func get_text(key: String) -> Variant:
	return T[key][0 if ko() else 1]


static func fmt(key: String, v: Variant) -> String:
	return String(get_text(key)) % v


## '3번째 사진' / '3rd photo'
static func nth_photo(n: int) -> String:
	if ko():
		return "%d번째 사진" % n
	var suf := "th"
	if n % 100 < 11 or n % 100 > 13:
		suf = ["th", "st", "nd", "rd", "th", "th", "th", "th", "th", "th"][n % 10]
	return "%d%s photo" % [n, suf]


## 날짜(YYYY-MM-DD)를 '11월 4일' / '4 Nov'로.
static func date(d: String) -> String:
	var p := d.split("-")
	if p.size() < 3:
		return d
	var m := int(p[1])
	var day := int(p[2])
	if ko():
		return "%d월 %d일" % [m, day]
	return "%d %s" % [day, MONTHS_EN[clampi(m - 1, 0, 11)]]


## 종 이름: 한국어 화면은 국명, 영어 화면은 영명.
static func name(sp: Dictionary) -> String:
	return String(sp["ko"] if ko() else sp["en"])


## 도감 쪽 둘째 줄: 한국어는 '영명 · 학명', 영어는 '국명 · 학명'.
static func names_line(sp: Dictionary) -> String:
	return "%s · %s" % [sp["en"] if ko() else sp["ko"], sp["sci"]]


## 도감 글(종마다 sp["text"][언어]): length, status, note(상태의 괄호 설명), desc.
static func dex(sp: Dictionary) -> Dictionary:
	var all: Dictionary = sp.get("text", {})
	return all.get(current(), all.get("ko", {}))
