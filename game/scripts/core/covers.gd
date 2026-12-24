class_name Covers
extends RefCounted
## 야장(도감) 표지의 색. 빙고로 줄을 채우면 하나씩 열리고 도감의 '목표'에서 고른다(보상은 야장 꾸미기, 결정 기록 2026-11-28).
## 표지 그림(assets/bag/dogam.png, dogam_en.png)에서 표지 종이의 색만 바꾸고, 새 그림과 속지는 그대로 둔다.
## 상태가 없는 값과 함수만 둔다 (단위 시험 대상). 고른 색은 Collection.cover.

const PLAIN := "paper"
## 열리는 차례대로: [id, 지금까지 채운 빙고 줄]
const LIST := [[PLAIN, 0], ["moss", 3], ["sky", 8], ["rose", 15], ["straw", 25], ["night", 40]]
## 표지 그림의 칸 색 → 바꾼 색: 종이, 테두리 선, 작은 제목 (디자인 원본 '표지색.json')
const COLORS := {
	"paper": {},
	"moss": {"fcfbf5": "c9d6a4", "c3c4b9": "a3b478", "8da74d": "56752f"},
	"sky": {"fcfbf5": "bcd9e6", "c3c4b9": "8db7cb", "8da74d": "2f6f93"},
	"rose": {"fcfbf5": "efc9c6", "c3c4b9": "d9a09e", "8da74d": "a8485a"},
	"straw": {"fcfbf5": "f0d58c", "c3c4b9": "d2ae58", "8da74d": "8f6416"},
	"night": {"fcfbf5": "93a0c9", "c3c4b9": "c6d0ee", "8da74d": "fff3c4"},
}


static func has(id: String) -> bool:
	return COLORS.has(id)


static func need(id: String) -> int:
	for c: Array in LIST:
		if c[0] == id:
			return int(c[1])
	return 0


## 채운 줄이 before에서 after로 늘었을 때 새로 열린 표지들.
static func opened(before: int, after: int) -> Array[String]:
	var out: Array[String] = []
	for c: Array in LIST:
		if int(c[1]) > before and int(c[1]) <= after:
			out.append(String(c[0]))
	return out


## 표지 그림의 색을 그 표지로 바꾼다 (그 자리에서 고친다).
static func paint(img: Image, id: String) -> void:
	var swap := {}
	for from: String in COLORS.get(id, {}):
		swap[Color(from).to_rgba32()] = Color(COLORS[id][from])
	if swap.is_empty():
		return
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y).to_rgba32()
			if swap.has(c):
				img.set_pixel(x, y, swap[c])
