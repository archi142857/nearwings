class_name Texts
extends RefCounted
## 화면 글. 설정에서 고른 언어를 쓰고, 고르지 않았으면 기기 언어를 따른다(한국어면 한국어, 그 밖은 영어).
## 실행 인자 --lang=ko|en은 기기 언어를 이것으로 친다.
## 영어 글은 컨셉 세션이 정한 것이다(`05_도감 글.md` '영어 화면 글', 2026-12-24).

const T := {
	"new": ["새로 찾았다!", "New bird!"],
	"complete_line": ["한 쪽 완성!", "Page complete!"],
	"bino_hint": [["새를 가운데 고리에 잠깐 두면 이름이 떠요", "끌거나 눌러서 둘러보기"], ["Hold a bird in the ring to see its name", "Drag or tap to look around"]],
	"camera_hint": ["새를 눌러 괄호에 담고 셔터로 찍기", "Tap a bird to frame it, then tap the shutter"],
	"no_bird": ["괄호 안에 새가 없어요", "No bird in the frame"],
	"dex": ["도감", "Field guide"],
	"back_bag": ["‹ 가방", "‹ Bag"],
	"back_dex": ["‹ 도감", "‹ Guide"],
	"back_urban_river_park": ["‹ 하천 공원", "‹ River park"],
	"back_mountain_forest": ["‹ 산과 숲", "‹ Wooded hills"],
	"back_farmland": ["‹ 논밭", "‹ Rice fields"],
	"back_tidal_flat": ["‹ 갯벌", "‹ Mudflats"],
	"back_sea": ["‹ 바다", "‹ Coast"],
	"put_away": ["‹ 도구 넣기", "‹ Put away"],
	"done_count": ["완성 %d", "%d complete"],
	"unknown": ["???", "???"],
	"seen_caption": ["관찰 · %d번", "Seen × %d"],
	"photo_caption": ["사진 · %d번", "Photographed × %d"],
	"first": ["처음 %s", "First on %s"],
	"seen_empty": ["쌍안경으로 보기", "Use the binoculars"],
	"photo_empty": ["카메라로 찍기", "Use the camera"],
	"complete": ["한 쪽 완성", "Page complete"],
	"plate_open": ["수채 도판", "Watercolour"],
	"plate_credit": ["수채 도판: Aves (Korea) 조류 도감 · 생성형 AI 그림", "Watercolour: Aves (Korea) · AI-generated"],
	# 도감의 광고. ad_band는 AdMob 규칙에 있는 말만 쓸 수 있다
	"ad_band": ["광고", "Advertisements"],
	"ad_watch": ["광고 보고 새의 색 미리 보기", "Watch an ad to see its colours"],
	"ad_watch_two": ["광고 보고\n새의 색 미리 보기", "Watch an ad to\nsee its colours"],   # 한 줄에 안 들어갈 때
	"ad_failed": ["광고를 불러오지 못했어요", "Could not load the ad"],
	"ad_after": ["이름은 새를 찾으면 나와요", "Find it to learn its name"],
	# 설정 화면
	"settings": ["설정", "Settings"],
	"back_settings": ["‹ 설정", "‹ Settings"],
	"music": ["음악", "Music"],
	"ambience": ["환경음", "Ambience"],
	"sfx": ["효과음", "Effects"],
	"haptics": ["진동", "Vibration"],
	"language": ["언어", "Language"],
	"device_language": ["기기 언어", "Device"],
	"on": ["켬", "On"],
	"off": ["끔", "Off"],
	"howto": ["하는 법", "How to play"],
	"credits": ["출처와 라이선스", "Credits and licences"],
	"privacy": ["개인정보 처리방침", "Privacy policy"],
	"terms": ["이용약관", "Terms of use"],
	"support": ["문의", "Contact"],
	"report_ad": ["광고 신고", "Report an ad"],
	"version": ["버전 %s", "Version %s"],
	"debug_on": ["시험용 표시 켬", "test display on"],
	"credit_font": ["글꼴", "Font"],
	"credit_font_name": ["갈무리", "Galmuri"],
	"credit_sound": ["음악과 소리", "Music and sound"],
	"credit_sound_note": ["CC0나 퍼블릭 도메인으로 공개된 악기 소리와 녹음, 직접 합성한 소리로 만들었어요.", "Made from CC0 and public domain instruments and recordings, and sounds synthesised for this app."],
	"credit_plate": ["수채 도판", "Watercolour plates"],
	"credit_engine": ["게임 엔진", "Game engine"],
	"credit_full": ["라이선스 전문", "Full licence texts"],
	"credit_parts": ["Godot에 포함된 오픈소스", "Open-source software in Godot"],
	"credit_ads": ["광고 SDK에 포함된 오픈소스", "Open-source software in the ads SDK"],
	"close": ["닫기", "Close"],
	# 0.2.0: 사진 네 칸, 별, 빙고
	"star_sharp": ["또렷", "Sharp"],
	"star_big": ["크게", "Big"],
	"star_center": ["가운데", "Centred"],
	"slot_perch": ["앉은 모습", "Perched"],
	"slot_swim": ["헤엄치는 모습", "Swimming"],
	"slot_fly": ["나는 모습", "In flight"],
	"new_slot": ["새로운 모습!", "New moment!"],
	"better": ["더 잘 찍었다!", "Better shot!"],
	"four_slots": ["넷 다 모았다!", "All 4 moments!"],
	"no_bird_near": ["새가 괄호 밖에 있어요", "The bird is outside the frame"],
	"bird_part": ["새가 괄호에 다 안 들어왔어요", "Part of the bird is outside the frame"],
	"bird_big": ["새가 괄호보다 커요. 줌을 줄여 보세요", "Too big for the frame. Zoom out"],
	"new_act": ["새로운 행동: %s", "New behaviour: %s"],
	"back_again": ["한 번 더 뒤로 가면 앱이 닫혀요", "Go back again to close the app"],
	"tip_bag": ["위로 밀면 가방이 열려요", "Swipe up to open the bag"],
	"tip_alert": ["새가 눈치챘어요. 가만히 있으면 경계를 풀어요", "It has noticed you. Keep still and it will relax"],
	"tip_flush": ["새가 놀라 날아갔어요. 천천히 다가가 보세요", "You startled it. Try moving more slowly"],
	"tip_dive": ["새가 놀라 잠수했어요. 천천히 다가가 보세요", "You startled it and it dived. Try moving more slowly"],
	"tip_lens": ["왼쪽 버튼으로 줌을 당기면 새가 크게 찍혀요", "Tap the button on the left to zoom in on the bird"],
	"tip_focus": ["괄호가 빨갛게 조여들 때 찍으면 또렷해요", "Tap the shutter when the frame turns red for a sharp photo"],
	"tip_print": ["사진이 나오면 눌러 보세요. 크게 볼 수 있어요", "When a photo pops up, tap it for a closer look"],
	"tip_moment": ["새 위가 반짝이면 아직 사진에 못 담은 모습이에요", "A sparkle marks a moment you have not photographed"],
	"tip_here": ["가방을 열면 지금 오는 새를 볼 수 있어요", "Open the bag to see which birds are around"],
	"tip_places": ["산과 숲에도 갈 수 있어요. 가방을 열고 골라 보세요", "Open the bag to visit the wooded hills"],
	"tip_farmland": ["논밭에도 갈 수 있어요. 가방을 열고 골라 보세요", "Open the bag to visit the rice fields"],
	"tip_tidal_flat": ["갯벌에도 갈 수 있어요. 가방을 열고 골라 보세요", "Open the bag to visit the mudflats"],
	"tip_sea": ["바다에도 갈 수 있어요. 가방을 열고 골라 보세요", "Open the bag to visit the coast"],
	"bingo_cell": ["빙고: %s", "Bingo: %s"],
	"bingo_first": ["빙고 칸을 채웠어요: %s. 빙고판은 도감의 '목표'에 있어요", "Bingo square filled: %s. Your card is under Goals in the guide"],
	"bingo_line": ["빙고! 한 줄을 채웠어요", "Bingo! You filled a line"],
	"bingo_full": ["빙고판을 다 채웠어요!", "You filled the whole card!"],
	"sticker": ["야장에 스티커를 붙였어요: %s", "New sticker on your notebook: %s"],
	"cover_new": ["새 표지 색을 받았어요: %s", "New cover colour: %s"],
	# 0.2.0: 도감의 새 쪽
	"tab_birds": ["새", "Birds"],
	"tab_goals": ["목표", "Goals"],
	"tab_text": ["설명", "Notes"],
	"tab_photos": ["사진", "Photos"],
	"photos_sub": ["네 가지 모습을 담아 보세요", "Photograph all four moments"],
	"photos_done": ["네 가지 모습을 다 모았어요", "All four moments collected"],
	"slot_watch": ["쌍안경으로 지켜보기", "Use the binoculars"],
	"phase_run": ["%s부터 %s까지", "%s to %s"],
	"slot_shoot": ["카메라로 찍기", "Use the camera"],
	"slot_where": ["%s에서", "On %s"],
	"slot_where_in": ["%s에서", "In %s"],   # 얕은 물, 덤불, 논바닥
	"slot_anywhere": ["마음이 편할 때", "When it is calm"],
	"slot_air": ["날면서", "In the air"],
	"when_title": ["만날 수 있는 때", "When to look"],
	"status_now": ["지금 볼 수 있어요", "Around right now"],
	"status_last": ["곧 떠나요", "Leaving soon"],
	"status_rare": ["지금은 드물어요", "Rare right now"],
	"status_rest": ["지금은 쉬고 있어요", "Resting right now"],
	"status_phase": ["%s에 볼 수 있어요", "Best time: %s"],
	"status_month": ["%s에 와요", "Arrives in %s"],
	"perches": ["앉는 곳: %s", "Where to look: %s"],
	"places": ["만나는 곳: %s", "Found in: %s"],
	"flight_undulating": ["날갯짓과 날개 접기를 반복하며 물결치듯 난다.", "Flaps, folds its wings and dips, again and again, in a bouncing line."],
	"flight_direct": ["쉬지 않고 날갯짓하며 곧게 난다.", "Flies straight and level with steady wingbeats."],
	"flight_slow": ["크고 느린 날갯짓으로 천천히 난다.", "Flies with big, slow wingbeats."],
	"bingo_title": ["탐조 빙고 %d", "Birding bingo %d"],
	"bingo_sub": ["사진을 찍으면 맞는 칸이 채워져요", "Each photo fills the squares it matches"],
	"bingo_when": ["요즘 %s은 %s~%s", "%s these days: %s-%s"],
	"bingo_stats": ["채운 줄 %d", "Lines filled: %d"],
	"bingo_next": ["다음 판으로", "Next card"],
	"bingo_sure": ["한 번 더 누르면 다음 판으로", "Tap again for the next card"],
	"bingo_need": ["한 줄을 채우면 다음 판으로 갈 수 있어요", "Fill a line to unlock the next card"],
	"bingo_past": ["지난 판은 화살표를 눌러 다시 볼 수 있어요", "Tap the arrows to see past cards"],
	"bingo_days": ["%s부터 %s까지", "%s to %s"],
	"save_photo": ["사진첩에 저장", "Save to gallery"],
	"send_photo": ["보내기", "Share"],
	"saved": ["사진첩에 저장했어요", "Saved to your gallery"],
	"kept_same": ["별이 같아서 도감 사진은 그대로예요", "Same stars, so the earlier one stays"],
	"kept_fewer": ["별이 적어서 도감 사진은 그대로예요", "Fewer stars, so the earlier one stays"],
	"swap_photo": ["이 사진으로 바꾸기", "Use this photo"],
	"swapped": ["이 사진으로 바꿨어요", "This photo is now in your guide"],
	"save_failed": ["저장하지 못했어요", "Could not save it"],
	"save_denied": ["기기 설정에서 사진을 허용해 주세요", "Allow Photos in iOS Settings"],   # 아이폰에서 사진첩에 더하는 것을 허락하지 않았다. iOS는 다시 묻지 않는다
	"not_saved": ["도감을 저장하지 못했어요. 저장 공간을 확인해 주세요", "Could not save your guide. Check your storage space"],
	"send_failed": ["보내지 못했어요", "Could not share it"],
	"covers_title": ["표지 색", "Cover colour"],
	"covers_sub": ["빙고 줄을 채우면 열려요", "Fill bingo lines to unlock"],
	"lines": ["%d줄", "%d lines"],
	"stickers_title": ["야장 스티커 %s", "Notebook stickers %s"],
	# 0.2.6: 가방 위의 '지금 오는 새' 목록, 공원 이름표, 달이 바뀐 뒤의 알림
	"here_now": ["지금 오는 새", "Here now"],
	"now": ["지금", "Now"],   # 지금 시간대의 단추에 붙는 딱지
	"here": ["여기", "Here"],   # 지금 있는 장소의 단추에 붙는 딱지
	"here_common": ["%s에 자주 보이는 새", "Common in %s"],
	"month_new": ["%s이에요. 새로 오는 새: %s", "%s is here. New arrivals: %s"],
	"month_common": ["%s이에요. 자주 보이는 새: %s", "%s is here. Now common: %s"],
	"month_rare": ["%s이에요. 드물어진 새: %s", "%s is here. Now rare: %s"],
	"month_more": ["%s 외 %d종", "%s and %d more"],
	"month_unknown": ["못 찾은 새 %d종", "%d not yet found"],
	# 0.6.0: 관찰 일지
	"tab_diary": ["일지", "Diary"],
	"diary_empty": ["관찰하거나 사진을 찍은 새가 날짜마다 적혀요", "Birds you see through binoculars or photograph are listed here by day"],
	"diary_sum": ["본 새 %d종, 새로 찾은 새 %d종", "%d species, %d new"],
	"diary_sum_known": ["본 새 %d종", "%d species"],   # 그 달에 새로 찾은 새가 없을 때
	"diary_kinds": ["%d종", "%d species"],
	"diary_bird": ["새로 찾은 새: %s", "New bird: %s"],
	"diary_birds": ["새로 찾은 새: %s", "New birds: %s"],   # 둘부터
	"diary_acts": ["새로운 행동: %s", "New behaviours: %s"],   # 둘부터. 하나면 new_act
	"diary_act_by": ["%s(%s)", "%s (%s)"],
}
const T_IOS := {   # 아이폰에서만 다르게 적는 글: 거기서는 사진첩 앱의 이름이 Photos다
	"save_photo": ["사진첩에 저장", "Save to Photos"],
	"saved": ["사진첩에 저장했어요", "Saved to Photos"],
}
## 설정의 '하는 법': [제목, 글] 다섯 토막. 셋째 글이 있으면 갈 수 있는 장소가 둘 이상일 때 그것을 쓴다. 첫 안내(tip_)에 쓰는 말과 맞춘다
const HOW_TO := [
	[["가방", "Bag"], ["화면 아래에서 위로 밀면 가방이 열려요. 가방에서 도구를 꺼내 쓰고, 다 쓰면 왼쪽 위의 '‹ 도구 넣기'를 눌러요.",
			"Swipe up from the bottom to open the bag. Take out a tool, and tap '‹ Put away' at the top left when you are done."]],
	[["쌍안경", "Binoculars"], ["새를 가운데 고리에 잠깐 두면 이름이 떠요. 끌거나 눌러서 둘러봐요. 두 손가락을 벌리거나 왼쪽 버튼을 누르면 더 크게 보여요. 새가 하는 행동을 지켜보면 도감에 행동 이름이 적혀요.",
			"Hold a bird in the ring to see its name. Drag or tap to look around. To get closer, spread two fingers or tap the button on the left. Watch what a bird does and your guide will name the behaviour."]],
	[["카메라", "Camera"], ["새를 눌러 괄호에 담고 셔터로 찍어요. 또렷하게, 크게, 가운데에 담으면 별이 하나씩 붙어요. 괄호가 빨갛게 조여들 때 찍으면 또렷하고, 왼쪽 버튼으로 줌을 당기면 크게 찍혀요. 새 위가 반짝이면 아직 사진에 못 담은 모습이에요.",
			"Tap a bird to frame it, then tap the shutter. A photo earns one star each for being sharp, big and centred. For a sharp photo, wait until the frame turns red. To get closer, zoom in with the button on the left. A sparkle marks a moment you have not photographed."]],
	[["새", "Birds"], ["계절과 시간에 따라 오는 새가 달라요. 새가 눈치채면 가만히 있어 보세요. 서두르면 놀라 달아나요.",
			"Different birds come at different times of day and year. If a bird notices you, keep still. If you rush, you will scare it away."],
			["장소, 계절, 시간에 따라 오는 새가 달라요. 장소는 가방을 열고 골라요. 새가 눈치채면 가만히 있어 보세요. 서두르면 놀라 달아나요.",
			"Different birds come to each place, and they change with the season and the time of day. Open the bag to choose a place. If a bird notices you, keep still. If you rush, you will scare it away."]],
	[["도감", "Field guide"], ["새마다 네 가지 모습을 사진으로 모아요. 빙고판과 스티커는 도감의 '목표'에 있어요. 그날 본 새는 '일지'에 적혀요.",
			"Photograph all four moments of each bird. Your bingo card and stickers are under Goals in the guide. The birds you saw each day are under Diary."]],
]
const PHASES := {"dawn": ["새벽", "Dawn"], "day": ["낮", "Day"], "evening": ["해 질 녘", "Dusk"], "night": ["밤", "Night"]}
const HERE_AT := {"dawn": ["새벽에 오는 새", "At dawn"], "day": ["낮에 오는 새", "By day"], "evening": ["해 질 녘에 오는 새", "At dusk"], "night": ["밤에 오는 새", "At night"]}
const ACTIVE_AT := {"dawn": ["새벽에 활발한 새", "Active at dawn"], "evening": ["해 질 녘에 활발한 새", "Active at dusk"], "night": ["밤에 활발한 새", "Active at night"]}
## 장소(Places)의 이름과 짧은 이름, 여기에는 드물고 그곳에 많은 새에 적는 말.
const PLACES := {"urban_river_park": ["하천 공원", "River park"], "mountain_forest": ["산과 숲", "Wooded hills"], "farmland": ["논밭", "Rice fields"], "tidal_flat": ["갯벌", "Mudflats"], "sea": ["바다", "Coast"]}
const PLACES_SHORT := {"urban_river_park": ["하천", "River"], "mountain_forest": ["숲", "Hills"], "farmland": ["논밭", "Fields"], "tidal_flat": ["갯벌", "Flats"], "sea": ["바다", "Coast"]}   # 종이가 좁을 때의 장소 단추 (1080화소 폰도 그렇다)
const TRY := {"urban_river_park": ["하천 공원에서 볼 수 있어요", "Try the river park"], "mountain_forest": ["산과 숲에서 볼 수 있어요", "Try the wooded hills"], "farmland": ["논밭에서 볼 수 있어요", "Try the rice fields"],
		"tidal_flat": ["갯벌에서 볼 수 있어요", "Try the mudflats"], "sea": ["바다에서 볼 수 있어요", "Try the coast"]}
const SEASONS := {"spring": ["봄", "Spring"], "summer": ["여름", "Summer"], "autumn": ["가을", "Autumn"], "winter": ["겨울", "Winter"]}
const PERCHES := {
	"branch": ["나뭇가지", "branches"], "lamp": ["가로등", "lamp posts"], "bench": ["벤치", "benches"], "ground": ["땅", "the ground"],
	"grass": ["풀밭", "grass"], "reed": ["갈대", "reeds"], "water": ["물 위", "open water"], "shallow": ["얕은 물", "the shallows"],
	"trunk": ["나무줄기", "tree trunks"], "post": ["물가 말뚝", "waterside posts"],
	"bush": ["덤불", "bushes"], "rock": ["바위", "rocks"], "log": ["통나무", "logs"],
	"wire": ["전깃줄", "wires"], "pole": ["전봇대", "utility poles"], "paddy": ["논바닥", "the paddies"], "mud": ["갯벌 바닥", "the mud"],
	"breakwater": ["방파제", "breakwaters"], "sand": ["모래밭", "the sand"],
}
const STICKERS := {
	"feather": ["첫 깃털", "First feather"], "bird": ["열다섯 종", "15 species"], "moon": ["밤의 새 다섯 종", "Five night birds"],
	"camera": ["세 종 네 모습", "All moments × 3"], "film": ["열 종 네 모습", "All moments × 10"],
	"snow": ["겨울 서른다섯 종", "35 winter birds"], "blossom": ["봄 서른다섯 종", "35 spring birds"],
	"sun": ["여름 서른다섯 종", "35 summer birds"], "maple": ["가을 서른다섯 종", "35 autumn birds"],
	"binoculars": ["40종 관찰", "40 birds seen"], "star": ["별 450개", "450 stars"], "bingo": ["빙고 백 줄", "100 bingo lines"],
	"wing": ["모든 새", "Every bird"],
}
const COVERS := {
	"paper": ["흰 종이", "Paper"], "moss": ["이끼", "Moss"], "sky": ["하늘", "Sky"], "rose": ["장미", "Rose"], "straw": ["겨자", "Mustard"], "night": ["밤", "Night"],
}
const MONTHS_EN := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
const MONTHS_FULL_EN := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
const WEEKDAYS_EN := ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
const BAG_TAGS_EN := {"dogam": "Field guide", "binoculars": "Binoculars", "camera": "Camera"}

const RARE := 2   # 볼 만한 정도가 이 아래면 '지금은 드물어요'

const LANGUAGES := {"": "", "ko": "한국어", "en": "English"}   # 설정에서 고를 수 있는 언어와 그 언어로 쓴 이름. ""은 기기 언어

static var lang := ""   # 지금 쓰는 언어 (아직 정하지 않았으면 "")
static var ios := OS.get_name() == "iOS"


## 설정에서 고른 언어로 바꾼다. ""이면 기기 언어를 따른다.
static func choose(id: String) -> void:
	lang = id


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
	return (T_IOS if ios and T_IOS.has(key) else T)[key][0 if ko() else 1]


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


## 날짜(YYYY-MM-DD)를 '11월 4일' / '4 Nov'로. 올해가 아니면 해도 적는다: '2025.11.4' / '4 Nov 2025'.
## full: 언제 봐도 알 수 있게 늘 해까지 적는다 (엽서): '2026년 11월 4일'.
static func date(d: String, full := false) -> String:
	var p := d.split("-")
	if p.size() < 3:
		return d
	if full and ko():
		return "%s년 %d월 %d일" % [p[0], int(p[1]), int(p[2])]
	return _day(p, full or not _this_year(d))


static func _this_year(d: String) -> bool:
	return int(d.get_slice("-", 0)) == int(Time.get_date_dict_from_system()["year"])


## p: [해, 달, 날]
static func _day(p: PackedStringArray, with_year: bool) -> String:
	var m := int(p[1])
	var day := int(p[2])
	if not ko():
		return "%d %s" % [day, MONTHS_EN[clampi(m - 1, 0, 11)]] + (" " + p[0] if with_year else "")
	return "%s.%d.%d" % [p[0], m, day] if with_year else "%d월 %d일" % [m, day]


## 날짜들의 처음과 끝: '12월 24일부터 1월 27일까지'. 하루뿐이면 그날만. 끝난 날이 올해가 아닐 때만 해를 적는다.
## 비었거나 모르는 날이 섞여 있으면 "".
static func days(list: Array) -> String:
	if list.is_empty() or list.any(func(d: String) -> bool: return d.split("-").size() < 3):
		return ""
	var first: String = list.min()
	var last: String = list.max()
	var with_year := not _this_year(last)
	if first == last:
		return _day(last.split("-"), with_year)
	return fmt("bingo_days", [_day(first.split("-"), with_year), _day(last.split("-"), with_year)])


## 사진 위에 작게 적는 날: '12/24' / '24 Dec'
static func day_tag(d: String) -> String:
	var p := d.split("-")
	if p.size() < 3:
		return ""
	return "%d/%d" % [int(p[1]), int(p[2])] if ko() else _day(p, false)


## 일지의 달(YYYY-MM): '2027년 1월' / 'January 2027'. short: 좁은 화면에서 영어의 달을 줄여 적는다.
static func diary_month(d: String, short := false) -> String:
	var p := d.split("-")
	return "%s년 %d월" % [p[0], int(p[1])] if ko() else "%s %s" % [(MONTHS_EN if short else MONTHS_FULL_EN)[int(p[1]) - 1], p[0]]


## 일지의 날(YYYY-MM-DD): '1월 14일 목요일' / 'Thursday 14 January'. short: 좁은 쪽에서 영어의 달(1, 'Thursday 14 Jan')과 요일까지(2, 'Thu 14 Jan') 줄인다.
static func diary_day(d: String, short := 0) -> String:
	var t := Time.get_datetime_dict_from_datetime_string(d, true)
	if ko():
		return "%d월 %d일 %s요일" % [t["month"], t["day"], "일월화수목금토"[t["weekday"]]]
	var weekday: String = WEEKDAYS_EN[t["weekday"]]
	return "%s %d %s" % [weekday.left(3) if short > 1 else weekday, t["day"], (MONTHS_EN if short > 0 else MONTHS_FULL_EN)[t["month"] - 1]]


## 일지에 적는 행동(ID): '틈에 끼워 깨기(동고비)' / 'Hammering a nut (Eurasian Nuthatch)'. 그 종에 없는 행동이면 "".
static func diary_act(sp: Dictionary, act: String) -> String:
	for slot: String in sp.get("act_info", {}):
		if sp["act_info"][slot]["id"] == act:
			return fmt("diary_act_by", [slot_name(sp, slot), name(sp)])
	return ""


## 종 이름: 한국어 화면은 국명, 영어 화면은 영명.
static func name(sp: Dictionary) -> String:
	return String(sp["ko"] if ko() else sp["en"])


static var _bingo := {}


## 빙고 목표의 글 (data/bingo.json: {목표: {"ko", "en"}}).
static func bingo(task: String) -> String:
	if _bingo.is_empty():
		_bingo = JSON.parse_string(FileAccess.get_file_as_string("res://data/bingo.json"))["tasks"]
	return String(_bingo.get(task, {}).get(current(), task))


## '하는 법'의 글을 차례대로 [모양, 글]로 (Credits.sections와 같은 꼴).
static func how_to() -> Array:
	var out := []
	for part: Array in HOW_TO:
		out.append(["head", pick(part[0])])
		out.append(["body", pick(part[-1] if Places.open().size() > 1 else part[1])])
	return out


static func pick(pair: Array) -> String:
	return String(pair[0 if ko() else 1])


## 사진 칸의 이름: 앉은 모습(물새가 물 위에서만 앉으면 헤엄치는 모습), 나는 모습, 그 종의 행동 이름.
static func slot_name(sp: Dictionary, slot: String) -> String:
	if slot in ["common", "special"]:
		var a: Dictionary = sp.get("act_info", {}).get(slot, {})
		return String(a.get("name", {}).get(current(), "")) if not a.is_empty() else ""
	return String(get_text("slot_" + slot))


static func phase(p: String) -> String:
	return pick(PHASES[p]) if PHASES.has(p) else ""


static func season(s: String) -> String:
	return pick(SEASONS[s]) if SEASONS.has(s) else ""


## 이 새를 만나는 장소들: '만나는 곳: 하천 공원, 산과 숲'. 장소가 하나뿐이면 "".
static func found_in(sp: Dictionary) -> String:
	if sp.get("months_at", {}).size() < 2:
		return ""
	var at: Array = sp["months_at"].keys().filter(func(p: String) -> bool: return sp["months_at"][p].max() > 0)
	return fmt("places", ", ".join(at.map(func(p: String) -> String: return pick(PLACES[p]) if ko() else pick(PLACES[p]).to_lower())))


## 횃대 이름들을 잇는다: '땅, 풀밭' / 'the ground or grass'
static func places(kinds: Array) -> String:
	var out := PackedStringArray()
	for k in kinds:
		if PERCHES.has(k):
			out.append(pick(PERCHES[k]))
	if ko() or out.size() < 2:
		return ", ".join(out)
	return ", ".join(out.slice(0, -1)) + " or " + out[-1]


## 달 이름: '3월' / 'Mar'
static func month(m: int) -> String:
	return "%d월" % m if ko() else MONTHS_EN[clampi(m - 1, 0, 11)]


## 줄이지 않은 달 이름: '3월' / 'March'
static func month_name(m: int) -> String:
	return month(m) if ko() else MONTHS_FULL_EN[clampi(m - 1, 0, 11)]


## 공원 이름표의 큰 줄: '12월 해 질 녘' / 'December dusk'
static func month_phase(m: int, p: String) -> String:
	return "%s %s" % [month_name(m), phase(p) if ko() else phase(p).to_lower()]


## '지금 오는 새' 목록의 제목 아래 줄: '하천 공원, 12월 밤 18:05~07:09' / 'River park, December, 18:05-07:09'. span: TimeOfDay.phase_span
static func here_line(place: String, m: int, p: String, span: Vector2) -> String:
	var times := [TimeOfDay.format(span.x), TimeOfDay.format(span.y)]
	if ko():
		return "%s, %s %s~%s" % ([pick(PLACES[place]), month_phase(m, p)] + times)
	return "%s, %s, %s-%s" % ([pick(PLACES[place]), month_name(m)] + times)


## 그 새에 붙은 표시(Here.mark)의 말: '밤에 활발한 새', '12월에 자주 보이는 새'. 표시가 없으면 "".
static func here_mark(mark: String, m: int, p: String) -> String:
	match mark:
		"phase":
			return pick(ACTIVE_AT[p])
		"month":
			return fmt("here_common", month_name(m))
	return ""


## 달이 바뀐 뒤의 알림 (Here.change): '3월이에요. 새로 오는 새: 제비'. 찾은 새는 이름을 둘까지 적고 나머지를 '외 3종'으로 붙인다(둘만 적고 끝내면 둘만 온 것처럼 읽힌다). 못 찾은 새는 수만 적는다. 달라진 새가 없으면 "".
static func month_change(change: Dictionary, m: int, c: Collection) -> String:
	if change.is_empty():
		return ""
	var who: Array = change["birds"].filter(func(sp: Dictionary) -> bool: return c.is_found(sp["id"])).map(Texts.name)
	var unknown: int = change["birds"].size() - who.size()
	if who.size() > 2:
		who = [fmt("month_more", [", ".join(who.slice(0, 2)), who.size() - 2])]
	if unknown > 0:   # 영어는 'plus'가 없으면 앞의 새 가운데 몇을 못 찾았다는 말로도 읽힌다
		who.append(("" if ko() or who.is_empty() else "plus ") + fmt("month_unknown", unknown))
	return fmt("month_" + change["kind"], [month_name(m), ", ".join(who)])


## 하는 달이 정해진 행동의 달: '2~6월' / 'Feb to Jun'. 해를 넘겨도 한 묶음이고(앞 달에도 '월'을 붙인다: 10월~3월), 떨어진 달은 쉼표로 나눈다.
static func months(list: Array) -> String:
	var out := PackedStringArray()
	for first in range(1, 13):
		if not first in list or (first + 10) % 12 + 1 in list:   # 앞 달에서 이어진 달은 그 묶음에 들어 있다
			continue
		var last := first
		while last % 12 + 1 in list:
			last = last % 12 + 1
		if last == first:
			out.append(month(first))
		else:
			out.append(("%d~%d월" if first < last else "%d월~%d월") % [first, last] if ko() else "%s to %s" % [month(first), month(last)])
	return ", ".join(out)


## 하는 달이 정해진 행동을 볼 수 있는 때와 자리: '2~6월, 나무줄기에서'. where가 없으면 달만 '2~6월에'.
static func in_months(list: Array, where := "") -> String:
	if where == "":
		return months(list) + ("에" if ko() else "")
	return "%s, %s" % [months(list), where if ko() else where.left(1).to_lower() + where.substr(1)]


## 지금은 안 하는 행동을 언제 하는지: '2~6월에' / 'Feb to Jun', '낮에' / 'By day', '해 질 녘부터 새벽까지' / 'Dusk to dawn'. 지금 있는
## 곳(place)에서는 안 하는 것이면 하는 곳: '산과 숲에서' / 'In the wooded hills'. 지금도 하면 "".
static func act_when(act: Dictionary, m: int, p: String, place := "") -> String:
	var only: Array = act.get("places", [])
	if place != "" and not only.is_empty() and not place in only:
		return fmt("slot_where" if only[0] in ["tidal_flat", "sea"] else "slot_where_in", pick(PLACES[only[0]]) if ko() else "the " + pick(PLACES[only[0]]).to_lower())   # 영어로 갯벌과 바닷가는 'On the'
	var ms: Array = act.get("months", [])
	if not ms.is_empty() and not m in ms:
		return in_months(ms)
	var on: Array = act.get("phases", [])
	if on.is_empty() or p in on:
		return ""
	var out := PackedStringArray()
	for i in Here.PHASES.size():
		if not Here.PHASES[i] in on or Here.PHASES[i - 1] in on:   # 앞 시간대에서 이어지면 그 묶음에 들어 있다 (새벽의 앞은 밤이다)
			continue
		var last := i
		while Here.PHASES[(last + 1) % Here.PHASES.size()] in on:
			last = (last + 1) % Here.PHASES.size()
		if last == i:
			out.append(phase(Here.PHASES[i]) + "에" if ko() else pick(HERE_AT[Here.PHASES[i]]))
		else:
			out.append(fmt("phase_run", [phase(Here.PHASES[i]), phase(Here.PHASES[last])]))
	var says := ", ".join(out)
	return says.left(1) + says.substr(1).to_lower()   # 영어는 맨 앞만 크게 쓴다: At dawn, at dusk


## 지금 만날 수 있는지 한마디와, 그것을 옅은 색으로 적을지: {"text", "soft"}. 위에서부터 먼저 맞는 것이다:
## 3월에 와요 / 낮에 볼 수 있어요 / 산과 숲에서 볼 수 있어요(지금 있는 place에는 이달에 안 오거나, 드물고 그곳에 많다) / 곧 떠나요 / 지금은 드물어요 /
## 지금은 쉬고 있어요(이달에 하는 대표 행동을 이 시간대에는 안 한다) / 지금 볼 수 있어요
static func status(sp: Dictionary, m: int, hour: float, place := "") -> Dictionary:
	var months: Array = sp.get("months", [])
	var much := Here.many(sp, m)
	var active: Dictionary = sp.get("active", {})
	var now := TimeOfDay.phase(hour)
	var moves := int(active.get(now, 3))
	if much == 0:
		var next := Seasons.next_month(months, m)
		return {"text": fmt("status_month", month(next)) if next > 0 else "", "soft": false}
	if moves == 0:
		var best := "day"
		for p in ["day", "dawn", "evening", "night"]:
			if int(active.get(p, 0)) > int(active.get(best, 0)):
				best = p
		return {"text": fmt("status_phase", phase(best) if ko() else phase(best).to_lower()), "soft": false}
	var near := Here.many(sp, m, place)
	if near == 0 or (much > RARE and near <= RARE):
		return {"text": pick(TRY[sp["months_at"].keys().filter(func(p: String) -> bool: return Here.many(sp, m, p) == much)[0]]), "soft": false}
	if Seasons.leaving_soon(months, m):
		return {"text": get_text("status_last"), "soft": false}
	if much <= RARE or moves <= 1:
		return {"text": get_text("status_rare"), "soft": true}
	var act: Dictionary = sp.get("act_info", {}).get("special", {})
	if not act.is_empty() and SpeciesDB.does_at(act.merged({"phases": []}, true), now, m) and not SpeciesDB.does_at(act, now, m):
		return {"text": get_text("status_rest"), "soft": true}
	return {"text": get_text("status_now"), "soft": false}


## 못 찾았을 때의 단서.
static func hint(sp: Dictionary) -> String:
	return String(sp.get("hint", {}).get(current(), ""))


## 구별 포인트. 철마다 모습이 다른 새는 그 모습에만 쓰는 글이 있으면 그것이다: 여름 깃의 청둥오리에는 초록 머리가 없다.
## month: 그달의 모습 (찍은 사진). 안 주면 지금 입은 모습이다.
static func mark(sp: Dictionary, month := 0) -> String:
	var look := SpeciesDB.look_of(sp, month) if month > 0 else String(sp.get("look", ""))
	return String(sp.get("looks", {}).get(look, {}).get("mark", sp.get("mark", {})).get(current(), ""))


## 도감 쪽 둘째 줄: 한국어는 '영명 · 학명', 영어는 '국명 · 학명'.
static func names_line(sp: Dictionary) -> String:
	return "%s · %s" % [sp["en"] if ko() else sp["ko"], sp["sci"]]


## 도감 글(종마다 sp["text"][언어]): length, status, note(상태의 괄호 설명), desc.
static func dex(sp: Dictionary) -> Dictionary:
	var all: Dictionary = sp.get("text", {})
	return all.get(current(), all.get("ko", {}))
