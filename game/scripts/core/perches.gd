class_name Perches
extends RefCounted
## 배경 한 벌의 횃대(새가 앉는 자리). 형식은 assets/habitats/<서식지>/<벌>/perches.json 참고.
## seasons를 적은 횃대는 그 계절(Seasons.ORDER)에만 있다: 봄에 물을 댄 논은 얕은 물이고, 거둔 뒤에는 논바닥이다. 적지 않으면 늘 있다.

const KINDS := ["branch", "lamp", "bench", "reed", "wire", "pole", "roof", "water", "shallow", "ground", "grass", "paddy", "mud", "trunk", "post", "bush", "rock", "log", "breakwater", "sand"]
const FIRST_IN := {"bush": "mountain_forest", "rock": "mountain_forest", "log": "mountain_forest",   # 이 장소가 생기면서 들어온 횃대. 그곳에 갈 수 있어야 도감의 '앉는 곳'과 빙고 칸에 나온다
		"wire": "farmland", "pole": "farmland", "paddy": "farmland", "mud": "tidal_flat", "breakwater": "sea", "sand": "sea"}
const LAND := ["ground", "grass", "paddy", "mud", "sand"]   # 땅에 내려앉는 자리: 빙고의 '땅에 내려온 새'이고, 여기와 얕은 물에서 새가 걷거나 뛴다
const PAVED := ["road", "path"]   # 포장된 땅 자리(id): 하천 공원의 자전거길과 산책로, 논밭의 농로. 산과 숲의 땅은 흙과 낙엽이다
const LEDGE := {"rock": 4.0, "breakwater": 3.0, "bench": 5.0, "log": 6.0, "lamp": 4.0, "post": 3.0, "pole": 3.0}   # 끝이 허공인 횃대: 발을 딛는 끝에서 이만큼(배경 칸) 밖까지는 바닥이 있다

var items: Array[Dictionary] = []


func load_file(path: String) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for p: Dictionary in data["perches"]:
		items.append(p)


## 이 새가 그 계절에 앉을 수 있는 횃대들.
func for_species(sp: Dictionary, width_cells: float, season: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in items:
		if p["kind"] in sp["perches"] and width_cells <= float(p["max_w"]) and in_season(p, season):
			out.append(p)
	return out


## 이 횃대가 그 계절에 있는지.
static func in_season(p: Dictionary, season: String) -> bool:
	return season in p.get("seasons", [season])


## 그 종류의 횃대가 갈 수 있는 장소들(places)에 있는지.
static func open_in(kind: String, places: Array) -> bool:
	return FIRST_IN.get(kind, Places.HOME) in places


## 횃대 위의 한 점(발끝 자리)을 고른다. inset: 넓은 자리(땅과 물)는 왼쪽과 오른쪽 끝을 이만큼 줄이고 고른다.
static func point_on(p: Dictionary, rng: RandomNumberGenerator, inset := 0.0) -> Vector2:
	match p["shape"]:
		"point":
			return Vector2(p["a"][0], p["a"][1])
		"segment":
			var a := Vector2(p["a"][0], p["a"][1])
			var b := Vector2(p["b"][0], p["b"][1])
			return a.lerp(b, rng.randf())
		"area":
			var r: Array = p["rect"]
			var side := minf(inset, (r[2] - r[0]) * 0.5)
			return Vector2(rng.randf_range(r[0] + side, r[2] - side), rng.randf_range(r[1], r[3]))
	return Vector2.ZERO


## 횃대 전체를 감싸는 사각형 (월드 칸).
static func bounds(p: Dictionary) -> Rect2:
	match p["shape"]:
		"area":
			var r: Array = p["rect"]
			return Rect2(r[0], r[1], r[2] - r[0], r[3] - r[1])
		"segment":
			var a := Vector2(p["a"][0], p["a"][1])
			var b := Vector2(p["b"][0], p["b"][1])
			return Rect2(a, Vector2.ZERO).expand(b)
	return Rect2(Vector2(p["a"][0], p["a"][1]), Vector2.ZERO)


## 이 x(배경 칸)에 횃대의 바닥이 있는지. 땅과 물, 가지처럼 끝 너머로도 이어지는 횃대는 늘 있다.
static func holds(p: Dictionary, x: float) -> bool:
	if not p["kind"] in LEDGE:
		return true
	var r := bounds(p).grow_individual(LEDGE[p["kind"]], 0.0, LEDGE[p["kind"]], 0.0)
	return x >= r.position.x and x <= r.end.x


## at에서 횃대를 따라 dx칸 옮긴 점. 끝을 넘으면 at 그대로. 줄기(face가 있는 횃대)는 dx칸 위로 오른다(음수면 내려온다).
static func along(p: Dictionary, at: Vector2, dx: float, inset := 0.0) -> Vector2:
	match p.get("shape", ""):
		"segment":
			var a := Vector2(p["a"][0], p["a"][1])
			var b := Vector2(p["b"][0], p["b"][1])
			if p.has("face"):
				var y := at.y - dx
				return Vector2(at.x, y) if y >= minf(a.y, b.y) and y <= maxf(a.y, b.y) else at
			if absf(b.x - a.x) < 0.01:
				return at
			var x := at.x + dx
			if x < minf(a.x, b.x) or x > maxf(a.x, b.x):
				return at
			return Vector2(x, at.y + dx * (b.y - a.y) / (b.x - a.x))
		"area":
			var r: Array = p["rect"]
			var side := minf(inset, (r[2] - r[0]) * 0.5)
			var x := at.x + dx
			return Vector2(x, at.y) if x >= r[0] + side and x <= r[2] - side else at
	return at

