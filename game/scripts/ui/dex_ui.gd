extends CanvasLayer
## 도감: 종 격자, 목표(탐조 빙고와 야장 스티커), 관찰 일지, 종마다 도감 쪽 (디자인 원본 1104 쌍안경·도장 '도감_쪽', 칸 그림 PixelArt·DexPages·DiaryPages).
## 격자: 위 띠(돌아가기 '‹ 가방', 제목, 찾은 수·받은 별), 그 아래 '새 | 목표 | 일지' 탭. 칸마다 새 그림·이름·작은 도장('관찰'·'사진',
##   없는 것은 옅게)과 받은 별. 못 찾은 칸은 실루엣과 '???', 언제 볼 수 있는지이고 누르면 단서 쪽이 열린다.
##   열 수는 화면 폭에 따라 짝수(폴더블 접는 선에서 깔끔하게 나뉘게).
## 도감 쪽: 그림판(새), 국명, 영명·학명, 몸길이·상태, 설명(`05_도감 글.md`), 큰 도장 두 칸과 날짜·횟수, '한 쪽 완성'.
##   그동안 새로 받은 도장은 쪽을 펼친 뒤 0.35초·0.55초에 찍힌다(찍힘 0.10초, 도장 칸 2 → 1.5 → 1배).
##   그림판을 누르면 수채 도판('Aves (Korea) 조류 도감', 결정 기록 2026-11-06·07)이 그 자리에 붙고, 다시 누르거나 뒤로
##   가면 떨어진다. 쪽과 함께 넘어가서 설명을 읽으며 볼 수 있다(디자인 원본 1224).
## 사진 쪽('설명 | 사진' 탭): 앉은·나는·흔한 행동·대표 행동 네 칸에 내가 찍은 사진과 별이 남는다. 누르면 크게 보고 그 행동의 설명을 읽는다.
## 광고(광고를 넣은 판에서만, core/ads.gd): 도감을 펼칠 때 배너가 와 있으면 맨 아래에 띠(AdBand)를 두고, 도감은 그 위까지만 쓴다(floor_y).
##   못 찾은 새의 단서 쪽에서 단추로 광고를 끝까지 보면 그림자가 그 새의 색으로 드러난다(Unveil). 이름은 새를 찾아야 나온다.
## 그림은 UI 칸(main.ui_cell(), 폰 4화소)으로 그리고 정수배로 키운다. 새 그림과 사진만 칸 경계 섞기 재질로 그린다.

const GAP := DexPages.CARD_GAP   # 격자 칸 사이 (칸)
const CARD_LINE := 76            # 격자 칸: 발끝 줄 (칸 위끝에서)
const STAMP_AT := [0.35, 0.55]   # 도감 쪽: 새 도장이 닿는 때
const STAMP_SEC := 0.10
const SHOW_SEC := 0.25           # 새 도장 자리가 화면 아래에 있으면 찍기 전에 이 시간 동안 내려가 보여 준다
const PLATE_DROP := 6            # 수채 도판은 이만큼(칸) 위에서 내려와 붙는다
const PLATE_DROP_SEC := 0.20
const PLATE_IN_SEC := 0.12       # 붙을 때와 뗄 때 알파
const PLATE_OUT_SEC := 0.25
const TABS := ["birds", "goals", "diary"]
const TABS_Y := 41               # 격자의 탭 (칸)
const LIST_Y := 66               # 격자와 목표, 일지가 시작하는 줄 (칸)
const WARM_LOOK := 8             # 가방이 열려 있는 동안 한 프레임에 이만큼의 칸만 다시 그릴 것인지 본다
const FLIP_DP := 40.0             # 쪽을 이만큼 넘게 옆으로 밀면 앞뒤 새의 쪽으로 넘어간다
const FLIP_FAST := 300.0         # 그보다 짧아도 1초에 이만큼(dp)보다 빠르게 밀고 놓으면 넘어간다
const FLIP_END := 0.3            # 더 넘길 쪽이 없으면 손가락의 이만큼만 따라온다
const FLIP_SEC := 0.18
const FLIP_STEP := 0.02          # 한 장면에 이만큼만 나아간다 (초): 새 쪽을 그리느라 늦은 장면에서 들어오는 움직임을 건너뛰지 않는다
const FLIP_CELLS := 22.0         # 새 쪽이 들어오기 시작하는 자리 (칸)
const SURE_SEC := 2.5            # '다음 판으로'를 누른 뒤 한 번 더 누르기를 기다리는 시간
const VIEW_SEC := 0.16           # 사진을 크게 볼 때 떠오르는 시간
const VIEW_DIM := 0.55           # 그때 뒤를 어둡게 하는 정도
const VIEW_BUTTON_H := 34        # 저장·보내기 단추 (칸)
const VIEW_FAIL_SEC := 2.5       # 못 했다는 말을 단추에 적어 두는 시간
const AD_REST := 1.0             # 크게 본 사진을 닫고 이만큼 지나야 광고가 다시 보인다: 닫으려고 이어 누른 손가락이 광고에 닿지 않게
const AD_WAIT := 3.0             # 광고 단추를 눌렀는데 아직 받는 중이면 이만큼 기다려 본다

var main: Node
var db: SpeciesDB
var collection: Collection
var sharp_mat: ShaderMaterial
var shadow_mat: ShaderMaterial   # 못 찾은 새: 같은 셰이더로 모양만 한 색
var u := 4
var top := 0                     # 노치와 카메라 구멍을 피해 내리는 칸
var low := 0                     # 홈 막대를 피해 비우는 칸
var floor_y := 0.0               # 도감이 쓰는 자리의 아래끝 (화소): 화면 끝이나 광고 띠의 위끝
var root: Control
var band: TextureRect
var band_back := Rect2()         # 격자 위 띠의 돌아가기 자리 (화면 화소)
var scroll: TouchScroll
var list: MarginContainer        # 격자와 목표, 일지를 담는다. 맨 아래에 홈 막대 자리를 비운다
var grid: FoldGrid
var notch: ColorRect             # 노치 자리: 위 띠와 같은 색이고, 쪽을 내려 읽어도 그대로다
var page_scroll: TouchScroll
var page_box: Control
var page_paper: ColorRect        # 쪽 그림 아래에 까는 종이: 홈 막대 자리에 격자가 비치지 않게
var page_pic: TextureRect
var page := {}                   # PixelArt.dex_page 결과
var page_sp := {}
var page_t := -1.0               # 쪽을 펼친 뒤 지난 시간 (도장 찍는 움직임)
var pending: Array[String] = []  # 이번에 찍는 도장
var fly := {}                    # 도장 종류 → TextureRect
var plate: Control               # 수채 도판. 쪽 그림 위에 있어서 쪽을 넘기면 같이 움직인다
var plate_pic: TextureRect
var plate_card: TextureRect      # 도판 자리만 뚫린 종이 (도판 위, PixelArt.plate_card)
var plate_side: ColorRect        # 종이보다 넓은 그림판(태블릿)에서 종이 옆으로 남는 '수채 도판' 이름표의 끝을 덮는다
var plate_on := false            # 붙어 있다 (떼면 바로 false이고, 그림은 잠깐 남아 사라진다)
var plate_t := 0.0               # 붙이고 지난 시간
var plate_at := Vector2.ZERO     # 붙은 자리 (쪽 안, 화소)
var press_at := Vector2.ZERO
var tab := "birds"               # 격자의 탭 (TABS)
var tabs: TextureRect
var tabs_room: Control           # 탭을 누르는 자리: 보이는 탭보다 위아래로 넓다
var tab_rects: Array[Rect2i] = []
var goals_pic: TextureRect
var goals := {}                  # DexPages.goals_page 결과
var boards: Array[Dictionary] = []    # 지나간 빙고판들 (Collection.past_boards). 목표를 펼 때 읽는다
var board_at := 0                # 보고 있는 판: boards의 번호, 끝을 하나 넘으면 지금 하는 판
var board_hint := false          # 처음으로 다음 판에 왔다: 지난 판을 다시 보는 법을 판 위에 적는다
var marks: Array[TextureRect] = []    # 빙고 칸마다 그 칸을 채운 사진.
var mark_tex := {}               # 그 사진들: [판, 칸, 한 변(화소)] → Texture2D, 남은 사진이 없으면 null. 도감을 닫으면 비운다
var diary_box: Control           # 일지: 한 달의 머리와 그달의 날들
var diary_head: TextureRect
var diary := {}                  # DiaryPages.head 결과
var months: Array = []           # 적은 것이 있는 달들 (DiaryPages.months). 일지를 펼 때 읽는다
var month_at := 0                # 보고 있는 달: months의 번호
var days: Array = []             # 그달의 날들을 놓은 자리 (DiaryPages.lay)
var day_pics: Array[TextureRect] = []
var undrawn: Array[int] = []     # 아직 안 그린 날: days의 번호 (_draw_next_day)
var sure_left := 0.0             # '다음 판으로'를 한 번 눌렀다: 이 안에 한 번 더 누르면 바뀐다
var page_kind := "text"          # 쪽의 탭: text(설명), photos(사진), clue(못 찾은 새)
var page_pick := "text"          # 마지막에 고른 탭. 새 도장을 찍은 쪽이나 못 찾은 새를 지나도 다음 쪽은 이 탭으로 펼친다
var page_under: Control          # 쪽을 옆으로 넘기는 동안 뒤에 깔리는 빈 종이 (격자가 비치지 않게)
var flip_t := 1.0                # 쪽이 제자리로 미끄러지기 시작한 뒤 지난 정도 (0 → 1)
var flip_x := 0.0                # 그때의 자리 (화소)와 알파
var flip_a := 0.0
var pulled := false              # 쪽을 옆으로 끄는 중이다
var home := "dex"                # 쪽을 닫으면 돌아가는 데: dex(격자), park(공원에서 인화지를 눌러 바로 펼쳤다), bag(가방 위의 목록에서 새를 눌렀다)
var page_band: TextureRect       # 쪽의 위 띠(쪽 그림의 윗부분). 쪽을 내려 읽거나 옆으로 넘겨도 그 자리에 있다
var spine: TextureRect           # 두 쪽으로 펼친 화면의 가운데 접힌 자리: 격자와 목표와 일지, 쪽
var page_spine: TextureRect
var more: MoreMark               # 아래에 더 있다는 표시: 격자와 목표와 일지, 쪽
var page_more: MoreMark
var sunk: TextureRect            # 지금 누르고 있는 것이 한 칸 내려앉은 모양
var sunk_photo: TextureRect      # 같이 내려앉은 사진
var show_to := 0.0               # 새 도장 자리가 화면 아래에 있을 때 찍기 전에 내려갈 자리 (화소)
var page_tabs: TextureRect
var page_tab_rects: Array[Rect2i] = []
var photos := {}                 # 칸 → TextureRect (찍은 사진)
var viewer: Control              # 사진 크게 보기
var view_paper: ColorRect        # 그때 쪽의 내용을 덮는 빈 종이: 뒤의 글이 단추 둘레에서 잘려 보이지 않는다. 위 띠는 남겨서 어디로 돌아가는지 보인다
var view_dim: ColorRect
var view_pic: TextureRect
var view_photo: TextureRect
var view_on := false
var view_n := 0                  # 크게 보는 사진이 바뀌거나 닫힐 때마다 는다. 엽서를 만드는 사이에 그랬는지 안다
var view_slot := ""              # 크게 보고 있는 칸
var view_note := ""              # 크게 본 종이의 맨 아랫줄 (Texts 이름): 별이 같거나 적어서 도감 사진은 그대로다, 바꿨다
var view_saved := false          # 크게 본 사진을 엽서로 남겼는지
var view_busy := false           # 엽서를 만드는 중이다: 저장과 보내기를 누를 수 없다
var view_failed := ""            # 방금 못 한 것 (save_failed, save_denied, send_failed). 잠깐 단추에 적었다가 걷는다
var view_fail_left := 0.0
var just := {}                   # 방금 찍었는데 칸에 안 남은 사진 {"slot", "rec", "photo"}: 크게 본 화면을 닫을 때까지만 들고 있는다
var card_tex := {}               # 격자 칸 그림: 종 → [_card_key, Texture2D]
var card_fit := []               # 잰 칸 크기: [무엇으로 쟀는지, 크기] (_card_size)
var warm_i := 0                  # 다음에 볼 칸 (warm)
var biggest := Vector2.ZERO      # 가장 큰 새의 폭과 높이 (새 그림의 칸, _card_scale)
var bare := {}                   # 아직 글과 도장을 안 그린 칸: 칸 → 종 (_dress_next)
var plate_of := ""               # 지금 쪽의 수채 도판 파일
var plate_tex: Texture2D = null  # 다 읽은 그 도판
var plate_asked: Array[String] = []   # 다른 스레드에서 읽고 있는 도판들
var view_bar_y := 0.0            # 단추 줄의 위끝 (화면 화소)
var view_swap: TextureButton     # '이 사진으로 바꾸기': 방금 찍은 사진의 별이 도감 사진과 같을 때 종이 안에 있다
var view_save: TextureButton     # '사진첩에 저장' (엽서 한 장으로, Share)
var view_send: TextureButton     # '보내기'
var ad_band: AdBand              # 맨 아래의 광고 띠
var ad_on := false               # 도감을 펼칠 때 배너가 와 있었다. 보는 중에 와도 다음에 펼칠 때부터 보여서 쪽이 밀리지 않는다
var ad_rest := 0.0               # 배너를 숨겨 두는 남은 시간
var watching := ""               # 보상형 광고를 보고 있는 새
var watch_left := 0.0            # 받는 중인 광고를 기다리는 남은 시간
var watch_failed := false        # 이 단서 쪽에서 광고를 못 띄웠다. 쪽을 벗어나면 다시 해 볼 수 있다
var watch_look := ""             # 단서 쪽에 그려 둔 것 (DexPages.clue_page의 watch)
var unveil: Unveil               # 그림자가 색으로 드러나는 중이다


func setup(main_node: Node, species_db: SpeciesDB, coll: Collection, mat: ShaderMaterial) -> void:
	main = main_node
	db = species_db
	collection = coll
	sharp_mat = mat
	shadow_mat = mat.duplicate()
	shadow_mat.set_shader_parameter("silhouette", 1.0)
	shadow_mat.set_shader_parameter("silhouette_color", PixelArt.COL["crease"])
	layer = 20

	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var bg := ColorRect.new()
	bg.color = PixelArt.COL["paper"]
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)

	scroll = TouchScroll.new()
	root.add_child(scroll)
	list = MarginContainer.new()
	scroll.add_child(list)
	grid = FoldGrid.new()
	list.add_child(grid)
	goals_pic = _rect(list)
	goals_pic.mouse_filter = Control.MOUSE_FILTER_PASS
	goals_pic.gui_input.connect(_on_goals_input)
	goals_pic.visible = false
	for i in 9:
		marks.append(_rect(goals_pic))
		marks[i].texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		marks[i].material = sharp_mat
	diary_box = Control.new()
	diary_box.mouse_filter = Control.MOUSE_FILTER_PASS
	diary_box.gui_input.connect(_on_diary_input)
	list.add_child(diary_box)
	diary_head = _rect(diary_box)
	spine = _add_spine()
	tabs_room = Control.new()
	tabs_room.gui_input.connect(_on_tabs_input)
	root.add_child(tabs_room)
	tabs = _rect(tabs_room)
	band = _rect(root)
	band.mouse_filter = Control.MOUSE_FILTER_STOP
	band.gui_input.connect(_on_band_input)
	more = MoreMark.new(scroll)
	root.add_child(more)

	page_under = Control.new()
	page_under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page_under.visible = false
	root.add_child(page_under)
	for c: String in ["paper", "paper_lo", "crease"]:   # 종이, 위 띠, 띠 아래 선
		var r := ColorRect.new()
		r.color = PixelArt.COL[c]
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page_under.add_child(r)

	page_scroll = TouchScroll.new()
	page_scroll.visible = false
	root.add_child(page_scroll)
	page_box = Control.new()
	page_box.mouse_filter = Control.MOUSE_FILTER_PASS
	page_scroll.add_child(page_box)
	page_paper = ColorRect.new()
	page_paper.color = PixelArt.COL["paper"]
	page_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page_box.add_child(page_paper)
	page_pic = _rect(page_box)
	page_pic.mouse_filter = Control.MOUSE_FILTER_PASS
	page_pic.gui_input.connect(_on_page_input)
	for kind in ["seen", "photo"]:
		fly[kind] = _rect(page_box)
	for slot: String in Shot.SLOTS:
		photos[slot] = _rect(page_box)
		photos[slot].texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		photos[slot].material = sharp_mat

	plate = Control.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE   # 누르기와 넘기기는 아래의 쪽 그림이 받는다
	page_box.add_child(plate)
	plate_side = ColorRect.new()
	plate_side.color = PixelArt.COL["paper_lo"]
	plate_side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(plate_side)
	plate_pic = _rect(plate)
	plate_pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	plate_card = _rect(plate)

	page_spine = _add_spine()
	page_more = MoreMark.new(page_scroll)
	root.add_child(page_more)
	page_band = _rect(root)
	page_band.mouse_filter = Control.MOUSE_FILTER_STOP
	page_band.gui_input.connect(_on_page_input)
	page_band.visible = false
	page_tabs = _rect(page_band)

	notch = ColorRect.new()
	notch.color = PixelArt.COL["paper_lo"]
	notch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(notch)

	ad_band = AdBand.new()
	root.add_child(ad_band)
	main.ads.reward_earned.connect(_on_ad_earned)
	main.ads.reward_closed.connect(_on_ad_closed)
	main.ads.reward_failed.connect(_on_ad_failed)

	viewer = Control.new()
	viewer.mouse_filter = Control.MOUSE_FILTER_STOP
	viewer.gui_input.connect(_on_view_input)
	root.add_child(viewer)
	view_paper = ColorRect.new()
	view_paper.color = PixelArt.COL["paper"]
	view_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewer.add_child(view_paper)
	view_dim = ColorRect.new()
	view_dim.color = Color(PixelArt.COL["dark"], VIEW_DIM)
	view_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	view_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewer.add_child(view_dim)
	view_photo = _rect(viewer)
	view_photo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	view_photo.material = sharp_mat
	view_pic = _rect(viewer)
	view_swap = _text_button(swap_photo)
	view_save = _text_button(save_postcard)
	view_send = _text_button(send_postcard)
	_clear_plate()
	visible = false


func _rect(parent: Node) -> TextureRect:
	var t := TextureRect.new()
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	parent.add_child(t)
	return t


func _add_spine() -> TextureRect:
	var t := _rect(root)
	var img := Image.create_empty(7, 1, false, Image.FORMAT_RGBA8)
	for x in 7:
		img.set_pixel(x, 0, PixelArt.COL[["paper_lo", "paper_lo", "rule", "crease", "rule", "paper_lo", "paper_lo"][x]])
	t.texture = PixelArt.texture(img)
	return t


## 접힌 자리를 화면 가운데에, y칸(위 띠 아래)부터 맨 아래까지 놓는다. 한 쪽만 보이는 화면에는 없다.
func _lay_spine(t: TextureRect, y: int) -> void:
	var W := _cells().x
	t.visible = PixelArt.half(W) > 0
	t.position = Vector2(W / 2 - 3, y) * u
	t.size = Vector2(7 * u, floor_y - t.position.y)


func _text_button(pressed: Callable) -> TextureButton:
	var b := TextureButton.new()
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_SCALE
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.pressed.connect(pressed)
	viewer.add_child(b)
	return b


## 글이 든 단추 그림을 입힌다. on이 아니면 누를 수 없고 옅은 글자다.
func _label_button(b: TextureButton, s: String, on := true) -> void:
	var t := FieldArt.text_image("g9", s, PixelArt.COL["ink"] if on else PixelArt.COL["ink_soft"])
	var W := maxi(56, t.get_width() + 20)
	b.texture_normal = PixelArt.texture(FieldArt.button(t, W, VIEW_BUTTON_H))
	b.texture_pressed = PixelArt.texture(FieldArt.button(t, W, VIEW_BUTTON_H, true))
	b.texture_disabled = PixelArt.texture(FieldArt.button(t, W, VIEW_BUTTON_H, false, true))
	b.disabled = not on
	b.size = Vector2(W, VIEW_BUTTON_H) * u


func _show(t: TextureRect, img: Image) -> void:
	t.texture = PixelArt.texture(img)
	t.custom_minimum_size = Vector2(img.get_size()) * u   # 크기보다 먼저 바꾼다. 앞 그림이 더 컸으면 그만큼 늘어난 채 남는다
	t.size = t.custom_minimum_size
	t.set_meta("img", img)


## 누르고 있는 동안 pic의 r 자리를 한 칸 내려앉은 모양으로 덮는다. 끌기 시작하거나 떼면 _lift로 걷는다.
func _sink(pic: TextureRect, r: Rect2i, photo: TextureRect = null) -> void:
	_lift()
	sunk = _rect(pic)
	pic.move_child(sunk, 0)   # 그 위에 얹은 사진은 가리지 않는다
	_show(sunk, PixelArt.pressed(pic.get_meta("img"), r))
	sunk.position = Vector2(r.position) * u
	sunk_photo = photo
	if photo != null:
		photo.position.y += u


func _lift() -> void:
	if is_instance_valid(sunk):
		sunk.free()
	if sunk_photo != null:
		sunk_photo.position.y -= u
		sunk_photo = null


## 누른 자리에서 벗어났는지: 벗어나면 누른 것이 아니라 끄는 것이다.
func _slipped(ev: InputEvent) -> bool:
	return ev.global_position.distance_to(press_at) > UiStyle.dp(UiStyle.SLIP_DP, App.density())


func is_open() -> bool:
	return visible


## 도감 쪽이 열려 있는지 (자체 시험·화면 캡처용).
func page_open() -> bool:
	return visible and page_scroll.visible


func plate_open() -> bool:
	return page_open() and plate_on


func view_open() -> bool:
	return page_open() and view_on


func open() -> void:
	main.sound.play("sfx_dex_open")
	visible = true
	home = "dex"
	_hide_page()
	tab = "birds"
	sure_left = 0.0
	scroll.scroll_vertical = 0
	_clear_plate()
	ad_on = main.ads.has_banner(main.view_px)
	_want_watch()
	refresh()


## 공원에서 방금 나온 인화지를 눌렀다: 그 새의 사진 쪽을 펼치고 방금 찍은 사진을 크게 띄운다. 칸에 남지 않은 사진이어도 그렇다.
## shot: {"sp" 종, "slot" 모습 칸, "kept" 칸에 남았는지, "rec" 기록, "photo" 그림} (main._record)
func open_photo(shot: Dictionary) -> void:
	visible = true
	home = "park"   # 이 쪽에는 광고 띠를 두지 않는다. 띠가 뜰 자리가 방금 누르던 셔터와 겹친다
	page_kind = "photos"
	page_scroll.scroll_vertical = 0
	_clear_plate()
	_clear_view()
	_render_page(shot["sp"], false)
	if not shot["kept"]:
		just = shot
	show_view(shot["slot"])


## 가방 위의 '지금 오는 새'에서 새를 눌렀다: 그 새의 쪽(못 찾은 새는 단서 쪽)을 바로 펼친다.
func open_bird(sp: Dictionary) -> void:
	main.sound.play("sfx_dex_open")
	visible = true
	home = "bag"
	ad_on = main.ads.has_banner(main.view_px)
	show_detail(sp)


func close() -> void:
	main.sound.play("sfx_dex_close")
	main.bag.refresh_news()
	visible = false
	mark_tex.clear()
	_clear_days()
	_hide_page()
	_clear_plate()
	_clear_view()
	page_t = -1.0


func _hide_page() -> void:
	_lift()
	_forget_watch()
	page_scroll.visible = false
	page_band.visible = false
	page_spine.visible = false


## 뒤로 가기: 크게 본 사진 → 수채 도판 → 도감 쪽 → 격자 차례로 닫는다(인화지나 가방 위의 목록으로 연 쪽은 바로 거기로). 닫은 것이 있으면 true.
func back() -> bool:
	if view_open():
		hide_view()
		return true
	if plate_open():
		hide_plate()
		return true
	if page_scroll.visible:
		close_page()
		return true
	if visible:
		close()
		return true
	return false


func on_resized() -> void:
	if not visible:
		return
	refresh()
	if page_scroll.visible and not page_sp.is_empty():
		_render_page(page_sp, false)
		if plate.visible:
			_lay_plate()
		if view_on:   # 화면을 돌려도 크게 본 사진은 그대로다
			show_view(view_slot, false)
		else:
			_clear_view()


## 칸 크기와, 노치와 홈 막대를 피할 칸을 지금 화면에 맞춘다.
func _measure() -> void:
	u = main.ui_cell()
	var ins := UiStyle.insets()
	top = ceili(ins.y / u)
	low = ceili(ins.w / u)
	floor_y = main.view_px.y
	ad_on = ad_on and main.ads.has_banner(main.view_px)
	ad_band.visible = ad_on and home != "park"
	if ad_band.visible:   # 도감은 띠 위까지만 쓴다. 홈 막대 자리는 띠가 맡는다
		var px: Vector2 = main.ads.banner_px
		var at := Vector2((main.view_px.x - px.x) * 0.5, AdBand.ad_top(main.view_px, px.y, ins.w, App.density()))
		floor_y = AdBand.strip_top(main.ads.place_banner(at).y, u)
		ad_band.lay(main.view_px, u, floor_y)
		low = 0
	root.position = Vector2.ZERO
	root.size = main.view_px
	notch.size = Vector2(main.view_px.x, top * u)


## 도감이 쓰는 칸 수: 노치와 홈 막대, 광고 띠 자리는 뺀다.
func _cells() -> Vector2i:
	return Vector2i(int(main.view_px.x) / u, ceili(floor_y / u) - top - low)


# ---- 격자 ----

func refresh() -> void:
	_measure()
	var vs: Vector2 = main.view_px
	var cells := _cells()
	# 위 띠
	var W := cells.x
	var ps := PixelArt.pages(W)
	var M := ps[0].x
	var head := DexPages.list_band(W, collection.found_count(), db.list.size(), collection.total_stars())
	var back: Rect2i = head["back"]
	_show(band, head["img"])
	band.position = Vector2(0, top) * u
	band_back = Rect2(Vector2(back.position + Vector2i(0, top)) * u, Vector2(back.size) * u)
	if tab == "goals" and collection.goals_new:
		collection.goals_new = false
		collection.save()
	_lay_tabs(ps[0])
	scroll.position = Vector2(0, top + LIST_Y) * u   # 화면 폭을 다 쓴다: 옆 여백에서 끌어도 넘어간다
	scroll.size = Vector2(vs.x, floor_y - scroll.position.y)
	list.add_theme_constant_override("margin_left", M * u if tab == "birds" else 0)
	list.add_theme_constant_override("margin_bottom", (low + MoreMark.ROOM) * u)
	more.lay(u, Vector2(vs.x, floor_y), low)
	_lay_spine(spine, top + 35)
	grid.visible = tab == "birds"
	goals_pic.visible = tab == "goals"
	diary_box.visible = tab == "diary"
	if tab == "goals":
		_lay_goals(W, cells.y - LIST_Y - MoreMark.ROOM, ps)
		return
	if tab == "diary":
		_lay_diary(W, ps)
		return
	# 칸
	for c in grid.get_children():
		c.queue_free()
	bare.clear()
	var card := _card_size()
	grid.columns = card.z
	grid.add_theme_constant_override("h_separation", GAP * u)
	grid.add_theme_constant_override("v_separation", (GAP - 1) * u)   # 한 칸은 칸 그림의 그림자 줄이다
	grid.fold = (ps[1].x - ps[0].x - ps[0].y - GAP) * u if ps.size() > 1 else 0
	# 화면에 보이는 칸만 그려서 바로 펼친다. 미리 못 그린(warm) 나머지는 펼친 채로 채운다
	var row := (card.y + GAP) * u
	var plain := PixelArt.texture(_card_base(card.x, card.y))
	for i in db.list.size():
		var sp: Dictionary = db.list[i]
		var btn := _card(sp, card.x, card.y)
		var y := i / card.z * row - scroll.scroll_vertical
		if y < scroll.size.y and y + row > 0.0 or _card_ready(sp, card):
			_dress(btn, sp)
		else:
			btn.texture_normal = plain
			bare[btn] = sp
		grid.add_child(btn)


## 목록이 펼쳐져 있는 동안 한 프레임에 한 칸씩 마저 그린다. 넘겨서 화면에 들어온 칸이 먼저다.
func _dress_next() -> void:
	var inside := scroll.get_global_rect()
	var pick: TextureButton = bare.keys()[0]
	for btn: TextureButton in bare:
		if inside.intersects(btn.get_global_rect()):
			pick = btn
			break
	_dress(pick, bare[pick])
	bare.erase(pick)


## 칸에 이름과 도장이 있는 그림을 입힌다.
func _dress(btn: TextureButton, sp: Dictionary) -> void:
	var card := _card_size()
	btn.texture_normal = _card_texture(sp, card.x, card.y)
	btn.texture_pressed = card_tex[sp["id"]][2]


## 그려 둔 칸 그림이 지금 것인지.
func _card_ready(sp: Dictionary, card: Vector3i) -> bool:
	return _card_key(sp, card.x, card.y) == card_tex.get(sp["id"], [[]])[0]


## 격자 칸의 폭과 높이(칸), 한 줄에 놓을 수 (x, y, z). 모든 새의 이름과 그림을 재서 정하므로, 폭이나 말, 찾은 새, 달이 바뀔 때만
## 다시 잰다 (철마다 모습이 다른 새는 달이 바뀌면 그림의 크기도 다르다).
func _card_size() -> Vector3i:
	var by := [_cells().x, Texts.current(), main.month, collection.species.keys()]
	if card_fit.is_empty() or card_fit[0] != by:
		biggest = Vector2.ZERO
		var ps := PixelArt.pages(by[0])
		var card := DexPages.cards(ps[0].y)
		card_fit = [by, Vector3i(card.x, _card_height(card.x), card.y * ps.size())]
	return card_fit[1]


## 가방이 열려 있는 동안 한 프레임에 한 칸씩 미리 그려 둔다. 다시 그릴 칸이 있는지도 한 번에 몇 칸씩만 돌아가며 본다.
func warm() -> void:
	if visible:
		warm_i = 0   # 덮은 다음에는 맨 위 칸부터 본다
		return
	u = main.ui_cell()
	var card := _card_size()
	for i in WARM_LOOK:
		var sp: Dictionary = db.list[warm_i]
		warm_i = (warm_i + 1) % db.list.size()
		if not _card_ready(sp, card):
			_card_texture(sp, card.x, card.y)
			return


## 탭은 쪽의 가운데에 둔다. 두 쪽이면 왼쪽 쪽이다: 탭이 셋이라 화면 가운데에 두면 '목표'가 접는 선 위에 온다.
## at: 그 쪽의 글과 그림 자리 [왼쪽 x, 폭] (PixelArt.pages).
func _lay_tabs(at: Vector2i) -> void:
	var t := DexPages.tabs(TABS.map(func(id: String) -> String: return Texts.get_text("tab_" + id)), TABS.find(tab), [1] if collection.goals_new else [], mini(at.y, 192) / TABS.size())
	tab_rects = t["rects"]
	_show(tabs, t["img"])
	_lift()
	var room := Vector2(0.0, maxf(0.0, UiStyle.dp(UiStyle.TOUCH_DP, App.density()) - tab_rects[0].size.y * u) * 0.5)   # 그림 맨 아랫줄은 그림자다
	tabs.position = room
	tabs_room.size = tabs.size + 2.0 * room
	tabs_room.position = Vector2(at.x + (at.y - t["img"].get_width()) / 2, top + TABS_Y) * u - room


func _on_tabs_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and _slipped(ev):
		_lift()
	if not (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT):
		return
	var i := UiStyle.touched(tab_rects, (ev.position - tabs.position) / u, u, App.density())
	if ev.pressed:
		press_at = ev.global_position
		if i >= 0 and TABS[i] != tab:
			_sink(tabs, tab_rects[i])
		return
	_lift()
	if i >= 0 and not ev.canceled:
		show_tab(TABS[i])


## 격자의 탭을 바꾼다: birds(새), goals(목표), diary(일지).
func show_tab(id: String) -> void:
	if id == tab:
		return
	tab = id
	sure_left = 0.0
	main.sound.play("sfx_dex_card")
	scroll.scroll_vertical = 0
	if id == "goals":
		_open_boards()
	if id == "diary":   # 가장 새 달을 편다
		months = DiaryPages.months(collection.diary_days(), db)
		month_at = maxi(0, months.size() - 1)
	refresh()


## 목록 안의 그림(목표, 일지)을 눌렀는지: 뗀 자리가 누른 자리면 true. 누르는 동안에는 sink가 그 자리(칸)의 것을 내려앉힌다.
func _tapped(ev: InputEvent, sink: Callable) -> bool:
	if ev is InputEventMouseMotion and _slipped(ev):
		_lift()
	if not (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT):
		return false
	if ev.pressed:
		press_at = ev.global_position
		if scroll.speed == 0.0:   # 아니면 미끄러지던 것을 세우는 손가락이다
			sink.call(ev.position / u)
		return false
	_lift()
	return not (ev.canceled or scroll.stopping or _slipped(ev))   # 폰이 가져간 손짓(뒤로 가기)이거나, 미끄러지던 것을 세웠거나, 끌어서 넘긴 것이 아니다


# ---- 목표 ----

## 지나간 판들을 읽고 지금 하는 판을 편다.
func _open_boards() -> void:
	boards = collection.past_boards()
	board_at = boards.size()
	board_hint = false


func _lay_goals(W: int, min_h: int, ps: Array[Vector2i]) -> void:
	var board := boards[board_at] if board_at < boards.size() else collection.board()
	var pics := {}
	for i in 9:   # 그 칸의 사진인지는 marks 가 안다 (없으면 폴더에 남은 옛 사진이다)
		if board["done"][i] and not board["marks"][i].is_empty() and _mark_photo(board["card"], i) != null:
			pics[i] = _mark_photo(board["card"], i)
	goals = DexPages.goals_page(collection, W, min_h, sure_left > 0.0, main.sun, ps,
			{"board": board, "at": board_at, "of": boards.size() + 1, "photos": pics.keys(), "hint": board_hint})
	_show(goals_pic, goals["img"])
	for i in 9:
		marks[i].visible = pics.has(i)
		if not pics.has(i):
			continue
		marks[i].texture = pics[i]
		marks[i].position = Vector2(goals["marks"][i].position) * u
		marks[i].size = Vector2(goals["marks"][i].size) * u


## 그 판의 그 칸을 채운 사진을 보일 크기로 줄인 것. 0.2.5까지 채운 칸에는 남은 사진이 없어서 null이다.
func _mark_photo(card: int, cell: int) -> Texture2D:
	var side := DexPages.MARK * u
	var key := [card, cell, side]
	if not mark_tex.has(key):
		var img := PhotoStore.load_photo(collection.path, PhotoStore.bingo_id(card), str(cell))
		if img != null and img.get_width() > side:
			img.resize(side, side, Image.INTERPOLATE_LANCZOS)
		mark_tex[key] = PixelArt.texture(img) if img != null else null
	return mark_tex[key]


## 앞뒤의 빙고판을 본다 (step: -1 지난 판, 1 다음 판). 더 없으면 그대로다.
func turn_board(step: int) -> void:
	if board_at + step < 0 or board_at + step > boards.size():
		return
	board_at += step
	board_hint = false
	sure_left = 0.0
	main.sound.play("sfx_dex_card")
	refresh()


## 목표 쪽의 p 자리(칸)에 있는 누를 수 있는 것: [next], [prev], [later](판을 넘기는 화살표), [mark, 빙고 칸], [cover, 표지 색]. 없으면 [].
func _goals_spot(p: Vector2) -> Array:
	var names := ["next", "prev", "later"]
	var hit := UiStyle.touched(names.map(func(k: String) -> Rect2i: return goals[k]), p, u, App.density())
	if hit >= 0:
		return [names[hit]]
	for i: int in goals["marks"]:
		if Rect2(goals["cells"][i]).has_point(p):
			return ["mark", i]
	for id: String in goals["covers"]:
		if Rect2(goals["covers"][id]).has_point(p):
			return ["cover", id]
	return []


## 그것을 누르고 있는 모양.
func _sink_goal(p: Vector2) -> void:
	match _goals_spot(p):
		["next"]:
			_sink(goals_pic, goals["next"])
		["prev"]:
			if board_at > 0:
				_sink(goals_pic, goals["prev"])
		["later"]:
			if board_at < boards.size():
				_sink(goals_pic, goals["later"])
		["mark", var i]:
			_sink(goals_pic, goals["prints"][i], marks[i])
		["cover", var id]:
			if goals["frames"].has(id):
				_sink(goals_pic, goals["frames"][id])


func _on_goals_input(ev: InputEvent) -> void:
	if not _tapped(ev, _sink_goal):
		return
	match _goals_spot(ev.position / u):
		["next"]:
			if sure_left > 0.0 or not collection.bingo["done"].has(false):   # 아홉 칸을 다 채웠으면 잃을 것이 없다
				next_bingo()
			else:   # 지난 판은 남지만 빈칸은 더 채울 수 없다. 넘기다가 닿기도 쉬운 자리라 한 번 묻는다
				sure_left = SURE_SEC
				main.sound.play("sfx_dex_card")
				refresh()
		["prev"]:
			turn_board(-1)
		["later"]:
			turn_board(1)
		["mark", var i]:
			_open_mark(i)
		["cover", var id]:
			pick_cover(id)


## 빙고 칸에 붙은 사진을 눌렀다: 그 새의 쪽을 편다. 닫으면 보던 빙고판이다.
func _open_mark(cell: int) -> void:
	var board := boards[board_at] if board_at < boards.size() else collection.board()
	var id: String = board["marks"][cell].get("id", "")
	if db.by_id.has(id):
		_open_from_list(db.by_id[id])


func _open_from_list(sp: Dictionary) -> void:
	main.sound.play("sfx_dex_card")
	main.sound.play("sfx_dex_detail")
	show_detail(sp)


## 다음 빙고판으로 넘어간다.
func next_bingo() -> void:
	sure_left = 0.0
	if collection.next_bingo():
		main.sound.play("sfx_dex_detail")
		_open_boards()
		board_hint = collection.take_tip("boards")
		scroll.scroll_vertical = 0
	collection.save()   # 저장 공간이 꽉 차서 못 넘어갔으면 이것도 안 적혀서 알림이 나온다
	refresh()


## 야장 표지 색을 고른다. 아직 안 열린 색이면 그대로 둔다.
func pick_cover(id: String) -> void:
	if id == collection.cover or not collection.choose_cover(id):
		return
	collection.save()
	main.bag.refresh_cover(collection)
	main.sound.play("sfx_sticker")
	refresh()


# ---- 일지 ----

## 보고 있는 달을 펼친다. 화면에 보이는 날만 그려서 바로 보이고, 나머지는 펼친 채로 채운다 (_draw_next_day).
func _lay_diary(W: int, ps: Array[Vector2i]) -> void:
	var at: Dictionary = {"month": Collection.today().left(7), "days": []} if months.is_empty() else months[month_at]
	diary = DiaryPages.head(at["month"], at["days"], month_at, months.size(), W, ps[0])
	_show(diary_head, diary["img"])
	_clear_days()
	days = DiaryPages.lay(at["days"], db, ps, diary["img"].get_height())
	var low_end: int = diary["img"].get_height()
	for i in days.size():
		var r: Rect2i = days[i]["r"]
		var t := _rect(diary_box)
		t.position = Vector2(r.position) * u
		t.size = Vector2(r.size) * u
		day_pics.append(t)
		undrawn.append(i)
		if Rect2(0.0, scroll.scroll_vertical, main.view_px.x, scroll.size.y).intersects(t.get_rect()):
			_draw_day(i)
		low_end = maxi(low_end, r.end.y)
	diary_box.custom_minimum_size = Vector2(W, low_end) * u


func _clear_days() -> void:
	for t in day_pics:
		t.queue_free()
	day_pics.clear()
	undrawn.clear()


func _draw_day(i: int) -> void:
	_show(day_pics[i], DiaryPages.day(days[i], db, int(months[month_at]["month"].right(2))))
	undrawn.erase(i)


## 일지가 펼쳐져 있는 동안 한 프레임에 하루씩 마저 그린다. 넘겨서 화면에 들어온 날이 먼저다.
func _draw_next_day() -> void:
	var inside := scroll.get_global_rect()
	for i in undrawn:
		if inside.intersects(day_pics[i].get_global_rect()):
			_draw_day(i)
			return
	_draw_day(undrawn[0])


## 앞뒤 달을 본다 (step: -1 지난달, 1 다음 달). 더 없으면 그대로다.
func turn_month(step: int) -> void:
	if month_at + step < 0 or month_at + step >= months.size():
		return
	month_at += step
	main.sound.play("sfx_dex_card")
	refresh()


## 일지의 p 자리(칸)에 있는 누를 수 있는 것: ["turn", 걸음], ["bird", 날, 얼굴 칸]. 없으면 [].
func _diary_spot(p: Vector2) -> Array:
	var hit := UiStyle.touched([diary["prev"], diary["later"]], p, u, App.density())
	if hit >= 0:
		return ["turn", hit * 2 - 1]
	var spots := []
	var rects := []
	for i in days.size():
		for n in days[i]["faces"].size():
			var r: Rect2i = days[i]["faces"][n][0]
			spots.append(["bird", i, n])
			rects.append(Rect2i(r.position + days[i]["r"].position, r.size))
	hit = UiStyle.touched(rects, p, u, App.density())
	return spots[hit] if hit >= 0 else []


func _sink_diary(p: Vector2) -> void:
	match _diary_spot(p):
		["turn", var step]:
			if month_at + step >= 0 and month_at + step < months.size():
				_sink(diary_head, diary["prev" if step < 0 else "later"])
		["bird", var i, var n]:
			if not i in undrawn:
				_sink(day_pics[i], days[i]["faces"][n][0])


func _on_diary_input(ev: InputEvent) -> void:
	if not _tapped(ev, _sink_diary):
		return
	match _diary_spot(ev.position / u):
		["turn", var step]:
			turn_month(step)
		["bird", var i, var n]:   # 그 새의 쪽을 편다. 닫으면 보던 날이다
			_open_from_list(db.by_id[days[i]["faces"][n][1]])


# ---- 칸 ----

func _name_lines(sp: Dictionary, card_w: int) -> Array:
	return DexPages.card_name(Texts.name(sp) if collection.is_found(sp["id"]) else String(Texts.get_text("unknown")), card_w)


func _card_height(card_w: int) -> int:
	var lines := 1
	for sp in db.list:
		lines = maxi(lines, _name_lines(sp, card_w).size())
	return _name_top(card_w) + lines * 13 + 4 + 13 + 7


## 이름 줄 위끝: 발끝 줄 아래로 내려가는 꼬리(가장 긴 것)보다 아래.
func _name_top(card_w: int) -> int:
	var tail := 0.0
	for sp in db.list:
		tail = maxf(tail, SpeciesDB.below_feet(sp) * _card_scale(sp, card_w))
	return CARD_LINE + int(ceil(tail)) + 6


## 새마다 칸에 맞게 키우되, 가장 큰 새의 배율의 2배를 넘지 않게 한다(칸, 새 그림 1칸 = 몇 UI 칸).
## 그래서 작은 새도 잘 보이면서 큰 새·작은 새의 크기 차이가 어느 정도 남는다.
func _card_scale(sp: Dictionary, card_w: int) -> float:
	var area := Vector2(card_w - 12, CARD_LINE - 8)
	if biggest == Vector2.ZERO:
		for s in db.list:
			biggest = biggest.max(Vector2(SpeciesDB.sprite_size(s, "stand").x, SpeciesDB.feet_row(s) + 1))
	var shared := minf(area.x / biggest.x, area.y / biggest.y)
	var size := Vector2(SpeciesDB.sprite_size(sp, "stand").x, SpeciesDB.feet_row(sp) + 1)
	return minf(minf(area.x / size.x, area.y / size.y), shared * 2.0)


## 이 새의 쪽에 아직 안 본 새 사진이나 새 도장이 있는지.
func _has_news(id: String) -> bool:
	return collection.has_fresh(id) or not collection.unshown(id).is_empty()


## 칸 그림을 정하는 것들. 하나라도 바뀌면 다시 그린다.
func _card_key(sp: Dictionary, card_w: int, card_h: int) -> Array:
	var id: String = sp["id"]
	if collection.is_found(id):
		return [card_w, card_h, Texts.current(), collection.has_seen(id), collection.has_photo(id), collection.stars_of(id), _has_news(id)]
	return [card_w, card_h, Texts.status(sp, main.month, main.sky_hour, main.place)["text"], main.month]


func _card_texture(sp: Dictionary, card_w: int, card_h: int) -> Texture2D:
	var key := _card_key(sp, card_w, card_h)
	var had: Array = card_tex.get(sp["id"], [[]])
	if had[0] != key:
		var img := _card_image(sp, card_w, card_h)
		card_tex[sp["id"]] = [key, PixelArt.texture(img), PixelArt.texture(PixelArt.pressed(img, Rect2i(0, 0, card_w, card_h)))]
	return card_tex[sp["id"]][1]


## 글도 새도 없는 칸.
func _card_base(card_w: int, card_h: int) -> Image:
	var img := Image.create_empty(card_w, card_h + 1, false, Image.FORMAT_RGBA8)   # 맨 아랫줄은 그림자
	img.fill_rect(Rect2i(0, 0, card_w, card_h), PixelArt.COL["crease"])
	img.fill_rect(Rect2i(1, 1, card_w - 2, card_h - 2), PixelArt.COL["paper_lo"])
	PixelArt.lip(img, Rect2i(0, 0, card_w, card_h))
	return img


func _card_image(sp: Dictionary, card_w: int, card_h: int) -> Image:
	var id: String = sp["id"]
	var found := collection.is_found(id)
	var img := _card_base(card_w, card_h)
	var y := _name_top(card_w)
	for line: Array in _name_lines(sp, card_w):
		var t := PixelArt.text(line[0], line[1], PixelArt.COL["ink"] if found else PixelArt.COL["ink_soft"])
		PixelArt.put_text(img, t, (card_w - int(t["w"])) / 2, y)
		y += 13
	if found:
		var a := PixelArt.stamp("seen", "mini" if collection.has_seen(id) else "mini_off")
		var b := PixelArt.stamp("photo", "mini" if collection.has_photo(id) else "mini_off")
		var x := (card_w - a.get_width() - 2 - b.get_width()) / 2
		PixelArt.put(img, a, Vector2i(x, y + 4))
		PixelArt.put(img, b, Vector2i(x + a.get_width() + 2, y + 4 + (a.get_height() - b.get_height()) / 2))
		var stars := collection.stars_of(id)
		if stars > 0:   # 오른쪽 위: 받은 별
			var st := PixelArt.text("g7", str(stars), PixelArt.COL["ink"])
			PixelArt.put_text(img, st, card_w - 5 - int(st["w"]), 5)
			PixelArt.put(img, FieldArt.star(true, true), Vector2i(card_w - 14 - int(st["w"]), 5))
		if _has_news(id):   # 왼쪽 위
			img.fill_rect(Rect2i(5, 5, 4, 4), PixelArt.COL["seal"])
	else:
		var here := Here.many(sp, main.month) > 0
		var st := Texts.status(sp, main.month, main.sky_hour, main.place)
		var says := DexPages.card_says(st["text"], card_w)
		y += 5 if says.size() == 1 else 3
		for line: Array in says:
			var t := PixelArt.text(line[0], line[1], PixelArt.COL["seal"] if here and not st["soft"] else PixelArt.COL["ink_soft"])
			PixelArt.put_text(img, t, (card_w - int(t["w"])) / 2, y)
			y += 9
	return img


func _card(sp: Dictionary, card_w: int, card_h: int) -> TextureButton:
	var btn := TextureButton.new()
	btn.ignore_texture_size = true
	btn.stretch_mode = TextureButton.STRETCH_SCALE
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.custom_minimum_size = Vector2(card_w, card_h + 1) * u
	btn.mouse_filter = Control.MOUSE_FILTER_PASS   # 칸 위에서 끌기 시작해도 목록이 넘어간다
	# 새 그림: 발끝 줄에 맞춘다 (꼬리는 줄 아래로 내려간다)
	var pic := TextureRect.new()
	pic.texture = sp["tex"]["stand"]
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pic.material = sharp_mat if collection.is_found(sp["id"]) else shadow_mat
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var k := _card_scale(sp, card_w) * u
	var tex_size := Vector2(pic.texture.get_size())
	pic.size = (tex_size * k).round()
	pic.position = Vector2(round((card_w * u - pic.size.x) * 0.5), round(CARD_LINE * u - (SpeciesDB.feet_row(sp) + 1) * k))
	btn.add_child(pic)
	var up := pic.position.y
	btn.draw.connect(func() -> void:   # 눌리면 새도 칸과 같이 내려앉는다
		var down := btn.get_draw_mode() in [BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED]
		pic.position.y = up + (u if down else 0))
	btn.pressed.connect(func() -> void:   # 끌어서 넘기려고 짚은 것일 수 있어, 소리는 뗄 때 낸다
		if scroll.stopping:   # 미끄러지던 목록을 세운 것이다
			return
		main.sound.play("sfx_dex_card")
		main.sound.play("sfx_dex_detail")
		show_detail(sp))
	return btn


func _on_band_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and _slipped(ev):
		_lift()
	if not (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT):
		return
	var hit := UiStyle.touched([band_back], ev.global_position, 1.0, App.density()) == 0
	if ev.pressed:
		press_at = ev.global_position
		if hit:
			_sink(band, Rect2i((band_back.position - band.position) / u, band_back.size / u))
		return
	_lift()
	if hit and not ev.canceled:
		close()


# ---- 도감 쪽 ----

## 종의 도감 쪽을 펼친다. 옆으로 밀면 앞뒤 새로 넘어간다(flip). animate면 그동안 새로 받은 도장을 찍는 움직임을 보인다.
func show_detail(sp: Dictionary, animate := true) -> void:
	_clear_plate()
	_clear_view()
	page_scroll.scroll_vertical = 0
	if not collection.is_found(sp["id"]):
		page_kind = "clue"
	else:   # 새 도장을 찍는 움직임은 설명 쪽에 있다
		page_kind = page_pick if collection.unshown(sp["id"]).is_empty() else "text"
	_render_page(sp, animate)


## 쪽의 탭을 바꾼다: text(설명), photos(사진).
func show_page(kind: String) -> void:
	if kind == page_kind or page_kind == "clue":
		return
	if page_t >= 0.0:   # 도장을 찍는 중이면 마저 찍은 것으로 한다
		_stamps_done()
	page_kind = kind
	page_pick = kind
	_clear_plate()
	page_scroll.scroll_vertical = 0
	main.sound.play("sfx_dex_card")
	_render_page(page_sp, false)


## 쪽 왼쪽 위 이름표의 글: '‹ 도감', '‹ 가방', 인화지에서 바로 왔으면 지금 있는 장소.
func _back_to() -> String:
	return "back_" + (String(main.place) if home == "park" else home)


## 도감 쪽 그림을 (다시) 그린다. 수채 도판·넘긴 자리는 그대로 둔다.
func _render_page(sp: Dictionary, animate: bool) -> void:
	_lift()
	_clear_unveil()
	_measure()   # 인화지로 바로 펼치면 refresh를 거치지 않는다
	if sp != page_sp:
		_forget_watch()
	page_sp = sp
	var cells := _cells()
	var number := db.list.find(sp) + 1
	var e := collection.entry(sp["id"])
	var back_to := _back_to()
	pending.clear()
	if animate:
		pending = collection.unshown(sp["id"])
	var p := PixelArt.half(cells.x)
	var open_kind := page_kind if page_kind == "clue" or p == 0 else "both"
	match open_kind:
		"both":   # 두 쪽으로 펼친 화면: 왼쪽에 설명, 오른쪽에 사진
			page = DexPages.spread(PixelArt.dex_page(sp, e, number, db.list.size(), p, cells.y, pending, back_to),
					DexPages.photo_page(sp, collection, number, db.list.size(), p, cells.y, main.month, main.sky_hour, back_to, Texts.get_text("tab_photos"), main.place),
					cells.x, p, number, db.list.size(), back_to)
			_read_plate_ahead(sp["plate"])
		"clue":
			_want_watch()
			watch_look = _watch_state(sp["id"])
			page = DexPages.clue_page(sp, number, db.list.size(), cells.x, cells.y, main.month, main.sky_hour, back_to, PixelArt.pages(cells.x), watch_look, collection.has_peeked(sp["id"]), main.place)
		"photos":
			page = DexPages.photo_page(sp, collection, number, db.list.size(), cells.x, cells.y, main.month, main.sky_hour, back_to, "", main.place)
		_:
			page = PixelArt.dex_page(sp, e, number, db.list.size(), cells.x, cells.y, pending, back_to)
			_read_plate_ahead(sp["plate"])
	_show(page_pic, page["img"])
	var head := Image.create_empty(cells.x + 1, DexPages.BAND + 1, false, Image.FORMAT_RGBA8)   # 격자의 띠처럼 한 칸 더
	head.blit_rect(page["img"], Rect2i(cells.x - 1, 0, 1, DexPages.BAND + 1), Vector2i(cells.x, 0))
	head.blit_rect(page["img"], Rect2i(0, 0, cells.x, DexPages.BAND + 1), Vector2i.ZERO)
	_show(page_band, head)
	page_band.position = Vector2(0, top) * u
	page_band.visible = true
	page_more.lay(u, Vector2(main.view_px.x, floor_y), low)
	_lay_spine(page_spine, top + DexPages.BAND + 1)
	_lay_photos()
	_lay_page_tabs(cells.x, number)
	page_pic.position = Vector2.ZERO
	page_box.custom_minimum_size = page_pic.size + Vector2(0, low * u)
	page_paper.size = page_box.custom_minimum_size
	page_scroll.position = Vector2(0, top) * u
	page_scroll.modulate.a = 1.0
	page_scroll.size = Vector2(main.view_px.x, floor_y - page_scroll.position.y)
	page_scroll.visible = true
	flip_t = 1.0
	pulled = false
	page_under.visible = false
	for kind in fly:
		fly[kind].visible = false
		if kind in pending:
			var big := PixelArt.scaled(PixelArt.stamp(kind), 2)
			fly[kind].texture = PixelArt.texture(big)
	page_t = 0.0 if not pending.is_empty() else -1.0
	show_to = 0.0
	for kind in pending:
		show_to = maxf(show_to, (page["stamps"][kind].end.y + 16 + low + MoreMark.ROOM) * u - page_scroll.size.y)


## 찍은 사진을 사진 쪽의 빈자리에 얹는다.
func _lay_photos() -> void:
	for slot: String in photos:
		var t: TextureRect = photos[slot]
		var at: Dictionary = page.get("slots", {}).get(slot, {})
		t.visible = not at.is_empty() and at["has"]
		if not t.visible:
			continue
		var img := PhotoStore.load_photo(collection.path, page_sp["id"], slot)
		t.visible = img != null
		if img != null:
			t.texture = PixelArt.texture(img)
		t.position = Vector2(at["photo"].position) * u
		t.size = Vector2(at["photo"].size) * u
	if page.has("slots") and collection.see_photos(page_sp["id"]):
		collection.save()


## '설명 | 사진' 탭: 위 띠의 돌아가기 이름표와 번호 사이. 못 찾은 새에는 없다.
func _lay_page_tabs(W: int, number: int) -> void:
	page_tabs.visible = page_kind != "clue" and PixelArt.half(W) == 0   # 두 쪽으로 펼치면 둘 다 보인다
	if not page_tabs.visible:
		return
	var mark := [1] if collection.has_fresh(page_sp["id"]) else []
	var t := DexPages.tabs([Texts.get_text("tab_text"), Texts.get_text("tab_photos")], int(page_kind == "photos"), mark, 42)
	page_tab_rects = t["rects"]
	_show(page_tabs, t["img"])
	var left: int = page["back"].end.x
	var right := W - PixelArt.margin(W) - PixelArt.ink_width("g9", "%d / %d" % [number, db.list.size()])
	page_tabs.position = Vector2((left + right - t["img"].get_width()) / 2, 8) * u


func close_page() -> void:
	if home != "dex":
		close()
		return
	main.sound.play("sfx_ui_back")
	_hide_page()
	_clear_plate()
	_clear_view()
	page_t = -1.0
	refresh()


func _process(delta: float) -> void:
	_collect_plates()
	if visible and not bare.is_empty():
		_dress_next()
	if visible and tab == "diary" and not undrawn.is_empty():
		_draw_next_day()
	ad_rest = AD_REST if view_on else maxf(0.0, ad_rest - delta)
	main.ads.show_banner(visible and ad_band.visible and ad_rest <= 0.0)
	if sure_left > 0.0:
		sure_left -= delta
		if sure_left <= 0.0 and visible and tab == "goals":
			refresh()
	if not page_open():
		return
	_move_plate(delta)
	_move_view(delta)
	_move_flip(delta)
	if page_kind == "clue":
		_tick_watch(delta)
	if page_t >= 0.0:
		_move_stamps(delta)


func _move_stamps(delta: float) -> void:
	var before := page_t
	page_t += delta
	if show_to > 0.0:
		if page_scroll.held:   # 손가락이 먼저다
			show_to = 0.0
		else:
			page_scroll.scroll_vertical = roundi(show_to * Binoculars.ease_out_cubic(minf(page_t / SHOW_SEC, 1.0)))
	var landed := 0
	for i in pending.size():
		var kind := pending[i]
		var at: float = STAMP_AT[i]
		var r: Rect2i = page["stamps"][kind]
		var t: TextureRect = fly[kind]
		var k := 1.0
		if page_t < at - STAMP_SEC:
			t.visible = false
			continue
		elif page_t < at - STAMP_SEC * 0.5:
			k = 2.0
		elif page_t < at:
			k = 1.5
		else:
			landed += 1
			if before < at:
				main.sound.play("sfx_stamp")
				App.buzz("stamp")
		t.visible = true
		var sz := Vector2(r.size) * u * k
		t.size = sz.round()
		t.position = ((Vector2(r.position) + Vector2(r.size) * 0.5) * u - sz * 0.5).round()
	if landed == pending.size():
		_stamps_done()
		_render_page(page_sp, false)   # 다 찍었다: 도장을 그림에 넣고 '한 쪽 완성'까지 다시 그린다


func _stamps_done() -> void:
	for kind in pending:
		collection.mark_shown(page_sp["id"], kind)
	collection.save()
	pending = []
	page_t = -1.0


func _on_page_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		if _slipped(ev):
			_lift()
		if page_scroll.held:
			_pull_page(ev.global_position - press_at)
		return
	if not (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT):
		return
	if ev.pressed:
		press_at = ev.global_position   # 쪽이 손가락을 따라 밀리면 ev.position은 그대로라 화면 자리로 잰다
		if page_scroll.speed == 0.0:   # 미끄러지던 쪽을 세우는 손가락에는 아무것도 눌리지 않는다
			_sink_spot(_page_spot(ev.position / u))
		return
	_lift()
	var d: Vector2 = ev.global_position - press_at
	if pulled:
		_drop_page(d, ev.canceled)
		return
	if ev.canceled:   # 폰이 손짓을 가져갔다(화면 옆을 민 뒤로 가기): 누른 것으로 치면 도판이 붙고, 뒤로 가기는 그 도판만 뗀다
		return
	if d.length() > UiStyle.dp(UiStyle.SLIP_DP, App.density()):   # 읽어 내려간 것
		return
	if page_scroll.stopping:   # 미끄러지던 쪽을 세운 것이다
		return
	var spot := _page_spot(ev.position / u)
	match spot:
		"back":
			close_page()
		"text", "photos":
			show_page(spot)
		"board":
			if plate_on:
				hide_plate()
			else:
				show_plate()
		"watch":
			watch_ad()
		"":
			pass
		_:
			show_view(spot)


## 쪽의 p 자리(칸)에 있는 누를 수 있는 것: back, text·photos(탭), board(그림판), watch(광고 단추), 사진 칸의 이름. 없으면 "".
func _page_spot(p: Vector2) -> String:
	var spots: Array[Rect2i] = [page["back"]]
	if page_tabs.visible:
		for r in page_tab_rects:
			spots.append(Rect2i(r.position + Vector2i(page_tabs.position / u), r.size))
	var hit := UiStyle.touched(spots, p, u, App.density())
	if hit >= 0:
		return ["back", "text", "photos"][hit]
	if page.has("watch") and UiStyle.touched([page["watch"]], p, u, App.density()) == 0:
		return "watch"
	for slot: String in page.get("slots", {}):
		if photos[slot].visible and Rect2(page["slots"][slot]["card"]).has_point(p):
			return slot
	if page.has("board") and page_sp["plate"] != "" and Rect2(page["board"]).grow(4.0).has_point(p):   # 붙은 도판 종이의 폭과 같다 (폰)
		return "board"
	return ""


## 그것을 누르고 있는 모양.
func _sink_spot(spot: String) -> void:
	match spot:
		"back":
			_sink(page_band, page["back"])
		"text", "photos":
			if spot != page_kind:
				_sink(page_tabs, page_tab_rects[int(spot == "photos")])
		"board":
			if not plate.visible:
				_sink(page_pic, page["board"])
		"watch":
			_sink(page_pic, page["watch"])
		"":
			pass
		_:
			_sink(page_pic, page["slots"][spot]["card"], photos[spot])


## d만큼 끈 것이 옆으로 넘기는 손짓인지. 화면 옆 끝에서 시작한 것은 뒤로 가기다.
func _is_flip(d: Vector2) -> bool:
	return absf(d.x) > UiStyle.dp(FLIP_DP, App.density()) and absf(d.x) > absf(d.y) * 1.5 \
			and not UiStyle.at_side(press_at.x, main.view_px.x, App.density())


## 옆으로 끄는 동안 쪽이 손가락을 따라온다. 먼저 간 쪽이 옆이면 옆으로 넘기는 것이고, 그 뒤로 위아래로는 넘어가지 않는다.
func _pull_page(d: Vector2) -> void:
	var slip := UiStyle.dp(UiStyle.SLIP_DP, App.density())
	if not pulled:
		if page_scroll.moving or d.length() <= slip or absf(d.x) <= absf(d.y) or UiStyle.at_side(press_at.x, main.view_px.x, App.density()):
			return
		pulled = true
		page_scroll.sideways = true
		flip_t = 1.0
		page_scroll.modulate.a = 1.0
		_lay_under()
	var x := d.x - clampf(d.x, -slip, slip)   # 끌기로 치기까지 간 만큼은 빼서 튀지 않게
	page_scroll.position.x = roundf(x if _neighbour(-1 if d.x > 0.0 else 1) >= 0 else x * FLIP_END)


## 끌던 쪽을 놓았다: 넉넉히 끌었거나 휙 밀었으면 넘기고, 아니면 제자리로 돌아간다.
func _drop_page(d: Vector2, canceled: bool) -> void:
	pulled = false
	var step := -1 if d.x > 0.0 else 1
	var v: float = page_scroll.flick().x / App.density()
	var fast := absf(v) > FLIP_FAST and signf(v) == signf(d.x)
	if not canceled and (fast or absf(d.x) > UiStyle.dp(FLIP_DP, App.density())) and _neighbour(step) >= 0:
		flip(step)
	else:
		_slide_page(page_scroll.position.x, 1.0)


## 지금 쪽에서 step만큼 옆의 새가 몇째인지. 없으면 -1.
func _neighbour(step: int) -> int:
	var i: int = db.list.find(page_sp) + step
	return i if i < db.list.size() else -1


## 앞뒤 새의 쪽으로 넘긴다 (step: 1 다음, -1 앞). 못 찾은 새는 단서 쪽이 나온다. 맨 앞과 맨 뒤에서는 그대로다.
func flip(step: int) -> void:
	var i := _neighbour(step)
	if i < 0:
		return
	if page_t >= 0.0:   # 도장을 찍는 중이면 마저 찍은 것으로 한다
		_stamps_done()
	main.sound.play("sfx_dex_card")
	show_detail(db.list[i])
	_lay_under()
	_slide_page(step * FLIP_CELLS * u, 0.0)   # 다음 새는 오른쪽에서, 앞 새는 왼쪽에서


## 쪽 뒤에 빈 종이를 깐다: 위 띠와 선은 지금 쪽이 넘어간 만큼 올라가 있다.
func _lay_under() -> void:
	var line := float((top + DexPages.BAND) * u)
	var tops := [0.0, 0.0, line]
	var heights := [main.view_px.y, line, u]
	for k in page_under.get_child_count():
		var r: ColorRect = page_under.get_child(k)
		r.position = Vector2(0.0, tops[k])
		r.size = Vector2(main.view_px.x, heights[k])
	page_under.visible = true


## 쪽이 옆으로 x화소 떨어진 곳에서 제자리로 미끄러져 들어온다. a: 그때의 알파.
func _slide_page(x: float, a: float) -> void:
	flip_t = 0.0
	flip_x = x
	flip_a = a
	_move_flip(0.0)


func _move_flip(delta: float) -> void:
	if flip_t >= 1.0:
		return
	flip_t = minf(1.0, flip_t + minf(delta, FLIP_STEP) / FLIP_SEC)
	var k := Binoculars.ease_out_cubic(flip_t)
	page_scroll.position.x = roundf(flip_x * (1.0 - k) / u) * u
	page_scroll.modulate.a = lerpf(flip_a, 1.0, k)
	page_under.visible = flip_t < 1.0


# ---- 수채 도판 ----

## 지금 펼친 쪽의 그림판 자리에 수채 도판을 붙인다. 도판이 없는 종은 그대로 둔다.
func show_plate() -> void:
	if page_sp["plate"] == "":
		return
	plate_pic.texture = _plate_texture()
	_lay_plate()
	page_kind = "text"   # 두 쪽으로 펼친 화면에서 붙이고 접으면 그림판이 있는 쪽이 남게
	page_pick = "text"
	plate_on = true
	plate_t = 0.0
	plate.visible = true
	main.sound.play("sfx_plate_on")


## 도판은 커서(1000×667) 읽는 데 0.1초가 넘게 걸린다. 쪽을 펼칠 때 다른 스레드에서 읽기 시작한다.
func _read_plate_ahead(path: String) -> void:
	if path == plate_of:
		return
	plate_of = path
	plate_tex = null
	if path != "" and not path in plate_asked:
		plate_asked.append(path)
		ResourceLoader.load_threaded_request(path)


## 다 읽은 도판을 받는다. 그 사이 다른 쪽으로 넘어갔으면 버린다 (받지 않으면 메모리에 남는다).
func _collect_plates() -> void:
	for p: String in plate_asked.duplicate():
		if ResourceLoader.load_threaded_get_status(p) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var tex: Texture2D = ResourceLoader.load_threaded_get(p)
			plate_asked.erase(p)
			if p == plate_of:
				plate_tex = tex


func _plate_texture() -> Texture2D:
	_read_plate_ahead(page_sp["plate"])
	if plate_tex == null and plate_of in plate_asked:   # 아직이면 기다린다
		plate_tex = ResourceLoader.load_threaded_get(plate_of)
		plate_asked.erase(plate_of)
	return plate_tex


## 도판을 뗀다. 0.25초 동안 사라진다.
func hide_plate() -> void:
	plate_on = false
	main.sound.play("sfx_plate_off")


## 움직임 없이 바로 치운다 (쪽을 닫거나 다른 쪽을 펼 때).
func _clear_plate() -> void:
	plate_on = false
	plate.visible = false
	plate.modulate.a = 0.0


## 종이와 도판을 지금 화면 폭에 맞춰 놓는다.
func _lay_plate() -> void:
	var W := _cells().x
	var p := PixelArt.half(W)
	var card := PixelArt.plate_card(p if p > 0 else W, plate_pic.texture.get_size())
	var pic: Rect2i = card["pic"]
	_show(plate_card, card["img"])
	plate_pic.position = Vector2(pic.position) * u
	plate_pic.size = Vector2(pic.size) * u
	plate_at = Vector2(card["pos"] + Vector2i(W / 2 - p if p > 0 else 0, 0)) * u
	plate.position = plate_at
	var tag := PixelArt.plate_tag_rect(page.get("board", Rect2i()))
	plate_side.position = Vector2(tag.position) * u - plate_at
	plate_side.size = Vector2(tag.size) * u


func _move_plate(delta: float) -> void:
	if not plate.visible:
		return
	plate_t += delta
	plate.modulate.a = move_toward(plate.modulate.a, 1.0 if plate_on else 0.0, delta / (PLATE_IN_SEC if plate_on else PLATE_OUT_SEC))
	plate.visible = plate_on or plate.modulate.a > 0.0
	if plate_on:
		var drop := (1.0 - Binoculars.ease_out_cubic(minf(plate_t / PLATE_DROP_SEC, 1.0))) * PLATE_DROP
		plate.position = plate_at - Vector2(0.0, round(drop * u))


# ---- 광고 보고 새의 색 미리 보기 ----

## 색을 아직 못 본 새가 남아 있으면 보상형 광고를 받아 둔다.
func _want_watch() -> void:
	if main.ads.wanted(collection.found_count()) \
			and db.list.any(func(sp: Dictionary) -> bool: return not collection.is_found(sp["id"]) and not collection.has_peeked(sp["id"])):
		main.ads.want_reward()


## 단서 쪽을 벗어났다: 못 띄웠다는 글도, 받기를 기다리던 것도 처음으로 돌린다.
func _forget_watch() -> void:
	watch_failed = false
	watch_left = 0.0
	watch_look = ""


## 단서 쪽의 '???' 옆에 둘 것 (DexPages.clue_page의 watch). 단추는 광고가 준비됐을 때만 보인다.
## 끝까지 안 보고 닫았을 때는 다음 광고를 받는 동안에도 그대로 둔다(watch_look).
func _watch_state(id: String) -> String:
	if collection.has_peeked(id):
		return "after"
	if watch_failed:
		return "failed"
	if main.ads.wanted(collection.found_count()) and (main.ads.has_reward() or (id == page_sp.get("id", "") and watch_look == "ready" and main.ads.reward == Ads.LOADING)):
		return "ready"
	return ""


func watch_ad() -> void:
	main.sound.play("sfx_dex_card")
	if main.ads.show_reward():
		watching = page_sp["id"]
	elif main.ads.reward == Ads.LOADING:
		watch_left = AD_WAIT
	else:
		_on_ad_failed()


## 끝까지 봤다. 광고를 닫기 전에 앱이 꺼져도 남게 바로 적는다.
func _on_ad_earned() -> void:
	collection.peek(watching)
	collection.save()


func _on_ad_closed() -> void:
	var id := watching
	watching = ""
	_want_watch()
	if not page_open() or page_kind != "clue" or page_sp["id"] != id:
		return
	if collection.has_peeked(id):
		_begin_unveil()
	else:
		_render_page(page_sp, false)


func _on_ad_failed() -> void:
	watching = ""
	watch_left = 0.0
	_want_watch()
	if page_open() and page_kind == "clue":
		watch_failed = true
		_render_page(page_sp, false)


## 그림자에서 색으로 (Unveil). 그동안 쪽은 단추만 없앤 채 그대로 두고, 다 드러나면 색을 넣어 다시 그린다.
func _begin_unveil() -> void:
	var cells := _cells()
	watch_look = ""
	page = DexPages.clue_page(page_sp, db.list.find(page_sp) + 1, db.list.size(), cells.x, cells.y, main.month, main.sky_hour, _back_to(), PixelArt.pages(cells.x), "", false, main.place)
	_show(page_pic, page["img"])
	unveil = Unveil.new()
	page_box.add_child(unveil)
	unveil.begin(page_sp["tex"]["stand"], PixelArt.COL["crease"])
	var at: Vector3i = page["bird"]
	unveil.position = Vector2(at.x, at.y) * u
	unveil.size = unveil.texture.get_size() * at.z * u
	page_scroll.scroll_vertical = 0   # 낮은 창에서는 단추를 누르려고 내린 만큼 그림이 위로 가려져 있다
	unveil.finished.connect(func() -> void: _render_page(page_sp, false))


func _clear_unveil() -> void:
	if is_instance_valid(unveil):
		unveil.queue_free()
	unveil = null


## 광고가 준비되면 단추를 보인다. 손가락이 닿아 있거나 쪽이 움직이는 동안에는 기다린다.
func _tick_watch(delta: float) -> void:
	if watch_left > 0.0:
		watch_left -= delta
		if main.ads.has_reward():
			watch_left = 0.0
			watch_ad()
		elif watch_left <= 0.0 or main.ads.reward != Ads.LOADING:
			_on_ad_failed()
	elif unveil == null and watching == "" and flip_t >= 1.0 and not pulled and not page_scroll.held and _watch_state(page_sp["id"]) != watch_look:
		_render_page(page_sp, false)


# ---- 사진 크게 보기 ----

## 사진 쪽의 한 칸을 크게 본다. 그 행동의 설명과 언제 찍었는지가 같이 나온다.
## 방금 찍은 사진(just)이 칸에 안 남았으면 그 사진을 보이고, 도감 사진은 그대로라고 종이 아래쪽에 적는다. 별이 같으면 바꾸는 단추도 둔다.
## fresh가 아니면 떠오르는 움직임과 소리 없이 다시 놓기만 한다 (화면을 돌렸을 때).
func show_view(slot: String, fresh := true) -> void:
	view_slot = slot
	view_photo.texture = PixelArt.texture(just["photo"]) if _is_just() else photos[slot].texture
	if fresh:
		view_n += 1
		view_saved = false
		view_busy = false
		view_failed = ""
		view_note = ""
		if _is_just():
			view_note = "kept_same" if int(just["rec"]["stars"]) == int(collection.slot(page_sp["id"], slot)["stars"]) else "kept_fewer"
	view_save.visible = Share.can_save()
	view_send.visible = Share.can_send()
	_lay_view()
	viewer.position = Vector2.ZERO
	viewer.size = main.view_px
	viewer.visible = true
	view_on = true
	if fresh:
		viewer.modulate.a = 0.0
		main.sound.play("sfx_plate_on")


## 크게 보고 있는 것이 방금 찍었는데 칸에 안 남은 사진인지.
func _is_just() -> bool:
	return just.get("slot", "") == view_slot


## 크게 보고 있는 사진의 기록.
func _view_rec() -> Dictionary:
	return just["rec"] if _is_just() else collection.slot(page_sp["id"], view_slot)


## 종이와 사진을 화면 가운데에, 단추 줄을 그 아래에 놓는다.
func _lay_view() -> void:
	var bar := VIEW_BUTTON_H + 4 if view_save.visible or view_send.visible else 0
	var note := String(Texts.get_text(view_note)) if view_note != "" else ""
	var card := DexPages.photo_view(page_sp, view_slot, _view_rec(), _cells().x, _cells().y - bar - 12, note, view_note in ["kept_same", "swapped"], view_note == "swapped")
	_show(view_pic, card["img"])
	var r: Rect2i = card["photo"]
	var spare := Vector2(main.view_px.x, floor_y) / u - Vector2(card["size"] + Vector2i(0, top + low + bar))
	var at := ((spare * 0.5).round() + Vector2(0, top)) * u
	view_pic.position = at
	view_paper.position = Vector2(0.0, (top + DexPages.BAND + 1) * u)
	view_paper.size = Vector2(main.view_px.x, floor_y - view_paper.position.y)
	view_bar_y = at.y + (card["size"].y + 4) * u
	_lay_view_buttons()
	view_swap.visible = view_note == "kept_same"
	if view_swap.visible:
		_label_button(view_swap, Texts.get_text("swap_photo"))
		view_swap.position = at + Vector2(card["swap"].x * u - view_swap.size.x * 0.5, card["swap"].y * u).round()
	view_photo.position = at + Vector2(r.position) * u
	view_photo.size = Vector2(r.size) * u


## 앞뒤 모습의 사진을 크게 본다 (step: 1 다음, -1 앞). 더 없으면 그대로다.
func next_view(step: int) -> void:
	var have := Shot.SLOTS.filter(func(slot: String) -> bool: return photos[slot].visible)
	var i := have.find(view_slot) + step
	if i >= 0 and i < have.size():
		show_view(have[i])
		viewer.modulate.a = 1.0   # 사진만 바뀐다


## 저장과 보내기에 지금 할 수 있는 말을 적고, 종이 아래 가운데에 나란히 놓는다.
func _lay_view_buttons() -> void:
	view_save.visible = Share.can_save()
	view_send.visible = Share.can_send()
	_label_button(view_save, Texts.get_text(view_failed if view_failed.begins_with("save") else "saved" if view_saved else "save_photo"), not view_busy and not view_saved)
	_label_button(view_send, Texts.get_text("send_failed" if view_failed == "send_failed" else "send_photo"), not view_busy)
	var row := [view_save, view_send].filter(func(b: TextureButton) -> bool: return b.visible)
	var w := -6.0 * u
	for b: TextureButton in row:
		w += b.size.x + 6 * u
	if row.size() > 1 and w > main.view_px.x - 8 * u:   # 못 한 이유가 길어 좁은 화면에 둘이 안 들어가면, 그 글이 있는 동안 그 단추만 둔다
		var other: TextureButton = view_save if view_failed == "send_failed" else view_send
		other.visible = false
		row.erase(other)
		w -= other.size.x + 6 * u
	var x: float = (main.view_px.x - w) * 0.5
	for b: TextureButton in row:
		b.position = Vector2(x, view_bar_y).round()
		x += b.size.x + 6 * u


## '이 사진으로 바꾸기': 방금 찍은 사진을 도감에 남긴다. 먼저 있던 사진은 없어진다.
func swap_photo() -> void:
	var id: String = page_sp["id"]
	collection.swap_shot(id, view_slot, just["rec"])
	PhotoStore.save(collection.path, id, view_slot, just["photo"])
	collection.save()
	photos[view_slot].texture = view_photo.texture
	just = {}
	view_note = "swapped"
	_lay_view()
	main.sound.play("sfx_plate_on")


## 크게 보고 있는 사진을 엽서 한 장으로 만든다. 폰에서 0.5초쯤 걸려서 다른 스레드에서 하고, 그동안 화면은 그대로 움직인다.
## 결과: PNG. 사진이 없으면 비어 있다.
func _postcard() -> PackedByteArray:
	var photo: Image = just["photo"] if _is_just() else PhotoStore.load_photo(collection.path, page_sp["id"], view_slot)
	if photo == null:
		return PackedByteArray()
	var paper := DexPages.postcard_paper(page_sp, view_slot, _view_rec())
	var out := [PackedByteArray()]
	var job := WorkerThreadPool.add_task(func() -> void: out[0] = DexPages.postcard(paper, photo).save_png_to_buffer(), true, "postcard")
	while not WorkerThreadPool.is_task_completed(job):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(job)
	return out[0]


func _postcard_name() -> String:
	return "%s %s %s" % ["새바라기" if Texts.ko() else "NearWings", Texts.name(page_sp), DexPages.slot_label(page_sp, view_slot, _view_rec())]


func save_postcard() -> void:
	var n := view_n
	var file_name := _postcard_name()
	view_busy = true
	_lay_view_buttons()
	var png := await _postcard()
	var ok := not png.is_empty() and (await Share.save(png, file_name)) != ""
	var why := "save_denied" if Share.denied and not png.is_empty() else "save_failed"
	main.sound.play("sfx_plate_on" if ok else "sfx_photo_empty")
	if n == view_n:
		view_saved = ok
		_card_done("" if ok else why)
	elif not ok:   # 그사이에 사진을 닫았거나 넘겼다
		main.notice.say(Texts.get_text(why))


func send_postcard() -> void:
	var n := view_n
	var file_name := _postcard_name()
	main.sound.play("sfx_dex_card")
	view_busy = true
	_lay_view_buttons()
	var png := await _postcard()
	if n == view_n:   # 그사이에 사진을 닫았으면 공유 창을 열지 않는다
		_card_done("" if not png.is_empty() and Share.send(png, file_name, Texts.get_text("send_photo")) else "send_failed")


## 엽서를 다 만들었다. failed: 못 했으면 단추에 잠깐 적을 말 (다시 눌러 볼 수 있다).
func _card_done(failed: String) -> void:
	view_busy = false
	view_failed = failed
	view_fail_left = VIEW_FAIL_SEC
	_lay_view_buttons()


func hide_view() -> void:
	view_on = false
	view_n += 1
	just = {}
	if view_note == "swapped":   # 뒤의 사진 쪽에도 바꾼 사진의 날짜를 적는다
		_render_page(page_sp, false)
	main.sound.play("sfx_plate_off")


func _clear_view() -> void:
	view_on = false
	view_n += 1
	just = {}
	viewer.visible = false


func _on_view_input(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and view_on) or ev.canceled:
		return
	if ev.pressed:
		press_at = ev.global_position
		return
	var d: Vector2 = ev.global_position - press_at
	if d.length() <= UiStyle.dp(UiStyle.SLIP_DP, App.density()):
		hide_view()
	elif _is_flip(d):
		next_view(1 if d.x < 0.0 else -1)


func _move_view(delta: float) -> void:
	if view_failed != "":
		view_fail_left -= delta
		if view_fail_left <= 0.0:
			view_failed = ""
			_lay_view_buttons()
	if viewer.visible:
		viewer.modulate.a = move_toward(viewer.modulate.a, float(view_on), delta / VIEW_SEC)
		viewer.visible = view_on or viewer.modulate.a > 0.0
