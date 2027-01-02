class_name Places
extends RefCounted
## 새를 만나는 장소들. 갈 곳은 '지금 오는 새' 목록에서 고른다(ui/here_list.gd). 어디를 골라도 새가 오는 간격과 마릿수는 같고 누가 오는지만 다르다.
## 이름은 Texts.PLACES, 장소마다의 달은 data/life.json의 months, 배경과 횃대는 assets/habitats/<장소>에 있다. 상태가 없는 함수만 둔다.
## 배경이 아직 없는 장소는 없는 것으로 친다(open): 고르는 단추도, 그곳에 처음 나오는 횃대(Perches.FIRST_IN)와 그 빙고 칸도 나오지 않는다.

const ORDER := ["urban_river_park", "mountain_forest", "farmland", "tidal_flat", "sea"]   # 고르는 단추의 차례
const HOME := "urban_river_park"                         # 처음 켰을 때 있는 곳
const TIPS := {"mountain_forest": "places", "farmland": "farmland", "tidal_flat": "tidal_flat", "sea": "sea"}   # 그곳에도 갈 수 있다는 첫 안내(Texts의 tip_). 이 차례로, 켤 때마다 하나씩 알린다


static var _open := []


static func dir(place: String) -> String:
	return "res://assets/habitats/" + place


## 갈 수 있는 장소들, ORDER 차례로.
static func open() -> Array:
	if _open.is_empty():
		_open = ORDER.filter(func(p: String) -> bool: return FileAccess.file_exists(dir(p) + "/palettes.json"))
	return _open
