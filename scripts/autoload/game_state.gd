extends Node
## 게임 전체에서 공유하는 상태 (선택한 모드, 참가 인원 등).
## 프로젝트 설정 > 자동 로드에 "GameState" 이름으로 등록되어 있어요.

enum Mode { FREE_FOR_ALL, TEAM_2V2, COOP }

const MAX_PLAYERS := 4

## 말 색 팔레트 (CUSTOMIZE 화면에서 고름). 바다 화면에 어울리게 채도를 살짝 낮춘 색들이에요.
## 같은 방에서 여러 명이 같은 색을 골라도 돼요. (CPU는 처음 들어올 때 안 겹치는 색을 받아요)
const PALETTE := [
	Color("ff7a6b"), Color("ffad7a"), Color("f0d49a"), Color("d6a560"), Color("b5e48c"), Color("4fe0c8"),
	Color("6cb8ff"), Color("3d7bd9"), Color("b49cff"), Color("e88aa8"), Color("eafffa"), Color("8a9bb0"),
	Color("f0b323"), Color("343a4a"),      # 황금 · 흑진주: 도전 과제 보상 (feats.gd 의 "color" 번호 12 · 13)
]
const PALETTE_NAMES := ["Coral", "Peach", "Sand", "Amber", "Lime", "Mint", "Sky", "Ocean", "Lavender", "Rose", "Pearl", "Slate", "Gold", "Black Pearl"]
## 자리별 기본 색 순서 (산호, 모래, 민트, 라벤더 ...)
const DEFAULT_COLOR_ORDER := [0, 2, 5, 8, 6, 9, 4, 1, 3, 7, 10, 11]

## 꾸미기 아이템. 종류마다 하나씩만 낄 수 있어요 (모자 하나 + 무늬 하나 + 장식품 하나 + 옷 하나).
const COSMETIC_CATEGORIES := ["hat", "pattern", "accessory", "outfit"]
const COSMETICS := {
	"hat": ["party_hat", "top_hat", "crown", "beanie"],
	"pattern": ["stripes", "diamond"],
	"accessory": ["scarf", "sunglasses", "pearl_necklace"],
	"outfit": ["red_cape", "swim_ring", "coat"],
}
const COSMETIC_NAMES := {
	"party_hat": "Birthday Hat", "top_hat": "Top Hat", "crown": "Crown", "beanie": "Beanie",
	"stripes": "Stripes", "diamond": "Diamond",
	"scarf": "Scarf", "sunglasses": "Sunglasses", "pearl_necklace": "Pearl Necklace",
	"red_cape": "Red Cape", "swim_ring": "Swim Ring", "coat": "Coat",
}
## 감정 표현 (보드에서 T). 앞 8개는 처음부터, 뒤 6개는 도전 과제 보상 (scripts/autoload/feats.gd)
const EMOTES := ["wave", "laugh", "cry", "angry", "tease", "dance", "shock", "sleep", "spin", "rocket", "flat", "rich", "kraken", "bow"]
const EMOTE_NAMES := {"wave": "Hello!", "laugh": "LOL", "cry": "Waaah", "angry": "Grrr", "tease": "Nyah nyah", "dance": "Groove", "shock": "Gasp!", "sleep": "Snooze",
	"spin": "Whirlwind", "rocket": "Blast Off", "flat": "Pancake", "rich": "Coin Shower", "kraken": "Kraken Dance", "bow": "Royal Bow"}
const EMOTE_SLOTS := 6
const EMOTES_FIRST := ["wave", "laugh", "tease", "cry", "dance", "angry"]

## true 로 바꾸면 종류와 상관없이 전체에서 아이템 하나만 낄 수 있어요
const ONE_ITEM_TOTAL := false

const MODE_NAMES := {
	Mode.FREE_FOR_ALL: "FREE-FOR-ALL",
	Mode.TEAM_2V2: "2 VS 2",
	Mode.COOP: "CO-OP",
}

## 메인화면에서 고른 모드 (Mode 값)
var selected_mode: int = Mode.FREE_FOR_ALL

## 보드 고르기에서 고른 보드 id (예: "sunken_island")
var selected_board: String = "sunken_island"

## 온라인 보드: 방장이 정한 씨앗 (모든 PC 가 같은 판을 진행)
var board_online := false
var board_seed := 0

## 다른 화면에서 메인화면으로 돌아올 때 바로 열 화면 ("mg_lobby" = 미니게임 로비). 메인화면이 읽고 비움
var rejoining := false      ## 다음에 여는 보드는 하던 판을 따라잡는 것 (scripts/ui/rejoin.gd)
var rejoin: Node            ## 끊긴 판으로 다시 들어가기
var return_to := ""

## 튜토리얼 진행 중인지 (메인화면 TUTORIAL → 튜토리얼 보드 끝까지)
var tutorial_active := false

## 개발용 자동 점검에서만 씀: 내 말도 CPU처럼 알아서 진행 / 모든 카드 시연 / 라운드 수 제한
var debug_autoplay := false
var debug_showcase := false
var debug_round_limit := 0
var debug_again := 0        ## 다시 하기로 이어 간 판 수
var debug_auto_minigames := false   ## 미니게임에서 내 몫도 자동으로 (튜토리얼 점검용)

## 로비 자리 4개. 빈자리는 {} (빈 딕셔너리)
##   {"kind": "host", "color": 0~11, "hat": "crown", ...}   방장(나), color = PALETTE 번호, 꾸미기는 종류별 아이템 id
##   {"kind": "cpu", "level": 0~2, "color": 0~11}   CPU (0 쉬움, 1 보통, 2 어려움)
##   {"kind": "friend", "name": "..."}  스팀 친구 (스팀 연동 후)
var players: Array[Dictionary] = [{}, {}, {}, {}]


## 이 PC가 조작하는 자리 (오프라인·방장 = 0, 온라인 손님 = 방장이 정해 준 자리)
var my_slot := 0
## 온라인으로 들어오기 전 내 말 꾸미기 (손님일 때 방장에게 보내고, 나가면 되돌림)
var my_profile := {}


const NICK_MAX := 12

## 사람 플레이어가 정한 이름 (없으면 "")
func nick(slot: int) -> String:
	return clean_nick(String(players[slot].get("nick", "")))


static func clean_nick(t: String) -> String:
	t = t.strip_edges().replace("\n", " ")
	return t.substr(0, NICK_MAX)


## 내 말 꾸미기 (색 + 아이템 + 이름)만 꺼냄
## 2:2 팀 ("A" / "B"). 대기화면에서 자유롭게 바꿈 (안 정했으면 1·2P = A, 3·4P = B)
func team_of(slot: int) -> String:
	var t := String(players[slot].get("team", ""))
	if t == "A" or t == "B":
		return t
	return "A" if slot < 2 else "B"


## 새로 들어온 자리의 팀: 원래 팀(1·2P / 3·4P)이 이미 둘이면 다른 팀으로
func seat_team(slot: int) -> void:
	players[slot].erase("team")
	var t := team_of(slot)
	if team_count(t) > 2:
		players[slot]["team"] = "B" if t == "A" else "A"


func team_count(t: String) -> int:
	var n := 0
	for i in MAX_PLAYERS:
		if not players[i].is_empty() and team_of(i) == t:
			n += 1
	return n


func profile(slot: int) -> Dictionary:
	var p: Dictionary = players[slot]
	var out := {"color": int(p.get("color", 0)), "team": team_of(slot)}
	if nick(slot) != "":
		out["nick"] = nick(slot)
	for c in COSMETIC_CATEGORIES:
		if p.has(c):
			out[c] = String(p[c])
	return out


## 네트워크로 받은 자리 정보 정리 (JSON 숫자는 실수라서 정수로)
static func clean_slot(d: Dictionary) -> Dictionary:
	var out := d.duplicate()
	for k in ["color", "level", "peer"]:
		if out.has(k):
			out[k] = int(out[k])
	return out


## 온라인에서 나와 혼자로 (내 말 꾸미기는 그대로)
func restore_offline() -> void:
	var me := {"kind": "host", "color": 0}
	if not my_profile.is_empty():
		me.merge(my_profile, true)
		me["kind"] = "host"
	players = [me, {}, {}, {}]
	my_slot = 0


## 손님: 방장이 보낸 "보드 시작" 소식대로 (로비에서 · 결과 화면의 다시 하기에서)
func apply_go(d: Dictionary) -> void:
	selected_board = String(d.get("board", "sunken_island"))
	set_mode(int(d.get("mode", 0)))
	board_seed = int(d.get("seed", 1))
	board_online = true
	var ps: Array = d.get("players", [])
	if ps.is_empty():
		return
	for i in MAX_PLAYERS:
		players[i] = clean_slot(ps[i]) if i < ps.size() and typeof(ps[i]) == TYPE_DICTIONARY else {}
		if int(players[i].get("peer", -1)) == Net.my_id and String(players[i].get("kind", "")) == "friend":
			my_slot = i


## 방장: 이 이름표를 가진 친구의 자리 (-1 = 없음)
func slot_of_uid(uid: String) -> int:
	if uid != "":
		for i in MAX_PLAYERS:
			if String(players[i].get("kind", "")) == "friend" and String(players[i].get("uid", "")) == uid:
				return i
	return -1


func reset_lobby() -> void:
	# 내 색과 꾸미기는 방을 새로 만들어도, 게임을 껐다 켜도 그대로
	var me := {"kind": "host", "color": 0}
	me.merge(Settings.look, true)
	if not players[0].is_empty():
		me = players[0].duplicate()
		me["kind"] = "host"
	var saved := clean_nick(Settings.nickname)
	if saved != "":
		me["nick"] = saved
	players = [me, {}, {}, {}]
	my_slot = 0


## 내 말 꾸미기를 저장 (다음에 켰을 때도 그대로)
func save_look() -> void:
	var p: Dictionary = players[my_slot]
	var out := {"color": int(p.get("color", 0))}
	for c in COSMETIC_CATEGORIES:
		if p.has(c):
			out[c] = String(p[c])
	if out.hash() != Settings.look.hash():
		Settings.look = out
		Settings.save_settings()


func equip(slot: int, category: String, item_id: String) -> void:
	if ONE_ITEM_TOTAL:
		for c in COSMETIC_CATEGORIES:
			players[slot].erase(c)
	players[slot][category] = item_id


func unequip(slot: int, category: String) -> void:
	players[slot].erase(category)


func equipped(slot: int, category: String) -> String:
	return str(players[slot].get(category, ""))


## 말 그림에 넘길 꾸미기 정보 {"hat": "crown", ...}
func look(slot: int) -> Dictionary:
	var out := {}
	for c in COSMETIC_CATEGORIES:
		var v := equipped(slot, c)
		if v != "":
			out[c] = v
	return out


## 아직 아무도 안 쓰는 색 중 첫 번째 (기본 순서대로)
func first_free_color() -> int:
	for c in DEFAULT_COLOR_ORDER:
		if color_owner(c) == -1:
			return c
	return 0


## 그 색을 쓰는 자리 번호 (없으면 -1)
func color_owner(color_idx: int) -> int:
	for i in players.size():
		if not players[i].is_empty() and int(players[i].get("color", -1)) == color_idx:
			return i
	return -1


func filled_count() -> int:
	var n := 0
	for p in players:
		if not p.is_empty():
			n += 1
	return n


## 시작할 수 있는지: 개인전·협동은 2명 이상, 2:2 팀전은 4명 모두
func can_start() -> bool:
	if selected_mode == Mode.TEAM_2V2:
		return filled_count() == MAX_PLAYERS and team_count("A") == 2 and team_count("B") == 2
	return filled_count() >= 2


func set_mode(mode: int) -> void:
	selected_mode = mode


func get_mode_name(mode: int = -1) -> String:
	if mode < 0:
		mode = selected_mode
	return MODE_NAMES.get(mode, "?")


func player_color(slot: int) -> Color:
	var p: Dictionary = players[slot]
	if p.is_empty():
		return PALETTE[DEFAULT_COLOR_ORDER[slot]]
	return PALETTE[int(p.get("color", 0)) % PALETTE.size()]


# ── 게임 끄기 · 화면 옮기기 (멈춤 방지) ─────────────────────────
## 창 X 버튼도 여기서 처리 (설정 저장 후 바로 끔)
func _ready() -> void:
	_make_rejoin.call_deferred()


func _make_rejoin() -> void:
	rejoin = load("res://scripts/ui/rejoin.gd").new()
	add_child(rejoin)


func _enter_tree() -> void:
	get_tree().set_auto_accept_quit(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()


## 게임 종료: 설정을 저장하고 바로 끔.
## 내보낸 게임(Windows)에서는 엔진 정리 단계에서 창이 멈춘 채 안 닫히는 일이 있어 프로세스를 곧바로 끝냄
func quit_game() -> void:
	Settings.save_settings()
	if OS.has_feature("template") and not OS.has_feature("editor"):
		OS.kill(OS.get_process_id())
		return
	get_tree().quit()


var _loading_layer: CanvasLayer
var _loading: Control
var _goto_no := 0
const BOARD_NAMES := {"palm_shore": "PALM SHORE", "sunken_island": "SUNKEN ISLAND"}


## 다른 화면으로: 나침반이 도는 "불러오는 중..." 화면을 띄우고, 다음 화면은 뒤에서 미리 불러온 뒤 바꿈.
## board_map 을 주면 그 맵의 무거운 계산도 뒤에서 여러 코어로 미리 해 둠 (예전엔 까만 화면으로 몇 초씩 멈춰 있었음)
func goto_scene(path: String, board_map: String = "") -> void:
	var tree := get_tree()
	tree.paused = false
	_goto_no += 1
	var my_no := _goto_no
	var t0 := Time.get_ticks_msec()
	Net.hold = true
	Net.be_patient()
	if _loading_layer == null:
		_loading_layer = CanvasLayer.new()
		_loading_layer.layer = 120
		_loading = load("res://scripts/ui/loading_screen.gd").new()
		_loading_layer.add_child(_loading)
		add_child(_loading_layer)
	_loading.open(tr(BOARD_NAMES.get(board_map, "")) if BOARD_NAMES.has(board_map) else "")
	_loading_layer.visible = true
	await tree.process_frame
	# 가려진 옛 화면은 그리지 않음 (불러오는 데 힘을 다 쓰게)
	if tree.current_scene is CanvasItem:
		(tree.current_scene as CanvasItem).visible = false
	tree.root.disable_3d = true
	await tree.process_frame
	if ResourceLoader.load_threaded_request(path, "", true) == OK:   # 하위 리소스도 여러 스레드로
		var pr := []
		while ResourceLoader.load_threaded_get_status(path, pr) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_loading.progress = float(pr[0]) * (0.45 if board_map != "" else 0.9)
			await tree.process_frame
	var ps := ResourceLoader.load_threaded_get(path) as PackedScene
	if board_map != "":
		var Prep := load("res://scripts/world3d/board_prep.gd")
		Prep.begin(board_map)
		while not Prep.is_ready(board_map):
			_loading.progress = minf(_loading.progress + 0.006, 0.85)
			await tree.process_frame
	if OS.is_debug_build() and OS.get_environment("LOADLAG") != "":      # 시험용: 느린 PC 흉내
		await tree.create_timer(float(OS.get_environment("LOADLAG"))).timeout
	tree.root.disable_3d = false
	_loading.progress = 0.92
	if OS.is_debug_build():
		print("OPEN %s prepared %dms" % [path.get_file(), Time.get_ticks_msec() - t0])
	for i in 3:
		await tree.process_frame
	if ps:
		tree.change_scene_to_packed(ps)
	else:
		tree.change_scene_to_file(path)
	# 새 화면이 자리 잡을 때까지 가렸다가 치움 (새 화면은 자기 페이드로 밝아짐).
	# 보드는 그래픽 준비(prewarm)가 끝날 때까지 기다림
	for i in 4:
		await tree.process_frame
	if my_no == _goto_no:
		Net.hold = false
	if OS.is_debug_build():
		print("OPEN %s scene up %dms" % [path.get_file(), Time.get_ticks_msec() - t0])
	while my_no == _goto_no and tree.current_scene and tree.current_scene.get("warming") == true:
		_loading.progress = 1.0
		await tree.process_frame
	if my_no == _goto_no:       # 그 사이 또 다른 화면으로 옮기는 중이면 그쪽이 치움
		_loading_layer.visible = false
