class_name Credits
extends RefCounted
## '출처와 라이선스'의 글: 앱에 든 글꼴, 소리, 수채 도판, 엔진과 그 라이선스 전문. 화면은 ui/settings_ui.gd가 그린다.
## 갈무리(OFL)와 Godot(MIT), Godot에 든 오픈소스는 라이선스 글을 앱과 함께 줘야 한다. 엔진 것은 엔진이 가진 자료를 그대로 쓴다.

const FONT_LICENSE := "res://assets/fonts/Galmuri-OFL.txt"
const FONT_VERSION := "2.40.3"
const ADS := "res://assets/licenses/ads_android.json"   # 광고 SDK에 든 오픈소스 (tools/ads_notices.py가 만든다). 광고를 넣지 않은 판에는 이 파일이 없다 (tools/build_aab.sh)
## 소리 소재(CC0 1.0 이나 퍼블릭 도메인): 이름, 만든이. assets/audio/README.md '출처와 라이선스'와 같다. 빠진 것은 tests/test_prefs.gd가 잡는다.
const SOUNDS := [
	["VCSL", "Versilian Studios"], ["VSCO 2 CE", "Versilian Studios"], ["50 RPG sound effects", "Kenney"],
	["202 More Sound Effects", "OwlishMedia"], ["100 CC0 SFX", "rubberduck"], ["40 CC0 water / splash / slime SFX", "rubberduck"],
	["42 Snow and Gravel Footsteps", "Corsica_S"], ["Bicycle Sounds", "AntumDeluge"], ["Sea and river wave sounds", "RandomMind"],
	["HyalessaFuscata KR", "kim.min.su"], ["20 Rustles of dry leaves", "qubodup"], ["100 CC0 metal and wood SFX", "rubberduck"],
	["Different steps on wood, stone, leaves, gravel and mud", "TinyWorlds"],
	["Waves", "Dsw4"], ["Water over rocks as tide recedes", "earthcalling"],
]
const CHUNK := 1200         # 글 한 덩이의 글자 수: 화면은 보이는 자리 가까이까지만 한 덩이씩 만든다
const LONG_LINE := 35       # 이보다 긴 줄은 문장 가운데서 끊긴 것으로 보고 다음 줄과 잇는다


## 차례대로 [모양, 글]. 모양: head(제목), body(본문), title(라이선스 이름), fine(라이선스 글).
static func sections() -> Array:
	var out := []
	out.append(["head", Texts.get_text("credit_font")])
	out.append(["body", "%s %s\n© 2019–2025 Lee Minseo\nSIL Open Font License 1.1" % [Texts.get_text("credit_font_name"), FONT_VERSION]])
	out.append(["head", Texts.get_text("credit_sound")])
	out.append(["body", Texts.get_text("credit_sound_note")])
	out.append(["body", "\n".join(SOUNDS.map(func(s: Array) -> String: return "%s · %s" % s))])
	out.append(["head", Texts.get_text("credit_plate")])
	out.append(["body", String(Texts.get_text("plate_credit")).get_slice(": ", 1)])
	out.append(["head", Texts.get_text("credit_engine")])
	out.append(["body", "Godot Engine %s\n© Godot Engine contributors, Juan Linietsky, Ariel Manzur\nMIT" % Engine.get_version_info()["string"].get_slice("-", 0)])
	var ads := FileAccess.file_exists(ADS)
	if ads:
		out.append(["head", Texts.get_text("ad_band")])
		out.append(["body", "Google Mobile Ads SDK\n© Google LLC\n\nGodot AdMob Plugin\n© 2020–present Poing Studios\nMIT"])
	out.append(["head", Texts.get_text("credit_full")])
	_add(out, Texts.get_text("credit_font_name"), FileAccess.get_file_as_string(FONT_LICENSE))
	_add(out, "Godot Engine", Engine.get_license_text())
	out.append(["title", Texts.get_text("credit_parts")])
	_add_paragraphs(out, parts())
	var texts := Engine.get_license_info()
	for name: String in texts:
		_add(out, "Expat (MIT)" if name == "Expat" else name, texts[name])
	if ads:
		var notices: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ADS))
		out.append(["title", Texts.get_text("credit_ads")])
		_add_paragraphs(out, PackedStringArray(notices["libraries"]))
		for t: Array in notices["texts"]:
			out.append(["title", t[0]])
			_add_paragraphs(out, PackedStringArray(t[1]))
	return out


## Godot에 든 오픈소스마다 한 문단: 이름, 저작권자들, 라이선스 이름. 엔진 자신은 위에 따로 있다.
static func parts() -> PackedStringArray:
	var out := PackedStringArray()
	for c: Dictionary in Engine.get_copyright_info():
		if c["name"] == "Godot Engine":
			continue
		var lines := PackedStringArray([c["name"]])
		var licenses := PackedStringArray()
		for p: Dictionary in c["parts"]:
			for who: String in p["copyright"]:
				if not "© " + who in lines:
					lines.append("© " + who)
			if not p["license"] in licenses:
				licenses.append(p["license"])
		lines.append(", ".join(licenses))
		out.append("\n".join(lines))
	out.append("Kotlin\n© JetBrains s.r.o. and Kotlin Programming Language contributors\nApache-2.0")   # 안드로이드용 엔진에 들어 있는데 엔진의 목록에는 없다
	return out


static func _add(out: Array, title: String, text: String) -> void:
	out.append(["title", title])
	_add_paragraphs(out, flow(text))


## 문단들을 CHUNK 글자쯤씩 묶어 넣는다.
static func _add_paragraphs(out: Array, paragraphs: PackedStringArray) -> void:
	var cur := ""
	for p in paragraphs:
		if cur != "" and cur.length() + p.length() > CHUNK:
			out.append(["fine", cur])
			cur = ""
		cur += p if cur == "" else "\n\n" + p
	if cur != "":
		out.append(["fine", cur])


## 80자쯤에서 줄을 끊어 둔 글을 문단으로 잇는다. 화면 폭에 맞춰 줄을 다시 나누기 위해서다.
## 띄어쓰기와 줄바꿈만 바뀌고, 줄 긋기(---, ===)만 뺀다. 짧은 줄(제목)과 항목(1., -, o), 저작권 줄은 줄을 바꾼 채로 둔다.
static func flow(text: String) -> PackedStringArray:
	var item := RegEx.create_from_string("^([o*•-] |\\(?[0-9a-zA-Z]{1,3}[.)] |Copyright (\\(c\\)|©|[0-9]))")
	var rule := RegEx.create_from_string("^[-=]{4,}$")
	var out := PackedStringArray()
	var cur := ""
	var before := 0   # 앞줄의 글자 수
	for raw in text.split("\n"):
		var line := " ".join(raw.replace("\t", " ").split(" ", false))
		if line == "" or rule.search(line):
			if cur != "":
				out.append(cur)
			cur = ""
			continue
		if cur == "":
			cur = line
		else:
			cur += (" " if before >= LONG_LINE and not item.search(line) else "\n") + line
		before = line.length()
	if cur != "":
		out.append(cur)
	return out
