extends Node3D
## 보드 위 게임 진행 공통 부분 (튜토리얼 보드와 진짜 게임이 같이 씀).
##   - 3D 보드 세상, 말, 카메라 (차례인 말을 가까이 따라감)
##   - 차례: 주사위 → 이동 (갈림길 고르기, START 보너스, 트로피 칸은 지나가도 멈춰서 물어봄) → 칸 효과
##   - 규칙: 동전 · 트로피 (숫자는 scripts/board/rules.gd), 찬스 카드, 상점, 미니게임(지금은 임시 순위)
##   - 화면: 이름표(동전·트로피), 칸 안내판, 주사위 버튼, 갈림길 화살표, 물어보는 창, 결과 화면
## 상속: scripts/tutorial_board.gd (튜토리얼), scripts/board_game.gd (진짜 게임)

const Rules := preload("res://scripts/board/rules.gd")
const Minigames := preload("res://scripts/minigames/registry.gd")
const BoardWorld := preload("res://scripts/world3d/board_world.gd")
const Pawn3D := preload("res://scripts/world3d/pawn3d.gd")
const Dice3D := preload("res://scripts/world3d/dice3d.gd")
const TutorialOverlay := preload("res://scripts/ui/tutorial_overlay.gd")
const PathArrow := preload("res://scripts/ui/path_arrow.gd")
const CargoCrate := preload("res://scripts/ui/cargo_crate.gd")
const PauseMenu := preload("res://scripts/ui/pause_menu.gd")
const MinigameIntro := preload("res://scripts/minigames/minigame_intro.gd")
const PirateFonts := preload("res://scripts/ui/pirate_fonts.gd")
const CARD_TEX := preload("res://textures/tiles/card_chance.png")
const COIN_TEX := preload("res://textures/ui/hud/coin.png")   ## 상태창과 같은 닻 동전
const TROPHY_TEX := preload("res://textures/ui/trophy.png")
const HEART_TEX := preload("res://textures/ui/hud/heart.png")
const HEART_EMPTY_TEX := preload("res://textures/ui/hud/heart_empty.png")
const POTION_TEX := preload("res://textures/ui/coop/potion.png")
const SHIELD_TEX := preload("res://textures/ui/coop/shield.png")
## 아이템 사진 (tools/render_item_icons.gd 로 3D 모델을 찍은 것)
const ITEM_TEX := {
	"potion": preload("res://textures/ui/items/potion.png"),
	"shield": preload("res://textures/ui/items/shield.png"),
	"dice": preload("res://textures/ui/items/dice.png"),
	"scroll": preload("res://textures/ui/items/scroll.png"),
	"conch": preload("res://textures/ui/items/conch.png"),
	"oxygen": preload("res://textures/ui/items/oxygen.png"),
	"net": preload("res://textures/ui/items/net.png"),
	"golden_dice": preload("res://textures/ui/items/golden_dice.png"),
	"diving_bell": preload("res://textures/ui/items/diving_bell.png"),
	"kraken_horn": preload("res://textures/ui/items/kraken_horn.png"),
	"mermaid_tear": preload("res://textures/ui/items/mermaid_tear.png"),
	"pirate_hook": preload("res://textures/ui/items/pirate_hook.png"),
	"bear_trap": preload("res://textures/ui/items/bear_trap.png"),
}
const GOLD := Color("ffcf4a")
const DICE_ATLAS := preload("res://textures/dice/dice_atlas.png")
const SHOP_TEX := {
	"wall": preload("res://textures/ui/shop/wall.png"),
	"awning": preload("res://textures/ui/shop/awning.png"),
	"counter": preload("res://textures/ui/shop/counter.png"),
	"slot": preload("res://textures/ui/shop/slot.png"),
	"sign": preload("res://textures/ui/shop/sign.png"),
	"tag": preload("res://textures/ui/shop/tag.png"),
	"shutter": preload("res://textures/ui/shop/shutter.png"),
	"button": preload("res://textures/ui/shop/button.png"),
	"awning_shadow": preload("res://textures/ui/shop/awning_shadow.png"),
	"lantern": preload("res://textures/ui/shop/lantern.png"),
	"glow": preload("res://textures/ui/shop/glow.png"),
}
const MAIN_MENU := "res://scenes/main_menu.tscn"
const Prewarm := preload("res://scripts/world3d/prewarm.gd")
const CurtainShader := preload("res://shaders/curtain.gdshader")
const AUC_NUM_FONT := preload("res://fonts/Poppins-Bold.ttf")   ## 경매 숫자: 또렷한 고딕

const PEARL := Color("eafffa")
const AQUA := Color("7ff0db")
const DEEP := Color("05302c")
const PAWN_SCALE := 1.7            ## 말 키 (미터)
const CLOSE := Vector3(0, 3.4, 6.2)   ## 말 가까이 볼 때 카메라 위치 (말 기준)
const ZOOM_MIN := 0.55
const ZOOM_MAX := 4.5
const TILE_ZOOM := 1.15            ## 칸을 강조할 때 늘 같은 거리 (칸 크기가 화면에서 늘 같게)
const DICE_H := 3.4                ## 말 위 주사위 높이
const HOP_TIME := 0.3

var world: BoardWorld
var _pawns: Array = []        ## {slot, name, color, cpu, team, node, spot, tile, prev, chip, coins, hearts}
var _camera: Camera3D
var _focus := Vector3.ZERO    ## 카메라가 바라보는 점
var _zoom := 1.0              ## 1 = 가까이, 클수록 멀리
var _zoom_goal := -1.0        ## 휠 줌 목표 (-1 = 없음). _zoom 이 매 프레임 이쪽으로 부드럽게 따라감
const ZOOM_SMOOTH := 9.0      ## 휠 줌 따라가는 빠르기 (클수록 빨리 붙음)
var _cine := 0.0              ## 0..1: 연출용 카메라(_cine_xf)로 넘어간 정도
var _cine_xf := Transform3D()
var _roll := 0.0              ## 화면 기울기 (급회전 때 배가 기우는 느낌)
var _follow: Node3D = null    ## 이 말을 카메라가 따라감
var _yaw := 0.0               ## 카메라가 말 둘레를 돈 각도 (0 = 남쪽에서 북쪽을 봄)
var _yaw_goal := 0.0
var _yaw_vel := 0.0           ## 자동 회전 속도 (갑자기 돌거나 멈추지 않게)
var _yaw_user := 0.0          ## 오른쪽 버튼으로 더 돌려 본 각도 (좌우)
var _pitch_user := 0.0        ## 오른쪽 버튼으로 더 기울여 본 각도 (위아래)
var _look_hold := 0.0         ## 손으로 돌린 뒤 이 시간 동안은 그대로 둠
var _wheel_zoom := false      ## 지금 거리가 휠로 맞춘 것인지
var _pref_zoom := -1.0        ## 휠로 맞춘 거리 (다음 차례에도 이어 씀, 해변 레이스)
var _yaw_key := ""            ## 마지막으로 방향을 잰 칸 (칸이 바뀔 때만 다시 잼)
var _cam_tween: Tween
var _ui: CanvasLayer
var _root: Control
var _chips: Control
var _my_pawn_btn: Button
var _emo_btn: Button
var _emotes: EmoteLayer          ## 감정 표현 (T)
var _result: ResultBoard         ## 최종 순위 창
var _start_marker: Control
var _screen_marker: Control
var _legend: PanelContainer
var _overlay
var _pause: Control
var _fade: ColorRect
var _title: Label
var _intro_done := false
var _focused := false
var _dragging := false

# 차례 진행 상태
var _dice: Dice3D
var _dice_btn: Button
var _click_hint: Label
var _steps_label: Label
var _turn_pawn: Dictionary = {}
var _awaiting_roll := false
var _dice_hit := false
var _last_roll := 0
var _steps_left := 0
var _choosing := false
var _choice := -1
var _forced_next := -1
var _arrows: Array = []
var _course_arrows: Array = []   ## 조타륜: 모두가 갈 방향을 잠깐 보여 주는 화살표 (누를 수 없음)
var _landed := false
var _shop_open := false
var _shop_panel: Control
var _shop_close: Button
var _shop_buy: Button
var _shop_buys: Array = []
var _popup_root: Control

# 규칙 상태
var _rng := RandomNumberGenerator.new()
var _round := 0
var _round_label: Label
var _voyage: VoyageLog
var _cmd_bar: HBoxContainer
var _roll_btn: Button
var _vignette: Control
var _face_vps: Node
var _crew_cards: Array = []
var _game_over := false
var _winner: Dictionary = {}
var _tile_mods := {}          ## 칸 → "coin_plus" / "coin_minus" (찬스 카드로 바뀐 칸)
var _legend_box: VBoxContainer
var _dialog_open := false
var _dialog_buttons: Array = []
var _dialog_panel: Control
var _dialog_choice := -1
var _picking_tile := false
var _pick_drag := false
## 플레이어가 직접 끌거나 줌해서 보고 있는 중: 남의 차례가 와도 카메라를 빼앗지 않음
var _free_view := false
var _pick_allowed: Array = []   ## 비어 있지 않으면 이 칸들만 고를 수 있음 (덫 해체)
var _picked_tile := -1
var _hover_tile := -1
var _pick_marker: MeshInstance3D
var _tile_catcher: Control

# 튜토리얼·점검용으로 결과를 미리 정해 둘 수 있음
var rig_ranking: Array = []   ## 다음 미니게임 순위 (pawn 목록)
var rig_card := ""            ## 다음 찬스 카드 id
var shop_price_mult := 1      ## 상점 가격 배수 (크라켄이 상점을 습격하면 2)
var rig_minigame := ""        ## 다음 미니게임 id ("" = 랜덤)
var rig_chest := -1           ## 개발용: 크라켄의 보물상자 결과 (1 = 보물, 0 = 크라켄, -1 = 확률대로)
var force_shop_stock: Array = []   ## 점검 · 촬영용: 다음 상점 진열을 이걸로
var shot_hint := ""           ## 자동 스크린샷용: 지금 보여 주는 장면 이름


func _ready() -> void:
	_rng.randomize()
	_aux_rng.randomize()
	_online = Net.is_online() and GameState.board_online
	if _online:
		_rng.seed = GameState.board_seed   # 모두 같은 씨앗 → 같은 주사위 · 크라켄 · 카드
		Net.message.connect(_on_board_net)
		Net.peer_left.connect(_on_board_peer_left)
		Net.room_closed.connect(_on_board_lost.bind("The host closed the room."))
		Net.disconnected.connect(_on_board_lost.bind("Lost connection to the server."))
	world = BoardWorld.new()
	world.map_id = map_id()
	add_child(world)
	_setup_pawns()
	if _online and Net.is_host():      # 시작하는 사이에 나간 친구는 처음부터 자동으로
		for q in _pawns:
			var pe := int(GameState.players[int(q["slot"])].get("peer", -1))
			if pe >= 0 and not Net.peers.has(pe):
				_departed[int(q["slot"])] = true
	if _online and Net.is_guest():
		Settings.set_last_room(Net.code)      # 게임이 꺼져도 다시 들어올 수 있게
		if GameState.rejoining:
			_replay_begin()
	GameState.rejoining = false
	_dice = Dice3D.new()
	add_child(_dice)
	_camera = Camera3D.new()
	_camera.fov = 50.0
	_camera.far = 400.0
	var attrs := CameraAttributesPractical.new()
	attrs.dof_blur_far_enabled = true
	attrs.dof_blur_far_distance = 22.0
	attrs.dof_blur_far_transition = 18.0
	attrs.dof_blur_amount = 0.05
	_camera.attributes = attrs
	add_child(_camera)
	_camera.make_current()
	_build_ui()
	_pearl_setup()
	_warm_then_intro()


var warming := false        ## 그래픽 준비 중 (불러오는 화면이 이게 끝날 때까지 가려 줌)


## 까만 화면 뒤에서 그래픽 준비를 끝내고 시작 (주사위 · 카드 · 폭발이 처음 나올 때 툭 끊기지 않게)
func _warm_then_intro() -> void:
	warming = true
	await Prewarm.run(self, _camera, [], true)
	warming = false
	if is_inside_tree():
		_intro()


# ── 다시 들어오기 (scripts/ui/rejoin.gd) ──────────────────────
## 방장은 손님들에게 알린 것(고른 것 · 미니게임 결과 · 차례 끝 상태)을 처음부터 다 적어 둠(_log).
## 돌아온 손님은 같은 씨앗으로 판을 처음부터 아주 빠르게 다시 진행하면서 그 기록을 차례대로 먹음(_feed).
## 상태만 베껴 오면 바닥 그림 · 덫 · 촉수 같은 게 빠지기 쉬운데, 같은 길을 그대로 밟으므로 화면까지 똑같아짐.
## 방장과 같은 차례까지 따라오면 그 차례가 끝나는 순간 자기 말을 돌려받음.
const REPLAY_SPEED := 60.0
var _log: Array = []        ## 방장: 손님들에게 알린 것 전부
var _catch := {}            ## 방장: 돌아오는 중인 손님 peer → {slot, n: 마지막으로 따라온 차례, on: 기록을 보냈는지}
var _syncing := -1          ## 방장: 지금 답을 기다리는 차례 번호
var _replay := false        ## 손님: 따라잡는 중
var _feed: Array = []       ## 손님: 아직 안 먹은 기록
var _feed_open := false     ## 다음 차례 끝까지 먹어도 되는지
var _fed := false           ## 기록을 받았는지
var _re_ans := {}           ## 차례 번호 → "re_go" 더 따라오기 / "re_live" 내 말을 돌려받음
var _mg_done := {}          ## 몇 번째 미니게임 → [등수 순서, 순위, 난수 자리]
var _replay_keep := {}
var _game_t := 0.0


func _replay_begin() -> void:
	_replay = true
	_replay_keep = {"mute": AudioServer.is_bus_mute(0), "fps": Engine.max_fps, "vsync": DisplayServer.window_get_vsync_mode(), "t": Time.get_ticks_msec()}
	AudioServer.set_bus_mute(0, true)
	Net.to_host({"k": "re_ready"})


## 매 프레임: 빠르게 · 소리 없이 · 그리지 않고
func _replay_tick() -> void:
	if warming:
		return
	if not get_tree().root.disable_3d:      # 그래픽 준비가 끝난 뒤부터
		get_tree().root.disable_3d = true
		Engine.max_fps = 0
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.time_scale = REPLAY_SPEED
	var goal := _sync_n
	for d: Dictionary in _feed:
		if String(d.get("k", "")) == "bd_sync":
			goal = maxi(goal, int(d.get("n", 0)))
	var note := tr("Catching up with your friends…")
	if _fed and goal <= _sync_n:
		note = tr("Your friends are in a minigame. You'll join right after it.") if _replay_mg else tr("Almost there. You'll join when this turn ends.")
	GameState.rejoin.follow(0.15 + 0.85 * (float(_sync_n) / maxf(1.0, goal)) if _fed else 0.1, note)


var _replay_mg := false


func _replay_end(live: bool = true) -> void:
	if not _replay:
		return
	_replay = false
	Engine.time_scale = 1.0
	AudioServer.set_bus_mute(0, bool(_replay_keep["mute"]))
	Engine.max_fps = int(_replay_keep["fps"])
	DisplayServer.window_set_vsync_mode(_replay_keep["vsync"])
	get_tree().root.disable_3d = false
	if live:
		_feed_open = true
		_pump()
		_dec_q.erase(GameState.my_slot)
		_focus_my_pawn()      # 돌아오면 먼저 내 말부터
		if OS.is_debug_build():
			print("REJOIN live at sync %d (round %d) after %d ms" % [_sync_n, _round, Time.get_ticks_msec() - int(_replay_keep["t"])])
	GameState.rejoin.done()


## 기록을 다음 차례 끝까지 먹음 (한꺼번에 다 먹으면 뒷 차례의 결정을 앞 차례에서 써 버릴 수 있음)
func _pump() -> void:
	while _feed_open and not _feed.is_empty():
		var d: Dictionary = _feed.pop_front()
		_board_msg(0, d)
		if _replay and String(d.get("k", "")) == "bd_sync":
			_feed_open = false


## 손님: 이 차례까지 따라왔는데 방장이 보낸 뒷 차례가 더 없으면 방장에게 묻고 답을 기다림
func _replay_ask(n: int) -> void:
	if _feed.any(func(d: Dictionary) -> bool: return String(d.get("k", "")) == "bd_sync"):
		_feed_open = true
		_pump()
		return
	Net.to_host({"k": "bd_ack", "n": n})
	while is_inside_tree() and _online and not _re_ans.has(n):
		await get_tree().process_frame
	if _re_ans.get(n, "") == "re_live":
		_replay_end()
	else:
		_feed_open = true
		_pump()


## 방장: 손님들에게 알리고 적어 둠
func _tell(d: Dictionary) -> void:
	Net.broadcast(d)
	if Net.is_host():
		_log.append(d)


## 방장: 판 도중에 누가 방에 들어옴 → 하던 사람이면 자리를 찾아 줌
func _on_rejoin_hello(from: int, d: Dictionary) -> void:
	if String(d.get("ver", "")) != Net.BUILD:
		Net.send_to(from, {"k": "old_ver", "ver": Net.BUILD})
		return
	var slot := GameState.slot_of_uid(String(d.get("uid", "")))
	if slot < 0:
		Net.send_to(from, {"k": "playing"})
		return
	for pe in _catch.keys():      # 돌아오다 또 끊긴 옛 연결
		if int(_catch[pe]["slot"]) == slot and int(pe) != from:
			_catch.erase(pe)
			Net.kick(int(pe))
	if not _departed.has(slot):      # 방장이 아직 끊긴 줄 모르고 있었음 (인터넷 주소가 바뀐 경우 등)
		var old := int(GameState.players[slot].get("peer", -1))
		if old != from:
			Net.kick(old)
		_gone(slot)
	_catch[from] = {"slot": slot, "n": -1, "on": false}
	if OS.is_debug_build():
		print("REJOIN host: slot %d is back as peer %d (sync %d)" % [slot, from, _sync_n])
	if _ended or _game_over:
		Net.send_to(from, {"k": "re_wait"})
		return
	Net.send_to(from, {"k": "re_ok", "slot": slot, "board": GameState.selected_board, "seed": GameState.board_seed, "mode": GameState.selected_mode,
		"scene": scene_file_path, "players": GameState.players, "lim": GameState.debug_round_limit})


## 방장: 이 자리 사람이 없음 → 자동으로. 서버가 그 연결 번호를 다른 사람(다시 들어온 본인 포함)에게 또 줄 수 있어서 번호도 지워 둠
func _gone(slot: int) -> void:
	_departed[slot] = true
	GameState.players[slot]["peer"] = 900 + slot


## 방장: 따라온 손님에게 자기 말을 돌려줌
func _hand_back(peer: int, n: int) -> void:
	var slot := int(_catch[peer]["slot"])
	_catch.erase(peer)
	GameState.players[slot]["peer"] = peer
	_departed.erase(slot)
	_at.erase(slot)
	_dec_q.erase(slot)
	Net.send_to(peer, {"k": "re_live", "n": n})
	if OS.is_debug_build():
		print("REJOIN host: slot %d live again at sync %d" % [slot, n])


func _setup_pawns() -> void:
	var list := []
	var cpu_no := 0
	for slot in 4:
		var p: Dictionary = GameState.players[slot]
		if p.is_empty():
			continue
		var pname := "You"
		var cpu := false
		match p.get("kind", ""):
			"cpu":
				cpu_no += 1
				pname = tr("CPU %d") % cpu_no
				cpu = true
			"host":
				if slot != GameState.my_slot:
					pname = "Host"
			"friend":
				if slot != GameState.my_slot:
					pname = tr("Player %d") % (slot + 1)
		var custom := GameState.nick(slot) != ""      # CPU 도 방장이 이름을 붙였으면 그 이름
		if custom:
			pname = GameState.nick(slot)    # 꾸미기 화면에서 정한 이름
		list.append({"slot": slot, "name": pname, "cpu": cpu, "color": GameState.player_color(slot), "look": GameState.look(slot), "custom_name": custom})
	if list.is_empty():
		list.append({"slot": 0, "name": "You", "cpu": false, "color": GameState.PALETTE[0], "look": {}})
	for d in list:
		d["coins"] = Rules.START_COINS
		d["hearts"] = Rules.HEARTS_START
		d["shield"] = 0
		d["items"] = []
		if OS.is_debug_build() and OS.get_environment("BOARD_TEST_ITEMS") != "":
			d["items"] = Array(OS.get_environment("BOARD_TEST_ITEMS").split(","))
		d["alive"] = true
		d["team"] = GameState.team_of(int(d["slot"])) if _team_mode() else ""
	var spots: Array = world.start_spots(list.size())
	for i in list.size():
		var d: Dictionary = list[i]
		var node := Pawn3D.new()
		node.color = d["color"]
		node.look = d["look"]
		node.scale = Vector3.ONE * PAWN_SCALE
		node.visible = false
		add_child(node)
		node.position = spots[i]
		node.rotation.y = 0.0   # 말 앞쪽(+Z)이 카메라(남쪽)를 보게
		d["node"] = node
		d["spot"] = spots[i]
		d["tile"] = world.start_index
		d["prev"] = -1
		d["start_i"] = i
		_pawns.append(d)


func _team_mode() -> bool:
	return GameState.selected_mode == GameState.Mode.TEAM_2V2


## 크라켄 생존전인지 (게임이 덮어씀). 트로피 대신 하트
func survival() -> bool:
	return false


## 이름표 · 결과에 보이는 두 숫자
func _stat_keys() -> Array:
	return ["coins", "hearts"] if survival() else ["coins"]


func _stat_tex(key: String) -> Texture2D:
	match key:
		"coins":
			return COIN_TEX
		"hearts":
			return HEART_TEX
	return COIN_TEX


func _alive_pawns() -> Array:
	return _pawns.filter(func(q: Dictionary) -> bool: return bool(q.get("alive", true)))


## 사람 대신 알아서 하는 말인지 (CPU, 또는 자동 점검 중인 내 말)
func _is_auto(p: Dictionary) -> bool:
	match _ctl(p):
		"cpu", "proxy":
			return true
		"me":
			return GameState.debug_autoplay
	return false


# ── 온라인 보드 (방 코드) ─────────────────────────────────────
## 모든 PC 가 같은 씨앗으로 같은 판을 진행하고, 사람이 고른 것(주사위 · 갈림길 · 대답 · 상점 · 칸 고르기)만
## 서로 주고받음. 차례가 끝날 때마다 방장이 상태를 보내 혹시 어긋난 걸 맞춤.
var _online := false
var _aux_rng := RandomNumberGenerator.new()   ## 내 말 자동 진행(점검용)에만 · 모두와 같은 _rng 를 건드리지 않게
var _dec_q := {}            ## slot → [받은 결정 …]
var _departed := {}         ## 방장: 나간 친구 slot → true (방장이 대신 정해서 보냄)
var _sync_n := 0
var _sync_got := {}         ## n → 상태 (손님)
var _acks := {}             ## n → {peer: true} (방장)
var _dec_rx := {}           ## slot → 지금까지 받은 결정 수
var _dec_used := {}         ## slot → 지금까지 쓴 결정 수
var _sync_mark := {}        ## n → 방장이 n 번째 차례를 끝냈을 때까지 받은 결정 수 {slot: 수}
var _host_n := 0            ## 손님: 방장이 끝낸 마지막 차례 번호
var _at := {}               ## 방장: slot → 그 친구가 기다리고 있는 차례 번호
var _mg_no := 0             ## 이번 판에서 시작한 미니게임 수
var _mg_calls := {}         ## 손님: 몇 번째 미니게임 → {id, seed} (방장이 정해서 알림)


## 이 말을 누가 움직이나: "cpu" 모두가 같은 _rng 로 · "me" 이 PC 사람 · "proxy" 방장이 나간 친구 대신 · "remote" 다른 PC 사람
func _ctl(p: Dictionary) -> String:
	if bool(p["cpu"]):
		return "cpu"
	if int(p["slot"]) == GameState.my_slot:
		return "remote" if _replay else "me"      # 따라잡는 동안은 내 말도 기록대로
	if not _online:
		return "me"
	if Net.is_host() and _departed.has(int(p["slot"])):
		return "proxy"
	return "remote"


func _is_remote(p: Dictionary) -> bool:
	return _ctl(p) == "remote"


## 사람 말을 자동으로 정할 때는 다른 _rng 를 써서 모두의 _rng 순서가 어긋나지 않게
func _use_aux(p: Dictionary) -> RandomNumberGenerator:
	var keep := _rng
	if _online and not bool(p["cpu"]):
		_rng = _aux_rng
	return keep


## 내가(또는 방장이 대신) 고른 것을 모두에게
func _put_dec(p: Dictionary, v: Variant) -> void:
	if _online and _ctl(p) in ["me", "proxy"]:
		_tell({"k": "bd", "s": int(p["slot"]), "v": Marshalls.variant_to_base64(v)})


## 다른 PC 사람이 고를 때까지 기다림.
##   고르는 도중에 그 친구가 나가면 방장이 instead 로 대신 정함 (예전엔 영원히 기다려서 게임이 멈췄음).
##   tell: 대신 정한 걸 여기서 바로 다른 손님들에게 알릴지 (부른 쪽이 나중에 _put_dec 하는 곳은 false)
func _get_dec(p: Dictionary, instead: Variant, tell: bool = true) -> Variant:
	var s := int(p["slot"])
	_waiting_label(p, true)
	while (not _dec_q.has(s) or (_dec_q[s] as Array).is_empty()) and is_inside_tree():
		if not _is_remote(p):
			_waiting_label(p, false)
			if tell:
				_put_dec(p, instead)
			return instead
		if _passed_by(s):      # 상대는 이미 이 순간을 지나감 (서로 어긋남) → 기본값으로 넘기고 차례 끝에서 맞춤
			_waiting_label(p, false)
			if OS.is_debug_build():
				print("BDEC lost slot %d at sync %d -> %s" % [s, _sync_n, str(instead)])
			if Net.is_host():
				_tell({"k": "bd", "s": s, "v": Marshalls.variant_to_base64(instead)})
			return instead
		await get_tree().process_frame
	_waiting_label(p, false)
	if not _dec_q.has(s) or (_dec_q[s] as Array).is_empty():
		return instead
	_dec_used[s] = int(_dec_used.get(s, 0)) + 1
	return (_dec_q[s] as Array).pop_front()


## 기다리는 결정이 영영 안 올 상황인지. (결정은 늘 "차례 끝" 소식보다 먼저 도착하므로, 차례 끝이 왔는데 결정이 없으면 안 오는 것)
func _passed_by(slot: int) -> bool:
	if Net.is_host():
		return int(_at.get(slot, 0)) > _sync_n
	return _host_n > _sync_n or _mg_calls.has(_mg_no + 1)


# ── 온라인: 자리를 비웠거나 ESC 메뉴를 열어 둔 채면 대신 진행 ──
## 온라인에서는 한 사람이 안 고르면 모두가 멈추므로, 고를 차례가 IDLE_SEC 초를 넘기면 기본값으로 넘어감 (마지막 10 초는 화면에 셈)
static var IDLE_SEC := float(OS.get_environment("IDLE_SEC")) if OS.get_environment("IDLE_SEC") != "" else 45.0
var _idle_t0 := 0
var _idle_lbl: Label
## 한 번 시간을 넘긴 사람은 자리를 비운 것 → 마우스 · 키를 다시 움직일 때까지는 짧게만 기다림 (고를 때마다 45초씩 모두가 기다리지 않게)
const AWAY_SEC := 8.0
var _away := false
var _away_mouse := Vector2.ZERO


func _idle_limit() -> float:
	return minf(IDLE_SEC, AWAY_SEC) if _away else IDLE_SEC


func _idle_begin() -> void:
	_idle_t0 = Time.get_ticks_msec() if _online else 0


func _idle_end() -> void:
	_idle_t0 = 0


func _idle_up() -> bool:
	var up := _idle_t0 > 0 and Time.get_ticks_msec() - _idle_t0 > _idle_limit() * 1000.0
	if up and not _away:
		_away = true
		_away_mouse = get_viewport().get_mouse_position()
	return up


func _idle_tick() -> void:
	if _away and (Input.is_anything_pressed() or get_viewport().get_mouse_position().distance_to(_away_mouse) > 6.0):
		_away = false      # 돌아옴
		if _idle_t0 > 0:
			_idle_t0 = Time.get_ticks_msec()
	var left := _idle_limit() - (Time.get_ticks_msec() - _idle_t0) / 1000.0 if _idle_t0 > 0 else 99.0
	if left > 10.0:
		if _idle_lbl:
			_idle_lbl.visible = false
		return
	if _idle_lbl == null:
		_idle_lbl = _pill_label()
		_root.add_child(_idle_lbl)
	_idle_lbl.text = tr("Auto-play in %d") % maxi(0, ceili(left))
	_idle_lbl.visible = true
	_idle_lbl.reset_size()
	_idle_lbl.position = Vector2(roundf((get_viewport().get_visible_rect().size.x - _idle_lbl.size.x) * 0.5), 176)


## 먹색 띠 위의 짧은 글 (기다리는 중 · 자동 진행)
func _pill_label() -> Label:
	var l := HudStyle.label("", 22, Color(HudStyle.BONE_HI, 0.95), HudStyle.SERIF)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var st := StyleBoxFlat.new()      # 밝은 모래 위에서도 읽히게
	st.bg_color = Color(HudStyle.INK, 0.78)
	st.border_color = Color(HudStyle.BRASS, 0.7)
	st.border_width_top = 1
	st.border_width_bottom = 1
	st.content_margin_left = 34
	st.content_margin_right = 34
	st.content_margin_top = 7
	st.content_margin_bottom = 8
	l.add_theme_stylebox_override("normal", st)
	return l


var _wait_lbl: Label
var _wait_t0 := 0      ## 기다리기 시작한 때 (0 = 안 기다림)


## 다른 PC 사람을 기다리는 중 표시. 설명창 · 고르기 창처럼 아래에 이미 다른 글이 떠 있으면 숨김 (글이 겹치지 않게 → _wait_tick)
var _wait_who := ""
var _wait_peer := -1


func _waiting_label(p: Dictionary, on: bool) -> void:
	if not on:
		_wait_t0 = 0
		if _wait_lbl:
			_wait_lbl.visible = false
		return
	if _wait_lbl == null:
		_wait_lbl = _pill_label()
		_root.add_child(_wait_lbl)
	var who := String(p["name"]) if bool(p.get("custom_name", false)) else tr(String(p["name"]))
	_wait_who = who
	_wait_peer = int(GameState.players[int(p["slot"])].get("peer", -1)) if Net.is_host() else 0
	_wait_lbl.text = tr("%s is choosing…") % who
	_wait_t0 = Time.get_ticks_msec()
	_wait_lbl.visible = false


func _wait_tick() -> void:
	if _wait_t0 == 0 or _wait_lbl == null:
		return
	var vs := get_viewport().get_visible_rect().size
	# 소식이 끊긴 사람을 기다리는 중이면 언제 넘어가는지 알려 줌 (계속 멈춘 줄 알지 않게)
	var quiet := Net.silent_ms(_wait_peer)
	if quiet > 6000:
		var left := maxi(0, ceili((Net.silent_limit() - quiet) / 1000.0))
		_wait_lbl.text = tr("%s lost connection. Auto-play in %d") % [_wait_who, left] if Net.is_host() else tr("The host lost connection. Leaving in %d") % left
	else:
		_wait_lbl.text = tr("%s is choosing…") % _wait_who
	_wait_lbl.reset_size()
	_wait_lbl.position = Vector2(roundf((vs.x - _wait_lbl.size.x) * 0.5), vs.y - 98)
	_wait_lbl.visible = Time.get_ticks_msec() - _wait_t0 > 350 and not _bottom_busy()


## 화면 아래 가운데에 이미 설명창 · 선택창 · 서랍 · 상점 · 경매가 떠 있는지
func _bottom_busy() -> bool:
	if _bag_open or _shop_open or _dialog_open:
		return true
	var vs := get_viewport().get_visible_rect().size
	var area := Rect2(vs.x * 0.25, vs.y - 330.0, vs.x * 0.5, 320.0)
	for c in _popup_root.get_children():
		var ct := c as Control
		if ct == null or not ct.is_visible_in_tree() or ct.modulate.a < 0.05 or ct.has_meta("hud"):
			continue
		if ct.get_global_rect().intersects(area):
			return true
	return false


func _on_board_net(from: int, d: Dictionary) -> void:
	if _replay:
		match String(d.get("k", "")):
			"re_log":
				_feed = bytes_to_var(Marshalls.base64_to_raw(String(d["z"])).decompress(int(d["len"]), FileAccess.COMPRESSION_ZSTD))
				_fed = true
				_feed_open = true
				_pump()
				return
			"re_go", "re_live":
				_re_ans[int(d.get("n", 0))] = String(d["k"])
				return
			"bd_exit", "go_board":
				pass
			_:
				if _fed:      # 기록을 받기 전에 온 소식은 기록에 이미 들어 있음
					_feed.append(d)
					_pump()
				return
	_board_msg(from, d)


func _board_msg(from: int, d: Dictionary) -> void:
	match String(d.get("k", "")):
		"hello":
			if Net.is_host():
				_on_rejoin_hello(from, d)
		"re_ready":
			if Net.is_host() and _catch.has(from):
				var raw := var_to_bytes(_log)
				Net.send_to(from, {"k": "re_log", "len": raw.size(), "z": Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_ZSTD))})
				_catch[from]["on"] = true
		"bd_mgr":
			_mg_done[int(d.get("no", 0))] = Marshalls.base64_to_variant(String(d.get("v", "")))
		"bd":
			var s := int(d.get("s", -1))
			var v = Marshalls.base64_to_variant(String(d.get("v", "")))
			if Net.is_host():
				_log.append({"k": "bd", "s": s, "v": d.get("v", "")})
			if s == GameState.my_slot and not (Net.is_host()) and not _replay:
				return      # 내 것을 방장이 대신 정한 것: 다른 손님들이 볼 것
			if not _dec_q.has(s):
				_dec_q[s] = []
			(_dec_q[s] as Array).append(v)
			_dec_rx[s] = int(_dec_rx.get(s, 0)) + 1
		"bd_at":
			for q in _pawns:
				if int(GameState.players[int(q["slot"])].get("peer", -999)) == from:
					_at[int(q["slot"])] = int(d.get("n", 0))
		"bd_mg":
			_mg_calls[int(d.get("no", 0))] = d
		"bd_sync":
			var sn := int(d.get("n", 0))
			_sync_got[sn] = Marshalls.base64_to_variant(String(d.get("st", "")))
			_sync_mark[sn] = _dec_rx.duplicate()
			_host_n = maxi(_host_n, sn)
		"bd_ack":
			var n := int(d.get("n", 0))
			if not _acks.has(n):
				_acks[n] = {}
			_acks[n][from] = true
			if _catch.has(from):
				_catch[from]["n"] = n
				if n != _syncing:
					Net.send_to(from, {"k": "re_go", "n": n})      # 방장은 이미 그 뒤 → 더 따라오기
		"bd_exit":
			if Net.is_guest():
				_exit_to_menu(true)
		"bd_want":
			_got_want(int(d.get("s", -1)))
		"go_board":
			if Net.is_guest() and not _again_go:      # 대기실로 막 나가던 참이어도 새 판으로
				GameState.apply_go(d)
				_go_again()


func _slot_of_peer(peer: int) -> int:
	for q in _pawns:
		if int(GameState.players[int(q["slot"])].get("peer", -999)) == peer:
			return int(q["slot"])
	return -1


## 차례가 끝날 때: 방장이 상태를 보내고 손님들이 받을 때까지 기다림 (서로 너무 앞서가지 않게 + 어긋남 보정)
func _net_sync() -> void:
	if not _online:
		return
	_sync_n += 1
	var n := _sync_n
	if Net.is_host():
		var st := {"pawns": {}, "departed": _departed.keys()}
		for q in _pawns:
			st["pawns"][int(q["slot"])] = [int(q["tile"]), int(q["coins"]), 0, int(q.get("hearts", 0)), int(q.get("shield", 0)), bool(q.get("alive", true)), bool(q.get("keg", false))]
		st["more"] = _sync_more()
		if OS.is_debug_build() and OS.get_environment("LOOKCHECK") != "":      # 점검: 화면에 그려진 것까지 비교
			st["look"] = load("res://scripts/dev/look_check.gd").sig(self)
			for wr in load("res://scripts/dev/look_check.gd").wrong(st["look"]):
				print("LOOKWRONG h sync %d %s" % [n, wr])
		_syncing = n
		_tell({"k": "bd_sync", "n": n, "st": Marshalls.variant_to_base64(st)})
		var t0 := Time.get_ticks_msec()
		while is_inside_tree() and Time.get_ticks_msec() - t0 < 15000:
			var got: Dictionary = _acks.get(n, {})
			var all := true
			for peer in Net.peers:
				if got.has(peer):
					continue
				if _catch.has(peer):      # 돌아오는 중인 손님은 바로 앞 차례까지 따라왔을 때만 기다림
					if int(_catch[peer]["n"]) >= n - 1 and bool(_catch[peer]["on"]):
						all = false
				elif _slot_of_peer(int(peer)) >= 0:
					all = false
			if all:
				break
			await get_tree().process_frame
		_syncing = -1
		for peer in _catch.keys():
			if (_acks.get(n, {}) as Dictionary).has(peer):
				_hand_back(int(peer), n)
		_acks.erase(n)
	else:
		var t0 := Time.get_ticks_msec()
		var said := false
		while is_inside_tree() and not _sync_got.has(n) and Time.get_ticks_msec() - t0 < 600000:
			if _mg_calls.has(_mg_no + 1):      # 방장은 미니게임을 시작했는데 나는 아님 (어긋남) → 나도 같이 들어감
				print("BMG join minigame %d late" % (_mg_no + 1))
				await _play_minigame("")
				continue
			if not said and Time.get_ticks_msec() - t0 > 1500:      # 나는 이 차례를 다 봤다고 알림 (방장이 내 결정을 기다리고 있으면 풀어 줌)
				said = true
				Net.to_host({"k": "bd_at", "n": n})
			await get_tree().process_frame
		var st = _sync_got.get(n)
		_sync_got.erase(n)
		if typeof(st) == TYPE_DICTIONARY:
			if (st as Dictionary).has("look") and OS.is_debug_build():
				var df: Array = load("res://scripts/dev/look_check.gd").diff(load("res://scripts/dev/look_check.gd").sig(self), st["look"])
				print("LOOK %s sync %d replay=%s" % ["OK" if df.is_empty() else "DIFF", n, _replay])
				for x in df.slice(0, 6):
					print("LOOKDIFF sync %d (round %d) %s" % [n, _round, x])
			_apply_sync(st)
		# 그 차례에 안 쓰고 남은 결정은 버림 (다음 차례의 결정으로 잘못 쓰이지 않게)
		var mark: Dictionary = _sync_mark.get(n, {})
		_sync_mark.erase(n)
		for s in mark:
			while int(_dec_used.get(s, 0)) < int(mark[s]) and _dec_q.has(s) and not (_dec_q[s] as Array).is_empty():
				(_dec_q[s] as Array).pop_front()
				_dec_used[s] = int(_dec_used.get(s, 0)) + 1
		if _replay:
			await _replay_ask(n)
			return
		Net.to_host({"k": "bd_ack", "n": n})


## 말마다 더 맞출 값 (그림이 따로 없는 것들). 없으면 null
const SYNC_KEYS := ["prev", "items", "skip", "fixed_roll", "extra_die", "rdie", "trail", "netted", "out_round"]


## 방장 → 손님: 앞으로의 진행을 좌우하는 나머지 전부 (난수 자리 · 가방 · 덫 · 바뀐 칸 …). 보드마다 더 붙임
func _sync_more() -> Dictionary:
	var ps := {}
	for q in _pawns:
		ps[int(q["slot"])] = SYNC_KEYS.map(func(k: String) -> Variant:
			var v = q.get(k)
			return v.duplicate() if v is Array else v)
	return {"rng": _rng.state, "p": ps, "traps": _traps.duplicate(), "mods": _tile_mods.duplicate(), "mult": shop_price_mult,
		"deck": _mg_deck.duplicate(), "last": _mg_last, "mg": _mg_no}


func _apply_more(m: Dictionary) -> void:
	var off := []
	if int(m.get("rng", 0)) != _rng.state:
		off.append("rng")
		_rng.state = int(m["rng"])
	var ps: Dictionary = m.get("p", {})
	for q in _pawns:
		var v: Array = ps.get(int(q["slot"]), [])
		for k in v.size():
			var key: String = SYNC_KEYS[k]
			if var_to_str(q.get(key)) == var_to_str(v[k]):
				continue
			off.append("%s.%s %s<-%s" % [q["slot"], key, str(q.get(key)), str(v[k])])
			if key == "netted" and not v[k]:
				_free_net(q)
			elif v[k] == null:
				q.erase(key)
			else:
				q[key] = v[k]
		_refresh_chip(q)
	var tr_: Dictionary = m.get("traps", {})
	if var_to_str(tr_) != var_to_str(_traps):
		off.append("traps %s<-%s" % [_traps, tr_])
		for t in _traps.keys():
			if not tr_.has(t) and _trap_marks.has(t):
				if is_instance_valid(_trap_marks[t]):
					(_trap_marks[t] as Node).queue_free()
				_trap_marks.erase(t)
		_traps = tr_.duplicate()
	var md: Dictionary = m.get("mods", {})
	if var_to_str(md) != var_to_str(_tile_mods):
		off.append("mods")
		for t in _tile_mods:
			if not md.has(t):
				world.set_tile_look(int(t), String(world.spaces[int(t)]["kind"]))
		for t in md:
			if _tile_mods.get(t) != md[t]:
				world.set_tile_look(int(t), String(md[t]))
		_tile_mods = md.duplicate()
	shop_price_mult = int(m.get("mult", shop_price_mult))
	if var_to_str(m.get("deck", [])) != var_to_str(_mg_deck):
		off.append("deck")
		_mg_deck = (m["deck"] as Array).duplicate()
	_mg_last = String(m.get("last", _mg_last))
	_mg_no = int(m.get("mg", _mg_no))
	if not off.is_empty() and OS.is_debug_build():
		print("BFIX at sync %d (round %d): %s" % [_sync_n, _round, str(off).left(500)])


func _apply_sync(st: Dictionary) -> void:
	_apply_more(st.get("more", {}))
	var ps: Dictionary = st.get("pawns", {})
	for q in _pawns:
		var v: Array = ps.get(int(q["slot"]), [])
		if v.size() < 6:
			continue
		var mine := [int(q["tile"]), int(q["coins"]), 0, int(q.get("hearts", 0)), int(q.get("shield", 0)), bool(q.get("alive", true)), bool(q.get("keg", false))]
		if OS.is_debug_build() and OS.get_environment("BOARD_NET_DEBUG") != "":
			print("BSYNC %d slot %d %s %s" % [_sync_n, q["slot"], "OK" if mine == v else "MISMATCH", str(mine) + " vs " + str(v)])
		if int(q["tile"]) != int(v[0]):
			push_warning("online board: tile mismatch for slot %d (%d vs %d) — corrected" % [q["slot"], q["tile"], v[0]])
			q["tile"] = int(v[0])
			(q["node"] as Node3D).position = _spot_on(int(v[0]), q)
		q["coins"] = int(v[1])
		q["hearts"] = int(v[3])
		q["shield"] = int(v[4])
		q["alive"] = bool(v[5])
		if v.size() > 6 and bool(v[6]) != bool(q.get("keg", false)):
			_set_keg(q, bool(v[6]))
		_refresh_chip(q)


## 방장: 친구가 나가면 그 말은 방장이 대신 (자동으로) 진행
func _on_board_peer_left(id: int) -> void:
	if not Net.is_host():
		return
	_catch.erase(id)
	for q in _pawns:
		if int(GameState.players[int(q["slot"])].get("peer", -999)) == id:
			_gone(int(q["slot"]))


func _on_board_lost(msg: String) -> void:
	if not _online:
		if GameState.return_to == "lobby" and GameState.my_slot != 0 and msg != "The host closed the room.":      # 판이 끝나 방으로 돌아가는 사이에 끊김
			GameState.return_to = ""
			GameState.restore_offline()
			GameState.rejoin.begin(Net.last_code)
		return
	_online = false      # 방장도 손님도 메뉴로 돌아가 이유를 봄 (다시 모이기 쉽게)
	var me := {"kind": "host", "color": 0}
	if not GameState.my_profile.is_empty():
		me.merge(GameState.my_profile, true)
		me["kind"] = "host"
	var guest := GameState.my_slot != 0
	GameState.players = [me, {}, {}, {}]
	GameState.my_slot = 0
	_replay_end(false)
	if guest and msg != "The host closed the room.":      # 내 연결이 끊긴 것 → 메뉴 뒤에서 알아서 다시 들어감
		GameState.rejoin.begin(Net.last_code)
		_exit_to_menu(true)
		return
	Settings.set_last_room("")
	GameState.return_to = "toast:" + msg
	_exit_to_menu(true)


## 왼쪽 위 나가기 버튼 글씨 (상속해서 바꿈)
func exit_label() -> String:
	return "EXIT TUTORIAL"


## 보드 제목 (상속해서 바꿈)
func board_title() -> String:
	return "TUTORIAL BOARD"


func _my_pawn() -> Dictionary:
	for p in _pawns:
		if int(p["slot"]) == GameState.my_slot:
			return p
	return _pawns[0]


# ── 카메라 ───────────────────────────────────────────────────
func _apply_camera() -> void:
	# 멀어질수록 더 위에서 내려다보게 (아주 멀면 보드판 전체가 보임)
	var off := Vector3(0, CLOSE.y * _zoom * (1.0 + 0.35 * maxf(_zoom - 1.0, 0.0)), CLOSE.z * _zoom)
	var yaw := _view_yaw()
	var look := _focus + Vector3(0, 0.9, 0)
	if _cam_turns():
		# 길을 따라가는 맵: 조금 더 위에서, 말보다 살짝 앞을 봐서 갈 길이 보이게 (섬 전체를 볼 땐 원래대로)
		var near := 1.0 - smoothstep(1.7, 2.6, _zoom)
		var d := off.length()
		var pit := clampf(atan2(off.y, off.z) + 0.15 * near + _pitch_user, 0.2, 1.35)
		off = Vector3(0, sin(pit) * d, cos(pit) * d)
		look += Vector3(0, 0, -1.4 * near).rotated(Vector3.UP, yaw)
	off = off.rotated(Vector3.UP, yaw)
	if _dice:
		_dice.view_yaw = yaw
	_camera.position = _focus + off
	if _cam_turns():      # 언덕 속으로 파묻히지 않게
		_camera.position.y = maxf(_camera.position.y, world.ground_height(_camera.position.x, _camera.position.z) + 1.0)
	_camera.look_at(look, Vector3.UP)
	if _cine > 0.001:
		_camera.transform = _camera.transform.interpolate_with(_cine_xf, _cine)
	if absf(_roll) > 0.0001:
		_camera.rotate_object_local(Vector3(0, 0, 1), _roll)
	var attrs := _camera.attributes as CameraAttributesPractical
	if attrs:
		attrs.dof_blur_far_distance = lerpf(off.length() + 7.0 + _zoom * 4.0, 400.0, _cine)


func _process(delta: float) -> void:
	if _follow and is_instance_valid(_follow):
		if _cam_turns():      # 콩콩 뛸 때 화면까지 위아래로 출렁이지 않게 높이는 천천히
			var fp := _follow.position
			var a := 1.0 - exp(-delta * 5.5)
			_focus = Vector3(lerpf(_focus.x, fp.x, a), lerpf(_focus.y, fp.y, 1.0 - exp(-delta * 2.4)), lerpf(_focus.z, fp.z, a))
		else:
			_focus = _focus.lerp(_follow.position, 1.0 - exp(-delta * 7.0))
	_game_t += delta
	if _replay:
		_replay_tick()
	if _cam_turns():
		_turn_camera(delta)
	_smooth_zoom(delta)
	_apply_camera()
	_wait_tick()
	_idle_tick()
	if _cam_turns():
		_hide_occluders()
	# 튜토리얼이 가리킬 START 광장 화면 위치
	var top: Vector3 = world.spaces[world.start_index]["pos"]
	var r := Rect2()
	var first := true
	for c in [Vector3(-3.6, 0, -3.6), Vector3(3.6, 0, -3.6), Vector3(-3.6, 0, 3.6), Vector3(3.6, 0, 3.6), Vector3(0, 2.4, 0)]:
		var wp: Vector3 = top + c
		if _camera.is_position_behind(wp):
			continue
		var sp := _camera.unproject_position(wp)
		if first:
			r = Rect2(sp, Vector2.ZERO)
			first = false
		else:
			r = r.expand(sp)
	_start_marker.position = r.position
	_start_marker.size = r.size
	var v := get_viewport().get_visible_rect().size
	_screen_marker.position = Vector2(60, 110)
	_screen_marker.size = v - Vector2(120, 220)
	_update_play_ui()


## 길을 따라 카메라가 말 뒤로 돌아가는 보드인지 (해변 레이스처럼 길이 섬을 빙 도는 맵)
func _cam_turns() -> bool:
	return false


## 따라가는 말이 앞으로 갈 길 쪽을 보도록 카메라를 천천히 돌림.
##   멀리서 보는 중(전체 보기)이면 원래 방향(남쪽)으로 돌아옴
func _turn_camera(delta: float) -> void:
	if _zoom > 2.2 and not _wheel_zoom:      # 섬 전체를 비추는 연출만 북쪽 고정 (휠로 멀리 볼 땐 보던 방향 그대로)
		_yaw_goal = 0.0
		_yaw_key = ""
		_yaw_user = lerpf(_yaw_user, 0.0, 1.0 - exp(-delta * 3.0))
		_pitch_user = lerpf(_pitch_user, 0.0, 1.0 - exp(-delta * 3.0))
	elif _follow and is_instance_valid(_follow):
		for q in _pawns:
			if q["node"] == _follow:
				var key := "%d:%d" % [int(q["slot"]), int(q["tile"])]
				if key != _yaw_key:
					_yaw_key = key
					var f := _path_heading(int(q["tile"]))
					if f.length() > 0.5:
						_yaw_goal = atan2(-f.x, -f.z)
				break
		# 손으로 돌려 본 각도는 잠깐 그대로 두고, 말이 움직이면 천천히 뒤로 돌아옴
		_look_hold = maxf(0.0, _look_hold - delta)
		if _look_hold <= 0.0 and Vector2(_follow.position.x - _focus.x, _follow.position.z - _focus.z).length() > 0.25:
			var k := 1.0 - exp(-delta * 1.4)
			_yaw_user = lerp_angle(_yaw_user, 0.0, k)
			_pitch_user = lerpf(_pitch_user, 0.0, k)
	# 용수철처럼: 천천히 돌기 시작해서 천천히 멈춤
	var dt := minf(delta, 0.05)
	const W := 2.6
	var diff := angle_difference(_yaw, _yaw_goal)
	_yaw_vel += (diff * W * W - _yaw_vel * 2.0 * W) * dt
	_yaw = wrapf(_yaw + _yaw_vel * dt, -PI, PI)


## 지금 화면이 보는 방향 (자동 회전 + 손으로 돌린 만큼)
func _view_yaw() -> float:
	return _yaw + _yaw_user


## 오른쪽 버튼 끌기: 말 둘레로 돌려 보기 (좌우) · 위에서 / 낮게 보기 (위아래)
func _cam_orbit(rel: Vector2) -> void:
	_yaw_user = wrapf(_yaw_user - rel.x * 0.005, -PI, PI)
	_pitch_user = clampf(_pitch_user + rel.y * 0.004, -0.45, 0.8)
	_look_hold = 2.5


## 차례마다 다가가는 거리: 휠로 맞춰 둔 거리가 있으면 그걸 씀
func _turn_zoom(z: float) -> float:
	return clampf(_pref_zoom, ZOOM_MIN, 2.6) if _cam_turns() and _pref_zoom > 0.0 else z


## 카메라와 말 사이(또는 카메라 바로 옆)에 있는 야자수 · 덤불은 숨김 (잎이 화면을 덮지 않게)
func _hide_occluders() -> void:
	var cam := _camera.global_position
	var c2 := Vector2(cam.x, cam.z)
	var f2 := Vector2(_focus.x, _focus.z)
	var seg := f2 - c2
	var L2 := maxf(seg.length_squared(), 0.001)
	for o: Array in world.occluders:
		var n: Node3D = o[0]
		if not is_instance_valid(n):
			continue
		var wp: Vector3 = o[1]
		var p2 := Vector2(wp.x, wp.z)
		var hide := p2.distance_to(c2) < 3.2
		if not hide and _cine < 0.5:
			var t := clampf((p2 - c2).dot(seg) / L2, 0.0, 1.0)
			hide = t < 0.85 and p2.distance_to(c2 + seg * t) < 2.2
		n.visible = not hide


## 이 칸에서 앞으로 3칸쯤 갈 길의 방향 (땅 위 방향만, 갈림길이면 두 길의 가운데)
func _path_heading(t: int) -> Vector3:
	if t < 0 or t >= world.spaces.size():
		return Vector3.ZERO
	var from: Vector3 = world.spaces[t]["pos"]
	var sum := Vector3.ZERO
	var nx: Array = world.spaces[t]["next"]
	for first in nx:
		var cur := int(first)
		for i in 3:
			var nn: Array = world.spaces[cur]["next"]
			if nn.is_empty():
				break
			cur = int(nn[0])
		var d: Vector3 = (world.spaces[cur]["pos"] as Vector3) - from
		d.y = 0.0
		if d.length() > 0.01:
			sum += d.normalized()
	if sum.length() < 0.01:
		return Vector3.ZERO
	return sum.normalized()


## 연출 카메라: from 에서 at 을 바라보게 부드럽게 넘어감 (to = 1) / 돌아옴 (to = 0)
## 장면 전환 컷: 화면이 잠깐 까맣게 → 그 사이 카메라를 eye 에서 look 을 보도록 옮김 → 다시 밝아짐
func _black_cut(eye: Vector3, look: Vector3, hold := 0.08) -> void:
	var blk := ColorRect.new()
	blk.color = Color(0, 0, 0, 0)
	blk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(blk)
	var t := create_tween()
	t.tween_property(blk, "color:a", 1.0, 0.1)
	await t.finished
	var lk := look - eye
	if lk.length() < 0.01:
		lk = Vector3(0, -0.3, -1)
	_cine_xf = Transform3D(Basis.looking_at(lk, Vector3.UP if absf(lk.normalized().y) < 0.98 else Vector3.FORWARD), eye)
	_cine = 1.0
	_follow = null
	await get_tree().create_timer(hold, false).timeout
	var t2 := create_tween()
	t2.tween_property(blk, "color:a", 0.0, 0.16)
	t2.tween_callback(blk.queue_free)


func _cinematic(from: Vector3, at: Vector3, to: float, time: float) -> void:
	if to > 0.0:
		var look := at - from
		if look.length() < 0.01:
			look = Vector3(0, -0.3, -1)
		# 바로 위/아래를 보면 UP 과 나란해져 계산이 깨짐 → 그땐 앞쪽을 위로
		var up := Vector3.UP if absf(look.normalized().y) < 0.98 else Vector3.FORWARD
		_cine_xf = Transform3D(Basis.looking_at(look, up), from)
	create_tween().tween_property(self, "_cine", to, time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func _move_camera(focus: Vector3, zoom: float, time: float) -> void:
	if _cam_tween:
		_cam_tween.kill()
	_wheel_zoom = false
	_zoom_goal = -1.0   # 연출 카메라가 줌을 잡으면 휠 줌 따라가기는 멈춤
	_cam_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_cam_tween.tween_property(self, "_focus", focus, time)
	_cam_tween.tween_property(self, "_zoom", zoom, time)


## 이 말을 가까이 보기 (차례마다 부름)
func focus_on(p: Dictionary, time: float = 0.9) -> void:
	if not _cam_follow_ok(p):
		return
	_follow = null
	_move_camera((p["node"] as Node3D).position, _turn_zoom(1.0), time)


## 남의 말 차례에 카메라를 그 말로 데려갈지.
##   설정에서 "다른 사람 차례 따라가기"를 껐거나, 내가 화면을 끌거나 줌해서 자유롭게 보는 중이면 안 데려감
func _cam_follow_ok(p: Dictionary) -> bool:
	if _ctl(p) == "me":
		return true
	return Settings.auto_follow and not _free_view


## TAB / [내 말]: 내 말로 카메라를 옮기되 확 당기지 않음 (가장 가까운 줌에서 휠 14 칸 물러난 거리)
func _focus_my_pawn() -> void:
	_free_view = false
	var me := _my_pawn()
	if me.is_empty():
		return
	_follow = null
	if _cam_turns():      # 해변 레이스: 내 말 바로 뒤로, 앞길을 보며
		var f := _path_heading(int(me["tile"]))
		if f.length() > 0.5:
			_yaw_goal = atan2(-f.x, -f.z)
		_look_hold = 0.0
		var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		t.tween_property(self, "_yaw_user", 0.0, 0.7)
		t.tween_property(self, "_pitch_user", 0.0, 0.7)
		_pref_zoom = -1.0
		_move_camera((me["node"] as Node3D).position, 1.6, 0.7)
		_focused = true
		return
	_move_camera((me["node"] as Node3D).position, clampf(ZOOM_MIN * pow(1.0 / 0.88, 14), ZOOM_MIN, world.zoom_max), 0.8)
	_focused = true


func _open_pause() -> void:
	if _pause and not _pause.is_open():
		_pause.open()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_open_pause()
		return
	if not _intro_done:
		return
	var ke := event as InputEventKey
	if ke and ke.pressed and not ke.echo and not _bag_open:
		var used := true
		match ke.keycode:
			KEY_SPACE:
				used = _awaiting_roll
				if used:
					_hit_dice()
			KEY_E:
				used = _awaiting_roll and not _turn_pawn.is_empty() and not _item_btn.disabled
				if used:
					_open_bag(_turn_pawn)
			KEY_H:
				used = _help_btn.visible
				if used:
					_open_help(_turn_pawn)
			KEY_TAB:
				used = _my_pawn_btn.visible
				if used:
					_focus_my_pawn()
			_:
				used = false
		if used:
			get_viewport().set_input_as_handled()
			return
	var mb := event as InputEventMouseButton
	if mb:
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
		else:
			_cam_wheel(mb)
	var mm := event as InputEventMouseMotion
	if mm and _cam_turns() and mm.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		_cam_orbit(mm.relative)
	elif mm and _dragging:
		_cam_pan(mm.relative)


## 휠 줌 (칸 고르기 중에도 쓰도록 따로 뺌)
func _cam_wheel(mb: InputEventMouseButton) -> bool:
	if not (mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN)):
		return false
	if _cam_tween:
		_cam_tween.kill()
	_wheel_zoom = true
	if not _cam_turns():      # 해변 레이스는 거리만 바꾼 걸로 따라가기가 풀리지 않음
		_free_view = true
	# 바로 바꾸지 않고 목표만 옮김 → _smooth_zoom 이 부드럽게 따라감 (휠을 여러 번 굴리면 목표가 쌓임)
	var base := _zoom_goal if _zoom_goal > 0.0 else _zoom
	_zoom_goal = clampf(base * (0.88 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 0.88), ZOOM_MIN, world.zoom_max)
	_pref_zoom = _zoom_goal
	return true


## 휠 줌: 목표까지 매 프레임 부드럽게 (로그 공간에서 섞어 가까이 · 멀리 모두 같은 느낌)
func _smooth_zoom(delta: float) -> void:
	if _zoom_goal <= 0.0:
		return
	_zoom_goal = clampf(_zoom_goal, ZOOM_MIN, world.zoom_max)   # 배 · 섬 전환으로 최대 거리가 바뀌어도 안전
	var a := 1.0 - exp(-delta * ZOOM_SMOOTH)
	_zoom = exp(lerpf(log(maxf(_zoom, 0.01)), log(_zoom_goal), a))
	if absf(_zoom - _zoom_goal) < 0.002:
		_zoom = _zoom_goal
		_zoom_goal = -1.0


func _cam_pan(rel: Vector2) -> void:
	if _cam_tween:
		_cam_tween.kill()
	_follow = null
	_free_view = true
	var k := 0.02 * _zoom
	_focus += Vector3(-rel.x * k, 0, -rel.y * k).rotated(Vector3.UP, _view_yaw())   # 카메라가 돌아가 있어도 끈 방향대로
	_focus.x = clampf(_focus.x, world.view_center.x - world.half_w, world.view_center.x + world.half_w)
	_focus.z = clampf(_focus.z, world.view_center.z - world.half_d, world.view_center.z + world.half_d)


# ── 화면 UI ──────────────────────────────────────────────────
func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 10
	add_child(_ui)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th := Theme.new()
	PirateFonts.style_theme(th)
	th.default_font_size = 24
	th.set_color("font_color", "Label", PEARL)
	root.theme = th
	_ui.add_child(root)
	_root = root
	PirateFonts.watch(self)    # 큰 글씨는 해적 깃발 글씨로

	_start_marker = Control.new()
	_start_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_start_marker)
	_screen_marker = Control.new()
	_screen_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_screen_marker)
	_vignette = _make_vignette()
	root.add_child(_vignette)

	# 주사위 누르는 곳 (주사위 위에 투명하게 겹쳐 둠)
	_dice_btn = Button.new()
	_dice_btn.flat = true
	_dice_btn.focus_mode = Control.FOCUS_NONE
	_dice_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_dice_btn.set_meta("sfx", "tick")
	_dice_btn.pressed.connect(_hit_dice)
	_dice_btn.visible = false
	for k in ["normal", "hover", "pressed", "focus", "disabled"]:
		_dice_btn.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	root.add_child(_dice_btn)
	_click_hint = _outlined_label("CLICK!", 30)
	_click_hint.visible = false
	root.add_child(_click_hint)
	# 아래 가운데 명령줄: [E 아이템] [SPACE 주사위를 던진다] [H 팀원 돕기] — 내 차례 · 주사위 전에만
	_cmd_bar = HBoxContainer.new()
	_cmd_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmd_bar.add_theme_constant_override("separation", 14)
	_cmd_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_cmd_bar.visible = false
	root.add_child(_cmd_bar)
	_item_btn = HudStyle.key_button("E", tr("ITEMS"))
	_item_btn.pressed.connect(func() -> void:
		if _awaiting_roll and not _turn_pawn.is_empty():
			_open_bag(_turn_pawn))
	_cmd_bar.add_child(_item_btn)
	_roll_btn = HudStyle.key_button("SPACE", tr("ROLL THE DIE"), true)
	_roll_btn.set_meta("sfx", "tick")
	_roll_btn.pressed.connect(func() -> void:
		if _awaiting_roll and not _bag_open:
			_hit_dice())
	_cmd_bar.add_child(_roll_btn)
	# [팀원 돕기] (2:2): 하트 1개나 아이템 하나를 팀원에게 (한 차례에 한 번)
	_help_btn = HudStyle.key_button("H", tr("HELP TEAMMATE"))
	_help_btn.pressed.connect(func() -> void:
		if _awaiting_roll and not _turn_pawn.is_empty():
			_open_help(_turn_pawn))
	_cmd_bar.add_child(_help_btn)
	_steps_label = _outlined_label("", 64)
	_steps_label.visible = false
	root.add_child(_steps_label)

	_legend = _build_legend()
	root.add_child(_legend)
	# 칸 안내: 왼쪽 가운데 (네 모서리는 플레이어 정보)
	_legend.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 24)
	_legend.grow_vertical = Control.GROW_DIRECTION_BOTH
	_legend.visible = false

	# 플레이어 정보: 1 왼쪽 위 · 2 오른쪽 위 · 3 왼쪽 아래 · 4 오른쪽 아래 (말 얼굴 + 하트 + 코인)
	_chips = Control.new()
	_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_chips)
	_chips.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# 장부형 상태창: A 팀 왼쪽 위 · B 팀 오른쪽 위로 쌓음 (지금 차례만 펼침)
	_crew_cards.clear()
	for p: Dictionary in _pawns:
		var team := String(p.get("team", ""))
		var right := team == "B" if team != "" else int(p["slot"]) % 2 == 1
		var card := CrewCard.new()
		card.setup(p, right, _face_tex(p), ITEM_TEX, TROPHY_TEX)
		p["chip"] = card
		_chips.add_child(card)
		_crew_cards.append(card)
	_chips.resized.connect(_layout_crew)
	_highlight_chip({})

	# 메뉴는 ESC (왼쪽 위 메뉴 버튼은 없앰 — 그 자리는 1 번 플레이어)
	var pl := CanvasLayer.new()
	pl.layer = 50
	pl.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(pl)
	_pause = PauseMenu.new()
	pl.add_child(_pause)
	_pause.set_leave_text(exit_label())
	_pause.leave_requested.connect(_exit_to_menu)
	# 가운데 위: 라운드 수
	_round_label = _outlined_label("", 28)
	_round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# 밝은 바닥 위에서도 읽히게 진한 판을 깔아 줌 (글 길이에 맞춰 늘어남)
	var rl_bg := StyleBoxFlat.new()
	rl_bg.bg_color = Color(0.015, 0.09, 0.1, 0.82)
	rl_bg.border_color = Color(AQUA, 0.35)
	rl_bg.set_border_width_all(1)
	rl_bg.set_corner_radius_all(14)
	rl_bg.content_margin_left = 16
	rl_bg.content_margin_right = 18
	rl_bg.content_margin_top = 8
	rl_bg.content_margin_bottom = 10
	_round_label.add_theme_stylebox_override("normal", rl_bg)
	_round_label.add_theme_constant_override("line_spacing", 2)
	_round_label.visible = false
	root.add_child(_round_label)
	_round_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 22)
	_round_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_round_label.modulate.a = 0.0     # 보이는 건 항해 일지 (이 글은 보임 여부 · 글 내용만 씀)
	_voyage = VoyageLog.new()
	_voyage.setup(self)
	root.add_child(_voyage)

	# 감정 표현: 왼쪽 아래 구석은 채팅 자리라, 오른쪽 아래 [내 말] 왼쪽에
	_emo_btn = HudStyle.key_button("T", tr("EMOTES"))
	_emo_btn.set_meta("sfx", "")
	_emo_btn.pressed.connect(func() -> void: _emotes.toggle())
	root.add_child(_emo_btn)
	_emo_btn.visible = false
	_my_pawn_btn = HudStyle.key_button("TAB", tr("MY PAWN"))
	_my_pawn_btn.pressed.connect(_focus_my_pawn)
	root.add_child(_my_pawn_btn)
	# 오른쪽 아래 구석
	_my_pawn_btn.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 28)
	_my_pawn_btn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_my_pawn_btn.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_my_pawn_btn.visible = false
	if _cam_turns():      # 시점 돌리기 안내 (내 말 버튼 바로 위에 같이 붙어 다님)
		var look := HudStyle.key_button("RIGHT DRAG", "LOOK AROUND")
		look.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for lb in look.find_children("*", "Label", true, false):      # 언어를 바꿔도 따라 바뀌게
			(lb as Label).auto_translate_mode = Node.AUTO_TRANSLATE_MODE_ALWAYS
		look.focus_mode = Control.FOCUS_NONE
		_my_pawn_btn.add_child(look)
		var put := func() -> void: look.position = Vector2(_my_pawn_btn.size.x - look.size.x, -look.size.y - 8.0)
		look.resized.connect(put)
		_my_pawn_btn.resized.connect(put)
		put.call_deferred()

	var put_emo := func() -> void: _emo_btn.position = _my_pawn_btn.position + Vector2(-_emo_btn.size.x - 10.0, _my_pawn_btn.size.y - _emo_btn.size.y)
	_my_pawn_btn.item_rect_changed.connect(put_emo)
	_my_pawn_btn.visibility_changed.connect(func() -> void:
		_emo_btn.visible = _my_pawn_btn.visible
		put_emo.call_deferred())
	_emo_btn.resized.connect(put_emo)

	_popup_root = Control.new()
	_popup_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_popup_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_popup_root)

	_emotes = EmoteLayer.new()
	_emotes.setup(self)
	root.add_child(_emotes)

	_title = Label.new()
	_title.text = board_title()
	_title.add_theme_font_size_override("font_size", 64)
	_title.add_theme_color_override("font_outline_color", DEEP)
	_title.add_theme_constant_override("outline_size", 18)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_title.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_title.position.y = 110
	_title.modulate.a = 0.0
	root.add_child(_title)

	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## 규칙 안내 카드 (가방 아이템 카드 모양): 그림 · 이름 · 작은 설명. hold 초 뒤 사라짐
func _rule_card(title: String, text: String, hold: float) -> void:
	var rc := RuleCard.new()
	rc.setup(title, text)
	_popup_root.add_child(rc)
	await get_tree().create_timer(hold, false).timeout
	if is_instance_valid(rc):
		await rc.fade_out()


## 고르는 창 · 묻는 창 (설명창과 같은 하단 모양)
func _rule_dialog(title: String, text: String = "", icon: Texture2D = null) -> RuleDialog:
	var d := RuleDialog.new()
	d.setup(title, text, icon)
	_popup_root.add_child(d)
	return d


## 규칙 안내 카드: 화면 가운데에 아이템 창과 같은 금테 창 (아이콘 · 이름 · 작은 글씨 설명). hold 초 뒤 사라짐
func _info_card(_icon_tex: Texture2D, title: String, body: String, hold: float) -> void:
	await _rule_card(title, body, hold)      # 설명창 모양으로 통일 (2026-12-12)


## 화면 아래 자막: 규칙 안내 같은 설명 (반투명 띠 위 흰 글씨). hold 초 동안 보였다가 사라짐
func _subtitle(text: String, hold: float) -> void:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.04, 0.06, 0.62)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = text
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_font_size_override("font_size", 34)
	l.add_theme_color_override("font_color", Color(0.96, 0.95, 0.9))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(l)
	_popup_root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_bottom = -110.0
	panel.offset_top = panel.offset_bottom - panel.get_combined_minimum_size().y
	panel.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(panel, "modulate:a", 1.0, 0.2)
	t.tween_interval(hold)
	t.tween_property(panel, "modulate:a", 0.0, 0.3)
	t.tween_callback(panel.queue_free)
	await get_tree().create_timer(0.2 + hold * 0.55, false).timeout      # 자막이 뜬 채로 다음 진행 (주사위가 굴러가는 동안에도 보임)


func _outlined_label(text: String, font_size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_outline_color", DEEP)
	l.add_theme_constant_override("outline_size", maxi(8, font_size / 4))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _glass(bg: Color, border: Color, bw: int, radius: int = 16) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(14)
	s.content_margin_left = 22
	s.content_margin_right = 22
	s.anti_aliasing = true
	return s


func _glass_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_stylebox_override("normal", _glass(Color(0.02, 0.17, 0.16, 0.7), Color(AQUA, 0.3), 1))
	b.add_theme_stylebox_override("hover", _glass(Color(0.08, 0.4, 0.36, 0.75), Color(AQUA, 0.6), 1))
	b.add_theme_stylebox_override("pressed", _glass(Color(0.03, 0.26, 0.24, 0.8), AQUA, 1))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return b


## 왼쪽 아래 칸 종류 안내판
func _build_legend() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := _glass(Color(0.02, 0.15, 0.14, 0.72), Color(AQUA, 0.25), 1, 14)
	st.content_margin_left = 16
	st.content_margin_right = 18
	st.content_margin_top = 12
	st.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", st)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	panel.add_child(v)
	_legend_box = v
	var head := Label.new()
	head.text = "SPACES"
	head.add_theme_font_size_override("font_size", 14)
	head.add_theme_color_override("font_color", AQUA)
	v.add_child(head)
	for kind in BoardWorld.KIND_ORDER:
		_legend_row(v, kind)
	if not world.spaces_of_kind("harpoon").is_empty():
		_legend_row(v, "harpoon")
	return panel


func _legend_row(v: VBoxContainer, kind: String) -> void:
	var row := HBoxContainer.new()
	row.name = "Row_" + kind
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	row.add_child(_kind_swatch(kind, 30))
	var l := Label.new()
	l.text = BoardWorld.KIND_NAMES[kind]
	l.add_theme_font_size_override("font_size", 17)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)


## +5 / -5 칸이 처음 생기면 안내판에도 한 줄 추가
func _legend_add(kind: String) -> void:
	if _legend_box and not _legend_box.has_node("Row_" + kind):
		_legend_row(_legend_box, kind)


func _kind_swatch(kind: String, px: int) -> Panel:
	var sw := Panel.new()
	sw.custom_minimum_size = Vector2(px, px)
	sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ss := StyleBoxFlat.new()
	ss.bg_color = BoardWorld.TILE_COLORS[kind]
	ss.border_color = Color(0.95, 0.95, 0.9)
	ss.set_border_width_all(2)
	ss.set_corner_radius_all(int(px * 0.2))
	sw.add_theme_stylebox_override("panel", ss)
	var ic := TextureRect.new()
	ic.texture = BoardWorld.ICONS[kind]
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ic.offset_left = px * 0.16
	ic.offset_top = px * 0.16
	ic.offset_right = -px * 0.16
	ic.offset_bottom = -px * 0.16
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sw.add_child(ic)
	return sw


## 이름표 판: 진한 바탕 + 플레이어 색 테두리 (지금 차례면 밝고 굵게)
## 상태창 겉판: 짙은 바다색 판 + 놋쇠 테두리 (차례인 사람은 자기 색으로 빛남)
const BRASS := Color(0.84, 0.68, 0.38)
func _chip_style(p: Dictionary, on: bool) -> StyleBoxFlat:
	var c: Color = p["color"]
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.02, 0.075, 0.09, 0.93) if not on else Color(0.03, 0.13, 0.14, 0.95)
	s.border_color = c.lightened(0.2) if on else Color(BRASS, 0.85)
	s.set_border_width_all(3 if on else 2)
	s.set_corner_radius_all(18)
	s.set_content_margin_all(4)
	s.shadow_color = Color(c, 0.6) if on else Color(0, 0, 0, 0.5)
	s.shadow_size = 16 if on else 8
	s.anti_aliasing = true
	return s


func _pill(bg: Color, radius := 10, mx := 8, my := 2) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = mx
	sb.content_margin_right = mx
	sb.content_margin_top = my
	sb.content_margin_bottom = my
	sb.anti_aliasing = true
	pc.add_theme_stylebox_override("panel", sb)
	return pc


func _make_chip(p: Dictionary, right := false) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_stylebox_override("panel", _chip_style(p, false))
	# 안쪽 가는 테 (내 색)
	var frame := PanelContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fs := StyleBoxFlat.new()
	fs.bg_color = Color(0, 0, 0, 0)
	fs.border_color = Color((p["color"] as Color).lightened(0.1), 0.45)
	fs.set_border_width_all(1)
	fs.set_corner_radius_all(14)
	fs.content_margin_left = 10
	fs.content_margin_right = 12
	fs.content_margin_top = 7
	fs.content_margin_bottom = 7
	fs.anti_aliasing = true
	frame.add_theme_stylebox_override("panel", fs)
	chip.add_child(frame)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	frame.add_child(h)
	var face := _portrait(p)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 3)
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var align := BoxContainer.ALIGNMENT_END if right else BoxContainer.ALIGNMENT_BEGIN
	# 이름 (+ 팀)
	var nr := HBoxContainer.new()
	nr.alignment = align
	nr.add_theme_constant_override("separation", 8)
	if String(p["team"]) != "":
		var tl := Label.new()
		tl.text = String(p["team"])
		tl.add_theme_font_size_override("font_size", 17)
		tl.add_theme_color_override("font_color", AQUA)
		nr.add_child(tl)
	# 1P · 2P 표시 (놋쇠 글씨) + 이름판 (내 색 띠)
	var badge := Label.new()
	badge.text = "%dP" % (int(p.get("slot", 0)) + 1)
	badge.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	badge.add_theme_font_size_override("font_size", 17)
	badge.add_theme_color_override("font_color", BRASS.lightened(0.15))
	badge.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	badge.add_theme_constant_override("outline_size", 4)
	var plate := _pill(Color((p["color"] as Color).darkened(0.45), 0.92), 8, 10, 1)
	var l := Label.new()
	l.text = p["name"]
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED if bool(p.get("custom_name", false)) else Node.AUTO_TRANSLATE_MODE_INHERIT
	l.add_theme_font_size_override("font_size", 21)
	l.add_theme_color_override("font_color", Color(0.98, 1.0, 0.98))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("outline_size", 3)
	plate.add_child(l)
	if right:
		nr.add_child(plate)
		nr.add_child(badge)
	else:
		nr.add_child(badge)
		nr.add_child(plate)
	info.add_child(nr)
	# 하트 줄
	var hr := HBoxContainer.new()
	hr.alignment = align
	hr.add_theme_constant_override("separation", 1)
	hr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 코인 · 방패 · 가방 줄
	var cr := HBoxContainer.new()
	cr.alignment = align
	cr.add_theme_constant_override("separation", 6)
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in _stat_keys():
		if k == "hearts":
			for q in Rules.HEARTS_MAX:
				var hi := TextureRect.new()
				hi.texture = HEART_TEX
				hi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				hi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				hi.custom_minimum_size = Vector2(26, 26)
				hi.pivot_offset = Vector2(13, 13)
				hr.add_child(hi)
			p["heart_row"] = hr
			continue
		var pill := _pill(Color(0, 0, 0, 0.32), 10, 8, 0)
		var ph := HBoxContainer.new()
		ph.add_theme_constant_override("separation", 5)
		pill.add_child(ph)
		var ic := TextureRect.new()
		ic.texture = _stat_tex(k)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(24, 24)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ph.add_child(ic)
		var n := Label.new()
		n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		n.add_theme_font_size_override("font_size", 23)
		n.add_theme_color_override("font_color", GOLD)
		n.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
		n.add_theme_constant_override("outline_size", 4)
		n.custom_minimum_size = Vector2(26, 0)
		ph.add_child(n)
		cr.add_child(pill)
		p[k + "_label"] = n
	if hr.get_child_count() > 0:
		var hp_pill := _pill(Color(0, 0, 0, 0.32), 10, 6, 2)
		hp_pill.size_flags_horizontal = Control.SIZE_SHRINK_END if right else Control.SIZE_SHRINK_BEGIN
		hp_pill.add_child(hr)
		info.add_child(hp_pill)
	info.add_child(cr)
	# 방패 (생존전: 있을 때만 보임)
	var sh := TextureRect.new()
	sh.texture = SHIELD_TEX
	sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sh.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sh.custom_minimum_size = Vector2(26, 26)
	sh.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sh.visible = false
	cr.add_child(sh)
	p["shield_icon"] = sh
	# 가방 (들고 있는 아이템 사진 · 최대 3)
	var bag := HBoxContainer.new()
	bag.add_theme_constant_override("separation", 2)
	bag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in Rules.BAG_SIZE:
		var it := TextureRect.new()
		it.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		it.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		it.custom_minimum_size = Vector2(28, 28)
		it.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		it.visible = false
		bag.add_child(it)
	cr.add_child(bag)
	p["bag_box"] = bag
	# 오른쪽 모서리는 얼굴이 바깥(오른쪽)에 오게
	if right:
		h.add_child(info)
		h.add_child(face)
	else:
		h.add_child(face)
		h.add_child(info)
	_refresh_chip(p)
	return chip


## 말 얼굴 사진: 내 말(색 · 꾸미기 그대로)의 머리를 작은 화면에 따로 찍어 동그란 판 위에 띄움
const FACE_PX := 88
func _portrait(p: Dictionary) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(FACE_PX, FACE_PX)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var disc := Panel.new()
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ds := StyleBoxFlat.new()
	var pc: Color = p["color"]
	ds.bg_color = pc.darkened(0.55).lerp(Color(0.02, 0.1, 0.12), 0.35)
	ds.border_color = BRASS
	ds.set_border_width_all(3)
	ds.anti_aliasing = true
	ds.set_corner_radius_all(FACE_PX / 2)
	disc.add_theme_stylebox_override("panel", ds)
	holder.add_child(disc)
	disc.position = Vector2(0, 0)
	disc.size = Vector2(FACE_PX, FACE_PX)
	# 안쪽 고리 (내 색)
	var ring := Panel.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rs := StyleBoxFlat.new()
	rs.bg_color = Color(0, 0, 0, 0)
	rs.border_color = pc.lightened(0.15)
	rs.set_border_width_all(2)
	rs.set_corner_radius_all(FACE_PX / 2 - 5)
	rs.anti_aliasing = true
	ring.add_theme_stylebox_override("panel", rs)
	holder.add_child(ring)
	ring.position = Vector2(5, 5)
	ring.size = Vector2(FACE_PX - 10, FACE_PX - 10)
	var vp := _make_face_vp(p)
	holder.add_child(vp)
	var tr_ := TextureRect.new()
	tr_.texture = vp.get_texture()
	tr_.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr_.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr_.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	holder.add_child(tr_)
	# 머리가 판 위로 살짝 튀어나오게 (모자까지 보이게)
	tr_.position = Vector2(-8, -14)
	tr_.size = Vector2(FACE_PX + 16, FACE_PX + 16)
	p["face_vp"] = vp
	# 한 번 찍고 나면 멈춤 (꾸미기가 바뀌면 다시 찍음)
	_freeze_face.call_deferred(vp)
	return holder


## 말 얼굴만 찍는 작은 화면 (모자 · 꾸미기 그대로)
func _make_face_vp(p: Dictionary) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(FACE_PX * 2, FACE_PX * 2)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.85, 0.9)
	e.ambient_light_energy = 0.55
	env.environment = e
	vp.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-30, 25, 0)
	key.light_energy = 1.25
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-15, 200, 0)
	rim.light_energy = 0.6
	rim.light_color = Color(0.6, 0.9, 1.0)
	vp.add_child(rim)
	var pawn := Pawn3D.new()
	pawn.color = p["color"]
	pawn.look = p.get("look", {})
	pawn.rotation.y = 0.35 if int(p.get("slot", 0)) % 2 == 0 else -0.35   # 살짝 비스듬히 (화면 안쪽을 봄)
	vp.add_child(pawn)
	var cam := Camera3D.new()
	cam.fov = 30.0
	var eye := Vector3(0, 0.9, 1.05)
	cam.transform = Transform3D(Basis.looking_at(Vector3(0, 0.83, 0) - eye, Vector3.UP), eye)   # 아직 트리 밖이라 look_at 대신
	vp.add_child(cam)
	return vp


## 상태창용 얼굴 그림: 화면 밖에 둔 작은 화면에 한 번 찍어 둠
func _face_tex(p: Dictionary) -> Texture2D:
	if _face_vps == null:
		_face_vps = Node.new()
		add_child(_face_vps)
	var vp := _make_face_vp(p)
	_face_vps.add_child(vp)
	p["face_vp2"] = vp
	_freeze_face.call_deferred(vp)
	return vp.get_texture()


func _freeze_face(vp: SubViewport) -> void:
	for k in 3:
		await get_tree().process_frame
	if is_instance_valid(vp):
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _refresh_chip(p: Dictionary) -> void:
	if p.has("chip") and p["chip"] is CrewCard:
		(p["chip"] as CrewCard).refresh()
		_layout_crew()


## 하트를 잃었을 때 이름표: 잃은 하트 칸이 붉게 번쩍 → 비고, 이름표가 좌우로 흔들림
func _chip_hurt(p: Dictionary, lost_from: int, lost_to: int) -> void:
	if p.has("chip") and p["chip"] is CrewCard:
		(p["chip"] as CrewCard).hurt(lost_from, lost_to)


## 내 말이 맞았을 때: 화면 가장자리가 붉게 번쩍
func _hit_flash() -> void:
	var cr := ColorRect.new()
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform float a = 0.0;
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float v = smoothstep(0.45, 1.25, length(p * vec2(0.9, 1.0)));
	COLOR = vec4(0.85, 0.05, 0.05, v * a);
}
"""
	m.shader = sh
	cr.material = m
	_popup_root.add_child(cr)
	cr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var t := create_tween()
	# (헤드리스에선 셰이더 속성 목록이 비어 tween_property 가 안 됨 → 직접 값을 넣음)
	var set_a := func(v: float) -> void: m.set_shader_parameter("a", v)
	t.tween_method(set_a, 0.0, 0.75, 0.08)
	t.tween_method(set_a, 0.75, 0.0, 0.6)
	t.tween_callback(cr.queue_free)


## 지금 차례인 사람 상태창만 펼침 (차례가 없을 때는 내 것을 펼쳐 둠)
func _highlight_chip(p: Dictionary) -> void:
	var me := _my_pawn() if p.is_empty() else {}
	for q in _pawns:
		if not (q.get("chip") is CrewCard):
			continue
		var card: CrewCard = q["chip"]
		var open: bool = q == p or (p.is_empty() and q == me)
		card.set_state(open, q == p)
	_layout_crew()


## 상태창 쌓기: 왼쪽 열 · 오른쪽 열 각각 위에서부터 (펼친 판은 '차례' 꼬리표 자리만큼 띄움)
func _layout_crew() -> void:
	if _chips == null:
		return
	var w := _chips.size.x
	var y := {false: 22.0, true: 22.0}
	for card: CrewCard in _crew_cards:
		if not is_instance_valid(card):
			continue
		if card.expanded and card.now:
			y[card.right] += 8.0
		card.position = Vector2(w - 22.0 - card.size.x if card.right else 22.0, y[card.right])
		y[card.right] += card.size.y + 8.0


# ── 매 프레임: 주사위 버튼 · 남은 칸 숫자 · 갈림길 화살표 위치 ─────────
func _update_play_ui() -> void:
	if _dice.visible:
		var r: Rect2 = _dice.screen_rect(_camera).grow(18.0)
		_dice_btn.position = r.position
		_dice_btn.size = r.size
		_click_hint.position = Vector2(r.get_center().x - _click_hint.size.x * 0.5, r.position.y - 46.0 + sin(Time.get_ticks_msec() * 0.008) * 6.0)
	_dice_btn.visible = _awaiting_roll and not _bag_open
	_click_hint.visible = false
	if _cmd_bar:
		var n_items := (_turn_pawn.get("items", []) as Array).size() if not _turn_pawn.is_empty() else 0
		_cmd_bar.visible = _awaiting_roll and not _bag_open
		_item_btn.disabled = n_items == 0
		HudStyle.key_text(_item_btn, tr("ITEMS") + "  %d / %d" % [n_items, Rules.BAG_SIZE])
		_help_btn.visible = _cmd_bar.visible and not _turn_pawn.is_empty() and _can_help(_turn_pawn)
		# 매번 정확히 화면 가운데 아래로 (버튼이 늘었다 줄었다 해도 가운데가 안 틀어지게)
		if _cmd_bar.visible:
			var vs := _root.size
			_cmd_bar.size = _cmd_bar.get_combined_minimum_size()
			_cmd_bar.position = Vector2(round((vs.x - _cmd_bar.size.x) * 0.5), vs.y - _cmd_bar.size.y - 30.0)
	if _steps_label.visible and not _turn_pawn.is_empty():
		var wp: Vector3 = (_turn_pawn["node"] as Node3D).position + Vector3(0, 3.0, 0)
		if not _camera.is_position_behind(wp):
			var sp := _camera.unproject_position(wp)
			_steps_label.position = sp - _steps_label.size * 0.5
	for btn in _arrows + _course_arrows:
		var t: int = btn.tile
		var from_t: int = int(btn.get_meta("from")) if btn.has_meta("from") else int(_turn_pawn.get("tile", -1))
		if from_t < 0:
			continue
		var from: Vector3 = world.spaces[from_t]["pos"]
		var to: Vector3 = world.spaces[t]["pos"]
		var dir := Vector3(to.x - from.x, 0, to.z - from.z).normalized()
		var at := from + dir * 1.9 + Vector3(0, 0.35, 0)
		if _camera.is_position_behind(at):
			continue
		var s0 := _camera.unproject_position(at)
		var s1 := _camera.unproject_position(at + dir)
		btn.angle = (s1 - s0).angle()
		btn.position = s0 - btn.size * 0.5


# ── 차례 진행 ────────────────────────────────────────────────
## 한 사람 차례: 주사위 → 이동(갈림길 고르기) → 칸에 멈춤. 칸 효과는 _tile_effect 로 따로.
## rig > 0 이면 그 숫자가 나오고, forced = {칸: 다음 칸} 이면 갈림길에서 그쪽만 고를 수 있음 (튜토리얼용)
func _play_turn(p: Dictionary, rig: int = 0, forced: Dictionary = {}) -> void:
	p.erase("helped")
	_turn_pawn = p
	_landed = false
	_dice_hit = false
	_bell_off(p)
	_highlight_chip(p)
	await _turn_banner(p)
	var node: Node3D = p["node"]
	if _ctl(p) == "me":
		_free_view = false   # 내 차례가 오면 다시 내 말로
	# 말과 머리 위 주사위가 같이 잘 보이게
	if _cam_follow_ok(p):
		_follow = null
		if _cam_follow_ok(p):
			# 내 차례는 조금 물러서서 (주변 칸과 갈림길이 보이게)
			_move_camera(node.position + Vector3(0, 1.3, 0), _turn_zoom(1.6 if _ctl(p) == "me" else 1.25), 0.6)
	await get_tree().create_timer(0.6, false).timeout
	# 보드마다: 주사위 대신 다른 걸 할 수 있음 (해변 레이스: 상점). true 면 이번 차례는 이동 없이 끝
	if await _pre_turn(p):
		_landed = true
		return
	_turn_dice(p)
	_dice.show_at(node.position + Vector3(0, DICE_H, 0))
	# 주사위 굴리기 전: 아이템을 쓸 수 있음 (순간이동서를 쓰면 이번 차례는 이동으로 끝)
	if _is_remote(p):
		while true:
			var d = await _get_dec(p, "roll")
			if typeof(d) == TYPE_STRING and String(d).begins_with("help:"):
				await _do_help(p, String(d).substr(5))
				await _back_to_dice(p)
				continue
			if typeof(d) == TYPE_STRING and String(d).begins_with("item:"):
				if await _use_item(p, int(String(d).substr(5))):
					_dice.hide_dice()
					_landed = true
					return
				await _back_to_dice(p)
				continue
			break
		_dice_hit = true
	elif _is_auto(p):
		await get_tree().create_timer(1.0, false).timeout
		var hk := _use_aux(p)
		var hh := _cpu_help(p)
		_rng = hk
		if hh != "":
			_put_dec(p, "help:" + hh)
			await _do_help(p, hh)
			await _back_to_dice(p)
		while true:
			var keep := _use_aux(p)
			var k := _cpu_pick_item(p)
			_rng = keep
			if k < 0:
				break
			_put_dec(p, "item:%d" % k)
			if await _use_item(p, k):
				_dice.hide_dice()
				_landed = true
				return
			await _back_to_dice(p)
		_dice_hit = true
		_put_dec(p, "roll")
	else:
		_item_req = -1
		_help_req = ""
		_awaiting_roll = true
		_idle_begin()
		while not _dice_hit:
			if _idle_up() and _item_req < 0 and _help_req == "":
				if _bag_open:
					_close_bag()
				_hit_dice()
				break
			if _help_req != "":
				var h := _help_req
				_help_req = ""
				_awaiting_roll = false
				_put_dec(p, "help:" + h)
				await _do_help(p, h)
				await _back_to_dice(p)
				_awaiting_roll = true
			if _item_req >= 0:
				var k := _item_req
				_item_req = -1
				_awaiting_roll = false
				_put_dec(p, "item:%d" % k)
				if await _use_item(p, k):
					_dice.hide_dice()
					_landed = true
					return
				await _back_to_dice(p)
				_awaiting_roll = true
				_idle_begin()
			await get_tree().process_frame
		_idle_end()
		_awaiting_roll = false
		_put_dec(p, "roll")
	# 그물에 걸렸으면 이번 주사위는 1~3 만
	var netted := bool(p.get("netted", false))
	var fixed := int(p.get("fixed_roll", 0))     # 황금 주사위: 고른 숫자 그대로
	p.erase("fixed_roll")
	var n: int = rig if rig > 0 else (fixed if fixed > 0 else (_rng.randi_range(1, 3) if netted else _roll_value(p)))
	Audio.play("dice_shake")
	_pawn_bump(node)
	await _roll_show(p, n)
	Audio.play("dice_land")
	if n == 6 and _counts(p):
		Feats.add("six")
	n = await _bonus_sum(p, n)
	if netted:
		_free_net(p)
	# 추가 주사위 (1~3) 를 한 번 더 굴려 더함
	if bool(p.get("extra_die", false)):
		p.erase("extra_die")
		_steps_label.text = str(n)
		_steps_label.visible = true
		_pop(_steps_label)
		await get_tree().create_timer(0.5, false).timeout
		var m := _rng.randi_range(1, 3)
		Audio.play("dice_shake")
		_dice.set_skin("")
		await _dice.roll_to(m)
		Audio.play("dice_land")
		_float_text(p, "+%d" % m, GOLD, ITEM_TEX["dice"])
		n += m
	n = await _after_roll(p, n)
	_last_roll = n
	_steps_left = n
	if not bool(p.get("moved_back", false)):
		_steps_label.text = str(n)
		_steps_label.visible = true
		_pop(_steps_label)
		await get_tree().create_timer(0.45, false).timeout
	p.erase("moved_back")
	_dice.hide_dice()
	if _cam_follow_ok(p):
		_follow = node
	while _steps_left > 0 and not _game_over:
		var opts := _next_options(p)
		if opts.is_empty():
			break   # 막다른 칸 (해변 레이스의 도착점)
		var nxt: int = opts[0]
		if opts.size() > 1:
			if _is_remote(p):
				nxt = int(await _get_dec(p, opts[0]))
			elif _is_auto(p):
				await get_tree().create_timer(0.5, false).timeout
				var keep := _use_aux(p)
				nxt = _cpu_pick_path(p, opts)
				_rng = keep
				_put_dec(p, nxt)
			else:
				nxt = await _choose(p, opts, int(forced.get(int(p["tile"]), -1)))
				_put_dec(p, nxt)
		if not await _before_step(p, nxt):
			_steps_left = 0
			break
		await _hop(p, nxt)
		_steps_left -= 1
		_steps_label.text = str(_steps_left)
		_pop(_steps_label)
		if _stop_here(p, nxt):
			_steps_left = 0
			break
		if nxt == world.start_index:
			_add_coins(p, Rules.START_BONUS)
	await get_tree().create_timer(0.2, false).timeout
	_steps_label.visible = false
	Audio.play("add")
	world.bubbles_at(node.position + Vector3(0, 0.2, 0), 12, 0.5, true)
	_landed = true


# ── 아이템 (상점에서 사서 가방에) ──────────────────────────────
var _item_req := -1          ## 가방 창에서 [사용] 을 누른 아이템 번호 (내 차례 주사위 전)
var _item_btn: Button
var _help_btn: Button
var _help_req := ""      ## 내 화면에서 고른 팀원 돕기 ("heart" / "item:k")
var _bag_open := false


## 한국어가 글자 중간에서 줄바뀌지 않게: 띄어쓰기 사이 글자들을 '단어 이음표(U+2060)'로 묶음
static func _keep_words(t: String) -> String:
	var out := ""
	for i in t.length():
		out += t[i]
		if i + 1 < t.length() and t[i] != " " and t[i + 1] != " " and t[i] != "\n" and t[i + 1] != "\n":
			out += char(0x2060)
	return out


## 아이템을 쓴 뒤 다시 주사위 앞으로
## 주사위 숫자 (보드마다: 해변 레이스는 고른 특수 주사위)
func _roll_value(_p: Dictionary) -> int:
	return _rng.randi_range(1, 6)


## 차례 주사위를 띄우기 직전 (해변 레이스: 미니게임 주사위를 옆에 같이 띄움)
func _turn_dice(_p: Dictionary) -> void:
	pass


## 같이 굴린 다른 주사위 더하기 (기본: 없음)
func _bonus_sum(_p: Dictionary, n: int) -> int:
	return n


## 주사위가 굴러 숫자가 보이는 연출 (기본: 보통 주사위)
func _roll_show(_p: Dictionary, n: int) -> void:
	await _dice.roll_to(n)


## 주사위 굴리기 전에 고르는 것 (기본: 없음). true 를 돌려주면 이번 차례는 이동 없이 끝
func _pre_turn(_p: Dictionary) -> bool:
	return false


func _back_to_dice(p: Dictionary) -> void:
	var node: Node3D = p["node"]
	_follow = null
	_cinematic(Vector3.ZERO, Vector3.ZERO, 0.0, 0.5)
	if _cam_follow_ok(p):
		_move_camera(node.position + Vector3(0, 1.3, 0), 1.25, 0.6)
	await get_tree().create_timer(0.6, false).timeout
	_dice.show_at(node.position + Vector3(0, DICE_H, 0))


func _item_usable(p: Dictionary, id: String) -> bool:
	match id:
		"potion":
			return int(p["hearts"]) < Rules.HEARTS_MAX
		"shield":
			return int(p.get("shield", 0)) <= 0
		"dice":
			return not bool(p.get("extra_die", false))
		"oxygen":
			return false
		"net", "kraken_horn", "pirate_hook", "bear_trap":
			return not _others(p).is_empty()
		"mermaid_tear":
			return int(p["hearts"]) < Rules.HEARTS_MAX
		"diving_bell":
			return not p.has("bell")
		"golden_dice":
			return not p.has("fixed_roll")
	return true


## CPU: 쓸 아이템 고르기 (없으면 -1)
func _cpu_pick_item(p: Dictionary) -> int:
	var items: Array = p.get("items", [])
	for k in items.size():
		var id := String(items[k])
		if not _item_usable(p, id):
			continue
		match id:
			"potion":
				if int(p["hearts"]) <= Rules.HEARTS_MAX - 2:
					return k
			"shield":
				if int(p["hearts"]) <= 3:
					return k
			"net":
				return k
			"conch":
				for t in _traps:
					if _trap_hits(int(t), p):
						return k
			"dice":
				if _rng.randf() < 0.5:
					return k
			"mermaid_tear":
				if int(p["hearts"]) <= Rules.HEARTS_MAX - 2:
					return k
			"diving_bell":
				if int(p["hearts"]) <= 2 or _rng.randf() < 0.3:
					return k
			"kraken_horn":
				return k
			"bear_trap":
				return k
			"pirate_hook":
				for q in _others(p):
					if not (q.get("items", []) as Array).is_empty() or int(q["coins"]) >= Rules.HOOK_COINS:
						return k
			"golden_dice":
				if _rng.randf() < 0.5:
					return k
	return -1


## CPU: 상점에서 살 것 (앞에서부터 돈 · 가방이 되는 만큼)
func _cpu_shop_wants(p: Dictionary) -> Array:
	var out := []
	var items: Array = p.get("items", [])
	if int(p["hearts"]) <= Rules.HEARTS_MAX - 2:
		out.append("potion")
	if int(p.get("shield", 0)) <= 0 and not "shield" in items:
		out.append("shield")
	if int(p["coins"]) >= 23 and not "oxygen" in items:
		out.append("oxygen")
	if _rng.randf() < 0.4:
		out.append("net")
	if _rng.randf() < 0.3:
		out.append("dice")
	if _rng.randf() < 0.3:
		out.append("bear_trap")
	if _rng.randf() < 0.15:
		out.append("conch")
	if int(p["coins"]) >= 28:      # 돈이 넉넉하면 특별 상품부터
		var sp: Array = Rules.AUCTION_ITEMS.duplicate()
		if int(p["hearts"]) >= Rules.HEARTS_MAX - 1:
			sp.erase("mermaid_tear")
		out = sp + out
	return out


## 아이템 사용 → 이번 차례가 끝나면(순간이동) true
func _use_item(p: Dictionary, k: int) -> bool:
	var items: Array = p.get("items", [])
	if k < 0 or k >= items.size():
		return false
	var id := String(items[k])
	items.remove_at(k)
	_refresh_chip(p)
	_dice.hide_dice()
	await _item_pop(p, id)
	match id:
		"potion":
			Audio.play("bubbles")
			await _closeup(p, 0.4)
			_heart_fx(p, 1)
			await _heal(p, 1)
			await get_tree().create_timer(0.4, false).timeout
			await _end_cine()
		"shield":
			await _closeup(p, 0.4)
			p["shield"] = 1
			_refresh_chip(p)
			Audio.play("equip")
			_float_text(p, tr("SHIELD UP!"), Color("bfe9ff"), ITEM_TEX["shield"])
			await _shield_fx(p)
			await _end_cine()
		"dice":
			p["extra_die"] = true
			_float_text(p, "+1~3", GOLD, ITEM_TEX["dice"])
			await get_tree().create_timer(0.6, false).timeout
		"scroll":
			var t: int = await _pick_tile(p, tr("Pick a space to teleport to!"))
			if t >= 0 and t != int(p["tile"]):
				await _warp_to(p, t)
			return true
		"conch":
			await _conch(p)
		"net":
			await _throw_net(p)
		"bear_trap":
			await _set_trap(p, 1)
		"mermaid_tear":
			Audio.play("bubbles")
			await _closeup(p, 0.4)
			_heart_fx(p, 2)
			await _heal(p, 2)
			await get_tree().create_timer(0.4, false).timeout
			await _end_cine()
		"diving_bell":
			_bell_on(p)
			await get_tree().create_timer(0.8, false).timeout
		"golden_dice":
			p["fixed_roll"] = await _pick_number(p, tr("Pick your roll!"))
			_float_text(p, str(int(p["fixed_roll"])), GOLD, ITEM_TEX["golden_dice"])
			await get_tree().create_timer(0.6, false).timeout
		"kraken_horn":
			await _kraken_horn(p)
		"pirate_hook":
			await _pirate_hook(p)
	return false


## 쓴 아이템이 말 머리 위로 떠올랐다 사라짐 (진짜 3D 모델)
## 아이템을 쓰면 화면 위 가운데에 "○○ 님이 [아이템] 사용" + 무슨 효과인지 설명 (모두의 화면에, 몇 초 동안)
func _item_announce(p: Dictionary, id: String) -> void:
	var info: Dictionary = Rules.ITEMS.get(id, {})
	if info.is_empty():
		return
	for old in _popup_root.get_children():
		if old.has_meta("item_announce"):
			old.queue_free()
	var who := String(p["name"]) if bool(p.get("custom_name", false)) else tr(String(p["name"]))
	var panel := PanelContainer.new()
	panel.set_meta("item_announce", true)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(HudStyle.INK, 0.9)
	st.border_color = Color(HudStyle.BRASS, 0.75)
	st.border_width_top = 2
	st.border_width_bottom = 2
	st.border_width_left = 1
	st.border_width_right = 1
	st.content_margin_left = 18
	st.content_margin_right = 26
	st.content_margin_top = 12
	st.content_margin_bottom = 14
	st.shadow_color = Color(0, 0, 0, 0.5)
	st.shadow_size = 14
	panel.add_theme_stylebox_override("panel", st)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(h)
	var ic := HudStyle.tex(ITEM_TEX.get(id), Vector2(92, 92))
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var cap := HudStyle.label(tr("%s USED AN ITEM") % who, 14, Color(HudStyle.BRASS_HI, 0.9), HudStyle.SERIF)
	cap.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	v.add_child(cap)
	v.add_child(HudStyle.label(tr(String(info["title"])), 28, HudStyle.BONE_HI, HudStyle.SERIF))
	var ds := HudStyle.label(_keep_words(tr(String(info["text"]))), 17, Color(HudStyle.BONE, 0.88), HudStyle.SERIF)
	ds.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ds.custom_minimum_size = Vector2(520, 0)
	v.add_child(ds)
	_popup_root.add_child(panel)
	panel.reset_size()
	var vs := get_viewport().get_visible_rect().size
	panel.position = Vector2((vs.x - panel.size.x) * 0.5, 130)
	panel.modulate.a = 0.0
	var y0 := panel.position.y
	panel.position.y -= 16
	var t := create_tween()
	t.tween_property(panel, "modulate:a", 1.0, 0.2)
	t.parallel().tween_property(panel, "position:y", y0, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_interval(3.6)
	t.tween_property(panel, "modulate:a", 0.0, 0.4)
	t.tween_callback(panel.queue_free)


func _item_pop(p: Dictionary, id: String) -> void:
	_item_announce(p, id)
	var node: Node3D = p["node"]
	var m := ItemModels.make(id)
	m.scale = Vector3.ONE * 0.05
	add_child(m)
	var base := node.position + Vector3(0, 2.3, 0)
	m.position = base
	_follow = null
	if _cam_follow_ok(p):
		_move_camera(node.position + Vector3(0, 1.6, 0), 1.0, 0.5)
	var t := create_tween()
	t.tween_property(m, "scale", Vector3.ONE * 0.85, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(m, "rotation:y", TAU * 0.75, 1.2).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(m, "position:y", base.y + 0.35, 1.2).set_trans(Tween.TRANS_SINE)
	t.tween_property(m, "scale", Vector3.ONE * 0.05, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_callback(m.queue_free)
	Audio.play("equip")
	await get_tree().create_timer(1.25, false).timeout


## 덫 탐지 소라: 숨겨진 덫이 보이고 하나를 골라 해체 (쓴 사람 화면에만 덫 위치 표시)
func _conch(p: Dictionary) -> void:
	var found := []
	for t in _traps:
		if _trap_hits(int(t), p):
			found.append(int(t))
	Audio.play("aura")
	if found.is_empty():
		await _banner(tr("NO TRAPS FOUND"), "", 0.9)
		return
	var mine := _ctl(p) == "me"
	if mine:
		for t in found:
			if not _trap_marks.has(t):
				_trap_marks[t] = _trap_mark(int(t), Color(1.0, 0.3, 0.22))
	_pick_allowed = found
	var pick: int = await _pick_tile(p, tr("Pick a trap to disarm!"), found[0], "49_pick_disarm", true, tr("%s IS DISARMING A TRAP"))
	_pick_allowed = []
	if _traps.has(pick):
		_traps.erase(pick)
		if _trap_marks.has(pick):
			(_trap_marks[pick] as Node).queue_free()
			_trap_marks.erase(pick)
		Audio.play("snap")
		if mine:
			_float_text(p, tr("DISARMED!"), Color("bfe9ff"), BoardWorld.ICONS["trap"])
		await get_tree().create_timer(0.6, false).timeout


## 그물: 상대를 골라 던짐 → 그물이 덮여 다음 주사위는 1~3
func _throw_net(p: Dictionary) -> void:
	var cands := _others(p)
	if cands.is_empty():
		return
	var target: Dictionary = await _pick_player(p, cands, tr("Pick a player to catch in the net!"), "hearts")
	var pnode: Node3D = p["node"]
	var tnode: Node3D = target["node"]
	var a := pnode.position + Vector3(0, 1.4, 0)
	var b := tnode.position + Vector3(0, 0.05, 0)
	var dir := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	if Vector2(b.x - a.x, b.z - a.z).length() < 0.2:
		dir = Vector3(0, 0, 1)   # 같은 칸(크라켄 배 등): 방향이 없으면 카메라가 바로 위에서 내려다봐 시점 계산이 깨짐
	var side := Vector3(dir.z, 0, -dir.x)
	var span := Vector2(b.x - a.x, b.z - a.z).length()
	var mid := a.lerp(b, 0.5)
	_follow = null
	_cinematic(mid + side * (4.0 + span * 0.6) - dir * (1.0 + span * 0.1) + Vector3(0, 2.4 + span * 0.2, 0), mid, 1.0, 0.6)
	await get_tree().create_timer(0.6, false).timeout
	var net := ItemModels.spread_net(0.9, 1.6)
	net.position = a
	net.scale = Vector3(0.25, 0.25, 0.25)
	add_child(net)
	Audio.play("whoosh")
	var fly := clampf(span / 16.0, 0.5, 1.1)
	var ft := create_tween()
	ft.tween_method(func(f: float) -> void:
		net.position = a.lerp(b + Vector3(0, 0.3, 0), f) + Vector3(0, sin(f * PI) * (1.0 + span * 0.08), 0)
		net.rotation.y = f * TAU * 1.5
		net.scale = Vector3.ONE * lerpf(0.25, 1.0, f), 0.0, 1.0, fly).set_trans(Tween.TRANS_SINE)
	await ft.finished
	shot_hint = "68_net"
	Audio.play("splash")
	var dt := create_tween()
	dt.tween_property(net, "position", b, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	dt.parallel().tween_property(net, "scale", Vector3(1.05, 0.9, 1.05), 0.18)
	await dt.finished
	_squash(tnode)
	target["netted"] = true
	target["net_node"] = net
	_float_text(target, tr("NET!"), Color("ffe08a"), ITEM_TEX["net"])
	await get_tree().create_timer(0.9, false).timeout
	_cinematic(Vector3.ZERO, Vector3.ZERO, 0.0, 0.6)


func _free_net(p: Dictionary) -> void:
	p.erase("netted")
	var net = p.get("net_node")
	p.erase("net_node")
	if net is Node3D and is_instance_valid(net):
		var t := create_tween()
		t.tween_property(net, "scale", Vector3.ONE * 0.05, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		t.tween_callback(net.queue_free)


## [E 아이템] → 아래에서 올라오는 가방 서랍: 고르고 SPACE 사용 / G 팀원에게 주기
func _open_bag(p: Dictionary) -> void:
	if _bag_open:
		return
	_bag_open = true
	var items: Array = p.get("items", [])
	var ok := []
	for id in items:
		ok.append(_item_usable(p, String(id)))
	var m := _mate(p) if String(p.get("team", "")) != "" else {}
	var give := not m.is_empty() and not p.has("helped") and _can_give_item(p, m)
	var d := BagDrawer.new()
	d.setup(items, ok, give, ITEM_TEX)
	_popup_root.add_child(d)
	d.use_item.connect(func(k: int) -> void:
		_bag_open = false
		_item_req = k)
	d.give_item.connect(func(k: int) -> void:
		_bag_open = false
		_help_req = "item:%d" % k)
	d.closed.connect(func() -> void: _bag_open = false)
	shot_hint = "69_bag"


## CPU 갈림길: 남은 걸음으로 멈출 칸을 내다보고
## 크라켄이 노린 붉은 칸 · 독가시 칸 (하트가 1 개면 크라켄의 보물상자도)을 피함, 비슷하면 아무 데나
func _cpu_pick_path(p: Dictionary, opts: Array) -> int:
	var pick: int = opts[0]
	var low := INF
	for o in opts:
		var r := _cpu_risk(p, int(o)) + _rng.randf() * 0.5
		if r < low:
			low = r
			pick = int(o)
	return pick


## 이 길(first)로 가면 멈출 칸이 얼마나 위험한지 (갈림길에선 첫 길로 간다고 보고 내다봄)
func _cpu_risk(p: Dictionary, first: int) -> float:
	var prev: int = p["tile"]
	var cur := first
	for k in maxi(_steps_left - 1, 0):
		var nxt := -1
		for l in world.spaces[cur]["links"]:
			if int(l) != prev:
				nxt = int(l)
				break
		if nxt < 0:
			nxt = prev
		prev = cur
		cur = nxt
	var risk := 0.0
	if world.danger_tiles().has(cur):
		risk += 10.0
	if String(_tile_mods.get(cur, "")) == "urchin":
		risk += 8.0
	var kind := String(world.spaces[cur]["kind"])
	if kind == "kraken_chest" and int(p.get("hearts", 3)) <= 1:
		risk += 5.0
	if kind == "shop" and int(p.get("hearts", 3)) < Rules.HEARTS_MAX and int(p["coins"]) >= Rules.POTION_PRICE * shop_price_mult:
		risk -= 2.0
	return risk


## from 칸에서(직전 칸 prev 로 되돌아가지 않고) target 까지 칸 수
func _distance(from: int, prev: int, target: int) -> int:
	var queue := [[from, prev, 0]]
	var seen := {}
	while queue.size() > 0:
		var it: Array = queue.pop_front()
		if int(it[0]) == target:
			return int(it[2])
		var key := "%d_%d" % [it[0], it[1]]
		if seen.has(key) or int(it[2]) > 40:
			continue
		seen[key] = true
		var links: Array = world.spaces[int(it[0])]["links"]
		for l in links:
			if int(l) == int(it[1]) and links.size() > 1:
				continue
			queue.append([int(l), int(it[0]), int(it[2]) + 1])
	return 999


## 주사위를 다 굴린 뒤 (보너스 주사위 · 관문 검사 등) — 움직일 칸 수를 돌려줌. 게임이 덮어씀
## 한 칸 나아가기 직전 (false 면 이동을 여기서 끝냄 · 해변 레이스 흔들다리 판정)
func _before_step(_p: Dictionary, _nxt: int) -> bool:
	return true


func _after_roll(_p: Dictionary, n: int) -> int:
	return n


## 한 칸 옮길 때마다 불림. true 면 남은 칸이 있어도 거기서 멈춤 (해변 레이스: 도착점) — 게임이 덮어씀
func _stop_here(_p: Dictionary, _tile: int) -> bool:
	return false


## 상점 · 화물칸에 나오는 아이템 목록 — 게임이 덮어씀 (해변 레이스는 하트 · 덫 아이템 없음)
## 상점 값: 가라앉은 섬에서 특별 상품(경매 물건)은 SPECIAL_MARKUP 배 · 상점 대혼란이면 두 배
func _item_cost(id: String) -> int:
	var c := float(Rules.ITEMS[id]["price"])
	if survival() and id in Rules.AUCTION_ITEMS:
		c *= Rules.SPECIAL_MARKUP
	return int(round(c)) * shop_price_mult


func _item_pool() -> Array:
	return Rules.ITEM_ORDER


func _next_options(p: Dictionary) -> Array:
	var links: Array = world.spaces[int(p["tile"])]["links"]
	var out := []
	for l in links:
		if int(l) != int(p["prev"]):
			out.append(int(l))
	if out.is_empty():
		out = links.duplicate()
	return out


## 갈림길: 화살표를 띄우고 고를 때까지 기다림 → 고른 칸 번호
func _choose(p: Dictionary, opts: Array, forced: int) -> int:
	_choice = -1
	_forced_next = forced
	_follow = null
	if _cam_follow_ok(p):
		_move_camera((p["node"] as Node3D).position, 1.25, 0.5)
	for t in opts:
		var a := PathArrow.new()
		a.tile = int(t)
		a.locked = forced >= 0 and int(t) != forced
		a.pressed.connect(func() -> void: _choice = a.tile)
		_root.add_child(a)
		_arrows.append(a)
	_choosing = true
	_idle_begin()
	while _choice < 0:
		if _idle_up():
			_choice = int(opts[0])
		await get_tree().process_frame
	_idle_end()
	_choosing = false
	for a in _arrows:
		(a as Node).queue_free()
	_arrows.clear()
	if _cam_follow_ok(p):
		_follow = p["node"]
	return _choice


func _forced_arrow() -> Control:
	for a in _arrows:
		if not a.locked:
			return a
	return _arrows[0] if _arrows.size() > 0 else null


func _pick_forced() -> void:
	var a := _forced_arrow()
	if a:
		_choice = a.tile


## 열어 둔 가방 · 팀원 돕기 창 닫기 (자리를 비워 자동으로 넘어갈 때)
func _close_bag() -> void:
	_bag_open = false
	for c in _popup_root.get_children():
		if c is BagDrawer or c is RuleDialog:
			c.queue_free()


func _hit_dice() -> void:
	if _awaiting_roll:
		_dice_hit = true


## 칸 위에 서는 자리 (여럿이 같은 칸이면 살짝 비켜 섬)
func _spot_on(tile: int, p: Dictionary) -> Vector3:
	var top: Vector3 = world.spaces[tile]["pos"]
	if tile == world.start_index:
		return world.start_spots(_pawns.size())[int(p["start_i"])]
	var f: float = world.tile_size / BoardWorld.TILE    # 큰 칸이면 말 사이도 넓게
	var offs := [Vector3.ZERO, Vector3(0.6, 0, 0.35) * f, Vector3(-0.6, 0, 0.35) * f, Vector3(0, 0, -0.55) * f]
	# 이미 누가 서 있는 자리는 빼고 고름. (사람 수로만 정하면, 먼저 온 말이 떠난 뒤 온 말이 남아 있던 말과 똑같은 자리에 포개졌음)
	var used := {}
	for q in _pawns:
		if q != p and int(q["tile"]) == tile and bool(q.get("alive", true)):
			var sq: Array = q.get("spot_at", [-1, 0])
			if int(sq[0]) == tile:
				used[int(sq[1])] = true
	var mine: Array = p.get("spot_at", [-1, 0])
	var k := int(mine[1]) if int(mine[0]) == tile else 0      # 이미 이 칸에 서 있으면 그 자리 그대로
	if used.has(k):
		k = 0
		while used.has(k) and k < offs.size() - 1:
			k += 1
	p["spot_at"] = [tile, k]
	return top + offs[k]


func _hop(p: Dictionary, nxt: int) -> void:
	var node: Node3D = p["node"]
	var from := node.position
	var to := _spot_on(nxt, p)
	p["prev"] = p["tile"]
	p["tile"] = nxt
	var dy := to.y - from.y
	var t := create_tween()
	if absf(dy) > 4.0:
		# 줄사다리 오르내리기 (크라켄의 배 돛대 망대): 천천히, 좌우로 살짝 흔들리며
		var dur := 0.35 + absf(dy) * 0.045
		t.tween_method(func(f: float) -> void:
			var e := f * f * (3.0 - 2.0 * f)
			node.position = from.lerp(to, e) + Vector3(0, sin(f * PI) * 0.6, 0) + Vector3(sin(f * TAU * 3.0) * 0.12, 0, 0), 0.0, 1.0, dur)
	else:
		var lift := 0.9 + maxf(0.0, dy)
		t.tween_method(func(f: float) -> void: node.position = from.lerp(to, f) + Vector3(0, sin(f * PI) * lift, 0), 0.0, 1.0, HOP_TIME)
	await t.finished
	Audio.play("step")
	_squash(node)


func _squash(node: Node3D) -> void:
	var t := create_tween()
	t.tween_property(node, "scale", Vector3(1.15, 0.82, 1.15) * PAWN_SCALE, 0.07)
	t.tween_property(node, "scale", Vector3.ONE * PAWN_SCALE, 0.16).set_trans(Tween.TRANS_BACK)


func _pawn_bump(node: Node3D) -> void:
	var y := node.position.y
	var t := create_tween()
	t.tween_property(node, "position:y", y + 0.9, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_property(node, "position:y", y, 0.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


func _pop(c: Control) -> void:
	c.pivot_offset = c.size * 0.5
	var t := create_tween()
	t.tween_property(c, "scale", Vector2.ONE * 1.3, 0.08)
	t.tween_property(c, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK)


func _turn_banner(p: Dictionary) -> void:
	var mine := not bool(p["cpu"]) and int(p["slot"]) == GameState.my_slot
	var who := String(p["name"]) if bool(p.get("custom_name", false)) else tr(String(p["name"]))
	var title := tr("YOUR TURN") if mine else tr("%s'S TURN") % who
	var r = get("_round")
	var cap := tr("ROUND %d") % int(r) if r != null and int(r) > 0 else ""
	var team := String(p.get("team", ""))
	var sub := ""
	if team != "":
		sub = tr("TEAM %s") % team
	await _serious_banner(cap, title, sub, HudStyle.team_color(team, int(p["slot"])), 0.9)


## 진지한 알림 띠: 작은 머리글 · 큰 명조 제목 · 놋쇠 선 · 아래 한 줄
func _serious_banner(cap: String, title: String, sub: String, accent: Color, hold: float) -> void:
	var vs := get_viewport().get_visible_rect().size
	var band := Control.new()
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popup_root.add_child(band)
	band.position = Vector2(0, vs.y * 0.5 - 80)
	band.size = Vector2(vs.x, 160)
	band.draw.connect(func() -> void:
		var w := band.size.x
		var h := band.size.y
		var c0 := Color(HudStyle.INK, 0.0)
		var c1 := Color(HudStyle.INK, 0.82)
		band.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w * 0.5, 0), Vector2(w * 0.5, h), Vector2(0, h)]), PackedColorArray([c0, c1, c1, c0]))
		band.draw_polygon(PackedVector2Array([Vector2(w * 0.5, 0), Vector2(w, 0), Vector2(w, h), Vector2(w * 0.5, h)]), PackedColorArray([c1, c0, c0, c1]))
		for y in [0.0, h]:
			band.draw_line(Vector2(w * 0.2, y), Vector2(w * 0.8, y), Color(HudStyle.BRASS, 0.35), 1.0)
		band.draw_line(Vector2(w * 0.5 - 120, 116), Vector2(w * 0.5 + 120, 116), Color(HudStyle.BRASS, 0.75), 1.0)
		band.draw_rect(Rect2(w * 0.5 - 3, 113, 6, 6), accent, true))
	var y := 18.0
	if cap != "":
		var c := HudStyle.label(cap, 14, Color(HudStyle.BRASS_HI, 0.9), HudStyle.SERIF)
		var cf := FontVariation.new()
		cf.base_font = HudStyle.SERIF
		cf.spacing_glyph = 5
		c.add_theme_font_override("font", cf)
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.position = Vector2(0, y)
		c.size = Vector2(vs.x, 20)
		band.add_child(c)
	var t := HudStyle.label(title, 46, HudStyle.BONE_HI, HudStyle.SERIF)
	t.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var tf := FontVariation.new()
	tf.base_font = HudStyle.SERIF
	tf.spacing_glyph = 6
	t.add_theme_font_override("font", tf)
	t.add_theme_constant_override("shadow_outline_size", 8)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.position = Vector2(0, 42)
	t.size = Vector2(vs.x, 64)
	band.add_child(t)
	if sub != "":
		var sl := HudStyle.label(sub, 15, Color(accent.lightened(0.25), 0.95), HudStyle.SERIF)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sl.position = Vector2(0, 126)
		sl.size = Vector2(vs.x, 22)
		band.add_child(sl)
	band.modulate.a = 0.0
	t.position.y += 10.0
	var tw := create_tween()
	tw.tween_property(band, "modulate:a", 1.0, 0.18)
	tw.parallel().tween_property(t, "position:y", t.position.y - 10.0, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(hold)
	tw.tween_property(band, "modulate:a", 0.0, 0.25)
	await tw.finished
	band.queue_free()


## 화면 위아래 가장자리를 살짝 어둡게 (HUD 글씨가 밝은 바닥 위에서도 읽히게)
func _make_vignette() -> Control:
	var v := Control.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for top in [true, false]:
		var g := Gradient.new()
		g.set_color(0, Color(0.0, 0.02, 0.03, 0.42))
		g.set_color(1, Color(0.0, 0.02, 0.03, 0.0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill_from = Vector2(0, 0) if top else Vector2(0, 1)
		gt.fill_to = Vector2(0, 1) if top else Vector2(0, 0)
		gt.width = 4
		gt.height = 128
		var r := TextureRect.new()
		r.texture = gt
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_SCALE
		v.add_child(r)
		if top:
			r.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
			r.offset_bottom = 170
		else:
			r.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
			r.offset_top = -150
	return v


## 화면 가운데 큰 글씨 (뿅 나타났다 사라짐)
func _banner(text: String, sub: String, hold: float) -> void:
	# 화면을 가로지르는 먹색 띠 (양 끝으로 갈수록 사라짐) + 위아래 가는 놋쇠 선 + 뼈색 명조 — 설명창과 같은 분위기
	var vs := get_viewport().get_visible_rect().size
	var h := 190.0 if sub != "" else 146.0
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.size = Vector2(vs.x, h)
	box.position = Vector2(0, (vs.y - h) * 0.5)
	box.set_meta("k", 0.0)
	_popup_root.add_child(box)
	box.draw.connect(func() -> void:
		var k: float = box.get_meta("k")
		var c := vs.x * 0.5
		var w := vs.x * 0.5 * lerpf(0.55, 1.0, k)
		for sg: float in [-1.0, 1.0]:
			box.draw_polygon(PackedVector2Array([Vector2(c, 0), Vector2(c + sg * w, 0), Vector2(c + sg * w, h), Vector2(c, h)]),
				PackedColorArray([Color(HudStyle.INK, 0.84), Color(HudStyle.INK, 0.0), Color(HudStyle.INK, 0.0), Color(HudStyle.INK, 0.84)]))
			for y: float in [0.0, h]:
				box.draw_polyline_colors(PackedVector2Array([Vector2(c, y), Vector2(c + sg * w * 0.62, y)]), PackedColorArray([Color(HudStyle.BRASS_HI, 0.95), Color(HudStyle.BRASS, 0.0)]), 1.5)
		for y: float in [0.0, h]:
			box.draw_colored_polygon(PackedVector2Array([Vector2(c, y - 5), Vector2(c + 5, y), Vector2(c, y + 5), Vector2(c - 5, y)]), HudStyle.BRASS_HI))
	var l := HudStyle.label(text, 60, HudStyle.BONE_HI, HudStyle.SERIF)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.set_meta("pirate_done", true)
	var fv := FontVariation.new()
	fv.base_font = HudStyle.SERIF
	fv.spacing_glyph = 10
	l.add_theme_font_override("font", fv)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = Vector2(0, 0)
	l.size = Vector2(vs.x, h - (52.0 if sub != "" else 0.0))
	box.add_child(l)
	if sub != "":
		var s := HudStyle.label(sub, 24, Color(HudStyle.BRASS_HI, 0.95), HudStyle.SERIF)
		s.set_meta("pirate_done", true)
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s.position = Vector2(0, h - 66)
		s.size = Vector2(vs.x, 36)
		box.add_child(s)
	box.modulate.a = 0.0
	l.pivot_offset = l.size * 0.5
	l.scale = Vector2.ONE * 1.08
	var t := create_tween()
	t.tween_property(box, "modulate:a", 1.0, 0.18)
	t.parallel().tween_property(l, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.parallel().tween_method(func(k: float) -> void:
		box.set_meta("k", k)
		box.queue_redraw(), 0.0, 1.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_interval(hold)
	t.tween_property(box, "modulate:a", 0.0, 0.25)
	await t.finished
	if is_instance_valid(box):
		box.queue_free()


# ── 동전 · 트로피 ───────────────────────────────────────────
## 이 말로 도전 과제를 셀지 (내가 직접 움직이는 말만 · 튜토리얼은 빼고)
func _counts(p: Dictionary) -> bool:
	return _ctl(p) == "me" and not GameState.tutorial_active


func _add_coins(p: Dictionary, n: int) -> void:
	if OS.is_debug_build() and n != 0 and OS.get_environment("COIN_STATS") != "":
		var st := get_stack()
		var why := "?"
		for k in range(1, mini(st.size(), 4)):
			why = String(st[k]["function"])
			if not why.begins_with("_add_coins"):
				break
		print("COINLOG slot=%d n=%d why=%s round=%d" % [int(p["slot"]), n, why, int(get("_round") if get("_round") != null else 0)])
	var before: int = p["coins"]
	p["coins"] = maxi(0, before + n)
	if _counts(p):
		Feats.best("rich", int(p["coins"]))
	var d: int = int(p["coins"]) - before
	_refresh_chip(p)
	_pop(p["chip"])
	if d > 0:
		Audio.play("add")
		_float_text(p, "+%d" % d, GOLD, COIN_TEX)
	elif d < 0:
		Audio.play("remove")
		_float_text(p, "%d" % d, Color("ff6b6b"), COIN_TEX)


## 말 머리 위로 떠오르는 +5 같은 글씨
func _float_text(p: Dictionary, text: String, col: Color, icon: Texture2D) -> void:
	var node: Node3D = p["node"]
	var wp := node.position + Vector3(0, 2.6, 0)
	if _camera.is_position_behind(wp):
		return
	var box := HBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 4)
	var ic := TextureRect.new()
	ic.texture = icon
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.custom_minimum_size = Vector2(52, 52)
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.add_child(ic)
	var l := _outlined_label(text, 54)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_color_override("font_color", col)
	box.add_child(l)
	box.visible = false
	_popup_root.add_child(box)
	await get_tree().process_frame
	if not is_instance_valid(box):
		return
	var sp := _camera.unproject_position(wp)
	box.position = sp - box.size * 0.5
	box.pivot_offset = box.size * 0.5
	box.scale = Vector2.ONE * 0.4
	box.visible = true
	var pop := create_tween()
	pop.tween_property(box, "scale", Vector2.ONE * 1.15, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(box, "scale", Vector2.ONE, 0.12)
	var t := create_tween()
	t.tween_property(box, "position:y", box.position.y - 80.0, 1.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.parallel().tween_property(box, "modulate:a", 0.0, 0.5).set_delay(0.9)
	await t.finished
	box.queue_free()


# ── 칸 효과 ──────────────────────────────────────────────────
## 칸에 도착 → 칸 효과. 점검할 때는 무엇이 달라졌는지 적어서, 발동이 빠지거나 PC 마다 다른지 비교 (LOOKCHECK)
func _land(p: Dictionary) -> void:
	if not OS.is_debug_build() or OS.get_environment("LOOKCHECK") == "":
		await _tile_effect(p)
		return
	var t := int(p["tile"])
	var kind := String(_tile_mods.get(t, world.spaces[t]["kind"])) + ("+trap" if _traps.has(t) and _trap_hits(t, p) else "") + ("+slip" if p.has("slip") else "")
	var snap := func() -> String:
		var o := []
		for q in _pawns:
			o.append("%s:%s,%s,%s,%s,%s" % [q["slot"], q["tile"], q["coins"], q.get("hearts", 0), (q.get("items", []) as Array).size(), int(q.get("skip", 0))])
		return " ".join(o)
	var was: String = snap.call()
	var hint := shot_hint
	var g0 := _game_t
	await _tile_effect(p)
	var now: String = snap.call()
	print("TRIG %d slot %s tile %d %s | %s | %s | %s" % [_sync_n + 1, p["slot"], t, kind, "바뀜" if now != was else "그대로", now, "장면" if shot_hint != hint or _game_t - g0 > 0.7 else "아무 일 없음"])


func _tile_effect(p: Dictionary) -> void:
	var tile: int = p["tile"]
	if _traps.has(tile) and _trap_hits(tile, p):
		await _spring_trap(p, tile)
		return
	if _tile_mods.get(tile, "") == "urchin":
		await _urchin_trap(p)
		return
	if _tile_mods.has(tile):
		var plus: bool = _tile_mods[tile] == "coin_plus"
		Audio.play("toast")
		await _closeup(p, 0.4)
		await _coin_fx(p, Rules.COIN_SPACE_AMOUNT if plus else -Rules.COIN_SPACE_AMOUNT)
		_add_coins(p, Rules.COIN_SPACE_AMOUNT if plus else -Rules.COIN_SPACE_AMOUNT)
		await get_tree().create_timer(0.5, false).timeout
		await _end_cine(0.4)
		return
	match String(world.spaces[tile]["kind"]):
		"portal":
			await _warp(p)
		"minigame":
			await _run_minigame(p)
		"chance":
			await _draw_card(p)
		"shop":
			await _open_shop(p)
		"kraken_chest":
			await _kraken_chest(p)
		"cargo":
			await _cargo(p)
		"helm":
			await _helm(p)
		"powder":
			await _powder(p)
		"surgeon":
			await _surgeon(p)
		"cannon":
			await _cannon(p)
		"harpoon":
			await _harpoon(p)
		"eel":
			await _eel(p)
		"pearl":
			await _pearl(p)
		"auction":
			await _auction(p)
		_:
			await get_tree().create_timer(0.3, false).timeout


## 작살: 다른 사람을 골라 작살을 쏨 → 맞으면 하트 -1 (방패가 막음 · 하트가 없는 판이면 동전 -5)
## 작살 칸이면 옆의 작살포가 돌아가 쏘고, 작살 카드면 내 말이 직접 던짐
func _harpoon(p: Dictionary, thrown: bool = false) -> void:
	var cands := _others(p)
	if cands.is_empty():
		return
	var target: Dictionary = await _pick_player(p, cands, tr("Pick a player to harpoon!"), "hearts" if survival() else "coins")
	var keg := await _keg_fire(p)   # 화약을 묶은 작살 ×2
	var tile := int(p["tile"])
	var gun := not thrown and world.harpoon_guns.has(tile)
	var pnode: Node3D = p["node"]
	var tnode: Node3D = target["node"]
	var src: Vector3 = (world.harpoon_guns[tile]["muzzle"] as Node3D).global_position if gun else pnode.position + Vector3(0, 1.1, 0)
	var tpos := tnode.position + Vector3(0, 0.75, 0)
	var dir := Vector3(tpos.x - src.x, 0, tpos.z - src.z).normalized()
	if Vector2(tpos.x - src.x, tpos.z - src.z).length() < 0.2:
		dir = Vector3(0, 0, 1)   # 같은 칸에 있는 상대
	var side := Vector3(dir.z, 0, -dir.x)
	# 컷 1: 검은 화면 → 쏘는 쪽 어깨너머 (작살이 나갈 방향을 봄)
	var shooter := src if gun else pnode.position + Vector3(0, 1.0, 0)
	await _black_cut(shooter - dir * 3.2 + side * 1.4 + Vector3(0, 1.5, 0), shooter + dir * 5.0 + Vector3(0, 0.2, 0))
	await get_tree().create_timer(0.35, false).timeout
	shot_hint = "64a_harpoon_aim"
	if gun:
		src = await world.harpoon_aim(tile, tpos)
		await get_tree().create_timer(0.25, false).timeout
		world.harpoon_fired(tile)
		Audio.play("cannon")
		_shake_camera(0.3, 0.25)
	else:
		# 내 말이 상대 쪽으로 돌아서 몸을 뒤로 젖혔다가 휙 던짐
		var face := atan2(dir.x, dir.z)
		var wt := create_tween()
		wt.tween_property(pnode, "rotation:y", pnode.rotation.y + angle_difference(pnode.rotation.y, face), 0.25)
		wt.tween_property(pnode, "rotation:x", -0.35, 0.22)
		wt.tween_property(pnode, "rotation:x", 0.25, 0.08)
		wt.tween_property(pnode, "rotation:x", 0.0, 0.3)
		await get_tree().create_timer(0.5, false).timeout
		src = pnode.position + Vector3(0, 1.2, 0) + dir * 0.4
	Audio.play("whoosh")
	# 날아가는 작살 + 뒤에 끌려가는 밧줄
	var hp := world.harpoon_mesh(1.9)
	add_child(hp)
	var rope := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.032
	rm.bottom_radius = 0.032
	rm.height = 1.0
	rm.radial_segments = 6
	rope.mesh = rm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.86, 0.76, 0.55)
	rmat.roughness = 0.95
	rope.material_override = rmat
	add_child(rope)
	var dist := src.distance_to(tpos)
	var fly := clampf(dist / 20.0, 0.85, 1.3)     # 컷이 두 번 들어가도록 조금 길게 날아감
	var apex := 0.3 + dist * 0.035
	var place := func(f: float) -> void:
		var pos := src.lerp(tpos, f) + Vector3(0, sin(f * PI) * apex, 0)
		var vel := (tpos - src) + Vector3(0, cos(f * PI) * PI * apex, 0)
		if vel.length() > 0.01 and absf(vel.normalized().y) < 0.98:
			hp.global_transform = Transform3D(Basis.looking_at(-vel.normalized(), Vector3.UP), pos)
		elif vel.length() > 0.01:
			hp.global_transform = Transform3D(Basis.looking_at(-vel.normalized(), Vector3.FORWARD), pos)
		var tail := pos - vel.normalized() * 1.1
		var rv := tail - src
		var rl := maxf(rv.length(), 0.01)
		rope.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, rv / rl)) * Basis.from_scale(Vector3(1, rl, 1)), src + rv * 0.5)
	place.call(0.0)
	var ft := create_tween()
	ft.tween_method(place, 0.0, 1.0, fly)
	# 컷 2: 날아가기 시작하고 잠깐 뒤 → 검은 화면 → 맞을 사람 앞에서 날아오는 작살을 봄
	await get_tree().create_timer(0.3, false).timeout
	await _black_cut(tpos + dir * 2.4 + side * 2.0 + Vector3(0, 0.9, 0), tpos - dir * 1.2 + Vector3(0, 0.1, 0))
	if ft.is_running():
		await ft.finished
	shot_hint = "64b_harpoon_hit"
	Audio.play("thud")
	Audio.play("splash")
	_shake_camera(0.45, 0.25)
	# 맞은 말: 뒤로 휘청
	var base := _spot_on(int(target["tile"]), target)
	var hop := create_tween()
	hop.tween_property(tnode, "position", base + dir * 0.6 + Vector3(0, 0.5, 0), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	hop.parallel().tween_property(tnode, "rotation:x", 0.5, 0.16)
	hop.tween_property(tnode, "position", base, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	hop.parallel().tween_property(tnode, "rotation:x", 0.0, 0.35)
	# 작살은 땅에 비스듬히 꽂힘
	var stuck := Transform3D(Basis.looking_at(-(dir + Vector3(0, -0.7, 0)).normalized(), Vector3.UP), base + dir * 0.9 + Vector3(0, 0.35, 0))
	create_tween().tween_property(hp, "global_transform", stuck, 0.12)
	await hop.finished
	_squash(tnode)
	if survival():
		await _damage(target, keg)
	else:
		var loss := await _keg_hit_coins(target, Rules.CANNON_COINS * keg)
		_add_coins(target, -loss)
		await get_tree().create_timer(0.8, false).timeout
	# 밧줄을 감아 작살을 회수
	var tail0 := hp.global_position
	var reel := create_tween()
	reel.tween_method(func(f: float) -> void:
		var pos := tail0.lerp(src, f)
		hp.global_position = pos
		var rv := pos - src
		var rl := maxf(rv.length(), 0.01)
		rope.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, rv / rl if rl > 0.02 else Vector3.UP)) * Basis.from_scale(Vector3(1, rl, 1)), src + rv * 0.5), 0.0, 1.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await reel.finished
	hp.queue_free()
	rope.queue_free()
	if gun:
		world.harpoon_reload(tile)
	_cinematic(Vector3.ZERO, Vector3.ZERO, 0.0, 0.8)
	await get_tree().create_timer(0.5, false).timeout


# ── 곰덫 카드 ─────────────────────────────────────────────
var _traps := {}        ## 칸 → 놓은 사람 slot (놓은 사람은 걸리지 않음)
var _trap_marks := {}   ## 칸 → 표시 (덫을 놓은 사람 · 2:2 면 그 팀원의 화면에만)


## 2:2: 내 팀원(사람이든 CPU 든)이 놓은 덫이면 나도 봄
func _my_team_trap(owner: Dictionary) -> bool:
	if not _team_mode():
		return false
	var me := _my_pawn()
	return not me.is_empty() and me != owner and String(me.get("team", "")) != "" and me["team"] == owner["team"]


func _set_trap(p: Dictionary, count := -1) -> void:
	# 덫을 하나씩 골라 숨김 (카드 = TRAP_COUNT 개 · 상점 곰덫 = 1 개, 이미 덫이 있는 칸은 못 고름)
	# CPU: 하트가 많은 상대부터 돌아가며, 그 상대가 지나갈 앞길 3~5 칸째
	var foes := _others(p)
	foes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["hearts"]) > int(b["hearts"]))
	var n := Rules.TRAP_COUNT if count < 0 else count
	for k in n:
		var auto_t := -1
		if not foes.is_empty():
			var q: Dictionary = foes[k % foes.size()]
			auto_t = int(q["tile"])
			for j in 3 + k / foes.size() + (k % 2):
				var nx: Array = world.spaces[auto_t]["next"]
				if nx.is_empty():
					break
				auto_t = int(nx[0])
			var guard := 0
			while _traps.has(auto_t) and guard < 6:
				var nx2: Array = world.spaces[auto_t]["next"]
				if nx2.is_empty():
					break
				auto_t = int(nx2[0])
				guard += 1
		_pick_block = _traps.keys()
		_pick_quick = k > 0   # 두 번째부터는 카메라가 이미 판 전체를 보고 있음
		var t: int = await _pick_tile(p, tr("Pick a space to hide the trap! (%d/%d)") % [k + 1, n], auto_t, "48_pick_trap", true, tr("%s IS SETTING A BEAR TRAP"))
		_pick_block = []
		_pick_quick = false
		if t < 0:
			continue
		_traps[t] = int(p["slot"])
		# 덫 놓은 사람 (2:2 면 같은 팀도) 화면에만 흐릿한 덫 표시. 팀원이 놓은 덫은 푸른빛
		var mine_trap := not bool(p["cpu"]) and int(p["slot"]) == GameState.my_slot
		if mine_trap or _my_team_trap(p):
			_trap_set_fx(t, mine_trap)
		await get_tree().create_timer(0.9, false).timeout   # 모두 같은 시간 기다림 (연출은 나 · 팀원만)
		if (mine_trap or _my_team_trap(p)) and not _trap_marks.has(t):
			_trap_marks[t] = _trap_mark(t, Color(1.0, 0.3, 0.22) if mine_trap else Color(0.35, 0.8, 1.0))
		if OS.is_debug_build() and OS.get_environment("BOARD_NET_DEBUG") != "":
			print("TRAPSET slot %d pick %d/%d tile %d traps %s" % [int(p["slot"]), k + 1, n, t, str(_traps.keys())])
		await get_tree().create_timer(0.3, false).timeout


## 덫이 있는 칸 표시 (덫 임자 · 2:2 팀원 화면에만): 입을 벌린 진짜 쇠덫 + 빛나는 고리 + 머리 위에 떠 있는 덫 표지
## 내 덫은 빨간빛, 팀원 덫은 파란빛
func _trap_mark(t: int, col: Color) -> Node3D:
	var root := Node3D.new()
	root.position = world.spaces[t]["pos"]
	add_child(root)
	var tr_: Dictionary = world.bear_trap()
	var model: Node3D = tr_["root"]
	model.scale = Vector3.ONE * 1.55
	model.position.y = 0.03
	model.rotation.y = 0.5 + t * 1.3
	root.add_child(model)
	for m in model.find_children("*", "GeometryInstance3D", true, false):
		(m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := func(a: float) -> StandardMaterial3D:
		var gm := StandardMaterial3D.new()
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.albedo_color = Color(col, a)
		return gm
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.98
	tm.outer_radius = 1.12
	tm.rings = 40
	tm.ring_segments = 6
	ring.mesh = tm
	ring.scale.y = 0.4
	ring.position.y = 0.05
	ring.material_override = glow.call(0.95)
	root.add_child(ring)
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 0.01
	disc.mesh = cm
	disc.position.y = 0.025
	disc.material_override = glow.call(0.32)
	root.add_child(disc)
	var sign_ := Sprite3D.new()
	sign_.texture = BoardWorld.ICONS["trap"]
	sign_.pixel_size = 0.9 / maxf(1.0, sign_.texture.get_width())
	sign_.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_.modulate = col.lerp(Color.WHITE, 0.25)
	sign_.no_depth_test = true
	sign_.render_priority = 4
	sign_.position.y = 2.5
	root.add_child(sign_)
	var tw := root.create_tween().set_loops()
	tw.tween_property(sign_, "position:y", 2.72, 0.7).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(ring, "scale", Vector3(1.07, 0.4, 1.07), 0.7).set_trans(Tween.TRANS_SINE)
	tw.tween_property(sign_, "position:y", 2.5, 0.7).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(ring, "scale", Vector3(1.0, 0.4, 1.0), 0.7).set_trans(Tween.TRANS_SINE)
	return root


## 덫 숨기기 연출 (나 · 팀원 화면만): 쇠덫이 내려앉아 모래에 반쯤 묻히고, 턱이 벌어지며 걸쇠가 철컥 → 서서히 모래 속으로
func _trap_set_fx(t: int, mine: bool) -> void:
	var pos: Vector3 = world.spaces[t]["pos"]
	var tr_ := world.bear_trap()
	var root: Node3D = tr_["root"]
	root.position = pos + Vector3(0, 1.4, 0)
	root.scale = Vector3.ONE * 1.5
	root.rotation.y = randf() * TAU
	add_child(root)
	for j in tr_["jaws"]:
		(j as Node3D).rotation.x = 1.42 if j == tr_["jaws"][1] else -1.42   # 닫힌 채로 내려옴
	# 떨어지는 동안 칸 둘레에 희미한 고리
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.05
	tm.outer_radius = 1.15
	ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_color = Color(1.0, 0.5, 0.4, 0.0) if mine else Color(0.5, 0.85, 1.0, 0.0)
	ring.material_override = rm
	ring.position = pos + Vector3(0, 0.08, 0)
	add_child(ring)
	Audio.play("trap_set")
	var tw := create_tween()
	tw.tween_property(root, "position:y", pos.y + 0.02, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(rm, "albedo_color:a", 0.7, 0.25)
	tw.tween_callback(func() -> void:
		world.bubbles_at(pos + Vector3(0, 0.2, 0), 10, 0.7, true)
		_shake_camera(0.12, 0.12))
	# 턱이 천천히 벌어져 걸림 (걸쇠 철컥은 효과음 끝에)
	tw.tween_property(tr_["jaws"][0], "rotation:x", 0.0, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(tr_["jaws"][1], "rotation:x", 0.0, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.25)
	# 모래 속으로 가라앉으며 사라짐 → 또렷한 덫 표시가 남음 (_trap_mark)
	tw.tween_property(root, "position:y", pos.y - 0.25, 0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(rm, "albedo_color:a", 0.0, 0.4)
	tw.tween_callback(func() -> void:
		root.queue_free()
		ring.queue_free())


## 덫에 걸림: 쇠 이빨이 철컥 → 하트 -1 + 다음 차례 쉼 (쉬는 동안 덫에 물려 있음)
func _spring_trap(p: Dictionary, tile: int) -> void:
	_traps.erase(tile)
	if _trap_marks.has(tile):
		(_trap_marks[tile] as Node).queue_free()
		_trap_marks.erase(tile)
	var node: Node3D = p["node"]
	_follow = null
	if _cam_follow_ok(p):
		_move_camera(node.position + Vector3(0, 0.8, 0), 0.9, 0.5)
	await get_tree().create_timer(0.5, false).timeout
	var tr_ := world.bear_trap()
	var root: Node3D = tr_["root"]
	root.position = world.spaces[tile]["pos"]
	root.scale = Vector3.ONE * 1.6
	add_child(root)
	shot_hint = "65_trap"
	var jt := create_tween().set_parallel(true)
	jt.tween_property(tr_["jaws"][0], "rotation:x", -1.42, 0.07).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	jt.tween_property(tr_["jaws"][1], "rotation:x", 1.42, 0.07).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	await jt.finished
	Audio.play("snap")
	_shake_camera(0.5, 0.25)
	world.bubbles_at(root.position + Vector3(0, 0.3, 0), 14, 0.5, true)
	p["skip"] = Rules.TRAP_SKIP
	p["trap_node"] = root
	await _damage(p, 1)
	if not bool(p.get("alive", true)) and is_instance_valid(root):
		root.queue_free()


## 덫에 물려 이번 차례를 쉼 → 덫이 풀림
func _skip_turn(p: Dictionary) -> void:
	p["skip"] = int(p.get("skip", 0)) - 1
	_highlight_chip(p)
	var node: Node3D = p["node"]
	_follow = null
	if _cam_follow_ok(p):
		_move_camera(node.position + Vector3(0, 0.8, 0), 1.0, 0.6)
	await get_tree().create_timer(0.6, false).timeout
	var mine := not bool(p["cpu"]) and int(p["slot"]) == GameState.my_slot
	await _banner(tr("YOU SKIP A TURN") if mine else tr("%s SKIPS A TURN") % tr(String(p["name"])), "", 0.9)
	var root = p.get("trap_node")
	if int(p["skip"]) <= 0 and root is Node3D and is_instance_valid(root):
		p.erase("trap_node")
		Audio.play("creak")
		var t := create_tween()
		t.tween_property(root, "scale", Vector3.ONE * 0.01, 0.35).set_delay(0.2)
		t.tween_callback(root.queue_free)
		await t.finished


# ── 전기뱀장어 칸 ─────────────────────────────────────────────
## 멈추면 굴 속 뱀장어가 튀어나와 방전: 내 칸 앞뒤 EEL_RANGE 칸씩 (모두 5 칸) 안의 다른 사람 하트 -1
func _eel_zone(tile: int) -> Array:
	var seen := {tile: 0}
	var q := [tile]
	while not q.is_empty():
		var a: int = q.pop_front()
		if int(seen[a]) >= Rules.EEL_RANGE:
			continue
		for b in world.spaces[a]["links"]:
			if not seen.has(int(b)) and world.in_play(int(b)):
				seen[int(b)] = int(seen[a]) + 1
				q.append(int(b))
	return seen.keys()


var _fx_rng := RandomNumberGenerator.new()   ## 번개 모양 같은 볼거리만 (게임 결과에 안 씀 · 온라인 순서와 무관)


func _eel(p: Dictionary) -> void:
	var tile := int(p["tile"])
	var zone := _eel_zone(tile)
	var victims := []
	for q in _others(p):
		if zone.has(int(q["tile"])):
			victims.append(q)
	var den: Dictionary = world.eel_dens.get(tile, {})
	_follow = null
	_move_camera((world.spaces[tile]["pos"] as Vector3) + Vector3(0, 0.6, 0), 1.7, 0.7)
	await get_tree().create_timer(0.75, false).timeout
	# 뱀장어가 몸을 쭉 내밀며 빛을 모음
	var head_pos: Vector3 = (world.spaces[tile]["pos"] as Vector3) + Vector3(0, 1.2, 0)
	if not den.is_empty():
		var body: Node3D = den["body"]
		var mat: StandardMaterial3D = den["mat"]
		Audio.play("splash")
		var lt := create_tween().set_parallel(true)
		lt.tween_property(body, "scale", Vector3(1.0, 1.15, 1.35), 0.35).set_trans(Tween.TRANS_BACK)
		lt.tween_property(mat, "emission_energy_multiplier", 3.0, 0.5)
		await lt.finished
		head_pos = (den["head"] as Node3D).global_position
	# 범위 칸들이 파랗게 번쩍
	var flashes := []
	for t in zone:
		var fm := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(world.tile_size, world.tile_size)
		fm.mesh = pm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color(0.45, 0.85, 1.0, 0.0)
		fm.material_override = m
		fm.position = (world.spaces[t]["pos"] as Vector3) + Vector3(0, 0.03, 0)
		fm.rotation.y = float(world.spaces[t]["yaw"])
		add_child(fm)
		flashes.append(fm)
		create_tween().tween_property(m, "albedo_color:a", 0.7, 0.25)
	await get_tree().create_timer(0.3, false).timeout
	shot_hint = "66_eel_zap"
	Audio.play("zap")
	_shake_camera(0.45, 0.5)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.55, 0.85, 1.0)
	glow.omni_range = 12.0
	glow.light_energy = 6.0
	glow.position = head_pos
	add_child(glow)
	# 번개: 뱀장어 머리 → 범위 칸마다, 맞는 사람에게는 굵게. 세 번 번쩍임
	var targets := []
	for t in zone:
		targets.append((world.spaces[t]["pos"] as Vector3) + Vector3(0, 0.2, 0))
	for q in victims:
		targets.append((q["node"] as Node3D).position + Vector3(0, 0.9, 0))
	for flick in 3:
		var bolts := []
		for k in targets.size():
			bolts.append(_bolt(head_pos, targets[k], 0.07 if k >= zone.size() else 0.035))
		for q in victims:
			var vn: Node3D = q["node"]
			vn.rotation.z = _fx_rng.randf_range(-0.25, 0.25)
		await get_tree().create_timer(0.12, false).timeout
		for b in bolts:
			b.queue_free()
		await get_tree().create_timer(0.05, false).timeout
	for q in victims:
		(q["node"] as Node3D).rotation.z = 0.0
	create_tween().tween_property(glow, "light_energy", 0.0, 0.4).finished.connect(glow.queue_free)
	for fm in flashes:
		var ft := create_tween()
		ft.tween_property((fm as MeshInstance3D).material_override, "albedo_color:a", 0.0, 0.4)
		ft.tween_callback(fm.queue_free)
	if not den.is_empty():
		var rt := create_tween().set_parallel(true)
		rt.tween_property(den["body"], "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_SINE)
		rt.tween_property(den["mat"], "emission_energy_multiplier", 0.0, 0.8)
	for q in victims:
		await _damage(q, 1)
	if victims.is_empty():
		await get_tree().create_timer(0.5, false).timeout


## 번개 한 줄기: 지그재그로 꺾인 빛 막대들 (가는 심 + 바깥 번짐)
func _bolt(a: Vector3, b: Vector3, w: float) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var core := StandardMaterial3D.new()
	core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core.albedo_color = Color(0.85, 0.97, 1.0)
	var halo := StandardMaterial3D.new()
	halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo.albedo_color = Color(0.3, 0.65, 1.0, 0.45)
	var n := 7
	var pts := [a]
	var dir := b - a
	var side := dir.cross(Vector3.UP).normalized()
	for k in range(1, n):
		var f := float(k) / n
		var off := side * _fx_rng.randf_range(-1.0, 1.0) * 0.35 + Vector3.UP * _fx_rng.randf_range(-0.3, 0.3)
		pts.append(a + dir * f + off * sin(f * PI) * minf(dir.length() * 0.12, 1.2))
	pts.append(b)
	for k in n:
		var p0: Vector3 = pts[k]
		var p1: Vector3 = pts[k + 1]
		var v := p1 - p0
		var L := maxf(v.length(), 0.01)
		var bs := Basis(Quaternion(Vector3.UP, v / L))
		for layer in [[w, core], [w * 3.2, halo]]:
			var cm := CylinderMesh.new()
			cm.top_radius = layer[0]
			cm.bottom_radius = layer[0]
			cm.height = 1.0
			cm.radial_segments = 5
			cm.rings = 1
			var mi := MeshInstance3D.new()
			mi.mesh = cm
			mi.material_override = layer[1]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.transform = Transform3D(bs * Basis.from_scale(Vector3(1, L, 1)), p0 + v * 0.5)
			root.add_child(mi)
	return root


# ── 흡혈 해파리 카드 ──────────────────────────────────────────
const JELLY_SCALE := 1.5
## 고른 사람에게 해파리가 날아가 하트 1 을 빨아 와서 나에게 (방패면 막힘). 내 하트가 가득이면 못 씀
func _vampire(p: Dictionary) -> void:
	if int(p["hearts"]) >= Rules.HEARTS_MAX:
		await _banner(tr("HEARTS FULL"), "", 0.8)
		return
	var cands := _others(p)
	if cands.is_empty():
		return
	var target: Dictionary = await _pick_player(p, cands, tr("Pick a player to drain!"), "hearts")
	var pnode: Node3D = p["node"]
	var tnode: Node3D = target["node"]
	var jf := world.jelly()
	add_child(jf)
	var a := pnode.position + Vector3(0, 2.2, 0)
	var b := tnode.position + Vector3(0, 2.0, 0)
	jf.position = a
	jf.scale = Vector3.ONE * 0.01
	var dir := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	if Vector2(b.x - a.x, b.z - a.z).length() < 0.2:
		dir = Vector3(0, 0, 1)
	var side := Vector3(dir.z, 0, -dir.x)
	var span := Vector2(b.x - a.x, b.z - a.z).length()
	# 카메라: 처음엔 내 말 곁 → 해파리를 따라 상대 곁으로
	var off := side * 3.6 - dir * 2.2 + Vector3(0, 1.4, 0)
	_follow = null
	_cinematic(a + off, a + Vector3(0, -0.5, 0), 1.0, 0.7)
	Audio.play("bubbles")
	create_tween().tween_property(jf, "scale", Vector3.ONE * JELLY_SCALE, 0.4).set_trans(Tween.TRANS_BACK)
	# 촉수가 물결치듯
	var swim := create_tween().set_loops()
	swim.tween_property(jf, "scale", Vector3(1.12, 0.85, 1.12) * JELLY_SCALE, 0.35).set_trans(Tween.TRANS_SINE)
	swim.tween_property(jf, "scale", Vector3(0.95, 1.08, 0.95) * JELLY_SCALE, 0.35).set_trans(Tween.TRANS_SINE)
	await get_tree().create_timer(0.7, false).timeout
	var fly := clampf(span / 14.0, 0.7, 1.8)
	_cinematic(b + off, b + Vector3(0, -0.7, 0), 1.0, fly)
	var mt := create_tween()
	mt.tween_method(func(f: float) -> void: jf.position = a.lerp(b, f) + Vector3(0, sin(f * PI) * 1.2, 0), 0.0, 1.0, fly).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await mt.finished
	# 내려앉아 감싸고 빨아들임 (붉게 빛남)
	shot_hint = "67_vampire"
	var dn := create_tween()
	dn.tween_property(jf, "position", tnode.position + Vector3(0, 1.75, 0), 0.3).set_trans(Tween.TRANS_QUAD)
	await dn.finished
	Audio.play("portal")
	var before := int(target["hearts"])
	await _damage(target, 1)
	var stolen := int(target["hearts"]) < before
	if stolen:
		# 빨간 빛 방울이 해파리를 타고 내 말로
		var orb := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.16
		sm.height = 0.32
		orb.mesh = sm
		var om := StandardMaterial3D.new()
		om.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		om.albedo_color = Color(1.0, 0.25, 0.4)
		orb.material_override = om
		add_child(orb)
		var o0 := jf.position
		var o1 := pnode.position + Vector3(0, 1.2, 0)
		var ot := create_tween()
		ot.tween_method(func(f: float) -> void: orb.position = o0.lerp(o1, f) + Vector3(0, sin(f * PI) * 1.5, 0), 0.0, 1.0, fly * 0.8).set_trans(Tween.TRANS_SINE)
		await ot.finished
		orb.queue_free()
		await _heal(p, 1)
	swim.kill()
	var gone := create_tween()
	gone.tween_property(jf, "scale", Vector3.ONE * 0.01, 0.35)
	gone.tween_callback(jf.queue_free)
	await gone.finished
	_cinematic(Vector3.ZERO, Vector3.ZERO, 0.0, 0.8)
	await get_tree().create_timer(0.4, false).timeout


## 대포 칸: 원하는 상대를 골라 대포를 쏨 → 맞은 상대는 동전 5개를 잃음
## ── 선의실 (크라켄의 배) ─────────────────────────────────────
## 배 의사가 상처를 꿰매 줌: 하트 +1. 이미 가득이면 남은 약값을 돌려받음 (동전 +2)
func _surgeon(p: Dictionary) -> void:
	await _closeup(p, 0.45)
	Audio.play("creak")
	await get_tree().create_timer(0.3, false).timeout
	if int(p["hearts"]) >= Rules.HEARTS_MAX:
		await _coin_fx(p, Rules.SURGEON_FULL_COINS)
		_add_coins(p, Rules.SURGEON_FULL_COINS)
		await _rule_card(tr("SHIP'S SURGEON"), tr("Already in one piece — have a couple of coins."), 1.8)
	else:
		_heart_fx(p, Rules.SURGEON_HEAL)
		await _heal(p, Rules.SURGEON_HEAL)
		await _banner(tr("SHIP'S SURGEON"), tr("Patched up! +%d heart") % Rules.SURGEON_HEAL, 1.1)
	await _end_cine(0.4)


## ── 화약고 (크라켄의 배) ─────────────────────────────────────
## 멈추면 화약통을 하나 챙김 (한 사람당 하나). 들고 있는 동안:
##   · 내가 쏘는 대포 · 작살 피해 ×2 (쏘면 화약통을 써 버림)
##   · 내가 받는 피해도 ×2 (맞으면 화약통이 터져 없어짐) — 대포 · 작살로 동전을 잃을 때도 두 배
func _powder(p: Dictionary) -> void:
	await _closeup(p, 0.45)
	if bool(p.get("keg", false)):
		await _rule_card(tr("POWDER MAGAZINE"), tr("You're already carrying a powder keg."), 1.7)
		await _end_cine(0.4)
		return
	Audio.play("creak")
	await get_tree().create_timer(0.35, false).timeout
	Audio.play("thud")
	_set_keg(p, true)
	_squash(p["node"])
	_float_text(p, tr("POWDER KEG!"), Color("ffb35c"), world.ICONS["powder"])
	await _rule_card(tr("POWDER KEG!"), tr("Your cannon and harpoon hit twice as hard — but you take double damage too."), 2.3)
	await _end_cine(0.4)


## 화약통 들기 · 내려놓기 (말 옆에 작은 통 + 심지 불꽃)
func _set_keg(p: Dictionary, on: bool) -> void:
	p["keg"] = on
	var node: Node3D = p["node"]
	var old := node.get_node_or_null("Keg")
	if old:
		old.queue_free()
	if not on:
		return
	var keg := Node3D.new()
	keg.name = "Keg"
	keg.position = Vector3(0.42, 0.28, -0.18)
	node.add_child(keg)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.46, 0.28, 0.14)   # 어두운 갑판에서도 통이 읽히게 조금 밝은 참나무
	wood.roughness = 0.8
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.16, 0.15, 0.14)
	iron.metallic = 0.7
	iron.roughness = 0.45
	var body := CylinderMesh.new()
	body.top_radius = 0.17
	body.bottom_radius = 0.17
	body.height = 0.42
	body.radial_segments = 14
	var bm := MeshInstance3D.new()
	bm.mesh = body
	bm.material_override = wood
	keg.add_child(bm)
	var hoop := CylinderMesh.new()
	hoop.top_radius = 0.185
	hoop.bottom_radius = 0.185
	hoop.height = 0.04
	hoop.radial_segments = 14
	for y in [-0.14, 0.0, 0.14]:
		var h := MeshInstance3D.new()
		h.mesh = hoop
		h.material_override = iron
		h.position.y = y
		keg.add_child(h)
	var fuse := CylinderMesh.new()
	fuse.top_radius = 0.012
	fuse.bottom_radius = 0.016
	fuse.height = 0.16
	var fm := MeshInstance3D.new()
	fm.mesh = fuse
	fm.material_override = iron
	fm.position = Vector3(0.03, 0.28, 0)
	fm.rotation.z = -0.35
	keg.add_child(fm)
	var spark_m := StandardMaterial3D.new()
	spark_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_m.albedo_color = Color(1.0, 0.85, 0.5)
	var spark := SphereMesh.new()
	spark.radius = 0.022   # 작고 뜨거운 불티 (크면 장난감 공처럼 보임)
	spark.height = 0.044
	var sm := MeshInstance3D.new()
	sm.mesh = spark
	sm.material_override = spark_m
	sm.position = Vector3(0.06, 0.36, 0)
	keg.add_child(sm)
	var lt := OmniLight3D.new()
	lt.light_color = Color(1.0, 0.6, 0.25)
	lt.light_energy = 0.45
	lt.omni_range = 1.1
	lt.position = sm.position + Vector3(0, 0.12, 0)   # 뚜껑이 주황으로 번들거리지 않게 살짝 위에서
	keg.add_child(lt)
	# 심지 불꽃이 파르르 떨림
	var tw := keg.create_tween().set_loops()
	tw.tween_property(sm, "scale", Vector3.ONE * 1.5, 0.12)
	tw.parallel().tween_property(lt, "light_energy", 0.7, 0.12)
	tw.tween_property(sm, "scale", Vector3.ONE * 0.8, 0.16)
	tw.parallel().tween_property(lt, "light_energy", 0.35, 0.16)


## 공격할 때: 화약통이 있으면 써 버리고 ×2 를 돌려줌 (없으면 1)
func _keg_fire(p: Dictionary) -> int:
	if not bool(p.get("keg", false)):
		return 1
	await _keg_blow(p, false)
	return Rules.KEG_MULT


## 대포 · 작살로 동전을 잃을 때: 맞은 사람이 화약통을 들고 있으면 터지며 ×2
func _keg_hit_coins(target: Dictionary, amt: int) -> int:
	if not bool(target.get("keg", false)):
		return amt
	await _keg_blow(target, true)
	return amt * Rules.KEG_MULT


## 화약통 터짐 연출. hit = 맞아서 터짐(내 손해) / 아니면 쏘는 데 씀(상대 손해)
func _keg_blow(p: Dictionary, hit: bool) -> void:
	var node: Node3D = p["node"]
	_set_keg(p, false)
	Audio.play("explode")
	_shake_camera(0.5, 0.3)
	world.bubbles_at(node.position + Vector3(0, 0.8, 0), 26, 0.8, true)
	_float_text(p, tr("KABOOM! ×2") if hit else tr("POWDER! ×2"), Color("ff7a3d") if hit else Color("ffb35c"), world.ICONS["powder"])
	await get_tree().create_timer(0.55, false).timeout


func _cannon(p: Dictionary) -> void:
	var cands := _others(p)
	if cands.is_empty() or world.ship == null or not world.ship.cannons.has(int(p["tile"])):
		await _rule_card(tr("CANNON"), tr("Nobody to fire at."), 1.6)
		return
	var target: Dictionary = await _pick_player(p, cands, tr("Pick a player to fire the cannon at!"), "coins")
	var keg := await _keg_fire(p)   # 화약통을 채워 쏘면 ×2
	var tnode: Node3D = target["node"]
	var c: Dictionary = world.ship.cannons[int(p["tile"])]
	var cpos: Vector3 = (c["yaw"] as Node3D).global_transform.origin
	var tpos := tnode.position
	# 대포 뒤 어깨너머에서 상대 쪽을 봄
	var dir := Vector3(tpos.x - cpos.x, 0, tpos.z - cpos.z).normalized()
	var side := Vector3(dir.z, 0, -dir.x)
	# 컷 1: 검은 화면 → 대포 뒤 어깨너머 (포구가 상대 쪽을 향함)
	await _black_cut(cpos - dir * 3.2 + side * 1.6 + Vector3(0, 2.4, 0), cpos + dir * 7.0 + Vector3(0, 0.4, 0))
	await get_tree().create_timer(0.3, false).timeout
	shot_hint = "63a_cannon_aim"
	# 컷 2: 쏘고 잠깐 뒤 → 검은 화면 → 맞을 사람 쪽에서 날아오는 포탄을 봄
	world.ship.cannon_fired.connect(func(_fly: float) -> void:
		_shake_camera(0.45, 0.3)
		shot_hint = "63b_cannon_fire"
		await get_tree().create_timer(0.28, false).timeout
		_black_cut(tpos + dir * 3.0 + side * 2.6 + Vector3(0, 1.6, 0), tpos - dir * 1.5 + Vector3(0, 0.6, 0)), CONNECT_ONE_SHOT)
	await world.ship.cannon_fire(int(p["tile"]), tpos + Vector3(0, 0.9, 0))
	get_tree().create_timer(0.3, false).timeout.connect(func() -> void: shot_hint = "63c_cannon_hit")
	_shake_camera(0.6, 0.4)
	# 맞은 말: 펄쩍 튀었다가 떨어짐 + 동전 -5
	var base := _spot_on(int(target["tile"]), target)
	var hop := create_tween()
	hop.tween_property(tnode, "position", base + Vector3(0, 1.6, 0), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	hop.parallel().tween_property(tnode, "rotation:z", 0.6, 0.22)
	hop.tween_property(tnode, "position", base, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	hop.parallel().tween_property(tnode, "rotation:z", 0.0, 0.3)
	await hop.finished
	Audio.play("thud")
	_squash(tnode)
	var loss := await _keg_hit_coins(target, Rules.CANNON_COINS * keg)
	_add_coins(target, -loss)
	await _banner(tr("BOOM!"), tr("%s loses %d coins") % [target["name"], loss], 1.1)
	_cinematic(Vector3.ZERO, Vector3.ZERO, 0.0, 0.8)
	await get_tree().create_timer(0.6, false).timeout


## 크라켄의 보물상자 칸: 가진 동전을 원하는 만큼 걸고 룰렛 → 보물상자면 건 동전의 두 배를 받고,
## 크라켄이면 건 동전을 잃고 하트 -1
func _kraken_chest(p: Dictionary) -> void:
	var coins: int = p["coins"]
	_follow = null
	var cp: Vector3 = world.spaces[int(p["tile"])]["pos"]
	_move_camera(cp + Vector3(2.0, 0.6, 0), 1.7, 0.7)
	await get_tree().create_timer(0.75, false).timeout
	if coins <= 0:
		await _rule_card(tr("KRAKEN'S CHEST"), tr("You have no coins to bet."), 1.8)
		return
	var bet := await _ask_bet(p, coins)
	_add_coins(p, -bet)
	await get_tree().create_timer(0.45, false).timeout
	var win: bool = _rng.randf() < Rules.KRAKEN_CHEST_WIN if rig_chest < 0 else rig_chest == 1
	rig_chest = -1
	# 상자 옆 크라켄의 행운 바퀴를 정면에서 보며 돌림
	var view: Array = world.ship.wheel_view()
	_cinematic(view[0], view[1], 1.0, 0.9)
	var cap := VBoxContainer.new()
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.add_theme_constant_override("separation", 2)
	_popup_root.add_child(cap)
	var title := _outlined_label(tr("KRAKEN'S CHEST"), 44)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", GOLD)
	cap.add_child(title)
	var sub := _outlined_label(tr("%s bets %d coins") % [p["name"], bet], 26)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.add_child(sub)
	await get_tree().process_frame
	var vs := get_viewport().get_visible_rect().size
	cap.position = Vector2((vs.x - cap.size.x) * 0.5, vs.y - cap.size.y - 70.0)
	await get_tree().create_timer(1.0, false).timeout
	Audio.play("creak")
	get_tree().create_timer(1.8, false).timeout.connect(func() -> void: shot_hint = "62b_chest_spin")
	await world.ship.wheel_spin(win)
	shot_hint = "62e_chest_wheel_stop"
	await get_tree().create_timer(0.6, false).timeout
	cap.queue_free()
	_cinematic(Vector3.ZERO, Vector3.ZERO, 0.0, 0.8)
	await get_tree().create_timer(0.6, false).timeout
	if world.ship:
		world.ship.chest_reveal(win)
	if win:
		Audio.play("trophy")
		Audio.play("coins")
		_add_coins(p, bet * 2)
		shot_hint = "62c_chest_win"
		await _banner(tr("TREASURE!"), tr("Your bet is doubled: +%d coins") % (bet * 2), 1.3)
	else:
		Audio.play("kraken_slam")
		Audio.play("roar")
		_shake_camera(0.55, 0.45)
		shot_hint = "62d_chest_kraken"
		await _banner(tr("THE KRAKEN!"), "", 1.0)
		await _damage(p, 1)


# ── 크라켄의 배: 화물칸 · 조타륜 ─────────────────────────────
## 화물칸 칸: 나무상자 6개 중 하나를 고름 (아이템 1 · 동전 많이 1 · 동전 조금 1 · 꽝 3). 고른 뒤 나머지도 다 열어 보여 줌
func _cargo(p: Dictionary) -> void:
	_follow = null
	var cp: Vector3 = world.spaces[int(p["tile"])]["pos"]
	_move_camera(cp + Vector3(0, -1.5, 0), 1.6, 0.7)
	await get_tree().create_timer(0.75, false).timeout
	# 상자 안: 모두의 _rng 로 섞어서 온라인에서도 같게
	var loot := ["item", "big", "small", "empty", "empty", "empty"]
	for i in range(loot.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp = loot[i]
		loot[i] = loot[j]
		loot[j] = tmp
	var item_id := String(_item_pool()[_rng.randi() % _item_pool().size()])
	var dlg := _rule_dialog(tr("CARGO HOLD"), tr("Pick one of the six crates.") if _ctl(p) == "me" else tr("%s, pick one of the six crates!") % (String(p["name"]) if bool(p.get("custom_name", false)) else tr(String(p["name"]))))
	dlg.body.add_child(RuleDialog.text_label(tr("1 item · 1 big coin pouch · 1 small coin pouch · 3 empty"), 17, Color(HudStyle.BRASS_HI, 0.75)))
	var grid := dlg.add_row(4)
	var crates: Array = []
	_dialog_choice = -1
	for k in 6:
		var c := CargoCrate.new()
		c.number = k + 1
		var idx := k
		c.pressed.connect(func() -> void: _dialog_choice = idx)
		grid.add_child(c)
		dlg.bind_key(c)
		crates.append(c)
	_dialog_open = true
	shot_hint = "65a_cargo_pick"
	if _ctl(p) != "me":
		_block(dlg, p)
	if _is_remote(p):
		_dialog_choice = int(await _get_dec(p, 0, false))
		await get_tree().create_timer(0.4, false).timeout
	elif _is_auto(p):
		await get_tree().create_timer(1.4, false).timeout
		var keep := _use_aux(p)
		_dialog_choice = _rng.randi_range(0, 5)
		_rng = keep
	_idle_begin()
	while _dialog_choice < 0:
		if _idle_up():
			_dialog_choice = 0
		await get_tree().process_frame
	_idle_end()
	var pick := _dialog_choice
	if not _is_remote(p):
		_put_dec(p, pick)
	for c in crates:
		(c as BaseButton).disabled = true
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 고른 상자: 덜컹덜컹 → 뚜껑이 튀어 열림 → 안에 든 것이 떠오름
	var me: Control = crates[pick]
	me.set("picked", true)
	Audio.play("creak")
	var sh := create_tween()
	sh.tween_property(me, "shake", 1.0, 0.25)
	sh.tween_interval(0.5)
	sh.tween_property(me, "shake", 0.0, 0.1)
	await sh.finished
	_cargo_fill(me, String(loot[pick]), item_id, p)
	await _cargo_open(me, String(loot[pick]))
	shot_hint = "65b_cargo_open"
	await get_tree().create_timer(0.9, false).timeout
	# 나머지 상자도 차례로 열어 무엇이 들어 있었는지 보여 줌
	for k in 6:
		if k == pick:
			continue
		var c: Control = crates[k]
		c.set("dim", 0.45)
		_cargo_fill(c, String(loot[k]), item_id, p)
		Audio.play("tick")
		_cargo_open(c, String(loot[k]), 0.35)
		await get_tree().create_timer(0.16, false).timeout
	shot_hint = "65c_cargo_all"
	await get_tree().create_timer(1.4, false).timeout
	_dialog_open = false
	dlg.close()
	# 상품 받기
	match String(loot[pick]):
		"item":
			if (p["items"] as Array).size() < Rules.BAG_SIZE:
				(p["items"] as Array).append(item_id)
				_refresh_chip(p)
				_pop(p["chip"])
				Audio.play("trophy")
				await _banner(tr("FOUND AN ITEM!"), tr(String(Rules.ITEMS[item_id]["title"])), 1.1)
			else:
				var cash := int(Rules.ITEMS[item_id]["price"]) / 2
				_add_coins(p, cash)
				Audio.play("coins")
				await _banner(tr("BAG FULL"), tr("Sold it for %d coins") % cash, 1.1)
		"big":
			Audio.play("coins")
			_add_coins(p, Rules.CARGO_COINS_BIG)
			await _banner(tr("TREASURE!"), "+%d" % Rules.CARGO_COINS_BIG, 0.9)
		"small":
			Audio.play("coins")
			_add_coins(p, Rules.CARGO_COINS_SMALL)
			await _banner(tr("A FEW COINS"), "+%d" % Rules.CARGO_COINS_SMALL, 0.8)
		_:
			Audio.play("toggle_off")
			await _banner(tr("EMPTY..."), tr("Only cobwebs and an old boot."), 0.9)


## 상자에 든 것 그림 · 글씨 채우기
func _cargo_fill(c: Control, kind: String, item_id: String, p: Dictionary) -> void:
	match kind:
		"item":
			var full := (p["items"] as Array).size() >= Rules.BAG_SIZE
			c.set("content_tex", ITEM_TEX.get(item_id, COIN_TEX))
			c.set("content_text", tr(String(Rules.ITEMS[item_id]["title"])) if not full else tr("Item (bag full)"))
			c.set("content_col", Color("9ff5e6"))
		"big":
			c.set("content_tex", COIN_TEX)
			c.set("content_text", "+%d" % Rules.CARGO_COINS_BIG)
			c.set("content_col", GOLD)
		"small":
			c.set("content_tex", COIN_TEX)
			c.set("content_tint", Color(0.85, 0.85, 0.85))
			c.set("content_text", "+%d" % Rules.CARGO_COINS_SMALL)
			c.set("content_col", Color(1.0, 0.9, 0.6))
		_:
			c.set("content_text", tr("Empty"))
			c.set("content_col", Color(0.7, 0.68, 0.64))


func _cargo_open(c: Control, kind: String, speed := 1.0) -> void:
	if speed >= 1.0:
		Audio.play("snap")
		if kind != "empty":
			Audio.play("coins" if kind != "item" else "trophy")
	var tw := create_tween()
	tw.tween_property(c, "lid", 1.0, 0.35 * speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "rise", 1.0, 0.45 * speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished


## 조타륜 칸 (급회전): 키를 확 꺾으면 배가 크게 기울어 → 키를 잡은 사람 말고 모두가 아래쪽으로 한 칸 미끄러지며
## 동전을 흘려 바다에 빠뜨림. 어느 쪽으로 기울지는 모두 같은 _rng 로 (온라인도 같게)
func _helm(p: Dictionary) -> void:
	var ship = world.ship
	if ship == null:
		return
	var side := 1.0 if _rng.randf() < 0.5 else -1.0
	# 배가 옆으로 기울고 뒤로 휘청 → 갑판 길을 따라 고물(배 뒤) 쪽 · 기운 쪽으로 한 칸씩 미끄러짐
	var downhill := Vector3(-0.8, 0, side * 0.6).normalized()
	# 조타륜을 앞에서 보며 힘껏 꺾음
	_follow = null
	var hv: Array = ship.helm_view()
	_cinematic(hv[0], hv[1], 1.0, 0.6)
	await get_tree().create_timer(0.6, false).timeout
	_float_text(p, tr("HARD TO PORT!") if side > 0.0 else tr("HARD TO STARBOARD!"), GOLD, BoardWorld.ICONS["helm"])
	Audio.play("creak")
	shot_hint = "66a_helm_spin"
	_shake_camera(0.25, 0.6)
	await ship.helm_spin(side > 0.0)
	# 배 전체: 화면이 확 기울고 모두 미끄러짐
	_cinematic(Vector3.ZERO, Vector3.ZERO, 0.0, 0.45)
	_move_camera(world.overview, world.overview_zoom * 0.9, 0.6)
	await get_tree().create_timer(0.6, false).timeout
	Audio.play("thud")
	Audio.play("splash")
	_shake_camera(0.6, 1.3)
	var rt := create_tween()
	rt.tween_property(self, "_roll", side * 0.17, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for q in _alive_pawns():
		if q == p:
			continue
		var t := int(q["tile"])
		var tp: Vector3 = world.spaces[t]["pos"]
		var best := -1
		var best_d := 0.2
		for nb in world.spaces[t]["links"]:
			var d: float = ((world.spaces[int(nb)]["pos"] as Vector3) - tp).dot(downhill)
			if d > best_d:
				best_d = d
				best = int(nb)
		var node: Node3D = q["node"]
		if best >= 0:
			q["prev"] = t
			q["tile"] = best
			var to := _spot_on(best, q)
			var mt := create_tween()
			mt.tween_property(node, "position", to, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			mt.parallel().tween_property(node, "rotation:x", side * 0.35, 0.25)
			mt.tween_property(node, "rotation:x", 0.0, 0.35).set_trans(Tween.TRANS_BACK)
		else:
			# 가장자리라 더 미끄러질 곳이 없으면 그 자리에서 휘청
			var wt := create_tween()
			wt.tween_property(node, "rotation:x", side * 0.4, 0.2)
			wt.tween_property(node, "rotation:x", 0.0, 0.4).set_trans(Tween.TRANS_BACK)
		var spill := mini(Rules.HELM_SPILL, int(q["coins"]))
		if spill > 0:
			_coin_fx(q, -spill)
			_add_coins(q, -spill)
	shot_hint = "66_helm_course"
	await get_tree().create_timer(1.3, false).timeout
	var bt := create_tween()
	bt.tween_property(self, "_roll", 0.0, 0.6).set_trans(Tween.TRANS_SINE)
	await _rule_card(tr("HARD TURN!"), tr("Everyone else slid and spilled %d coins.") % Rules.HELM_SPILL, 1.9)
	focus_on(p, 0.6)
	await get_tree().create_timer(0.6, false).timeout
	if _cam_follow_ok(p):
		_follow = p["node"]


## 걸 동전 고르기 (−5 −1 [금액] +1 +5 · 최소 · 절반 · 전부 → 돌리기). 자동이면 가진 돈의 25~70%
func _ask_bet(p: Dictionary, coins: int) -> int:
	var dlg := _rule_dialog(tr("KRAKEN'S CHEST"), tr("Bet your coins and spin the wheel.\nTreasure chest: your bet is doubled.\nKraken: you lose your bet and 1 heart."))
	var st := {"bet": clampi(coins / 2, 1, coins), "done": false}
	var row := dlg.add_row(12)
	var amount := HudStyle.label("", 46, HudStyle.GOLD_NUM, HudStyle.OLD)
	amount.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	amount.custom_minimum_size = Vector2(110, 0)
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var have := RuleDialog.text_label("", 18, Color(HudStyle.BONE, 0.7))
	var btns := {}
	var refresh := func() -> void:
		amount.text = str(st["bet"])
		have.text = tr("You have %d coins") % coins
		for k in btns:
			var d: int = int(k)
			(btns[k] as Button).disabled = int(st["bet"]) + d < 1 or int(st["bet"]) + d > coins
	var step_btn := func(d: int) -> Button:
		var b := RuleDialog.plate_button("%+d" % d, Vector2(74, 52), 22)
		b.pressed.connect(func() -> void:
			st["bet"] = clampi(int(st["bet"]) + d, 1, coins)
			Audio.play("tick")
			refresh.call())
		btns[d] = b
		return b
	row.add_child(step_btn.call(-5))
	row.add_child(step_btn.call(-1))
	var mid := HBoxContainer.new()
	mid.add_theme_constant_override("separation", 6)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(HudStyle.tex(COIN_TEX, Vector2(40, 40)))
	mid.add_child(amount)
	row.add_child(mid)
	row.add_child(step_btn.call(1))
	row.add_child(step_btn.call(5))
	dlg.body.add_child(have)
	var row2 := dlg.add_row(12)
	for q in [["MIN", 0.0], ["HALF", 0.5], ["ALL", 1.0]]:
		var b := RuleDialog.plate_button(tr(q[0]), Vector2(110, 46), 18)
		var f: float = q[1]
		b.pressed.connect(func() -> void:
			st["bet"] = clampi(int(round(coins * f)), 1, coins)
			Audio.play("tick")
			refresh.call())
		row2.add_child(b)
	var go := dlg.add_button(row2, tr("SPIN"), true)
	go.pressed.connect(func() -> void:
		Audio.play("click")
		st["done"] = true)
	refresh.call()
	_dialog_open = true
	shot_hint = "62a_chest_bet"
	if _ctl(p) != "me":
		_block(dlg, p)
	if _is_remote(p):
		st["bet"] = int(await _get_dec(p, 1, false))
		refresh.call()
		await get_tree().create_timer(0.5, false).timeout
		st["done"] = true
	elif _is_auto(p):
		await get_tree().create_timer(1.2, false).timeout
		var keep := _use_aux(p)
		var k := 0.15 if int(p.get("hearts", 3)) <= 1 else _rng.randf_range(0.25, 0.7)
		_rng = keep
		st["bet"] = clampi(int(round(coins * k)), 1, coins)
		refresh.call()
		await get_tree().create_timer(0.8, false).timeout
		st["done"] = true
	_idle_begin()
	while not bool(st["done"]):
		if _idle_up():
			st["bet"] = 1
			st["done"] = true
		await get_tree().process_frame
	_idle_end()
	if not _is_remote(p):
		_put_dec(p, int(st["bet"]))
	_dialog_open = false
	dlg.close()
	return int(st["bet"])


## 성게 함정 칸에 멈춤 (생존전에서 크라켄이 만든 칸)
func _urchin_trap(p: Dictionary) -> void:
	await _damage(p, 1)


## 하트 잃기 (방패가 있으면 대신 깨짐). 0 이 되면 탈락
func _damage(p: Dictionary, n: int) -> void:
	if not bool(p.get("alive", true)):
		return
	var node: Node3D = p["node"]
	if p.has("bell"):
		# 잠수종 안: 아무것도 못 건드림
		Audio.play("toggle_off")
		_float_text(p, tr("SAFE!"), Color("ffe08a"), ITEM_TEX["diving_bell"])
		world.bubbles_at(node.position + Vector3(0, 1.0, 0), 18, 0.6, true)
		await get_tree().create_timer(0.7, false).timeout
		return
	if int(p.get("shield", 0)) > 0:
		p["shield"] = int(p["shield"]) - 1
		_refresh_chip(p)
		Audio.play("toggle_off")
		_float_text(p, tr("PROTECTED!"), Color("bfe9ff"), SHIELD_TEX)
		world.bubbles_at(node.position + Vector3(0, 1.0, 0), 18, 0.6, true)
		await get_tree().create_timer(0.7, false).timeout
		return
	if bool(p.get("keg", false)):
		# 화약통을 든 채 맞음: 터지면서 피해 두 배
		n *= Rules.KEG_MULT
		await _keg_blow(p, true)
	if OS.is_debug_build() and OS.get_environment("COIN_STATS") != "":
		print("HPLOG slot=%d dmg=%d hp=%d round=%d" % [int(p["slot"]), n, int(p["hearts"]), int(get("_round") if get("_round") != null else 0)])
	var oxygen := int(p["hearts"]) - n <= 0 and "oxygen" in (p.get("items", []) as Array)
	var hp_before := int(p["hearts"])
	p["hearts"] = maxi(1 if oxygen else 0, int(p["hearts"]) - n)
	if oxygen:
		(p["items"] as Array).erase("oxygen")
	_refresh_chip(p)
	_chip_hurt(p, hp_before, int(p["hearts"]))
	Audio.play("remove")
	_float_text(p, "-%d" % n, Color("ff4f5e"), HEART_TEX)
	if not bool(p["cpu"]) and int(p["slot"]) == GameState.my_slot:
		_hit_flash()
	_shake_camera(0.35, 0.18)
	var t := create_tween()
	t.tween_property(node, "scale", Vector3(1.3, 0.6, 1.3) * PAWN_SCALE, 0.08)
	t.tween_property(node, "scale", Vector3.ONE * PAWN_SCALE, 0.3).set_trans(Tween.TRANS_ELASTIC)
	await get_tree().create_timer(0.8, false).timeout
	if oxygen:
		# 산소통: 마지막 하트에서 버팀 (공기 방울이 확 터지며 숨을 돌림)
		await _item_pop(p, "oxygen")
		Audio.play("bubbles")
		world.bubbles_at(node.position + Vector3(0, 1.2, 0), 40, 1.0, true)
		_float_text(p, tr("OXYGEN!"), Color("ffe08a"), ITEM_TEX["oxygen"])
		await get_tree().create_timer(0.8, false).timeout
	if int(p["hearts"]) <= 0:
		await _eliminate(p)


func _heal(p: Dictionary, n: int) -> void:
	if OS.is_debug_build() and OS.get_environment("COIN_STATS") != "":
		print("HPLOG slot=%d heal=%d hp=%d round=%d" % [int(p["slot"]), n, int(p["hearts"]), int(get("_round") if get("_round") != null else 0)])
	var before: int = p["hearts"]
	p["hearts"] = mini(Rules.HEARTS_MAX, before + n)
	_refresh_chip(p)
	_pop(p["chip"])
	if int(p["hearts"]) > before:
		Audio.play("add")
		Audio.play("aura")
		_heal_fx(p, int(p["hearts"]) - before)
		_float_text(p, "+%d" % (int(p["hearts"]) - before), Color("ff8fa3"), HudStyle.HEART)
	else:
		_float_text(p, tr("FULL"), Color("ff8fa3"), HEART_TEX)
	await get_tree().create_timer(0.6, false).timeout


## 하트 회복 연출: 발밑에 붉은 빛 고리가 퍼지고, 몸을 감싸는 빛기둥 · 위로 감아 오르는 빛 알갱이,
##   머리 위로 루비 하트가 떠올라 반짝이며 사라짐, 몸에 잠깐 따뜻한 빛
func _heal_fx(p: Dictionary, n: int) -> void:
	var node: Node3D = p["node"]
	var pos := node.position
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	# 발밑 고리
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.42
	tm.outer_radius = 0.5
	tm.rings = 40
	ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	rm.albedo_color = Color(1.0, 0.35, 0.42, 0.9)
	ring.material_override = rm
	ring.position.y = 0.05
	ring.scale = Vector3(0.4, 1.0, 0.4)
	root.add_child(ring)
	# 빛기둥 (아래가 진하고 위로 갈수록 사라지는 원통)
	var col := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.55
	cm.bottom_radius = 0.6
	cm.height = 2.6
	cm.cap_top = false
	cm.cap_bottom = false
	col.mesh = cm
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.0))
	g.add_point(0.25, Color(1, 1, 1, 0.55))
	g.set_color(1, Color(1, 1, 1, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 1)
	gt.fill_to = Vector2(0, 0)
	gt.width = 4
	gt.height = 64
	var cmat := StandardMaterial3D.new()
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cmat.albedo_texture = gt
	cmat.albedo_color = Color(1.0, 0.45, 0.5, 0.0)
	col.material_override = cmat
	col.position.y = 1.3
	root.add_child(col)
	# 감아 오르는 빛 알갱이
	var cp := CPUParticles3D.new()
	cp.amount = 40
	cp.lifetime = 1.3
	cp.one_shot = true
	cp.explosiveness = 0.15
	cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	cp.emission_ring_axis = Vector3.UP
	cp.emission_ring_radius = 0.55
	cp.emission_ring_inner_radius = 0.35
	cp.emission_ring_height = 0.1
	cp.direction = Vector3.UP
	cp.spread = 12.0
	cp.gravity = Vector3(0, 1.2, 0)
	cp.initial_velocity_min = 0.6
	cp.initial_velocity_max = 1.4
	cp.orbit_velocity_min = 0.35
	cp.orbit_velocity_max = 0.6
	cp.scale_amount_min = 0.5
	cp.scale_amount_max = 1.1
	var q := QuadMesh.new()
	q.size = Vector2(0.12, 0.12)
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pm.vertex_color_use_as_albedo = true
	pm.albedo_texture = world._soft_dot()
	q.material = pm
	cp.mesh = q
	var cg := Gradient.new()
	cg.set_color(0, Color(1.0, 0.85, 0.7, 1.0))
	cg.add_point(0.4, Color(1.0, 0.4, 0.5, 0.9))
	cg.set_color(1, Color(1.0, 0.3, 0.4, 0.0))
	cp.color_ramp = cg
	root.add_child(cp)
	cp.emitting = true
	# 머리 위 루비 하트 (얻은 개수만큼)
	var hearts := []
	for k in n:
		var sp := Sprite3D.new()
		sp.texture = HudStyle.HEART
		sp.pixel_size = 0.0045
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.no_depth_test = true
		sp.render_priority = 5
		sp.position = Vector3((k - (n - 1) * 0.5) * 0.45, 1.5, 0)
		sp.scale = Vector3.ONE * 0.2
		sp.modulate.a = 0.0
		root.add_child(sp)
		hearts.append(sp)
	# 잠깐 따뜻한 빛
	var lt := OmniLight3D.new()
	lt.light_color = Color(1.0, 0.45, 0.5)
	lt.omni_range = 3.5
	lt.light_energy = 0.0
	lt.position = Vector3(0, 1.0, 0)
	root.add_child(lt)
	var t := create_tween().set_parallel(true)
	t.tween_property(ring, "scale", Vector3(2.4, 1.0, 2.4), 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(rm, "albedo_color:a", 0.0, 0.8)
	t.tween_property(cmat, "albedo_color:a", 0.75, 0.25)
	t.tween_property(cmat, "albedo_color:a", 0.0, 0.7).set_delay(0.45)
	t.tween_property(lt, "light_energy", 2.5, 0.2)
	t.tween_property(lt, "light_energy", 0.0, 0.8).set_delay(0.3)
	for k in hearts.size():
		var sp: Sprite3D = hearts[k]
		var d := 0.15 + k * 0.12
		t.tween_property(sp, "modulate:a", 1.0, 0.15).set_delay(d)
		t.tween_property(sp, "scale", Vector3.ONE * 1.15, 0.25).set_delay(d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(sp, "scale", Vector3.ONE, 0.2).set_delay(d + 0.25)
		t.tween_property(sp, "position:y", 2.25, 1.0).set_delay(d).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		t.tween_property(sp, "modulate:a", 0.0, 0.35).set_delay(d + 0.8)
	t.chain().tween_interval(0.5)
	t.chain().tween_callback(root.queue_free)


# ── 효과 컷씬 (2026-12-04): 공격 · 회복 · 동전 등은 카메라가 다가가 장면으로 보여 줌 ─────
## 말을 앞 비스듬히 가까이에서 봄
func _closeup(p: Dictionary, t := 0.5, dist := 1.0) -> void:
	var pos: Vector3 = (p["node"] as Node3D).position
	var to_cam := _closeup_dir(p)
	var side := Vector3(to_cam.z, 0, -to_cam.x)
	_follow = null
	_cinematic(pos + (to_cam * 3.3 + side * 1.3) * dist + Vector3(0, 1.8 * dist, 0), pos + Vector3(0, 0.85, 0), 1.0, t)
	await get_tree().create_timer(t, false).timeout


## 가까이 볼 방향: 지금 카메라 쪽에 가깝되, 옆에 선 다른 말이 앞을 가리지 않는 방향
func _closeup_dir(p: Dictionary) -> Vector3:
	var pos: Vector3 = (p["node"] as Node3D).position
	var cur := _camera.global_position - pos
	cur.y = 0.0
	cur = cur.normalized() if cur.length() > 0.1 else Vector3(0, 0, 1)
	var best := cur
	var best_score := -INF
	var head := pos + Vector3(0, 0.85, 0)
	for k in 16:
		var d := cur.rotated(Vector3.UP, k * TAU / 16.0)
		var side := Vector3(d.z, 0, -d.x)
		var cam := pos + d * 3.3 + side * 1.3 + Vector3(0, 1.8, 0)
		var v1 := (head - cam).normalized()
		var near := (head - cam).length() + 0.6
		var block := 0.0
		for q in _pawns:
			if q == p or not bool(q.get("alive", true)):
				continue
			var qp: Vector3 = (q["node"] as Node3D).position + Vector3(0, 0.8, 0)
			var v2 := qp - cam
			if v2.length() > near:
				continue
			# 화면 가운데(내 말) 가까이 보이는 다른 말일수록 큰 감점 (화면 폭의 절반쯤 안)
			block = maxf(block, 0.8 - v1.angle_to(v2.normalized()))
		var score := -maxf(block, 0.0) * 40.0 + d.dot(cur)
		if score > best_score:
			best_score = score
			best = d
	return best


func _end_cine(t := 0.5) -> void:
	_cinematic(Vector3.ZERO, Vector3.ZERO, 0.0, t)
	await get_tree().create_timer(t * 0.8, false).timeout


## 두 말을 옆에서 함께 담는 카메라 (던지기 · 낚아채기)
func _two_shot(a: Vector3, b: Vector3, t := 0.6) -> void:
	var dir := Vector3(b.x - a.x, 0, b.z - a.z)
	if dir.length() < 0.2:
		dir = Vector3(0, 0, 1)
	dir = dir.normalized()
	var side := Vector3(dir.z, 0, -dir.x)
	var span := Vector2(b.x - a.x, b.z - a.z).length()
	var mid := a.lerp(b, 0.5)
	_follow = null
	_cinematic(mid + side * (4.0 + span * 0.6) - dir * (1.0 + span * 0.1) + Vector3(0, 2.4 + span * 0.2, 0), mid + Vector3(0, 0.6, 0), 1.0, t)
	await get_tree().create_timer(t, false).timeout


## 동전 연출: 얻으면 위에서 금화가 쏟아져 말에게 빨려 들고, 잃으면 말에게서 금화가 튀어 흩어짐
## (보이는 것만 · 난수는 전역 randf — 온라인 같은 판 진행용 _rng 를 건드리지 않음)
func _coin_fx(p: Dictionary, amount: int) -> void:
	if amount == 0:
		return
	var node: Node3D = p["node"]
	var base := node.position
	var n := clampi(absi(amount), 3, 12)
	for i in n:
		var c := ItemModels.coin(0.17, false)
		add_child(c)
		var ang := randf() * TAU
		var r := randf_range(0.2, 0.8)
		var t := create_tween()
		if amount > 0:
			c.position = base + Vector3(cos(ang) * r, 3.4 + randf() * 0.8, sin(ang) * r)
			c.rotation = Vector3(randf() * TAU, randf() * TAU, 0)
			t.tween_interval(i * 0.06)
			t.tween_property(c, "position", base + Vector3(cos(ang) * 0.15, 1.0, sin(ang) * 0.15), 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			t.parallel().tween_property(c, "rotation:x", c.rotation.x + TAU * 2.0, 0.42)
			t.tween_property(c, "scale", Vector3.ONE * 0.05, 0.12)
		else:
			c.position = base + Vector3(0, 1.0, 0)
			var to := base + Vector3(cos(ang) * (1.4 + r), 0.08, sin(ang) * (1.4 + r))
			t.tween_interval(i * 0.04)
			t.tween_method(func(f: float) -> void:
				c.position = (base + Vector3(0, 1.0, 0)).lerp(to, f) + Vector3(0, sin(f * PI) * 1.3, 0)
				c.rotation.x = f * TAU * 2.5, 0.0, 1.0, 0.5).set_trans(Tween.TRANS_SINE)
			t.tween_interval(0.35)
			t.tween_property(c, "scale", Vector3.ONE * 0.05, 0.25)
		t.tween_callback(c.queue_free)
		if i % 3 == 0:
			Audio.play("coins", 40)
	await get_tree().create_timer(0.35 + n * 0.05, false).timeout


## 하트가 말 위로 몽글몽글 떠오름 (회복)
func _heart_fx(p: Dictionary, n: int) -> void:
	var node: Node3D = p["node"]
	world.bubbles_at(node.position + Vector3(0, 0.6, 0), 14, 0.6, true)
	for i in maxi(3, n * 4):
		var sp := Sprite3D.new()
		sp.texture = HEART_TEX
		sp.pixel_size = 0.004
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.no_depth_test = true
		sp.modulate = Color(1, 0.55, 0.65, 0.0)
		var a := randf() * TAU
		sp.position = node.position + Vector3(cos(a) * 0.5, 0.4, sin(a) * 0.5)
		add_child(sp)
		var t := create_tween()
		t.tween_interval(i * 0.08)
		t.tween_property(sp, "modulate:a", 1.0, 0.15)
		t.parallel().tween_property(sp, "position:y", sp.position.y + 1.8, 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		t.tween_property(sp, "modulate:a", 0.0, 0.3)
		t.tween_callback(sp.queue_free)


## 방패: 말을 감싸는 물방울 막이 부풀었다가 살짝 줄어듦
func _shield_fx(p: Dictionary) -> void:
	var node: Node3D = p["node"]
	var b := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	b.mesh = sm
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.6, 0.9, 1.0, 0.22)
	m.emission_enabled = true
	m.emission = Color(0.4, 0.8, 1.0)
	m.emission_energy_multiplier = 0.8
	m.rim_enabled = true
	m.rim = 1.0
	m.metallic_specular = 1.0
	m.roughness = 0.05
	b.material_override = m
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.position = node.position + Vector3(0, 0.75, 0)
	b.scale = Vector3.ONE * 0.1
	add_child(b)
	world.bubbles_at(b.position, 18, 0.6, true)
	var t := create_tween()
	t.tween_property(b, "scale", Vector3.ONE * 1.25, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(b, "scale", Vector3.ONE * 1.05, 0.25)
	t.tween_interval(0.6)
	t.tween_property(m, "albedo_color:a", 0.0, 0.4)
	t.parallel().tween_property(m, "emission_energy_multiplier", 0.0, 0.4)
	t.tween_callback(b.queue_free)
	await get_tree().create_timer(1.1, false).timeout


## 갈고리 낚아채기: p 의 말에서 밧줄 달린 갈고리가 날아가 target 에게서 loot(3D 모델)를 낚아 돌아옴
func _hook_snatch(p: Dictionary, target: Dictionary, loot: Node3D) -> void:
	var pnode: Node3D = p["node"]
	var tnode: Node3D = target["node"]
	var a := pnode.position + Vector3(0, 1.2, 0)
	var b := tnode.position + Vector3(0, 0.9, 0)
	await _two_shot(a, b, 0.6)
	var hook := ItemModels.make("pirate_hook")
	hook.scale = Vector3.ONE * 0.45
	add_child(hook)
	var rope := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.025
	cm.bottom_radius = 0.025
	cm.height = 1.0
	cm.radial_segments = 6
	rope.mesh = cm
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.55, 0.42, 0.25)
	rm.roughness = 0.9
	rope.material_override = rm
	add_child(rope)
	var span := a.distance_to(b)
	var put := func(at: Vector3) -> void:
		hook.position = at
		var d := at - a
		if d.length() > 0.05:
			var dn := d.normalized()
			# 두 말이 같은 자리에 겹쳐 있으면 갈고리가 똑바로 위로 뜸 → 그땐 '위' 대신 '앞'을 기준으로
			hook.basis = Basis.looking_at(dn, Vector3.UP if absf(dn.y) < 0.98 else Vector3.FORWARD).scaled(Vector3.ONE * 0.45)
			rope.position = a.lerp(at, 0.5)
			rope.basis = Basis(Quaternion(Vector3.UP, d.normalized())) * Basis.from_scale(Vector3(1, d.length(), 1))
			rope.visible = true
		else:
			rope.visible = false
	Audio.play("whoosh")
	var fly := clampf(span / 14.0, 0.35, 0.8)
	var t := create_tween()
	t.tween_method(func(f: float) -> void: put.call(a.lerp(b, f) + Vector3(0, sin(f * PI) * (0.6 + span * 0.05), 0)), 0.0, 1.0, fly).set_trans(Tween.TRANS_SINE)
	await t.finished
	Audio.play("snap")
	_squash(tnode)
	_shake_camera(0.3, 0.2)
	shot_hint = "69_hook"
	add_child(loot)
	loot.position = b
	await get_tree().create_timer(0.25, false).timeout
	var back := create_tween()
	back.tween_method(func(f: float) -> void:
		var at := b.lerp(a, f) + Vector3(0, sin(f * PI) * (0.9 + span * 0.05), 0)
		put.call(at)
		loot.position = at + Vector3(0, -0.25, 0), 0.0, 1.0, fly * 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await back.finished
	var sh := create_tween()
	sh.tween_property(loot, "scale", Vector3.ONE * 0.02, 0.2)
	sh.tween_callback(loot.queue_free)
	hook.queue_free()
	rope.queue_free()
	_squash(pnode)
	Audio.play("coins")


# ── 2:2 팀원 돕기 ────────────────────────────────────────────
func _mate(p: Dictionary) -> Dictionary:
	if String(p.get("team", "")) == "":
		return {}
	for q in _pawns:
		if q != p and q["team"] == p["team"] and bool(q.get("alive", true)):
			return q
	return {}


func _can_give_heart(p: Dictionary, m: Dictionary) -> bool:
	return survival() and int(p["hearts"]) >= 2 and int(m["hearts"]) < Rules.HEARTS_MAX


func _can_give_item(p: Dictionary, m: Dictionary) -> bool:
	return not (p.get("items", []) as Array).is_empty() and (m.get("items", []) as Array).size() < Rules.BAG_SIZE


func _can_help(p: Dictionary) -> bool:
	if p.has("helped"):
		return false
	var m := _mate(p)
	if m.is_empty():
		return false
	return _can_give_heart(p, m) or _can_give_item(p, m)


## CPU: 팀원이 하트 1 개면 하트를, 팀원 가방이 비고 내 가방에 물약이 있으면 물약을
func _cpu_help(p: Dictionary) -> String:
	if not _can_help(p):
		return ""
	var m := _mate(p)
	if _can_give_heart(p, m) and int(m["hearts"]) <= 1 and int(p["hearts"]) >= 3:
		return "heart"
	if _can_give_item(p, m) and int(m["hearts"]) <= 1:
		var items: Array = p["items"]
		for k in items.size():
			if String(items[k]) in ["potion", "mermaid_tear", "shield"]:
				return "item:%d" % k
	return ""


## 팀원 돕기 창: 하트 주기 / 가방 아이템 하나 주기
func _open_help(p: Dictionary) -> void:
	if _bag_open:
		return
	var m := _mate(p)
	if m.is_empty():
		return
	_bag_open = true
	var dlg := _rule_dialog(tr("HELP TEAMMATE"), tr("Give %s a heart or one of your items (once per turn).") % m["name"])
	var row := dlg.add_row(14)
	var done := func(req: String) -> void:
		_help_req = req
		_bag_open = false
		dlg.close()
	var hb := RuleDialog.plate_button(tr("GIVE 1 HEART"), Vector2(210, 84), 18)
	hb.icon = HEART_TEX
	hb.expand_icon = false
	hb.disabled = not _can_give_heart(p, m)
	hb.pressed.connect(done.bind("heart"))
	row.add_child(hb)
	dlg.bind_key(hb)
	var items: Array = p.get("items", [])
	for k in items.size():
		var id := String(items[k])
		var ib := RuleDialog.plate_button("", Vector2(84, 84), 18)
		ib.icon = ITEM_TEX.get(id, COIN_TEX)
		ib.expand_icon = true
		ib.tooltip_text = tr(String(Rules.ITEMS[id]["title"]))
		ib.disabled = not _can_give_item(p, m)
		ib.pressed.connect(done.bind("item:%d" % k))
		row.add_child(ib)
		dlg.bind_key(ib)
	var close := dlg.add_button(dlg.add_row(), tr("CLOSE"), false)
	close.set_meta("sfx", "back")
	close.pressed.connect(func() -> void:
		_bag_open = false
		dlg.close())


## 팀원 돕기 실행 (모두 같게): 하트 · 아이템이 팀원에게 날아감
func _do_help(p: Dictionary, req: String) -> void:
	var m := _mate(p)
	if m.is_empty():
		return
	p["helped"] = true
	var a := (p["node"] as Node3D).position + Vector3(0, 1.2, 0)
	var b := (m["node"] as Node3D).position + Vector3(0, 1.2, 0)
	await _two_shot(a, b, 0.6)
	var gift: Node3D
	if req == "heart":
		if not _can_give_heart(p, m):
			return
		p["hearts"] = int(p["hearts"]) - 1
		_refresh_chip(p)
		_pop(p["chip"])
		var sp := Sprite3D.new()
		sp.texture = HEART_TEX
		sp.pixel_size = 0.008
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.no_depth_test = true
		gift = sp
	elif req.begins_with("item:"):
		var k := int(req.substr(5))
		var items: Array = p.get("items", [])
		if k < 0 or k >= items.size() or not _can_give_item(p, m):
			return
		var id := String(items[k])
		items.remove_at(k)
		(m["items"] as Array).append(id)
		_refresh_chip(p)
		gift = ItemModels.make(id)
		gift.scale = Vector3.ONE * 0.45
	else:
		return
	add_child(gift)
	Audio.play("whoosh")
	var t := create_tween()
	t.tween_method(func(f: float) -> void: gift.position = a.lerp(b, f) + Vector3(0, sin(f * PI) * 1.6, 0), 0.0, 1.0, 0.8).set_trans(Tween.TRANS_SINE)
	await t.finished
	gift.queue_free()
	if req == "heart":
		_heart_fx(m, 1)
		await _heal(m, 1)
	else:
		_refresh_chip(m)
		_pop(m["chip"])
		Audio.play("equip")
	shot_hint = "71_help"
	await get_tree().create_timer(0.6, false).timeout
	await _end_cine(0.4)


## 하트 0: 촉수가 휘감아 바닷속으로 끌고 감 (게임이 덮어써서 승패 판정)
func _eliminate(p: Dictionary) -> void:
	if OS.is_debug_build() and OS.get_environment("COIN_STATS") != "":
		print("HPLOG slot=%d OUT round=%d" % [int(p["slot"]), int(get("_round") if get("_round") != null else 0)])
	p["alive"] = false
	var node: Node3D = p["node"]
	_follow = null
	if _cam_follow_ok(p):
		_move_camera(node.position + Vector3(0, 1.0, 0), 1.2, 0.6)
	await get_tree().create_timer(0.6, false).timeout
	await world.tentacle_drag(node)
	_refresh_chip(p)
	var mine := not bool(p["cpu"]) and int(p["slot"]) == GameState.my_slot
	await _banner(tr("YOU'RE GONE!") if mine else tr("%s IS GONE!") % tr(String(p["name"])), "", 1.2)


## 화면 흔들기 (촉수가 내려칠 때)
func _shake_camera(amount: float, time: float) -> void:
	Pad.rumble(amount, time)
	var t := create_tween()
	var steps := int(time / 0.03)
	for k in steps:
		var f := 1.0 - float(k) / steps
		t.tween_property(_camera, "h_offset", randf_range(-1, 1) * amount * f, 0.03)
		t.parallel().tween_property(_camera, "v_offset", randf_range(-1, 1) * amount * f, 0.03)
	t.tween_property(_camera, "h_offset", 0.0, 0.03)
	t.parallel().tween_property(_camera, "v_offset", 0.0, 0.03)


## 포탈: 짝 포탈로
func _warp(p: Dictionary) -> void:
	var b: int = world.portal_partner(int(p["tile"]))
	if b >= 0:
		await _warp_to(p, b)


## 어느 칸으로든 순간이동 (빨려 들어가 → 튀어나옴)
func _warp_to(p: Dictionary, b: int) -> void:
	var node: Node3D = p["node"]
	var a: int = p["tile"]
	Audio.play("bubbles")
	var t := create_tween().set_parallel(true)
	t.tween_property(node, "scale", Vector3.ONE * 0.05, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_property(node, "position:y", node.position.y + 1.3, 0.55)
	t.tween_property(node, "rotation:y", node.rotation.y + TAU * 2.0, 0.55)
	await t.finished
	world.portal_burst(world.spaces[a]["pos"])
	node.visible = false
	_follow = null
	_move_camera(world.spaces[b]["pos"], 1.0, 1.0)
	await get_tree().create_timer(1.0, false).timeout
	p["prev"] = -1
	p["tile"] = b
	var spot := _spot_on(b, p)
	node.position = spot + Vector3(0, 1.3, 0)
	node.rotation.y = 0.0
	node.visible = true
	world.portal_burst(world.spaces[b]["pos"])
	Audio.play("add")
	var t2 := create_tween().set_parallel(true)
	t2.tween_property(node, "scale", Vector3.ONE * PAWN_SCALE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t2.tween_property(node, "position", spot, 0.45).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	await t2.finished
	if _cam_follow_ok(p):
		_follow = node


## 미니게임: 순위대로 동전
func _run_minigame(lander: Dictionary) -> void:
	Engine.time_scale = 1.0   # CPU 차례 중에 열려도 사람은 제 속도로
	Audio.play("start")
	# "미니게임!" 배너 대신 설명창으로: 무엇을 걸고 하는지
	var rw: Array = Rules.MINIGAME_REWARDS
	var why := tr("Coins by rank.\n1st %d · 2nd %d · 3rd %d · 4th %d") % [rw[0], rw[1], rw[2], rw[3]]
	await _rule_card(tr("MINIGAME TIME"), why, 2.2)
	var order: Array
	if rig_ranking.size() == _pawns.size():
		order = rig_ranking.duplicate()
		_mg_ranks = {}
	else:
		order = await _play_minigame(rig_minigame)
	rig_ranking = []
	rig_minigame = ""
	# 결과 창
	var rows := []
	for k in order.size():
		var q: Dictionary = order[k]
		var rk := _rank_at(order, k)
		var reward := int(Rules.MINIGAME_REWARDS[mini(rk, Rules.MINIGAME_REWARDS.size() - 1)])
		if q == lander:
			reward += Rules.MINIGAME_LANDER_BONUS
		rows.append(_result_data(rk + 1, q, [[HudStyle.COIN, "+%d" % reward]]))
	var dim := ResultBoard.new()
	dim.setup(tr("RESULTS"), "", rows, 620.0)
	_popup_root.add_child(dim)
	shot_hint = "43_minigame_results"
	await get_tree().create_timer(2.4, false).timeout
	dim.queue_free()
	for k in order.size():
		var q: Dictionary = order[k]
		var rk := _rank_at(order, k)
		var reward := int(Rules.MINIGAME_REWARDS[mini(rk, Rules.MINIGAME_REWARDS.size() - 1)])
		if q == lander:
			reward += Rules.MINIGAME_LANDER_BONUS
		_add_coins(q, reward)
	if Rules.MINIGAME_WIN_HEAL > 0 and survival() and order.size() > 0:
		for k in order.size():
			if _rank_at(order, k) == 0 and bool(order[k].get("alive", true)):
				await get_tree().create_timer(0.4, false).timeout
				await _heal(order[k], Rules.MINIGAME_WIN_HEAL)
	await get_tree().create_timer(0.8, false).timeout


var _mg_reward_text := "auto"     ## 소개 화면의 보상 안내 줄 (MinigameIntro.reward_text)
var _mg_deck: Array = []     ## 아직 안 나온 미니게임 (다 돌면 다시 섞음 → 한 판 안에서 겹치지 않게)
var _mg_last := ""


## 카드 더미처럼: 모든 미니게임이 한 번씩 나오기 전엔 같은 게임이 다시 안 나옴.
## 다시 섞을 때 방금 한 게임이 맨 앞에 오지 않게. 모두 같은 _rng 로 섞어 온라인도 같은 순서
func _next_from_deck() -> String:
	if _mg_deck.is_empty():
		_mg_deck = Minigames.ids()
		_shuffle(_mg_deck)
		if _mg_deck.size() > 1 and String(_mg_deck[0]) == _mg_last:
			_mg_deck.push_back(_mg_deck.pop_front())
	_mg_last = String(_mg_deck.pop_front())
	return _mg_last


var _mg_ranks := {}   ## 마지막 미니게임의 slot → 순위 (공동 순위 포함)


## 순위표의 k 번째 사람의 순위 (공동 순위면 같은 숫자 · 0 = 1등)
func _rank_at(order: Array, k: int) -> int:
	return int(_mg_ranks.get(int(order[k]["slot"]), k))


## 따라잡는 중: 미니게임은 하지 않고 결과만 (지금 친구들이 하는 중이면 끝날 때까지 기다림)
func _replay_minigame() -> Array:
	_rng.randi()      # 미니게임 씨앗 자리
	_mg_no += 1
	_replay_mg = true
	while is_inside_tree() and _online and not _mg_done.has(_mg_no):
		await get_tree().process_frame
	_replay_mg = false
	_mg_calls.erase(_mg_no)
	if not _mg_done.has(_mg_no):
		return _pawns.duplicate()
	var r: Array = _mg_done[_mg_no]
	_mg_ranks = r[1]
	_rng.state = int(r[2])
	var out := []
	for s in r[0]:
		for q in _pawns:
			if int(q["slot"]) == int(s):
				out.append(q)
	return out


## 미니게임 한 판: 검은 화면 → 소개 화면(전용 음악, 미리보기, 준비) → 검은 화면 → 게임(게임별 음악) → 보드로
func _play_minigame(id: String) -> Array:
	if id == "" or not Minigames.LIST.has(id):
		id = _next_from_deck()
	else:
		id = Minigames.pick(id, _rng)
	if _replay:
		return await _replay_minigame()
	var auto := GameState.debug_autoplay or GameState.debug_auto_minigames
	var hint_cb := func(h: String) -> void: shot_hint = h
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 0)
	black.mouse_filter = Control.MOUSE_FILTER_STOP
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(black)
	Audio.stop_music(0.5)
	Audio.play_ambience("", -60.0, 0.5)
	await _fade_black(black, 1.0, 0.5)
	# 미니게임 동안 보드 세상은 그리지 않음 (미니게임은 자기 3D 무대가 따로 있어서 겹쳐 그리면 무거움)
	world.visible = false
	await get_tree().create_timer(0.7, false).timeout
	# 소개 화면
	var net_mode := ("host" if Net.is_host() else "client") if _online else ""
	var mg_seed := _rng.randi() % 2000000000 + 1
	_mg_no += 1
	if net_mode == "host":
		_tell({"k": "bd_mg", "no": _mg_no, "id": id, "seed": mg_seed})
	elif net_mode == "client":
		# 어느 미니게임인지는 방장 말을 따름. 방장이 이 차례를 이미 끝냈으면 (나만 미니게임 칸에 선 셈) 그냥 돌아감
		while is_inside_tree() and _online and not _mg_calls.has(_mg_no):
			if _host_n > _sync_n:
				_mg_no -= 1
				world.visible = true
				await _fade_black(black, 0.0, 0.4)
				layer.queue_free()
				_board_sound_on()
				_mg_ranks = {}
				return _pawns.duplicate()
			await get_tree().process_frame
		if _mg_calls.has(_mg_no):
			var call_: Dictionary = _mg_calls[_mg_no]
			if String(call_.get("id", id)) != id and OS.is_debug_build():
				print("BMG id %s <- host %s" % [id, call_.get("id")])
			id = String(call_.get("id", id))
			mg_seed = int(call_.get("seed", mg_seed))
			_mg_calls.erase(_mg_no)
	var intro := MinigameIntro.new()
	intro.reward_text = _mg_reward_text
	intro.setup(id, _pawns, auto, hint_cb)
	intro.net_setup(net_mode, GameState.my_slot)
	layer.add_child(intro)
	layer.move_child(black, -1)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Audio.play_music(0.0, "mg_intro")
	await _fade_black(black, 0.0, 0.45)
	await intro.run()
	if _online:
		Net.hold = true       # 게임 화면을 만드는 동안 온 신호는 모아 뒀다가 만들어지면 전해 줌
	black.mouse_filter = Control.MOUSE_FILTER_STOP
	Audio.stop_music(0.5)
	await _fade_black(black, 1.0, 0.45)
	intro.queue_free()
	await get_tree().create_timer(1.0, false).timeout
	# 게임
	var stand_in: Array = _pawns.filter(func(q: Dictionary) -> bool: return not bool(q["cpu"]) and _ctl(q) == "proxy")
	for q in stand_in:      # 나간 친구의 말은 미니게임도 컴퓨터가 대신 (가만히 서 있지 않게). 끝나면 되돌림
		q["cpu"] = true
	var mg := Minigames.create(id, _rng)
	mg.setup(_pawns, auto, hint_cb)
	mg.net_seed = mg_seed
	mg.net_setup(net_mode, GameState.my_slot)
	if has_method("_round_limit"):
		pass   # 보드 진행에 따른 난이도 변화 없음 (미니게임 기본 난이도만 살짝 높게 · heat 기본값)
	if GameState.debug_autoplay and mg.duration < 100.0:
		mg.duration *= 0.4   # 자동 점검은 짧게
	layer.add_child(mg)
	layer.move_child(black, -1)
	if _online:
		Net.hold = false
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Audio.play_music(0.0, id)
	await _fade_black(black, 0.0, 0.4)
	var order: Array = await mg.run()
	_mg_ranks = mg.final_ranks.duplicate()
	if _counts(_my_pawn()):
		Feats.once("mg_all", id)
		if int(_mg_ranks.get(GameState.my_slot, 9)) == 0:
			Feats.add("mg_king")
	for q in stand_in:
		q["cpu"] = false
	if net_mode == "host":      # 다시 들어오는 친구가 이 미니게임을 건너뛸 수 있게
		_tell({"k": "bd_mgr", "no": _mg_no, "v": Marshalls.variant_to_base64([order.map(func(q: Dictionary) -> int: return int(q["slot"])), _mg_ranks, _rng.state])})
	black.mouse_filter = Control.MOUSE_FILTER_STOP
	Audio.stop_music(0.4)
	await _fade_black(black, 1.0, 0.4)
	mg.queue_free()
	world.visible = true
	await get_tree().create_timer(0.4, false).timeout
	_board_sound_on()
	await _fade_black(black, 0.0, 0.4)
	layer.queue_free()
	return order


## 모두 같은 순서로 섞기 (온라인: 전역 난수 대신 _rng)
func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := _rng.randi() % (i + 1)
		var tmp = a[i]
		a[i] = a[j]
		a[j] = tmp


func _fade_black(black: ColorRect, to: float, time: float) -> void:
	var t := create_tween()
	t.tween_property(black, "color:a", to, time)
	await t.finished


## 결과 창 한 줄에 들어갈 것들
func _result_data(rank: int, q: Dictionary, cells: Array) -> Dictionary:
	var nm := String(q["name"]) if bool(q.get("custom_name", false)) else tr(String(q["name"]))
	if String(q.get("team", "")) != "" and _team_mode():
		nm = "%s · %s" % [q["team"], nm]
	return {"slot": int(q["slot"]), "rank": rank, "color": q["color"], "look": q.get("look", {}), "name": nm, "me": int(q["slot"]) == GameState.my_slot and not bool(q["cpu"]), "cells": cells}


# ── 찬스 카드 ────────────────────────────────────────────────
func _draw_card(p: Dictionary) -> void:
	# 시험용: BOARD_TEST_CARD=<카드 id> 면 찬스 카드가 늘 그 카드
	if rig_card == "" and OS.get_environment("BOARD_TEST_CARD") != "":
		rig_card = OS.get_environment("BOARD_TEST_CARD")
	var c: Dictionary = Rules.card(rig_card) if rig_card != "" else Rules.random_card(_rng, survival())
	rig_card = ""
	await _card_popup(c)
	await _apply_card(p, String(c["id"]))


## 찬스 카드 그림 경로 (보드마다 다른 그림을 쓰려면 덮어쓰기)
func _card_art_path(id: String) -> String:
	return "res://textures/ui/cards/art/%s.png" % id


func _card_icon(id: String) -> Texture2D:
	match id:
		"warp":
			return BoardWorld.ICONS["portal"]
		"lucky_spaces":
			return BoardWorld.ICONS["coin_plus"]
		"trap_spaces":
			return BoardWorld.ICONS["coin_minus"]
		"roll_again":
			return DICE_ATLAS
		"heal":
			return HEART_TEX
		"shield":
			return SHIELD_TEX
		"bait":
			return BoardWorld.ICONS["boss"]
		"harpoon":
			return BoardWorld.ICONS["harpoon"]
		"trap":
			return BoardWorld.ICONS["trap"]
		"vampire":
			return BoardWorld.ICONS["jelly"]
	return COIN_TEX


## 카드가 날아와 뒤집히면 앞면에 내용
const CHANCE_BACK := preload("res://textures/ui/cards/chance_back.png")
const CHANCE_FRONT := preload("res://textures/ui/cards/chance_front.png")
const CCARD_SIZE := Vector2(440, 640)
const CCARD_COUNT := 7


func _chance_back_card() -> TextureRect:
	var b := TextureRect.new()
	b.texture = CHANCE_BACK
	b.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	b.stretch_mode = TextureRect.STRETCH_SCALE
	b.size = CCARD_SIZE
	b.pivot_offset = CCARD_SIZE * 0.5
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


## 찬스 카드 뽑기 (크라켄 행동 카드처럼): 뒷면 카드들이 둥글게 돌다 느려져 멈춤 → 뽑힌 카드가 앞으로 와 천천히 뒤집힘
## 카드는 실물처럼: 남색 리넨 천 뒷면에 금박 나침반, 앞면은 바랜 양피지에 금박 테두리 · 잉크로 찍은 그림
func _card_popup(c: Dictionary) -> void:
	var v := get_viewport().get_visible_rect().size
	var size := CCARD_SIZE
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_popup_root.add_child(holder)
	var dim := ColorRect.new()
	dim.color = Color(0, 0.02, 0.03, 0.0)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(dim)
	var deck := Control.new()
	deck.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deck.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(deck)
	var center := v * 0.5
	var k_n := CCARD_COUNT
	var chosen := _fx_rng.randi() % k_n
	var cards: Array[TextureRect] = []
	for k in k_n:
		var b := _chance_back_card()
		deck.add_child(b)
		cards.append(b)
	var rx := minf(v.x * 0.3, 520.0)
	var ry := 70.0
	var base_scale := 0.6
	var place := func(spin: float, spread: float) -> void:
		var order := []
		for k in k_n:
			var th := spin + TAU * k / k_n
			var depth := cos(th)
			var cd: TextureRect = cards[k]
			var sc := base_scale * (0.72 + 0.28 * (depth + 1.0) * 0.5)
			cd.scale = Vector2(sc, sc)
			cd.position = center + Vector2(sin(th) * rx * spread, cos(th) * ry * spread - 30.0) - size * 0.5
			cd.rotation = sin(th) * 0.12 * spread
			cd.modulate = Color(1, 1, 1).darkened(0.45 * (1.0 - (depth + 1.0) * 0.5))
			order.append([depth, cd])
		order.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
		for o in order:
			deck.move_child(o[1], -1)
	# 1) 펼쳐짐
	Audio.play("card_draw")
	var t0 := create_tween()
	t0.tween_property(dim, "color:a", 0.5, 0.3)
	t0.parallel().tween_method(func(f: float) -> void: place.call(-f * 1.2, f), 0.0, 1.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await t0.finished
	# 2) 돌다가 느려져 멈춤 (카드가 스칠 때마다 스윽)
	var start := -1.2
	var target := TAU * 4.0 - TAU * chosen / k_n
	while target - start < TAU * 3.0:
		target += TAU
	var last_slot := [int(floor(start / (TAU / k_n)))]
	var spin_t := create_tween()
	spin_t.tween_method(func(sp: float) -> void:
		place.call(sp, 1.0)
		var slot := int(floor(sp / (TAU / k_n)))
		if slot != last_slot[0]:
			last_slot[0] = slot
			Audio.play("card_pass", 40), start, target, 1.5).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	await spin_t.finished
	await get_tree().create_timer(0.45, false).timeout   # 멈춘 카드를 잠깐 보여 줌
	# 3) 뽑힌 카드만 앞으로
	var pick: TextureRect = cards[chosen]
	var gather := create_tween().set_parallel(true)
	for k in k_n:
		if k == chosen:
			continue
		var cd: TextureRect = cards[k]
		gather.tween_property(cd, "modulate:a", 0.0, 0.5)
		gather.tween_property(cd, "scale", cd.scale * 0.8, 0.5)
	gather.tween_property(pick, "position", center - size * 0.5, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	gather.tween_property(pick, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	gather.tween_property(pick, "rotation", 0.0, 0.5)
	gather.tween_property(pick, "modulate", Color.WHITE, 0.22)
	await gather.finished
	# 앞면: 양피지 + 제목 · 그림 · 설명
	var front := TextureRect.new()
	front.texture = CHANCE_FRONT
	front.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	front.stretch_mode = TextureRect.STRETCH_SCALE
	front.size = size
	front.pivot_offset = size * 0.5
	front.position = center - size * 0.5
	front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	front.scale = Vector2(0.05, 1.0)
	front.visible = false
	holder.add_child(front)
	var ink := Color(0.13, 0.07, 0.03)
	var id := String(c["id"])
	var W := size.x
	# 머리글 · 제목: 짙은 먹색 + 양피지색 테두리 → 얼룩진 종이 위에서도 또렷
	var head := _card_label(tr("CHANCE CARD"), 18, Color(0.5, 0.32, 0.08), PirateFonts.title_for(tr("CHANCE CARD")), 0)
	head.position = Vector2(30, 40)
	head.size = Vector2(W - 60, 26)
	front.add_child(head)
	var t1 := _card_label(String(c["title"]), 40, ink, PirateFonts.title_for(tr(String(c["title"]))), 6)
	t1.position = Vector2(30, 62)
	t1.size = Vector2(W - 60, 54)
	front.add_child(t1)
	# 그림: 카드마다 바닷속 장면을 사진처럼 찍은 삽화 (금테 액자 + 안쪽 그림자)
	var art_w := W - 72
	var art_h := roundf(art_w * 2.0 / 3.0)
	var frame := Panel.new()
	frame.position = Vector2(36, 124)
	frame.size = Vector2(art_w, art_h)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fsb := StyleBoxFlat.new()
	fsb.bg_color = Color(0.1, 0.08, 0.05)
	fsb.border_color = Color(0.62, 0.45, 0.16)
	fsb.set_border_width_all(4)
	fsb.set_corner_radius_all(6)
	fsb.shadow_color = Color(0.2, 0.12, 0.04, 0.45)
	fsb.shadow_size = 5
	fsb.shadow_offset = Vector2(0, 2)
	frame.add_theme_stylebox_override("panel", fsb)
	front.add_child(frame)
	var art_path := _card_art_path(id)
	if ResourceLoader.exists(art_path):
		var art := TextureRect.new()
		art.texture = load(art_path)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.position = Vector2(4, 4)
		art.size = frame.size - Vector2(8, 8)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(art)
	else:
		var cc := CenterContainer.new()
		cc.size = frame.size
		cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cc.add_child(_icon(_card_icon(id), int(art_h * 0.8)))
		frame.add_child(cc)
	# 그림 안쪽 가는 금선 (인쇄된 카드 액자처럼)
	var inner := Panel.new()
	inner.position = Vector2(8, 8)
	inner.size = frame.size - Vector2(16, 16)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var isb := StyleBoxFlat.new()
	isb.draw_center = false
	isb.border_color = Color(0.95, 0.8, 0.45, 0.55)
	isb.set_border_width_all(1)
	isb.set_corner_radius_all(3)
	inner.add_theme_stylebox_override("panel", isb)
	frame.add_child(inner)
	# 설명: 밝은 종이 띠 위에 큰 먹 글씨
	var box := Panel.new()
	box.position = Vector2(34, 124 + art_h + 16)
	box.size = Vector2(W - 68, size.y - (124 + art_h + 16) - 46)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(1.0, 0.97, 0.88, 0.62)
	bsb.border_color = Color(0.55, 0.38, 0.14, 0.55)
	bsb.set_border_width_all(1)
	bsb.set_corner_radius_all(8)
	box.add_theme_stylebox_override("panel", bsb)
	front.add_child(box)
	var t2 := _card_label(_keep_words(tr(String(c["text"]))), 25, ink, PirateFonts.body(), 0)
	t2.autowrap_mode = TextServer.AUTOWRAP_WORD
	t2.add_theme_constant_override("line_spacing", 4)
	t2.position = Vector2(12, 6)
	t2.size = box.size - Vector2(24, 12)
	box.add_child(t2)
	# 4) 잠깐 뜸 들였다 천천히 뒤집힘
	await get_tree().create_timer(0.5, false).timeout
	Audio.play("card_flip")
	var flip := create_tween()
	flip.tween_property(pick, "scale:x", 0.05, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	flip.tween_callback(func() -> void:
		pick.visible = false
		front.visible = true)
	flip.tween_property(front, "scale:x", 1.0, 0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await flip.finished
	shot_hint = "42_card_" + id
	await get_tree().create_timer(1.8, false).timeout
	var t3 := create_tween()
	t3.tween_property(holder, "modulate:a", 0.0, 0.3)
	await t3.finished
	holder.queue_free()

## 찬스 카드 글씨: 자동 금박 꾸밈은 끄고, 먹색 + (원하면) 양피지색 테두리
func _card_label(text: String, fs: int, col: Color, font: Font, outline: int) -> Label:
	var l := Label.new()
	l.set_meta("pirate_done", true)
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	l.add_theme_constant_override("outline_size", outline)
	l.add_theme_color_override("font_outline_color", Color(0.98, 0.93, 0.8))
	return l


## 이 덫에 p 가 걸리는지: 놓은 사람 본인과 (2:2 면) 같은 팀은 안 걸림
func _trap_hits(t: int, p: Dictionary) -> bool:
	var owner_slot := int(_traps[t])
	if owner_slot == int(p["slot"]):
		return false
	if String(p["team"]) != "":
		for q in _pawns:
			if int(q["slot"]) == owner_slot and q["team"] == p["team"]:
				return false
	return true


func _others(p: Dictionary) -> Array:
	var out := []
	for q in _pawns:
		if q != p and bool(q.get("alive", true)) and (String(p["team"]) == "" or q["team"] != p["team"]):
			out.append(q)
	return out


func _apply_card(p: Dictionary, id: String) -> void:
	match id:
		"coins5", "coins10":
			var amt := 5 if id == "coins5" else 10
			await _closeup(p, 0.45)
			await _coin_fx(p, amt)
			_add_coins(p, amt)
			await get_tree().create_timer(0.6, false).timeout
			await _end_cine()
		"roll_again":
			await _play_turn(p)
			if not _game_over:
				await _tile_effect(p)
		"lucky_spaces":
			await _spawn_coin_spaces(p, "coin_plus")
		"trap_spaces":
			await _spawn_coin_spaces(p, "coin_minus")
		"pickpocket":
			var cands := _others(p)
			if cands.is_empty():
				return
			var target: Dictionary = await _pick_player(p, cands, tr("Who do you take %d coins from?") % Rules.STEAL_COINS, "coins")
			var amount := mini(Rules.STEAL_COINS, int(target["coins"]))
			var pile := ItemModels.make("coin")
			pile.scale = Vector3.ONE * 0.5
			await _hook_snatch(p, target, pile)
			_add_coins(target, -amount)
			await get_tree().create_timer(0.3, false).timeout
			_add_coins(p, amount)
			await get_tree().create_timer(0.8, false).timeout
			await _end_cine()
		"warp":
			var t: int = await _pick_tile(p)
			if t >= 0 and t != int(p["tile"]):
				await _warp_to(p, t)
				await get_tree().create_timer(0.35, false).timeout
				if not _game_over and bool(p.get("alive", true)):
					await _tile_effect(p)      # 옮겨 간 칸의 효과도 그대로 일어남
		"heal":
			await _closeup(p, 0.45)
			_heart_fx(p, 1)
			await _heal(p, 1)
			await get_tree().create_timer(0.5, false).timeout
			await _end_cine()
		"shield":
			await _closeup(p, 0.45)
			p["shield"] = int(p.get("shield", 0)) + 1
			_refresh_chip(p)
			Audio.play("toggle_on")
			_float_text(p, "+1", Color("bfe9ff"), SHIELD_TEX)
			await _shield_fx(p)
			await _end_cine()
		"bait":
			var cands := _others(p)
			if cands.is_empty():
				return
			var target: Dictionary = await _pick_player(p, cands, tr("Who do you throw the bait at?"), "hearts")
			await _bait(target)
		"harpoon":
			await _harpoon(p, true)
		"trap":
			await _set_trap(p)
		"vampire":
			await _vampire(p)


## 미끼: 그 사람 칸을 크라켄이 노림 (게임이 덮어씀)
func _bait(_target: Dictionary) -> void:
	pass


## 찬스 카드: 보드 곳곳에 +5 / -5 동전 칸이 생김
var _spines := {}             ## 독가시 칸 → {"until": 이 라운드 끝에 풀림, "prev": 원래 칸 변화}
var _coin_mods := {}   ## 칸 → {"until": 라운드, "prev": 덮어쓰기 전 _tile_mods 값} (행운 · 함정 칸, 시간이 지나면 원래대로)


## 행운(+5) · 함정(-5) 칸이 판의 약 30% 에 한꺼번에 생김 — 원래 다른 칸이었어도 덮어씀.
## 컷씬: 판을 몇 구역으로 나눠 구역마다 카메라가 다가가서 칸들이 차례로 바뀌는 걸 보여 주고, 마지막에 전체
func _spawn_coin_spaces(p: Dictionary, kind: String) -> void:
	var pool := []
	for i in world.spaces.size():
		if not world.in_play(i) or i == world.start_index:
			continue
		var kd := String(world.spaces[i]["kind"])
		if kd in ["start", "junction", "portal", "goal"] or kd.begins_with("gate_"):      # 관문 · 도착점은 그대로
			continue
		if String(_tile_mods.get(i, "")) == "urchin" or _traps.has(i):
			continue
		pool.append(i)
	_shuffle(pool)
	var chosen: Array = pool.slice(0, int(round(pool.size() * Rules.COIN_SPACES_FRACTION)))
	# 구역 나누기: 판 가운데에서 본 방향으로 5 갈래
	var center := Vector3.ZERO
	for i in chosen:
		center += world.spaces[i]["pos"]
	center /= maxf(1.0, chosen.size())
	var groups := {}
	for i in chosen:
		var d: Vector3 = (world.spaces[i]["pos"] as Vector3) - center
		var sector := int(floor((atan2(d.z, d.x) + PI) / TAU * 5.0)) % 5
		if not groups.has(sector):
			groups[sector] = []
		groups[sector].append(i)
	_follow = null
	_legend_add(kind)
	shot_hint = "44_" + kind + "_start"
	for sector in range(5):
		if not groups.has(sector):
			continue
		var g: Array = groups[sector]
		g.sort()
		var c := Vector3.ZERO
		for i in g:
			c += world.spaces[i]["pos"]
		c /= g.size()
		var spread := 0.0
		for i in g:
			spread = maxf(spread, ((world.spaces[i]["pos"] as Vector3) - c).length())
		_move_camera(c + Vector3(0, 0.5, 0), clampf(1.4 + spread / 12.0, 1.7, 3.2), 0.75)   # 위에서 넓게 내려다봐 동전 칸이 여러 개 보이게
		await get_tree().create_timer(0.8, false).timeout
		for i in g:
			_set_coin_mod(i, kind)
			world.bubbles_at((world.spaces[i]["pos"] as Vector3) + Vector3(0, 0.3, 0), 8, 0.5, true)
			Audio.play("coins" if kind == "coin_plus" else "toast", 60)
			await get_tree().create_timer(0.07, false).timeout
		shot_hint = "44_" + kind
		await get_tree().create_timer(0.55, false).timeout
	# 마지막: 판 전체
	_move_camera(world.overview, world.overview_zoom, 1.0)
	await get_tree().create_timer(1.6, false).timeout
	focus_on(p, 0.8)
	await get_tree().create_timer(0.8, false).timeout
	if _cam_follow_ok(p):
		_follow = p["node"]


func _set_coin_mod(i: int, kind: String) -> void:
	var prev := String(_tile_mods.get(i, ""))
	if _coin_mods.has(i):
		prev = String(_coin_mods[i]["prev"])     # 이미 동전 칸이면 처음 원래 모습을 기억
	_coin_mods[i] = {"until": _round + Rules.COIN_SPACES_ROUNDS, "prev": prev}
	_tile_mods[i] = kind
	world.set_tile_look(i, kind)


## 기한이 끝난 행운 · 함정 칸을 원래대로. 생길 때처럼 컷씬: 구역마다 카메라가 다가가 칸들이 하나씩 원래 모습으로 돌아감
func _expire_coin_mods(r: int) -> void:
	var done := []
	for t in _coin_mods:
		if int(_coin_mods[t]["until"]) <= r:
			done.append(t)
	if done.is_empty():
		return
	# 실제로 모습이 바뀌는 칸만 보여 줌 (그 사이 다른 효과가 덮인 칸은 조용히 정리)
	var shown := []
	for t in done:
		var now := String(_tile_mods.get(t, ""))
		if now != "coin_plus" and now != "coin_minus":
			if _spines.has(t):
				_spines[t]["prev"] = String(_coin_mods[t]["prev"])
			_coin_mods.erase(t)
		else:
			shown.append(t)
	if shown.is_empty():
		return
	var center := Vector3.ZERO
	for i in shown:
		center += world.spaces[i]["pos"]
	center /= maxf(1.0, shown.size())
	var groups := {}
	for i in shown:
		var d: Vector3 = (world.spaces[i]["pos"] as Vector3) - center
		var sector := int(floor((atan2(d.z, d.x) + PI) / TAU * 5.0)) % 5
		if not groups.has(sector):
			groups[sector] = []
		groups[sector].append(i)
	_follow = null
	shot_hint = "45_coin_fade_start"
	for sector in range(5):
		if not groups.has(sector):
			continue
		var g: Array = groups[sector]
		g.sort()
		var c := Vector3.ZERO
		for i in g:
			c += world.spaces[i]["pos"]
		c /= g.size()
		var spread := 0.0
		for i in g:
			spread = maxf(spread, ((world.spaces[i]["pos"] as Vector3) - c).length())
		_move_camera(c + Vector3(0, 0.5, 0), clampf(1.4 + spread / 12.0, 1.7, 3.2), 0.65)
		await get_tree().create_timer(0.7, false).timeout
		for t in g:
			var prev := String(_coin_mods[t]["prev"])
			_coin_mods.erase(t)
			if prev == "":
				_tile_mods.erase(t)
				world.set_tile_look(t, String(world.spaces[t]["kind"]))
			else:
				_tile_mods[t] = prev
				world.set_tile_look(t, prev)
			# 동전이 모래처럼 흩어지는 느낌: 낮게 퍼지는 거품
			world.bubbles_at((world.spaces[t]["pos"] as Vector3) + Vector3(0, 0.2, 0), 6, 0.4, true)
			Audio.play("tick", 60)
			await get_tree().create_timer(0.07, false).timeout
		shot_hint = "45_coin_fade"
		await get_tree().create_timer(0.45, false).timeout
	_move_camera(world.overview, world.overview_zoom, 0.9)
	await get_tree().create_timer(1.2, false).timeout


# ── 상점 ─────────────────────────────────────────────────────
## 들를 때마다 가끔 트로피가 진열됨 (다른 상품은 나중에)
## 나무 가게가 문을 여는 화면: 차양이 내려오고 간판이 흔들리고 덧문이 양쪽으로 열려요
func _open_shop(p: Dictionary) -> void:
	# 상인의 진열장: 먹색 판 + 놋쇠 액자, 위에 명조 "상 점", 가운데 진열 카드 4 장, 아래 설명 줄 · 가방 · 닫기
	var dim := _modal_dim()
	dim.color = Color(0, 0.02, 0.025, 0.0)
	create_tween().tween_property(dim, "color:a", 0.7, 0.25)
	var stall := Control.new()
	stall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stall.size = Vector2(1240, 860)
	dim.add_child(stall)
	var vp := get_viewport().get_visible_rect().size
	var sc := minf(vp.x / 1320.0, vp.y / 920.0)
	stall.scale = Vector2.ONE * sc
	stall.position = (vp - stall.size * sc) * 0.5
	stall.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO, stall.size)
		# 판: 위는 짙은 바다빛, 아래로 갈수록 먹색
		var top := Color(0.05, 0.11, 0.12, 0.97)
		var bot := Color(0.015, 0.035, 0.04, 0.98)
		stall.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, 0), r.end, Vector2(0, r.end.y)]), PackedColorArray([top, top, bot, bot]))
		# 등불빛 (위 가운데가 따뜻하게)
		HudStyle.glow(stall, Vector2(r.size.x * 0.5, 40), 560.0, Color(0.95, 0.65, 0.3, 0.16))
		stall.draw_rect(r, Color(HudStyle.BRASS, 0.85), false, 2.0)
		stall.draw_rect(r.grow(-10), Color(HudStyle.BRASS, 0.3), false, 1.0)
		for c in [[Vector2(-5, -5), 1.0, 1.0], [Vector2(r.end.x + 5, -5), -1.0, 1.0], [Vector2(-5, r.end.y + 5), 1.0, -1.0], [r.end + Vector2(5, 5), -1.0, -1.0]]:
			var o: Vector2 = c[0]
			stall.draw_line(o, o + Vector2(c[1] * 26.0, 0), HudStyle.BRASS_HI, 2.0)
			stall.draw_line(o, o + Vector2(0, c[2] * 26.0), HudStyle.BRASS_HI, 2.0)
		# 제목 아래 선 · 진열대 선반 선
		stall.draw_line(Vector2(380, 132), Vector2(600, 132), Color(HudStyle.BRASS, 0.7), 1.0)
		stall.draw_line(Vector2(640, 132), Vector2(860, 132), Color(HudStyle.BRASS, 0.7), 1.0)
		var m := Vector2(620, 132)
		stall.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -5), m + Vector2(5, 0), m + Vector2(0, 5), m + Vector2(-5, 0)]), HudStyle.BRASS_HI)
		stall.draw_rect(Rect2(60, 642, 1120, 3), Color(HudStyle.BRASS, 0.35), true)
		stall.draw_rect(Rect2(60, 645, 1120, 10), Color(0, 0, 0, 0.35), true))
	var title := HudStyle.label(tr("SHOP"), 52, HudStyle.BONE_HI, HudStyle.SERIF)
	var tf := FontVariation.new()
	tf.base_font = HudStyle.SERIF
	tf.spacing_glyph = 16
	title.add_theme_font_override("font", tf)
	title.add_theme_constant_override("shadow_outline_size", 10)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(0, 40)
	title.size = Vector2(1240, 70)
	stall.add_child(title)
	var cap := HudStyle.label(tr("THE DROWNED MERCHANT"), 15, Color(HudStyle.BRASS_HI, 0.85), HudStyle.SERIF)
	var cf := FontVariation.new()
	cf.base_font = HudStyle.SERIF
	cf.spacing_glyph = 4
	cap.add_theme_font_override("font", cf)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.position = Vector2(0, 144)
	cap.size = Vector2(1240, 22)
	stall.add_child(cap)
	_shop_buy = null
	# 진열칸 4개: 들를 때마다 아이템 7가지 중 4가지가 무작위로 진열됨 (모두 같은 _rng → 온라인도 같은 진열)
	var pool := _item_pool()
	var stock: Array = pool.duplicate()
	_shuffle(stock)
	stock = stock.slice(0, 4)
	if survival():
		stock[3] = Rules.AUCTION_ITEMS[_rng.randi() % Rules.AUCTION_ITEMS.size()]
	if not force_shop_stock.is_empty():   # 점검 · 촬영용
		stock = force_shop_stock.duplicate()
		force_shop_stock = []
	stock.sort_custom(func(a: String, b: String) -> bool:
		return (pool.find(a) if a in pool else 99) < (pool.find(b) if b in pool else 99))      # 특별 상품은 맨 오른쪽
	# 아래 설명 줄 (마우스를 올린 물건의 자세한 설명)
	var msg_text := tr("Point at an item for details · use items with the E key before you roll")
	if shop_price_mult > 1:
		msg_text = tr("Prices are doubled at every shop — the kraken scared the merchants!")
	var msg := HudStyle.label(msg_text, 19, Color(HudStyle.BONE, 0.85), HudStyle.SERIF)
	msg.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.position = Vector2(90, 672)
	msg.size = Vector2(1060, 60)
	if shop_price_mult > 1:
		msg.add_theme_color_override("font_color", Color(0.95, 0.55, 0.5))
	stall.add_child(msg)
	var bag_ref := [null]
	var coins_ref := [null]
	_shop_buys = []
	var cards := []
	var refresh := func() -> void:
		var full := (p["items"] as Array).size() >= Rules.BAG_SIZE
		for bb in _shop_buys:
			var bt: Button = bb[0]
			bt.disabled = full or int(p["coins"]) < int(bb[2])
			HudStyle.key_text(bt, tr("BAG FULL") if full else tr("BUY"))
		if bag_ref[0]:
			(bag_ref[0] as Label).text = tr("Bag %d/%d") % [(p["items"] as Array).size(), Rules.BAG_SIZE]
		if coins_ref[0]:
			(coins_ref[0] as Label).text = str(int(p["coins"]))
	for k in stock.size():
		var gid: String = stock[k]
		var it: Dictionary = Rules.ITEMS[gid]
		var cost: int = _item_cost(gid)
		var special: bool = survival() and gid in Rules.AUCTION_ITEMS
		var card := Control.new()
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.position = Vector2(70 + k * 280, 196)
		card.size = Vector2(260, 440)
		card.set_meta("hover", false)
		stall.add_child(card)
		cards.append(card)
		card.draw.connect(func() -> void:
			var r := Rect2(Vector2.ZERO, card.size)
			var on: bool = card.get_meta("hover")
			if on:
				for i in 5:
					card.draw_rect(r.grow(3.0 + i * 4.0), Color(HudStyle.BRASS, 0.05), true)
			var tc := Color(0.07, 0.17, 0.19, 0.97)
			var bc := Color(0.02, 0.05, 0.06, 0.98)
			card.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, 0), r.end, Vector2(0, r.end.y)]), PackedColorArray([tc, tc, bc, bc]))
			var ctr := Vector2(r.size.x * 0.5, 108)
			HudStyle.glow(card, ctr, 118.0, Color(0.4, 0.68, 0.7, 0.34))
			var line := HudStyle.BRASS_HI if on else Color(HudStyle.BRASS, 0.7)
			card.draw_rect(r, line, false, 1.5 if on else 1.0)
			card.draw_rect(r.grow(-6), Color(line, 0.3), false, 1.0)
			card.draw_line(Vector2(30, 212), Vector2(r.size.x - 30, 212), Color(HudStyle.BRASS, 0.35), 1.0)
			var m := Vector2(r.size.x * 0.5, 212)
			card.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -4), m + Vector2(4, 0), m + Vector2(0, 4), m + Vector2(-4, 0)]), Color(HudStyle.BRASS, 0.85))
			if special:      # 특별 상품: 붉은 바탕빛 + 위쪽 이름표
				card.draw_rect(r.grow(-7), Color(0.55, 0.1, 0.12, 0.16), true)
				card.draw_rect(Rect2(r.size.x * 0.5 - 62, -13, 124, 27), Color(0.42, 0.08, 0.1), true)
				card.draw_rect(Rect2(r.size.x * 0.5 - 62, -13, 124, 27), HudStyle.BRASS_HI, false, 1.0))
		if special:
			var tag := HudStyle.label(tr("SPECIAL"), 15, HudStyle.BONE_HI, HudStyle.SERIF)
			tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			tag.position = Vector2(68, -13)
			tag.size = Vector2(124, 27)
			card.add_child(tag)
		var ic := HudStyle.tex(ITEM_TEX[gid], Vector2(176, 176))
		ic.position = Vector2(42, 22)
		card.add_child(ic)
		var nm := HudStyle.label(tr(String(it["title"])), 20, HudStyle.BONE_HI, HudStyle.SERIF)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.position = Vector2(8, 224)
		nm.size = Vector2(244, 30)
		nm.clip_text = true
		card.add_child(nm)
		var sl := HudStyle.label(tr(String(it.get("short", ""))), 15, Color(HudStyle.BONE, 0.78), HudStyle.SERIF)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sl.position = Vector2(14, 256)
		sl.size = Vector2(232, 44)
		card.add_child(sl)
		var wh := HudStyle.label(tr(String(it.get("when", "Before your roll"))), 13, Color(HudStyle.BRASS_HI, 0.8), HudStyle.SERIF)
		wh.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		wh.position = Vector2(8, 302)
		wh.size = Vector2(244, 20)
		card.add_child(wh)
		var price := HBoxContainer.new()
		price.mouse_filter = Control.MOUSE_FILTER_IGNORE
		price.alignment = BoxContainer.ALIGNMENT_CENTER
		price.add_theme_constant_override("separation", 8)
		price.position = Vector2(0, 330)
		price.size = Vector2(260, 34)
		card.add_child(price)
		price.add_child(HudStyle.tex(HudStyle.COIN, Vector2(26, 26)))
		var pl := HudStyle.label(str(cost), 26, Color(0.95, 0.5, 0.45) if shop_price_mult > 1 else HudStyle.GOLD_NUM, HudStyle.OLD)
		pl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		price.add_child(pl)
		if shop_price_mult > 1:
			var x2 := HudStyle.label("×%d" % shop_price_mult, 15, Color(0.95, 0.5, 0.45), HudStyle.SERIF)
			x2.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			price.add_child(x2)
		var buy := HudStyle.key_button(str(k + 1), tr("BUY"), true)
		buy.set_meta("sfx", "equip")
		card.add_child(buy)
		buy.position = Vector2(55, 378)
		# 글씨("사기" · "가방 가득")가 바뀌어 폭이 달라져도 늘 카드 한가운데
		var mid := func() -> void:
			buy.size = Vector2.ZERO
			buy.position.x = (260 - buy.size.x) * 0.5
		buy.minimum_size_changed.connect(mid)
		mid.call_deferred()
		_shop_buys.append([buy, gid, cost])
		if _shop_buy == null:
			_shop_buy = buy
		var long_txt := _keep_words(tr(String(it["text"])))
		var show_desc := func() -> void:
			card.set_meta("hover", true)
			card.queue_redraw()
			msg.text = long_txt
		var hide_desc := func() -> void:
			card.set_meta("hover", false)
			card.queue_redraw()
			msg.text = msg_text
		card.mouse_entered.connect(show_desc)
		card.mouse_exited.connect(hide_desc)
		buy.mouse_entered.connect(show_desc)
		buy.pressed.connect(func() -> void:
			if buy.disabled or not _shop_open:      # 닫은 뒤 창이 사라지는 동안 눌리면 산 사람만 사지고 친구들 화면과 어긋났음
				return
			_put_dec(p, gid)
			_add_coins(p, -cost)
			(p["items"] as Array).append(gid)
			_refresh_chip(p)
			_pop(p["chip"])
			Audio.play("equip")
			# 산 물건: 그림이 반짝 커졌다 돌아옴
			ic.pivot_offset = ic.size * 0.5
			var bt := create_tween()
			bt.tween_property(ic, "scale", Vector2.ONE * 1.15, 0.08)
			bt.tween_property(ic, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK)
			refresh.call())
	# 아래: 내 동전 · 가방 · 닫기
	var foot := HBoxContainer.new()
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 36)
	foot.position = Vector2(0, 760)
	foot.size = Vector2(1240, 56)
	stall.add_child(foot)
	var purse := HBoxContainer.new()
	purse.add_theme_constant_override("separation", 8)
	purse.add_child(HudStyle.tex(HudStyle.COIN, Vector2(28, 28)))
	var coins_l := HudStyle.label(str(int(p["coins"])), 26, HudStyle.GOLD_NUM, HudStyle.OLD)
	coins_l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	purse.add_child(coins_l)
	foot.add_child(purse)
	var bag_l := HudStyle.label("", 20, Color(HudStyle.BONE, 0.85), HudStyle.SERIF)
	foot.add_child(bag_l)
	bag_ref[0] = bag_l
	var close := HudStyle.key_button("ESC", tr("CLOSE"))
	close.set_meta("sfx", "back")
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(close)
	coins_ref[0] = coins_l
	refresh.call()
	_shop_panel = dim
	_shop_close = close
	_shop_open = true
	_shop_p = p
	close.pressed.connect(_close_shop)
	# 고르는 사람이 아니면 여는 순간부터 못 누르게. (예전엔 판이 떠오르는 0.6초 동안 구경하는 사람도 사거나 닫을 수 있어서
	# 그 PC 만 가방 · 동전이 달라지고, 거기서부터 온라인 판이 통째로 어긋났음)
	if _ctl(p) != "me":
		_block(dim, p)
	# 키보드: 1~4 사기, ESC 닫기 (내가 고를 때만)
	if _ctl(p) == "me" and not _is_auto(p):
		var keys := Control.new()
		keys.set_script(preload("res://scripts/ui/key_relay.gd"))
		stall.add_child(keys)
		keys.key_pressed.connect(func(code: int) -> void:
			if not _shop_open:
				return
			if code == KEY_ESCAPE:
				_close_shop()
			elif code >= KEY_1 and code <= KEY_4:
				var i := code - KEY_1
				if i < _shop_buys.size():
					var bb: Button = _shop_buys[i][0]
					if not bb.disabled:
						bb.pressed.emit())
	# 여는 연출: 판이 살짝 올라오며 나타나고, 카드가 하나씩 떠오름
	Audio.play("toast")
	stall.modulate.a = 0.0
	stall.position.y += 30.0 * sc
	for k in cards.size():
		(cards[k] as Control).modulate.a = 0.0
		(cards[k] as Control).position.y += 24.0
	var t := create_tween()
	t.tween_property(stall, "modulate:a", 1.0, 0.25)
	t.parallel().tween_property(stall, "position:y", stall.position.y - 30.0 * sc, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for k in cards.size():
		var cd: Control = cards[k]
		t.parallel().tween_property(cd, "modulate:a", 1.0, 0.25).set_delay(0.15 + k * 0.07)
		t.parallel().tween_property(cd, "position:y", cd.position.y - 24.0, 0.3).set_delay(0.15 + k * 0.07).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_callback(func() -> void: Audio.play("tab"))
	await t.finished
	shot_hint = "45_shop"
	if _is_remote(p):
		# 다른 PC 사람의 쇼핑을 그대로 따라 보여줌
		while _shop_open:
			var d = await _get_dec(p, "close", false)
			if String(d) == "close":
				_close_shop()
			else:
				for bb in _shop_buys:
					if bb[1] == String(d) and not (bb[0] as Button).disabled:
						(bb[0] as Button).pressed.emit()
						break
		return
	if _is_auto(p):
		await get_tree().create_timer(1.4, false).timeout
		var keep := _use_aux(p)
		var wants := _cpu_shop_wants(p)
		_rng = keep
		for want in wants:
			for bb in _shop_buys:
				if bb[1] == want:
					var b0: Button = bb[0]
					if not b0.disabled:
						b0.pressed.emit()
						await get_tree().create_timer(0.8, false).timeout
					break
		_close_shop()
	_idle_begin()
	while _shop_open:
		if _idle_up():
			_close_shop()
		await get_tree().process_frame
	_idle_end()


var _shop_p: Dictionary = {}


func _close_shop() -> void:
	if not _shop_open:
		return
	if not _shop_p.is_empty() and not _is_remote(_shop_p):
		_put_dec(_shop_p, "close")
	_shop_open = false
	for bb in _shop_buys:
		if is_instance_valid(bb[0]):
			(bb[0] as Button).disabled = true
	if is_instance_valid(_shop_panel):
		var panel := _shop_panel
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var t := create_tween()
		t.tween_property(panel, "modulate:a", 0.0, 0.25)
		t.tween_callback(panel.queue_free)


func _tex_rect(tex: Texture2D, pos: Vector2, size_: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.position = pos
	r.size = size_
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## 나무 판자 버튼
func _wood_button(text: String, size_: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.size = size_
	b.custom_minimum_size = size_
	b.pivot_offset = size_ * 0.5
	b.add_theme_font_size_override("font_size", 24)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, Color(1.0, 0.95, 0.85))
	b.add_theme_color_override("font_disabled_color", Color(0.85, 0.78, 0.7, 0.6))
	b.add_theme_color_override("font_outline_color", Color(0.25, 0.12, 0.05))
	b.add_theme_constant_override("outline_size", 6)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var st := StyleBoxTexture.new()
		st.texture = SHOP_TEX["button"]
		st.texture_margin_left = 30
		st.texture_margin_right = 30
		st.texture_margin_top = 24
		st.texture_margin_bottom = 24
		match state:
			"hover":
				st.modulate_color = Color(1.15, 1.12, 1.05)
			"pressed":
				st.modulate_color = Color(0.85, 0.82, 0.78)
			"disabled":
				st.modulate_color = Color(0.55, 0.5, 0.48)
		b.add_theme_stylebox_override(state, st)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.mouse_entered.connect(func() -> void: b.create_tween().tween_property(b, "scale", Vector2.ONE * 1.06, 0.1))
	b.mouse_exited.connect(func() -> void: b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.1))
	return b


# ── 창 · 고르기 ──────────────────────────────────────────────
func _modal_dim() -> ColorRect:
	var dim := ColorRect.new()
	dim.color = Color(0, 0.04, 0.04, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_popup_root.add_child(dim)
	return dim


func _modal_panel(dim: Control, border: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	var st := _glass(Color(0.03, 0.17, 0.16, 0.96), border, 3, 26)
	st.set_content_margin_all(30)
	panel.add_theme_stylebox_override("panel", st)
	dim.add_child(panel)
	return panel


func _show_modal(panel: Control) -> void:
	await get_tree().process_frame
	panel.position = (get_viewport().get_visible_rect().size - panel.size) * 0.5
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2.ONE * 0.6
	create_tween().tween_property(panel, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _icon(tex: Texture2D, px: int) -> TextureRect:
	var ic := TextureRect.new()
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ic.texture = tex
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(px, px)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return ic


func _dot(c: Color, px: int) -> Panel:
	var dot := Panel.new()
	dot.custom_minimum_size = Vector2(px, px)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ds := StyleBoxFlat.new()
	ds.bg_color = c
	ds.set_corner_radius_all(px / 2)
	dot.add_theme_stylebox_override("panel", ds)
	return dot


## 물어보는 창 → 고른 버튼 번호. 자동이면 auto_choice 를 잠깐 뒤에 고름. locked 번호는 못 누름 (튜토리얼)
func _ask(p: Dictionary, title: String, body: String, options: Array, auto_choice: int, icon: Texture2D = null, locked: Array = []) -> int:
	var dlg := _rule_dialog(title, body, icon)
	_dialog_panel = dlg
	var row := dlg.add_row()
	_dialog_buttons = []
	_dialog_choice = -1
	for k in options.size():
		var btn := dlg.add_button(row, String(options[k]), k == 0)
		btn.disabled = k in locked
		var idx := k
		btn.pressed.connect(func() -> void: _dialog_choice = idx)
		_dialog_buttons.append(btn)
	_dialog_open = true
	if _ctl(p) != "me":
		_block(dlg, p)
	if _is_remote(p):
		_dialog_choice = int(await _get_dec(p, maxi(auto_choice, 0), false))
		await get_tree().create_timer(0.4, false).timeout
	elif _is_auto(p):
		await get_tree().create_timer(1.5, false).timeout
		_dialog_choice = auto_choice
	_idle_begin()
	while _dialog_choice < 0:
		if _idle_up():
			_dialog_choice = maxi(auto_choice, 0)
		await get_tree().process_frame
	_idle_end()
	if not _is_remote(p):
		_put_dec(p, _dialog_choice)
	_dialog_open = false
	_dialog_buttons = []
	dlg.close()
	return _dialog_choice


## 다른 사람(다른 PC · CPU)이 고르는 창: 보이기만 하고 누를 수 없게 + 아래에 "○○ 고르는 중…"
##   버튼에 마우스를 올려도 커지거나 밝아지지 않음
func _block(panel: Control, who: Dictionary = {}) -> void:
	if not is_instance_valid(panel) or panel.has_meta("blocked"):
		return
	panel.set_meta("blocked", true)
	var blk := Control.new()
	blk.mouse_filter = Control.MOUSE_FILTER_STOP
	blk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_child(blk)
	for b in panel.find_children("*", "BaseButton", true, false):
		(b as BaseButton).mouse_filter = Control.MOUSE_FILTER_IGNORE
		(b as BaseButton).mouse_default_cursor_shape = Control.CURSOR_ARROW
	if who.is_empty():
		return
	if panel is RuleDialog:
		var wn := String(who["name"]) if bool(who.get("custom_name", false)) else tr(String(who["name"]))
		_dots((panel as RuleDialog).add_note(tr("%s IS CHOOSING") % wn))
		return
	var box: Node = panel.get_child(0) if panel.get_child_count() > 0 else null
	if not (box is VBoxContainer):
		return
	var who_name := String(who["name"]) if bool(who.get("custom_name", false)) else tr(String(who["name"]))
	var l := HudStyle.label(tr("%s IS CHOOSING") % who_name, 18, Color(HudStyle.BRASS_HI, 0.9), HudStyle.SERIF)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)
	_dots(l)


## 글 끝에 … 이 천천히 늘었다 줄었다 (기다리는 중 표시)
func _dots(l: Label) -> void:
	var base := l.text
	var n := [0]
	var tm := Timer.new()
	tm.wait_time = 0.4
	tm.autostart = true
	l.add_child(tm)
	tm.timeout.connect(func() -> void:
		n[0] = (n[0] + 1) % 4
		l.text = base + ".".repeat(n[0]))


## 열린 창의 버튼 누르기 (튜토리얼 자동 점검용)
func _press_dialog(i: int) -> void:
	if i < _dialog_buttons.size():
		(_dialog_buttons[i] as Button).pressed.emit()


func _dialog_button(i: int) -> Control:
	return _dialog_buttons[i] if i < _dialog_buttons.size() else null


## 사람 고르기 (동전 뺏기 · 트로피 뺏기)
func _pick_player(p: Dictionary, cands: Array, prompt: String, by: String) -> Dictionary:
	var dlg := _rule_dialog(tr("CHOOSE A PLAYER"), prompt)
	var row := dlg.add_row(12)
	_dialog_buttons = []
	_dialog_choice = -1
	for k in cands.size():
		var q: Dictionary = cands[k]
		var nm := String(q["name"]) if bool(q.get("custom_name", false)) else tr(String(q["name"]))
		var btn := dlg.add_button(row, nm, false)
		# 이름 앞에 말 색 점, 뒤에 하트 · 동전 같은 상태
		var h := btn.get_child(0) as HBoxContainer
		var dot := _dot(q["color"], 16)
		h.add_child(dot)
		h.move_child(dot, 1)
		for key in _stat_keys():
			h.add_child(HudStyle.tex(_stat_tex(key), Vector2(22, 22)))
			var m := HudStyle.label(str(q[key]), 17, HudStyle.GOLD_NUM, HudStyle.SERIF)
			m.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(m)
		var idx := k
		btn.pressed.connect(func() -> void: _dialog_choice = idx)
		_dialog_buttons.append(btn)
	_dialog_open = true
	shot_hint = "46_pick_player"
	if _ctl(p) != "me":
		_block(dlg, p)
	if _is_remote(p):
		# (고르는 사람 PC 에서는 안 쓰는 난수이므로 _aux 로: 그냥 부르면 구경하는 PC 만 _rng 가 앞서가 다음 주사위가 달라짐)
		_dialog_choice = int(await _get_dec(p, _cpu_target_aux(p, cands, by), false))
		await get_tree().create_timer(0.4, false).timeout
	elif _is_auto(p):
		await get_tree().create_timer(1.5, false).timeout
		_dialog_choice = _cpu_target_aux(p, cands, by)
	_idle_begin()
	while _dialog_choice < 0:
		if _idle_up():
			_dialog_choice = _cpu_target_aux(p, cands, by)
		await get_tree().process_frame
	_idle_end()
	if not _is_remote(p):
		_put_dec(p, _dialog_choice)
	_dialog_open = false
	_dialog_buttons = []
	dlg.close()
	return cands[_dialog_choice]


## CPU 가 상대를 고를 때: 기본은 by 값이 가장 큰 사람 (보드마다 덮어쓰기)
func _cpu_target(_p: Dictionary, cands: Array, by: String) -> int:
	var best := 0
	for k in cands.size():
		if int(cands[k].get(by, 0)) > int(cands[best].get(by, 0)):
			best = k
	return best


## 자리를 비운 사람 대신 고르기: 모두의 _rng 순서를 건드리지 않게
func _cpu_target_aux(p: Dictionary, cands: Array, by: String) -> int:
	var keep := _use_aux(p)
	var k := _cpu_target(p, cands, by)
	_rng = keep
	return k


## CPU 난이도 (0 쉬움 · 1 보통 · 2 어려움). 사람이면 1
func _cpu_level(p: Dictionary) -> int:
	var slot := int(p.get("slot", -1))
	if slot < 0 or slot >= GameState.players.size():
		return 1
	return clampi(int(GameState.players[slot].get("level", 1)), 0, 2)


## 원하는 칸 고르기 (순간이동 카드): 보드 전체를 보여주고 칸을 클릭
var _pick_block: Array = []   ## 고를 수 없는 칸 (이미 덫을 숨긴 칸 등)
var _pick_quick := false      ## 연달아 고를 때: 카메라 이동 · 기다림 생략


func _pick_tile(p: Dictionary, text: String = "", auto_tile: int = -1, shot: String = "47_pick_tile", secret: bool = false, others_text: String = "") -> int:
	_follow = null
	if not _pick_quick:
		_move_camera(world.overview, world.overview_zoom * 1.06, 1.0)
		await get_tree().create_timer(1.0, false).timeout
	# secret: 남이 고르는 칸은 보여 주지 않음 (곰덫)
	var hide := secret and _ctl(p) != "me"
	# 안내는 설명창 모양으로 (화면 아래 · 보드 클릭은 막지 않음)
	var prompt := RuleCard.new()
	if _ctl(p) != "me":
		# 남(다른 사람 · CPU)이 고르는 중: "○○ 님이 칸을 고르는 중…" (곰덫이면 "곰덫을 설치하는 중…")
		var who := String(p["name"]) if bool(p.get("custom_name", false)) else tr(String(p["name"]))
		prompt.setup(tr("CHOOSE A SPACE"), (others_text if others_text != "" else tr("%s IS CHOOSING A SPACE")) % who, true)
	else:
		prompt.setup(tr("CHOOSE A SPACE"), text if text != "" else tr("Click the space you want to warp to!"), true)
	_popup_root.add_child(prompt)
	if _ctl(p) != "me":
		_dots(prompt.find_child("Text", true, false) as Label)
	if not _pick_marker:
		var tm := TorusMesh.new()
		tm.inner_radius = 1.2
		tm.outer_radius = 1.45
		var mm := StandardMaterial3D.new()
		mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mm.albedo_color = AQUA
		_pick_marker = MeshInstance3D.new()
		_pick_marker.mesh = tm
		_pick_marker.material_override = mm
		add_child(_pick_marker)
	_pick_marker.visible = false
	_picked_tile = -1
	_hover_tile = -1
	shot_hint = shot
	if _is_remote(p):
		var rt := int(await _get_dec(p, auto_tile if auto_tile >= 0 and not auto_tile in _pick_block else int(world.regular_tiles()[0]), false))
		if not hide:
			_show_pick_marker(rt)
		await get_tree().create_timer(0.6, false).timeout
		_picked_tile = rt
	elif _is_auto(p):
		await get_tree().create_timer(1.2, false).timeout
		var t := auto_tile
		if t < 0 or t == int(p["tile"]) or t in _pick_block:
			var pool: Array = world.regular_tiles()
			var keep := _use_aux(p)
			t = pool[_rng.randi() % pool.size()]
			_rng = keep
		if not hide:
			_show_pick_marker(t)
		await get_tree().create_timer(0.6, false).timeout
		_picked_tile = t
	else:
		_tile_catcher = Control.new()
		_tile_catcher.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_tile_catcher.mouse_filter = Control.MOUSE_FILTER_STOP
		_tile_catcher.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_tile_catcher.gui_input.connect(_on_pick_input)
		_popup_root.add_child(_tile_catcher)
		_picking_tile = true
		_idle_begin()
		while _picked_tile < 0:
			if _idle_up():
				var free: Array = _pick_allowed if not _pick_allowed.is_empty() else world.regular_tiles().filter(func(i: int) -> bool: return not i in _pick_block)
				_picked_tile = auto_tile if auto_tile >= 0 and not auto_tile in _pick_block else int(free[0])
			await get_tree().process_frame
		_idle_end()
		_picking_tile = false
		_tile_catcher.queue_free()
	if not _is_remote(p):
		_put_dec(p, _picked_tile)
	prompt.queue_free()
	_pick_marker.visible = false
	return _picked_tile


func _on_pick_input(event: InputEvent) -> void:
	# 칸 고르는 동안에도 휠로 줌, 오른쪽 / 가운데 버튼 끌기로 화면 이동
	var wb := event as InputEventMouseButton
	if wb and _cam_wheel(wb):
		return
	if wb and (wb.button_index == MOUSE_BUTTON_RIGHT or wb.button_index == MOUSE_BUTTON_MIDDLE):
		_pick_drag = wb.pressed
		return
	var mm := event as InputEventMouseMotion
	if mm and _pick_drag:
		_cam_pan(mm.relative)
		return
	if mm:
		var best := -1
		var bd := 70.0
		for i in world.spaces.size():
			var wp: Vector3 = world.spaces[i]["pos"]
			if _camera.is_position_behind(wp) or i == world.start_index or not world.in_play(i):
				continue
			if not _pick_allowed.is_empty() and not (i in _pick_allowed):
				continue
			if i in _pick_block:
				continue
			var d := _camera.unproject_position(wp).distance_to(mm.position)
			if d < bd:
				bd = d
				best = i
		if best != _hover_tile:
			_hover_tile = best
			if best >= 0:
				_show_pick_marker(best)
				Audio.play("hover", 0.05)
			else:
				_pick_marker.visible = false
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _hover_tile >= 0:
		Audio.play("click")
		_picked_tile = _hover_tile


func _show_pick_marker(i: int) -> void:
	_pick_marker.visible = true
	_pick_marker.position = (world.spaces[i]["pos"] as Vector3) + Vector3(0, 0.15, 0)


# ── 결과 화면 ────────────────────────────────────────────────
func _ranking() -> Array:
	var order := _pawns.duplicate()
	if survival():
		# 오래 살아남은 순 (탈락 라운드가 늦을수록 위) → 하트 → 동전
		order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var la := 999 if bool(a["alive"]) else int(a.get("out_round", 0))
			var lb := 999 if bool(b["alive"]) else int(b.get("out_round", 0))
			if la != lb:
				return la > lb
			if int(a["hearts"]) != int(b["hearts"]):
				return int(a["hearts"]) > int(b["hearts"])
			return int(a["coins"]) > int(b["coins"]))
		return order
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["coins"]) > int(b["coins"]))
	return order


var _ended := false   ## 결과 화면까지 옴
var board_music := "board"     ## 보드 배경음악 (보드마다 덮어씀)
var board_ambience := ""       ## 보드 배경 소리 (파도 등). 빈 문자열이면 없음
var board_ambience_db := -14.0


## 보드 음악 · 배경 소리 켜기 (처음 · 미니게임에서 돌아올 때)
func _board_sound_on(fade := 0.0) -> void:
	Audio.play_music(fade, "ship" if world.on_ship else board_music)
	if board_ambience != "":
		Audio.play_ambience(board_ambience, board_ambience_db, 1.5)


func _show_results() -> void:
	_ended = true
	Audio.play_ambience("", -60.0, 1.0)
	Audio.play_music(0.3, "results")
	if _winner.is_empty():
		_winner = _ranking()[0]
	var w := _winner
	_follow = null
	_move_camera((w["node"] as Node3D).position, 1.1, 1.2)
	await get_tree().create_timer(1.2, false).timeout
	for k in 3:
		world.bubbles_at((w["node"] as Node3D).position + Vector3(0, 0.5, 0), 30, 0.8, true)
		world.portal_burst((w["node"] as Node3D).position)
		await get_tree().create_timer(0.25, false).timeout
	_count_game(w)
	var head: String = tr("%s WINS!") % w["name"]
	if String(w["team"]) != "":
		head = tr("TEAM %s WINS!") % w["team"]
	elif int(w["slot"]) == GameState.my_slot and not w["cpu"]:
		head = tr("YOU WIN!")
	var rows := []
	var order := _ranking()
	var teams: bool = String(w["team"]) != "" and _team_mode()
	if teams:      # 팀전: 이긴 팀 둘이 1등, 진 팀 둘이 2등
		order = order.filter(func(q: Dictionary) -> bool: return q["team"] == w["team"]) + order.filter(func(q: Dictionary) -> bool: return q["team"] != w["team"])
	for k in order.size():
		var q: Dictionary = order[k]
		var cells := []
		var keys := _stat_keys().duplicate()
		keys.reverse()
		for key in keys:
			cells.append([HudStyle.HEART if key == "hearts" else _stat_tex(key), str(q[key])])
		rows.append(_result_data((1 if q["team"] == w["team"] else 2) if teams else k + 1, q, cells))
	var board := ResultBoard.new()
	board.setup(head, tr("FINAL RESULTS"), rows, 760.0, 0.66)
	_popup_root.add_child(board)
	_result = board
	_again_btn = board.add_button("SPACE", tr("PLAY AGAIN"), true, _on_again)
	var out := board.add_button("ESC", tr("BACK TO LOBBY") if _online else tr("BACK TO MENU"), false, _exit_to_menu)
	out.set_meta("sfx", "back")
	board.add_button("T", tr("EMOTES"), false, func() -> void: _emotes.toggle())
	_again_note = board.add_line()
	_again_show()
	await get_tree().create_timer(0.3, false).timeout
	shot_hint = "48_results"
	Audio.play("start")
	if GameState.debug_autoplay:
		await get_tree().create_timer(3.0, false).timeout
		if OS.is_debug_build() and int(OS.get_environment("REMATCH")) > GameState.debug_again:
			_on_again()
			return
		_exit_to_menu()


## 판이 끝남: 도전 과제 세기
func _count_game(w: Dictionary) -> void:
	var me := _my_pawn()
	if me.is_empty() or not _counts(me):
		return
	Feats.add("regular")
	if _online and _pawns.any(func(q: Dictionary) -> bool: return _ctl(q) == "remote"):
		Feats.add("friends")
	var won: bool = q_same(me, w) or (_team_mode() and String(w["team"]) != "" and me["team"] == w["team"])
	if won:
		Feats.add("first_win")
		_count_win(me)
	elif not _team_mode() and _pawns.size() > 1 and q_same(me, _ranking()[-1]):
		Feats.add("last")


func _count_win(_me: Dictionary) -> void:
	pass


static func q_same(a: Dictionary, b: Dictionary) -> bool:
	return int(a["slot"]) == int(b["slot"])


## 최종 순위 창에서 그 자리 말이 그려진 곳 (창이 없으면 INF)
func result_spot(slot: int) -> Vector2:
	return _result.spot(slot) if is_instance_valid(_result) else Vector2.INF


# ── 다시 하기 ────────────────────────────────────────────────
## 같은 사람 · 같은 보드로 바로 새 판. 온라인: 친구가 누르면 "한 판 더" 표시가 방장과 모두에게 보이고, 방장이 누르면 다 같이 시작.
## 판 도중에 나간 친구 자리는 그대로 두고 자동으로 움직임 (새 판 도중에도 돌아올 수 있음)
var _want := {}            ## 한 판 더 하고 싶다고 누른 자리
var _again_btn: Button
var _again_note: Label
var _again_go := false
var _leaving := false      ## 메뉴 · 대기실로 나가는 중


func _on_again() -> void:
	if _again_go or _leaving:
		return
	if OS.is_debug_build() and OS.get_environment("MONKEY") != "" and (GameState.debug_again >= int(OS.get_environment("REMATCH")) or Time.get_ticks_msec() - _result._born < 1000.0 * float(OS.get_environment("REMATCH_WAIT"))):
		return      # 시험용 가짜 플레이어가 끝없이 새 판을 하지 않게
	if _online and Net.is_guest():
		if not _want.has(GameState.my_slot):
			Net.broadcast({"k": "bd_want", "s": GameState.my_slot})
			_got_want(GameState.my_slot)
		return
	GameState.board_seed = randi() % 2000000000 + 1
	if _online:
		for pe in _catch:      # 돌아오는 중이던 친구도 새 판부터 자기 자리에
			GameState.players[int(_catch[pe]["slot"])]["peer"] = int(pe)
		Net.broadcast({"k": "go_board", "board": GameState.selected_board, "seed": GameState.board_seed, "mode": GameState.selected_mode,
			"scene": scene_file_path, "players": GameState.players})
	_go_again()


func _got_want(slot: int) -> void:
	_want[slot] = true
	if _again_btn:
		Audio.play("add")
		_again_show()


func _again_show() -> void:
	if _again_btn == null:
		return
	if _online and Net.is_guest() and _want.has(GameState.my_slot):
		_again_btn.disabled = true
		_again_note.text = tr("Waiting for the host to start the next game…")
	elif not _want.is_empty():
		var names := []
		for q in _pawns:
			if _want.has(int(q["slot"])) and int(q["slot"]) != GameState.my_slot:
				names.append(String(q["name"]))
		_again_note.text = tr("%s wants to play again!") % ", ".join(names)


## 새 판으로 (방장 · 손님 · 혼자 모두 여기로)
func _go_again() -> void:
	if _again_go:
		return
	_again_go = true
	GameState.debug_again += 1
	GameState.return_to = ""
	get_tree().paused = false
	Engine.time_scale = 1.0
	_replay_end(false)
	GameState.rejoin.done()
	Audio.play("start")
	Audio.play_ambience("", -60.0, 0.4)
	Audio.stop_music(0.5)
	_online = false      # 이 판은 끝: 옛 판의 소식 · 끊김 처리는 더 하지 않음
	_fade.get_parent().move_child(_fade, -1)
	var t := create_tween()
	t.tween_property(_fade, "color:a", 1.0, 0.4)
	await t.finished
	GameState.goto_scene(scene_file_path, map_id())


# ── 튜토리얼 도우미 ──────────────────────────────────────────
## 칸 윗면 네 모서리의 화면 위치 (스포트라이트를 칸 모양에 딱 맞춤)
func _tile_quad(i: int) -> PackedVector2Array:
	var sp: Dictionary = world.spaces[i]
	var half: float = (world.tile_size + (0.2 if sp["kind"] == "junction" else 0.0)) * 0.5
	var b := Basis(Vector3.UP, float(sp["yaw"]))
	var top: Vector3 = sp["pos"]
	var out := PackedVector2Array()
	for c in [Vector3(-half, 0, -half), Vector3(half, 0, -half), Vector3(half, 0, half), Vector3(-half, 0, half)]:
		var wp: Vector3 = top + b * c
		if _camera.is_position_behind(wp):
			return PackedVector2Array()
		out.append(_camera.unproject_position(wp))
	return out


## 말이 선 칸으로 카메라를 늘 같은 거리에서 맞추고, 그 칸만 딱 밝힘
func _explain_tile(p: Dictionary, text: String, shot: String) -> void:
	var i: int = p["tile"]
	_follow = null
	_move_camera(world.spaces[i]["pos"], TILE_ZOOM, 0.7)
	await get_tree().create_timer(0.75, false).timeout
	await _say({"text": text, "quad": func() -> PackedVector2Array: return _tile_quad(i), "shot": shot})


## MY PAWN 버튼 안내 전에 카메라를 딴 데로 돌려 둠
func _look_away() -> void:
	_focused = false
	_follow = null
	_move_camera(Vector3(-6, 0, -8), 2.2, 0.8)


func _say(st: Dictionary) -> void:
	_overlay.show_step(st)
	await _overlay.step_done


func _wait_for(cond: Callable) -> void:
	while not cond.call():
		await get_tree().process_frame


## 지금 자리에서 target 칸까지 가는 길 (되돌아가기 없이) → {rig: 칸 수, forced: {칸: 다음 칸}}
func _plan(p: Dictionary, target: int) -> Dictionary:
	var start := [int(p["tile"]), int(p["prev"])]
	var seen := {}
	var queue := [[start[0], start[1], []]]
	while queue.size() > 0:
		var it: Array = queue.pop_front()
		var cur: int = it[0]
		var prev: int = it[1]
		var path: Array = it[2]
		if cur == target and path.size() > 0:
			var forced := {}
			var at: int = start[0]
			for nx in path:
				forced[at] = nx
				at = nx
			return {"rig": mini(path.size(), 6), "forced": forced}
		var key := "%d_%d" % [cur, prev]
		if seen.has(key) or path.size() >= 6:
			continue
		seen[key] = true
		for l in world.spaces[cur]["links"]:
			if int(l) == prev and world.spaces[cur]["links"].size() > 1:
				continue
			queue.append([int(l), cur, path + [int(l)]])
	return {"rig": 0, "forced": {}}


func _tile_near(x: float, z: float) -> int:
	var best := 0
	var bd := INF
	for i in world.spaces.size():
		if not world.in_play(i):
			continue
		var q: Vector3 = world.spaces[i]["base"]
		var d := Vector2(q.x - x, q.z - z).length()
		if d < bd:
			bd = d
			best = i
	return best


## 어떤 맵을 쓸지 (튜토리얼 · 게임이 덮어씀)
func map_id() -> String:
	return "tutorial"


# ── 들어가기 연출 ────────────────────────────────────────────
func _intro() -> void:
	# 1) 보드판처럼 위에서 내려다보기
	_focus = world.overview + Vector3(0, 0, 0.5)
	_zoom = world.zoom_max * 1.1
	_apply_camera()
	await get_tree().process_frame
	await get_tree().process_frame
	_board_sound_on()   # 보드가 나타나는 순간 처음부터
	var t := create_tween()
	t.tween_property(_fade, "color:a", 0.0, 0.7)
	t.parallel().tween_property(_title, "modulate:a", 1.0, 0.7)
	await get_tree().create_timer(1.15, false).timeout
	# 2) 판 속으로 쑥
	Audio.play("bubbles")
	create_tween().tween_property(_title, "modulate:a", 0.0, 0.5)
	var me: Dictionary = _my_pawn()
	_move_camera(me["spot"], 1.0, 1.7)
	await _cam_tween.finished
	# 3) START 광장 전체를 비추고, 말을 하나씩 손으로 내려놓듯
	_move_camera(world.spaces[world.start_index]["pos"], 1.35, 0.7)
	await get_tree().create_timer(0.35, false).timeout
	for i in _pawns.size():
		_drop_pawn(_pawns[i])
		await get_tree().create_timer(0.2, false).timeout
	await get_tree().create_timer(0.5, false).timeout
	_intro_done = true
	_my_pawn_btn.visible = true
	_after_intro()


## 말 내려놓기: 조금 위에서 살짝 기운 채 내려와 '톡' 놓이며 바로 섬 (통통 튀지 않음)
func _drop_pawn(p: Dictionary) -> void:
	var node: Node3D = p["node"]
	var spot: Vector3 = p["spot"]
	var base_scale := node.scale
	var tilt := Vector3(randf_range(-0.12, 0.12), 0.0, randf_range(0.14, 0.22) * (1.0 if randf() < 0.5 else -1.0))
	node.visible = true
	node.position = spot + Vector3(0, 1.4, 0)
	node.rotation = tilt
	var t := create_tween()
	t.tween_property(node, "position", spot, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(node, "rotation", Vector3.ZERO, 0.46).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await t.finished
	Audio.play("place")
	world.bubbles_at(spot + Vector3(0, 0.1, 0), 6, 0.3, true)
	var sq := create_tween()
	sq.tween_property(node, "scale", base_scale * Vector3(1.04, 0.94, 1.04), 0.06)
	sq.tween_property(node, "scale", base_scale, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## 들어가기 연출이 끝나면 (상속해서 채움: 튜토리얼 / 게임 진행)
func _after_intro() -> void:
	pass


func _exit_to_menu(from_host: bool = false) -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	Audio.play_ambience("", -60.0, 0.4)
	if _fade.color.a > 0.5 and not _intro_done and not from_host:
		return
	_leaving = true
	GameState.tutorial_active = false
	_replay_end(false)
	if _online:
		Settings.set_last_room("")
		_online = false
		if Net.is_host():
			# 방장이 나가면 모두 같은 방의 로비로
			Net.broadcast({"k": "bd_exit"})
			for pe in _catch:      # 돌아오던 친구도 로비 자리에
				GameState.players[int(_catch[pe]["slot"])]["peer"] = int(pe)
			GameState.return_to = "lobby"
		elif (from_host or _ended) and Net.is_guest():
			# 게임이 끝난 뒤 나가면 방은 그대로 · 같은 방 로비에서 방장을 기다림
			GameState.return_to = "lobby"
		else:
			# 손님이 스스로 나감 → 방에서 나와 내 원래 말로
			Net.leave()
			var me := {"kind": "host", "color": 0}
			if not GameState.my_profile.is_empty():
				me.merge(GameState.my_profile, true)
				me["kind"] = "host"
			GameState.players = [me, {}, {}, {}]
			GameState.my_slot = 0
	GameState.board_online = false
	_fade.get_parent().move_child(_fade, -1)
	var t := create_tween()
	t.tween_property(_fade, "color:a", 1.0, 0.4)
	await t.finished
	if not _again_go:
		GameState.goto_scene(MAIN_MENU)



# ══ 진주 조개 칸 ═══════════════════════════════════════════════
## 아무도 안 열면 라운드마다 진주가 자라 코인이 쌓이고, 처음 멈춘 사람이 다 가져감 (가져가면 다시 0 부터)
var _pearl_pot := {}        ## 칸 → 쌓인 코인
var _pearl_marks := {}      ## 칸 → [뿌리, 진주, 숫자]


func _pearl_setup() -> void:
	for t in world.spaces_of_kind("pearl"):
		_pearl_pot[t] = Rules.PEARL_START
		var root := Node3D.new()
		root.position = (world.spaces[t]["pos"] as Vector3) + Vector3(0, 1.45, 0)
		add_child(root)
		var pearl := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.2
		sm.height = 0.4
		pearl.mesh = sm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.95, 0.97)
		m.roughness = 0.12
		m.metallic = 0.3
		m.rim_enabled = true
		m.rim = 0.7
		m.emission_enabled = true
		m.emission = Color(1.0, 0.72, 0.86)
		m.emission_energy_multiplier = 0.4
		pearl.material_override = m
		root.add_child(pearl)
		var lbl := Label3D.new()
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.font_size = 72
		lbl.pixel_size = 0.0055
		lbl.outline_size = 16
		lbl.modulate = GOLD
		lbl.outline_modulate = Color(0.2, 0.04, 0.1)
		lbl.position = Vector3(0, 0.62, 0)
		root.add_child(lbl)
		_pearl_marks[t] = [root, pearl, lbl]
		var bob := root.create_tween().set_loops()
		bob.tween_property(root, "position:y", root.position.y + 0.18, 1.3).set_trans(Tween.TRANS_SINE)
		bob.tween_property(root, "position:y", root.position.y, 1.3).set_trans(Tween.TRANS_SINE)
		var spin := pearl.create_tween().set_loops()
		spin.tween_property(pearl, "rotation:y", TAU, 6.0).from(0.0)
		_pearl_refresh(t)


func _pearl_refresh(t: int) -> void:
	if not _pearl_marks.has(t):
		return
	var pot := int(_pearl_pot.get(t, 0))
	var mk: Array = _pearl_marks[t]
	(mk[2] as Label3D).text = "+%d" % pot
	(mk[0] as Node3D).visible = pot > 0
	(mk[1] as Node3D).scale = Vector3.ONE * (0.75 + 1.1 * float(pot) / Rules.PEARL_MAX)


## 라운드가 시작될 때마다 (게임이 부름)
func _pearls_grow() -> void:
	for t in _pearl_pot:
		var before := int(_pearl_pot[t])
		_pearl_pot[t] = mini(Rules.PEARL_MAX, before + Rules.PEARL_GROW)
		_pearl_refresh(t)
		if int(_pearl_pot[t]) > before and _pearl_marks.has(t):
			var pearl: Node3D = _pearl_marks[t][1]
			var s0 := pearl.scale
			var tw := create_tween()
			tw.tween_property(pearl, "scale", s0 * 1.25, 0.15)
			tw.tween_property(pearl, "scale", s0, 0.3).set_trans(Tween.TRANS_BACK)


func _pearl(p: Dictionary) -> void:
	var t := int(p["tile"])
	var pot := int(_pearl_pot.get(t, 0))
	var node: Node3D = p["node"]
	_follow = null
	if _cam_follow_ok(p):
		_move_camera(node.position + Vector3(0, 1.2, 0), 1.1, 0.6)
	await get_tree().create_timer(0.6, false).timeout
	if pot <= 0:
		await _banner(tr("EMPTY CLAM"), tr("The pearl is still growing…"), 0.9)
		return
	shot_hint = "72_pearl"
	# 진주가 말에게 날아와 반짝 터짐
	if _pearl_marks.has(t):
		var pearl: Node3D = _pearl_marks[t][1]
		var from := pearl.global_position
		var fly := MeshInstance3D.new()
		fly.mesh = (pearl as MeshInstance3D).mesh
		fly.material_override = (pearl as MeshInstance3D).material_override
		fly.scale = pearl.scale
		add_child(fly)
		fly.global_position = from
		_pearl_pot[t] = 0
		_pearl_refresh(t)
		var to := node.position + Vector3(0, 1.4, 0)
		var tw := create_tween()
		tw.tween_property(fly, "global_position", to, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(fly, "scale", fly.scale * 0.5, 0.5)
		await tw.finished
		fly.queue_free()
	_pearl_pot[t] = 0
	_pearl_refresh(t)
	Audio.play("coins")
	world.bubbles_at(node.position + Vector3(0, 1.2, 0), 30, 0.8, true)
	_add_coins(p, pot)
	await _banner(tr("PEARL!"), tr("+%d coins") % pot, 1.0)


# ══ 경매 칸 ═══════════════════════════════════════════════════
## 아무나 멈추면 경매가 열림: 특수 아이템 하나 공개 → 모두 몰래 코인을 걸고 → 한꺼번에 공개 → 제일 많이 건 사람이 가져감 (건 돈은 모두 사라짐)
## (같으면 경매를 연 사람부터 차례 순서가 빠른 쪽 · 못 사도 건 돈은 사라짐 · 가방이 꽉 차면 못 걺)
var force_auction_item := ""   ## 점검 · 촬영용
var _auc_bid := -1
var _auc_amount := 0


func _auction(p: Dictionary) -> void:
	Engine.time_scale = 1.0   # CPU 차례 중에 열려도 사람은 제 속도로
	var item: String = Rules.AUCTION_ITEMS[_rng.randi() % Rules.AUCTION_ITEMS.size()]
	if force_auction_item != "":
		item = force_auction_item
		force_auction_item = ""
	var info: Dictionary = Rules.ITEMS[item]
	# 경매를 연 사람부터 차례 순서
	var bidders := []
	var st := _pawns.find(p)
	for k in _pawns.size():
		var q: Dictionary = _pawns[(st + k) % _pawns.size()]
		if bool(q.get("alive", true)):
			bidders.append(q)
	# CPU 는 먼저 정해 둠 (모든 PC 가 같은 _rng 순서)
	var bids := {}
	for q in bidders:
		if bool(q["cpu"]):
			bids[int(q["slot"])] = _cpu_bid(q, item)
	Audio.play("toast")
	var dim := _modal_dim()
	dim.color = Color(0.02, 0.0, 0.01, 0.0)
	create_tween().tween_property(dim, "color:a", 0.72, 0.3)
	# 무대 (1280 x 820 을 화면에 맞춰 줄임)
	var stage := Control.new()
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.size = Vector2(1280, 820)
	dim.add_child(stage)
	var vpsz := get_viewport().get_visible_rect().size
	var sc := minf(vpsz.x / 1360.0, vpsz.y / 880.0)
	stage.pivot_offset = stage.size * 0.5    # 가운데를 기준으로 줄임 → 위치는 그냥 화면 가운데
	stage.scale = Vector2.ONE * sc
	stage.position = (vpsz - stage.size) * 0.5
	var back := Panel.new()
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.045, 0.02, 0.025, 0.98)
	bsb.border_color = Color(HudStyle.BRASS, 0.85)
	bsb.set_border_width_all(2)
	bsb.set_corner_radius_all(4)
	bsb.shadow_color = Color(0, 0, 0, 0.6)
	bsb.shadow_size = 28
	bsb.anti_aliasing = true
	back.add_theme_stylebox_override("panel", bsb)
	back.size = stage.size
	stage.add_child(back)
	# 안쪽 얇은 놋쇠 선 (액자처럼 두 겹)
	var inner_line := Panel.new()
	inner_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ils := StyleBoxFlat.new()
	ils.bg_color = Color(0, 0, 0, 0)
	ils.border_color = Color(HudStyle.BRASS, 0.3)
	ils.set_border_width_all(1)
	inner_line.add_theme_stylebox_override("panel", ils)
	inner_line.position = Vector2(10, 10)
	inner_line.size = stage.size - Vector2(20, 20)
	stage.add_child(inner_line)
	# 무대 바닥 빛 (가운데 아래가 은은하게 밝음)
	var floor_glow := _tex_rect(SHOP_TEX["glow"], Vector2(240, 330), Vector2(800, 520))
	floor_glow.modulate = Color(0.9, 0.55, 0.32, 0.22)
	var addm := CanvasItemMaterial.new()
	addm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	floor_glow.material = addm
	stage.add_child(floor_glow)
	# 3D 받침대 + 돌아가는 아이템 + 위에서 비추는 조명
	var show := _auction_stage_3d(item)
	show.position = Vector2(130, 150)
	show.size = Vector2(470, 370)
	stage.add_child(show)
	var spot := _tex_rect(SHOP_TEX["glow"], Vector2(175, 60), Vector2(380, 380))
	spot.modulate = Color(1.0, 0.92, 0.7, 0.0)
	var addm2 := CanvasItemMaterial.new()
	addm2.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	spot.material = addm2
	stage.add_child(spot)
	# 물건 이름표 (금 명판) + 설명
	var plaque := PanelContainer.new()
	plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(HudStyle.INK, 0.92)
	psb.border_color = Color(HudStyle.BRASS, 0.8)
	psb.set_border_width_all(1)
	psb.border_width_top = 2
	psb.border_width_bottom = 2
	psb.set_corner_radius_all(2)
	psb.content_margin_left = 22
	psb.content_margin_right = 22
	psb.content_margin_top = 6
	psb.content_margin_bottom = 8
	plaque.add_theme_stylebox_override("panel", psb)
	var nm := HudStyle.label(tr(String(info["title"])), 30, HudStyle.BONE_HI, HudStyle.SERIF)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plaque.add_child(nm)
	stage.add_child(plaque)
	plaque.position = Vector2(150, 516)
	plaque.custom_minimum_size = Vector2(430, 0)
	var ds_box := PanelContainer.new()
	ds_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ds_box.add_theme_stylebox_override("panel", _auc_box(Color(0.0, 0.0, 0.0, 0.35), Color(HudStyle.BRASS, 0.18)))
	ds_box.position = Vector2(140, 578)
	ds_box.size = Vector2(450, 0)
	ds_box.custom_minimum_size = Vector2(450, 0)
	var ds := HudStyle.label(_keep_words(tr(String(info["text"]))), 18, Color(HudStyle.BONE, 0.88), HudStyle.SERIF)
	ds.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	ds.autowrap_mode = TextServer.AUTOWRAP_WORD
	ds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ds_box.add_child(ds)
	stage.add_child(ds_box)
	# 오른쪽: 내 입찰 칸 / 안내
	var side_box := PanelContainer.new()
	side_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side_box.add_theme_stylebox_override("panel", _auc_box(Color(HudStyle.INK, 0.72), Color(HudStyle.BRASS, 0.45), 22, 24))
	side_box.position = Vector2(650, 170)
	side_box.custom_minimum_size = Vector2(490, 440)
	stage.add_child(side_box)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 14)
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side_box.add_child(side)
	var status := HudStyle.label("", 24, HudStyle.BONE_HI, HudStyle.SERIF)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.custom_minimum_size = Vector2(440, 0)
	side.add_child(status)
	var me_box := VBoxContainer.new()
	me_box.add_theme_constant_override("separation", 12)
	side.add_child(me_box)
	# 입찰자 카드 (아래 줄)
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 12)
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.position = Vector2(104, 680)
	cards.size = Vector2(1072, 100)
	stage.add_child(cards)
	var slots := {}
	for q in bidders:
		var cd := _auction_card(q)
		cd["stage"] = stage
		cd["cards"] = cards
		cards.add_child(cd["root"])
		slots[int(q["slot"])] = cd
		if bids.has(int(q["slot"])):
			_auction_card_sealed(cd)
	# 커튼 · 휘장 · 금 현판 (맨 앞)
	var curtains := []
	for side_i in 2:
		var cr := ColorRect.new()
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cm := ShaderMaterial.new()
		cm.shader = CurtainShader
		cm.set_shader_parameter("flip", side_i == 1)
		cr.material = cm
		cr.size = Vector2(640, 812)
		cr.position = Vector2(4 if side_i == 0 else 636, 4)
		stage.add_child(cr)
		curtains.append(cr)
	var val := ColorRect.new()
	val.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vm := ShaderMaterial.new()
	vm.shader = CurtainShader
	vm.set_shader_parameter("valance", 1.0)
	val.material = vm
	val.position = Vector2(4, 4)
	val.size = Vector2(1272, 110)
	stage.add_child(val)
	# 제목: 금판 대신 명조 "경 매" + 아래 작은 머리글, 양옆 가는 놋쇠 선과 마름모
	var banner := VBoxContainer.new()
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_theme_constant_override("separation", 0)
	var bt := HudStyle.label(tr("AUCTION"), 46, HudStyle.BONE_HI, HudStyle.SERIF)
	var btf := FontVariation.new()
	btf.base_font = HudStyle.SERIF
	btf.spacing_glyph = 14
	bt.add_theme_font_override("font", btf)
	bt.add_theme_constant_override("shadow_outline_size", 10)
	bt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_child(bt)
	var rule := Control.new()
	rule.custom_minimum_size = Vector2(520, 14)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule.draw.connect(func() -> void:
		var w := rule.size.x
		var y := 7.0
		rule.draw_line(Vector2(0, y), Vector2(w * 0.5 - 14, y), Color(HudStyle.BRASS, 0.7), 1.0)
		rule.draw_line(Vector2(w * 0.5 + 14, y), Vector2(w, y), Color(HudStyle.BRASS, 0.7), 1.0)
		var c := Vector2(w * 0.5, y)
		rule.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -5), c + Vector2(5, 0), c + Vector2(0, 5), c + Vector2(-5, 0)]), HudStyle.BRASS_HI))
	banner.add_child(rule)
	var bcap := HudStyle.label(tr("SEALED-BID AUCTION"), 14, Color(HudStyle.BRASS_HI, 0.85), HudStyle.SERIF)
	var bcf := FontVariation.new()
	bcf.base_font = HudStyle.SERIF
	bcf.spacing_glyph = 4
	bcap.add_theme_font_override("font", bcf)
	bcap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_child(bcap)
	stage.add_child(banner)
	var sub := HudStyle.label(tr("Highest bid wins - but every bid is spent, win or lose!"), 18, Color(HudStyle.BONE, 0.9), HudStyle.SERIF)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stage.add_child(sub)
	await get_tree().process_frame
	banner.position = Vector2((1280 - banner.size.x) * 0.5, -120)
	sub.size = Vector2(1280, 30)
	sub.position = Vector2(0, 128)
	sub.modulate.a = 0.0
	# 열리는 연출: 현판이 내려오고 커튼이 양옆으로 걷힘 → 조명 켜짐
	Audio.play("tab")
	var op := create_tween()
	op.tween_property(banner, "position:y", 22.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	op.tween_callback(func() -> void: Audio.play("whoosh"))
	op.tween_property(curtains[0], "position:x", -556.0, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	op.parallel().tween_property(curtains[1], "position:x", 1192.0, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	op.tween_callback(func() -> void: Audio.play("aura"))
	op.tween_property(spot, "modulate:a", 0.55, 0.35)
	op.parallel().tween_property(sub, "modulate:a", 1.0, 0.35)
	await op.finished
	stage.move_child(cards, stage.get_child_count() - 1)   # 커튼이 걷힌 뒤 카드를 맨 앞으로 (낙찰 카드가 커지면 커튼에 안 가리게)
	var flick := spot.create_tween().set_loops()
	flick.tween_property(spot, "modulate:a", 0.45, 0.9).set_trans(Tween.TRANS_SINE)
	flick.tween_property(spot, "modulate:a", 0.6, 0.9).set_trans(Tween.TRANS_SINE)
	shot_hint = "70_auction"
	# 사람들 입찰 (내 것 먼저 · 다른 사람 입찰은 오는 대로 쌓여 있음)
	var order := bidders.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _ctl(a) == "me" and _ctl(b) != "me")
	for q in order:
		if bool(q["cpu"]):
			continue
		var slot := int(q["slot"])
		var full := (q.get("items", []) as Array).size() >= Rules.BAG_SIZE
		var b := 0
		match _ctl(q):
			"me":
				if full:
					status.text = tr("Bag full - can't bid")
					await get_tree().create_timer(1.2, false).timeout
				elif _is_auto(q):
					status.text = tr("Waiting for the others…")
					await get_tree().create_timer(1.2, false).timeout
					var keep := _use_aux(q)
					b = _cpu_bid(q, item)
					_rng = keep
				else:
					status.text = ""
					b = await _bid_input(me_box, q)
				_put_dec(q, b)
			"proxy":
				var keep2 := _use_aux(q)
				b = 0 if full else _cpu_bid(q, item)
				_rng = keep2
				_put_dec(q, b)
			_:
				status.text = tr("Waiting for the others…")
				b = int(await _get_dec(q, 0))
		bids[slot] = clampi(b, 0, int(q["coins"])) if not full else 0
		_auction_card_sealed(slots[slot])
		Audio.play("snap")
	status.text = tr("All bids are in!")
	for c in me_box.get_children():
		c.queue_free()
	await get_tree().create_timer(0.7, false).timeout
	# 공개: 작은 금액부터 한 장씩 뒤집기 · 마지막 한 장은 두구두구 뜸 들이기
	shot_hint = "71_auction_reveal"
	var reveal := bidders.duplicate()
	reveal.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ba := int(bids.get(int(a["slot"]), 0))
		var bb := int(bids.get(int(b["slot"]), 0))
		if ba != bb:
			return ba < bb
		return bidders.find(a) > bidders.find(b))
	status.text = tr("Opening the bids…")
	for k in reveal.size():
		var q: Dictionary = reveal[k]
		if k == reveal.size() - 1 and reveal.size() > 1:
			status.text = tr("And the highest bid is…")
			for d in 5:
				Audio.play("dice_shake", 0)
				var pc: Control = slots[int(q["slot"])]["root"]
				var jt := create_tween()
				jt.tween_property(pc, "rotation", 0.04, 0.06)
				jt.tween_property(pc, "rotation", -0.04, 0.06)
				jt.tween_property(pc, "rotation", 0.0, 0.06)
				await get_tree().create_timer(0.22, false).timeout
		await _auction_card_flip(slots[int(q["slot"])], int(bids.get(int(q["slot"]), 0)), k == reveal.size() - 1)
		await get_tree().create_timer(0.5, false).timeout
	# 제일 많이 건 사람. 같은 금액이 둘 이상이면 그 사람들끼리 다시 입찰 (최대 3 번, 그래도 같으면 앞 순서)
	var paid := {}      # 낙찰되지 않아도 건 돈은 사라짐 (다시 입찰하면 더 많이 건 금액)
	for q in bidders:
		paid[int(q["slot"])] = int(bids.get(int(q["slot"]), 0))
	var tops := _auction_top(bidders, bids)
	var top: int = tops[0]
	var tied: Array = tops[1]
	var again := 0
	while tied.size() > 1 and again < 3:
		again += 1
		var names := []
		for q in tied:
			names.append(String(q["name"]) if bool(q.get("custom_name", false)) else tr(String(q["name"])))
		status.text = _keep_words(tr("TIE at %d coins! %s bid again.") % [top, tr(" & ").join(PackedStringArray(names))])
		status.add_theme_color_override("font_color", HudStyle.BRASS_HI)
		var tie_st: Control = await _auction_stamp(stage, tr("TIE"), Color(0.85, 0.7, 0.35))
		await get_tree().create_timer(1.1, false).timeout
		create_tween().tween_property(tie_st, "modulate:a", 0.0, 0.3).finished.connect(tie_st.queue_free)
		status.add_theme_color_override("font_color", HudStyle.BONE_HI)
		# 동점자 팻말을 다시 생각 중으로
		for q in tied:
			_auction_card_reset(slots[int(q["slot"])])
		var order2 := tied.duplicate()
		order2.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _ctl(a) == "me" and _ctl(b) != "me")
		# CPU 는 모든 PC 가 같은 순서로 미리 정함 (_rng)
		for q in tied:
			if bool(q["cpu"]):
				bids[int(q["slot"])] = _cpu_rebid(q, item, top)
				_auction_card_sealed(slots[int(q["slot"])])
		for q in order2:
			if bool(q["cpu"]):
				continue
			var slot2 := int(q["slot"])
			var b3 := 0
			match _ctl(q):
				"me":
					if _is_auto(q):
						var keep3 := _use_aux(q)
						b3 = _cpu_rebid(q, item, top)
						_rng = keep3
						await get_tree().create_timer(0.8, false).timeout
					else:
						status.text = tr("Raise or match the tied bid - PASS to drop out.")
						b3 = await _bid_input(me_box, q, top)
					_put_dec(q, b3)
				"proxy":
					var keep4 := _use_aux(q)
					b3 = _cpu_rebid(q, item, top)
					_rng = keep4
					_put_dec(q, b3)
				_:
					status.text = tr("Waiting for the others…")
					b3 = int(await _get_dec(q, 0))
			bids[slot2] = clampi(b3, 0, int(q["coins"]))
			_auction_card_sealed(slots[slot2])
			Audio.play("snap")
		for c in me_box.get_children():
			c.queue_free()
		status.text = tr("Opening the bids…")
		await get_tree().create_timer(0.6, false).timeout
		var rev2 := tied.duplicate()
		rev2.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(bids.get(int(a["slot"]), 0)) < int(bids.get(int(b["slot"]), 0)))
		for k in rev2.size():
			await _auction_card_flip(slots[int(rev2[k]["slot"])], int(bids.get(int(rev2[k]["slot"]), 0)), k == rev2.size() - 1)
			await get_tree().create_timer(0.45, false).timeout
		for q in tied:
			paid[int(q["slot"])] = maxi(int(paid[int(q["slot"])]), int(bids.get(int(q["slot"]), 0)))
		var before_tie := tied.duplicate()
		tops = _auction_top(tied, bids)
		top = tops[0]
		tied = tops[1]
		if tied.is_empty():      # 다시 입찰에서 모두 포기: 돈은 이미 걸었으니 앞 순서가 가져감
			tied = before_tie
			top = int(paid[int(before_tie[0]["slot"])])
			break
	var win: Dictionary = tied[0] if not tied.is_empty() else {}
	shot_hint = "72_auction_sold"
	if win.is_empty():
		status.text = _keep_words(tr("No bids! The item sinks back into the deep."))
		await _auction_stamp(stage, tr("NO SALE"), Color(0.75, 0.75, 0.78))
	else:
		status.text = _keep_words(tr("SOLD! %s gets it for %d coins.") % [tr(String(win["name"])), top])
		status.add_theme_color_override("font_color", GOLD)
		var wc: Dictionary = slots[int(win["slot"])]
		_auction_card_win(wc)
		await _auction_stamp(stage, tr("SOLD!"), Color(0.86, 0.12, 0.12))
		Audio.play("coins")
		_auction_coin_burst(stage, (wc["root"] as Control).position + cards.position + Vector2(110, 0))
		for q in bidders:
			var lost := int(paid.get(int(q["slot"]), 0))
			if lost <= 0:
				continue
			_add_coins(q, -lost)
			_auction_card_pay(slots[int(q["slot"])], lost)
		(win["items"] as Array).append(item)
		_refresh_chip(win)
		_pop(win["chip"])
	await get_tree().create_timer(2.4, false).timeout
	var ft := create_tween()
	ft.tween_property(stage, "scale", Vector2.ONE * sc * 0.92, 0.3)
	ft.parallel().tween_property(dim, "modulate:a", 0.0, 0.3)
	await ft.finished
	dim.queue_free()


## [최고 금액, 그 금액을 건 사람들 (앉은 순서)] — 아무도 안 걸었으면 [0, []]
func _auction_top(who: Array, bids: Dictionary) -> Array:
	var top := 0
	for q in who:
		top = maxi(top, int(bids.get(int(q["slot"]), 0)))
	var out := []
	if top > 0:
		for q in who:
			if int(bids.get(int(q["slot"]), 0)) == top:
				out.append(q)
	return [top, out]


## 건 돈이 사라짐: 카드 위로 -금액 이 떠오름
func _auction_card_pay(cd: Dictionary, n: int) -> void:
	var root: Control = cd["root"]
	var l := HudStyle.label("-%d" % n, 30, Color("ff7a6b"), HudStyle.SERIF)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	var stage: Control = cd["stage"]
	stage.add_child(l)
	(cd["coins"] as Label).text = str(int(cd["q"]["coins"]))      # 카드의 남은 돈도 바로 줄어듦
	l.position = root.position + (cd["cards"] as Control).position + Vector2(70.0, -26.0)
	var t := l.create_tween()
	t.tween_property(l, "position:y", l.position.y - 26.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_interval(1.2)
	t.tween_property(l, "modulate:a", 0.0, 0.4)


## CPU 재입찰: 원래 매긴 값어치가 동점 금액보다 많이 낮으면 포기, 아니면 조금 올려 부름
func _cpu_rebid(q: Dictionary, item: String, tie: int) -> int:
	var coins := int(q["coins"])
	var v := _cpu_bid(q, item)
	if v < int(tie * 0.85) or coins < tie:
		return 0
	return clampi(maxi(v, tie) + _rng.randi_range(0, 3), tie, coins)


## 동점 뒤 다시 입찰: 팻말을 '…' 생각 중으로 되돌림
func _auction_card_reset(cd: Dictionary) -> void:
	cd["sealed"] = false
	var slot: PanelContainer = cd["slot"]
	for ch in slot.get_children():
		ch.queue_free()
	slot.add_theme_stylebox_override("panel", _paddle(Color(0.04, 0.02, 0.02, 0.9), Color(1, 1, 1, 0.14)))
	var think := Label.new()
	think.text = "…"
	think.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	think.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	think.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	think.add_theme_font_size_override("font_size", 30)
	think.add_theme_color_override("font_color", Color(1, 1, 1, 0.65))
	slot.add_child(think)
	var pulse := think.create_tween().set_loops()
	pulse.tween_property(think, "modulate:a", 0.3, 0.5)
	pulse.tween_property(think, "modulate:a", 1.0, 0.5)


## 경매 무대 3D: 대리석 받침대 + 붉은 벨벳 방석 + 그 위에서 천천히 도는 아이템 + 위에서 비추는 조명
func _auction_stage_3d(item: String) -> Control:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	vp.size = Vector2i(940, 860)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	holder.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.4, 0.4)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var key := SpotLight3D.new()
	key.light_color = Color(1.0, 0.92, 0.75)
	key.light_energy = 5.0
	key.spot_range = 8.0
	key.spot_angle = 26.0
	key.shadow_enabled = true
	var kp := Vector3(0.4, 3.6, 1.6)
	key.transform = Transform3D(Basis.looking_at(Vector3(0, 1.0, 0) - kp, Vector3.UP), kp)
	vp.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.55, 0.35, 0.3)
	fill.light_energy = 0.35
	fill.transform = Transform3D(Basis.looking_at(Vector3(1, -0.3, -1), Vector3.UP), Vector3.ZERO)
	vp.add_child(fill)
	var marble := StandardMaterial3D.new()
	marble.albedo_color = Color(0.32, 0.3, 0.29)   # 짙은 돌
	marble.roughness = 0.35
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.72, 0.55, 0.26)
	gold.metallic = 0.85
	gold.roughness = 0.3
	var velvet := StandardMaterial3D.new()
	velvet.albedo_color = Color(0.24, 0.03, 0.06)
	velvet.roughness = 0.9
	velvet.rim_enabled = true
	velvet.rim = 0.5
	var add := func(mesh: Mesh, mat: Material, pos: Vector3) -> void:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.position = pos
		vp.add_child(mi)
	var col := CylinderMesh.new()
	col.top_radius = 0.42
	col.bottom_radius = 0.5
	col.height = 0.62
	add.call(col, marble, Vector3(0, 0.31, 0))
	var base := CylinderMesh.new()
	base.top_radius = 0.62
	base.bottom_radius = 0.66
	base.height = 0.1
	add.call(base, marble, Vector3(0, 0.05, 0))
	var cap := CylinderMesh.new()
	cap.top_radius = 0.56
	cap.bottom_radius = 0.5
	cap.height = 0.08
	add.call(cap, marble, Vector3(0, 0.66, 0))
	for y: float in [0.11, 0.62]:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.46 if y > 0.5 else 0.6
		ring.outer_radius = 0.52 if y > 0.5 else 0.66
		add.call(ring, gold, Vector3(0, y, 0))
	var cushion := SphereMesh.new()
	cushion.radius = 0.42
	cushion.height = 0.2
	add.call(cushion, velvet, Vector3(0, 0.76, 0))
	# 아이템: 크기를 맞추고 방석 위에서 천천히 돌며 둥실
	var piv := Node3D.new()
	piv.position = Vector3(0, 0.84, 0)
	vp.add_child(piv)
	var m := ItemModels.make(item)
	m.scale = Vector3.ONE * 1.05
	piv.add_child(m)
	var spin := piv.create_tween().set_loops()
	spin.tween_property(piv, "rotation:y", TAU, 7.0).from(0.0)
	var bob := m.create_tween().set_loops()
	bob.tween_property(m, "position:y", 0.08, 1.2).set_trans(Tween.TRANS_SINE)
	bob.tween_property(m, "position:y", 0.0, 1.2).set_trans(Tween.TRANS_SINE)
	var cam := Camera3D.new()
	cam.fov = 34.0
	var cp := Vector3(0, 1.7, 4.1)
	cam.transform = Transform3D(Basis.looking_at(Vector3(0, 0.78, 0) - cp, Vector3.UP), cp)
	vp.add_child(cam)
	var tr_ := TextureRect.new()
	tr_.texture = vp.get_texture()
	tr_.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr_.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr_.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr_.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(tr_)
	return holder


## 경매창 판 (어두운 반투명 + 얇은 테)
func _auc_box(bg: Color, border: Color, mx := 16, my := 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = mx
	sb.content_margin_right = mx
	sb.content_margin_top = my
	sb.content_margin_bottom = my
	sb.anti_aliasing = true
	return sb


## 입찰자 카드 = 입찰 팻말: [내 색 띠 + 1P] [금테 얼굴] [이름 / 코인] [동그란 팻말: … → 밀랍 도장 → 금화 금액]
func _auction_card(q: Dictionary) -> Dictionary:
	var c: Color = q["color"]
	var root := PanelContainer.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.custom_minimum_size = Vector2(259, 90)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(HudStyle.INK, 0.95)
	sb.border_color = Color(HudStyle.BRASS, 0.6)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 3)
	sb.anti_aliasing = true
	root.add_theme_stylebox_override("panel", sb)
	root.set_meta("band", c)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	root.add_child(h)
	# 왼쪽 띠 (내 색 · 둥근 막대)
	var strip := Panel.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.custom_minimum_size = Vector2(7, 0)
	var ss := StyleBoxFlat.new()
	ss.bg_color = c
	ss.set_corner_radius_all(4)
	ss.anti_aliasing = true
	strip.add_theme_stylebox_override("panel", ss)
	h.add_child(strip)
	# 얼굴 (금테 동그라미)
	var face_box := Control.new()
	face_box.custom_minimum_size = Vector2(62, 76)
	var ring := Panel.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rs := StyleBoxFlat.new()
	rs.bg_color = c.darkened(0.6)
	rs.border_color = Color(0.95, 0.76, 0.38)
	rs.set_border_width_all(3)
	rs.set_corner_radius_all(30)
	rs.anti_aliasing = true
	ring.add_theme_stylebox_override("panel", rs)
	ring.position = Vector2(2, 14)
	ring.size = Vector2(58, 58)
	face_box.add_child(ring)
	var face := _portrait(q)
	for ch in face.get_children():
		if ch is Panel:
			(ch as Panel).visible = false    # 얼굴 사진 자체 테두리는 숨김 (금테로 대신)
	face.scale = Vector2.ONE * (56.0 / FACE_PX)
	face.position = Vector2(3, 15)
	face_box.add_child(face)
	# 1P 번호 배지 (얼굴 왼쪽 위)
	var num := PanelContainer.new()
	num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ns := StyleBoxFlat.new()
	ns.bg_color = c
	ns.border_color = Color(1, 1, 1, 0.85)
	ns.set_border_width_all(2)
	ns.set_corner_radius_all(9)
	ns.content_margin_left = 6
	ns.content_margin_right = 6
	ns.content_margin_top = 0
	ns.content_margin_bottom = 1
	ns.anti_aliasing = true
	num.add_theme_stylebox_override("panel", ns)
	var nl := Label.new()
	nl.text = "%dP" % (int(q.get("slot", 0)) + 1)
	nl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	nl.add_theme_font_override("font", AUC_NUM_FONT)
	nl.add_theme_font_size_override("font_size", 13)
	nl.add_theme_color_override("font_color", Color(0.08, 0.04, 0.03) if c.get_luminance() > 0.55 else Color(1, 1, 1))
	nl.add_theme_constant_override("outline_size", 0)
	num.add_child(nl)
	num.position = Vector2(-2, 0)
	face_box.add_child(num)
	h.add_child(face_box)
	# 이름 · 코인
	var nv := VBoxContainer.new()
	nv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nv.add_theme_constant_override("separation", 4)
	h.add_child(nv)
	var n := Label.new()
	n.text = q["name"]
	n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED if bool(q.get("custom_name", false)) else Node.AUTO_TRANSLATE_MODE_INHERIT
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	n.custom_minimum_size = Vector2(80, 0)
	n.set_meta("pirate_done", true)
	n.add_theme_font_override("font", HudStyle.SERIF)
	n.add_theme_font_size_override("font_size", 18)
	n.add_theme_color_override("font_color", HudStyle.BONE_HI)
	n.add_theme_constant_override("outline_size", 0)
	nv.add_child(n)
	# 이름 밑 내 색 밑줄
	var ul := ColorRect.new()
	ul.color = Color(c, 0.85)
	ul.custom_minimum_size = Vector2(0, 3)
	nv.add_child(ul)
	var have := HBoxContainer.new()
	have.add_theme_constant_override("separation", 5)
	have.add_child(_icon(COIN_TEX, 18))
	var hl := Label.new()
	hl.text = str(int(q["coins"]))
	hl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	hl.add_theme_font_override("font", AUC_NUM_FONT)
	hl.add_theme_font_size_override("font_size", 16)
	hl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	hl.add_theme_constant_override("outline_size", 0)
	have.add_child(hl)
	nv.add_child(have)
	# 동그란 입찰 팻말
	var slot := PanelContainer.new()
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.custom_minimum_size = Vector2(74, 74)
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slot.add_theme_stylebox_override("panel", _paddle(Color(0.04, 0.02, 0.02, 0.9), Color(1, 1, 1, 0.14)))
	h.add_child(slot)
	var think := Label.new()
	think.text = "…"
	think.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	think.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	think.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	think.add_theme_font_size_override("font_size", 30)
	think.add_theme_color_override("font_color", Color(1, 1, 1, 0.65))
	slot.add_child(think)
	var pulse := think.create_tween().set_loops()
	pulse.tween_property(think, "modulate:a", 0.3, 0.5)
	pulse.tween_property(think, "modulate:a", 1.0, 0.5)
	root.pivot_offset = Vector2(130, 46)
	return {"root": root, "slot": slot, "think": think, "sb": sb, "q": q, "strip": strip, "coins": hl}


## 동그란 팻말 판
func _paddle(bg: Color, border: Color, bw := 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(37)
	sb.set_content_margin_all(4)
	sb.anti_aliasing = true
	return sb


## 봉인: 동그란 팻말에 붉은 밀랍 도장이 쿵
func _auction_card_sealed(cd: Dictionary) -> void:
	if cd.get("sealed", false):
		return
	cd["sealed"] = true
	var slot: PanelContainer = cd["slot"]
	for ch in slot.get_children():
		ch.queue_free()
	var wax := _paddle(Color(0.66, 0.08, 0.1), Color(0.42, 0.02, 0.04), 4)
	wax.shadow_color = Color(0, 0, 0, 0.45)
	wax.shadow_size = 4
	slot.add_theme_stylebox_override("panel", wax)
	var l := Label.new()
	l.text = "✔"
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 30)
	l.add_theme_color_override("font_color", Color(1.0, 0.8, 0.7))
	l.add_theme_color_override("font_outline_color", Color(0.35, 0.0, 0.02))
	l.add_theme_constant_override("outline_size", 5)
	slot.add_child(l)
	slot.pivot_offset = Vector2(37, 37)
	slot.scale = Vector2.ONE * 1.6
	var t := slot.create_tween()
	t.tween_property(slot, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## 입찰 팻말 뒤집기 → 금액 공개 (금박 숫자가 0 부터 촤라락 올라가다 멈춤)
func _auction_card_flip(cd: Dictionary, amount: int, top := false) -> void:
	var slot: PanelContainer = cd["slot"]
	slot.pivot_offset = slot.size * 0.5
	var t := create_tween()
	t.tween_property(slot, "scale:x", 0.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await t.finished
	for ch in slot.get_children():
		ch.queue_free()
	var pad := _paddle(Color(0.2, 0.1, 0.04) if amount > 0 else Color(0.04, 0.02, 0.02, 0.9),
		Color(0.96, 0.74, 0.32) if amount > 0 else Color(1, 1, 1, 0.12), 3 if amount > 0 else 2)
	if amount > 0:
		pad.shadow_color = Color(1.0, 0.7, 0.2, 0.35)
		pad.shadow_size = 6
	slot.add_theme_stylebox_override("panel", pad)
	var l := Label.new()
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED if amount > 0 else Node.AUTO_TRANSLATE_MODE_INHERIT
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if amount > 0:
		l.text = "0"
		l.add_theme_font_size_override("font_size", 44 if top else 40)   # 큰 글씨 → 해적 금박 글씨 (자동)
		l.add_theme_color_override("font_color", Color(1.0, 0.86, 0.42))
	else:
		l.text = tr("PASS")
		l.add_theme_font_size_override("font_size", 16)
		l.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
		l.add_theme_constant_override("outline_size", 0)
	slot.add_child(l)
	Audio.play("card_flip")
	var t2 := create_tween()
	t2.tween_property(slot, "scale:x", 1.0, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await t2.finished
	if amount > 0:
		# 촤라락: 0 → 금액
		var steps := clampi(amount, 4, 14)
		for k in steps:
			l.text = str(int(round(float(amount) * (k + 1) / steps)))
			if k % 2 == 0:
				Audio.play("tick", 0)
			await get_tree().create_timer(0.035 + 0.012 * k, false).timeout
		l.pivot_offset = l.size * 0.5
		Audio.play("coins" if top else "place")
		var bt := create_tween()
		bt.tween_property(l, "scale", Vector2.ONE * 1.35, 0.08)
		bt.tween_property(l, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK)


## 낙찰된 카드: 금빛 테 + 빛 + 통통
func _auction_card_win(cd: Dictionary) -> void:
	var sb: StyleBoxFlat = (cd["sb"] as StyleBoxFlat).duplicate()
	sb.border_color = Color(1.0, 0.84, 0.36)
	sb.set_border_width_all(3)
	sb.bg_color = Color(0.26, 0.15, 0.03, 0.97)
	sb.shadow_color = Color(1.0, 0.75, 0.25, 0.75)
	sb.shadow_size = 22
	var root: Control = cd["root"]
	root.add_theme_stylebox_override("panel", sb)
	var t := create_tween()
	t.tween_property(root, "scale", Vector2(1.1, 1.1), 0.15).set_trans(Tween.TRANS_BACK)
	t.tween_property(root, "scale", Vector2(1.04, 1.04), 0.25)
	# 우승컵: 카드 위 가운데에 떠오름 (카드는 컨테이너라 무대에 따로 붙임)
	var stage_: Control = cd.get("stage")
	if stage_:
		var crown := _icon(TROPHY_TEX, 52)
		var at: Vector2 = (cd["cards"] as Control).position + root.position + Vector2(root.size.x * 0.5 - 26, -58)
		crown.position = at + Vector2(0, 20)
		crown.modulate.a = 0.0
		stage_.add_child(crown)
		var ct := create_tween()
		ct.tween_property(crown, "position", at, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		ct.parallel().tween_property(crown, "modulate:a", 1.0, 0.2)


## 큰 도장 (낙찰! / 유찰): 위에서 쾅 찍히고 무대가 흔들림
func _auction_stamp(stage: Control, text: String, col: Color) -> Control:
	var st := PanelContainer.new()
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col, 0.12)
	sb.border_color = col
	sb.set_border_width_all(8)
	sb.set_corner_radius_all(18)
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	sb.content_margin_top = 0
	sb.content_margin_bottom = 6
	st.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = text
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.set_meta("pirate_done", true)
	l.add_theme_font_override("font", HudStyle.SERIF)
	l.add_theme_font_size_override("font_size", 84)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.12, 0.02, 0.02))
	l.add_theme_constant_override("outline_size", 6)
	st.add_child(l)
	stage.add_child(st)
	await get_tree().process_frame
	st.pivot_offset = st.size * 0.5
	st.position = Vector2(365, 330) - st.size * 0.5
	st.rotation = -0.22
	st.scale = Vector2.ONE * 3.2
	st.modulate.a = 0.0
	Audio.play("whoosh")
	var t := create_tween()
	t.tween_property(st, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(st, "modulate:a", 1.0, 0.12)
	await t.finished
	Audio.play("thud")
	Audio.play("trophy")
	var p0 := stage.position
	var sh := create_tween()
	for k in 6:
		sh.tween_property(stage, "position", p0 + Vector2(randf_range(-10, 10), randf_range(-8, 8)) * (1.0 - k / 6.0), 0.035)
	sh.tween_property(stage, "position", p0, 0.04)
	return st


## 낙찰 금화가 카드에서 튀어 오름
func _auction_coin_burst(stage: Control, at: Vector2) -> void:
	for k in 14:
		var c := _icon(COIN_TEX, 30)
		c.position = at
		stage.add_child(c)
		var dx := randf_range(-140, 140)
		var up := randf_range(120, 230)
		var t := create_tween()
		t.tween_property(c, "position", at + Vector2(dx * 0.6, -up), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.tween_property(c, "position", at + Vector2(dx, -up * 0.4), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.parallel().tween_property(c, "modulate:a", 0.0, 0.35)
		t.tween_callback(c.queue_free)


## 금빛 경매 버튼
func _gold_button(text: String, size_: Vector2, font := 22) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = size_
	b.set_meta("pirate_done", true)
	b.add_theme_font_override("font", HudStyle.SERIF)
	b.add_theme_font_size_override("font_size", font)
	b.add_theme_constant_override("outline_size", 0)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, HudStyle.BONE_HI)
	for st in [["normal", Color(0.24, 0.16, 0.06, 0.95), 0.75], ["hover", Color(0.34, 0.23, 0.09, 0.98), 1.0], ["pressed", Color(0.16, 0.1, 0.04, 0.98), 0.9]]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = st[1]
		sb.border_color = Color(HudStyle.BRASS_HI, st[2])
		sb.set_border_width_all(1)
		sb.border_width_bottom = 2
		sb.set_corner_radius_all(3)
		sb.anti_aliasing = true
		b.add_theme_stylebox_override(st[0], sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return b


## 내 입찰: 큰 금화 숫자 + [-5][-1][+1][+5][전부] + [안 걸기][걸기]
func _bid_input(box: VBoxContainer, q: Dictionary, min_bid := 0) -> int:
	var coins := int(q["coins"])
	_auc_bid = -1
	_auc_amount = 0
	var cap := HudStyle.label(tr("Your bid") if min_bid <= 0 else tr("Re-bid (at least %d)") % min_bid, 24, Color(HudStyle.BRASS_HI, 0.95), HudStyle.SERIF)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(cap)
	var show := HBoxContainer.new()
	show.alignment = BoxContainer.ALIGNMENT_CENTER
	show.add_theme_constant_override("separation", 10)
	box.add_child(show)
	show.add_child(_icon(COIN_TEX, 56))
	var amt := Label.new()
	amt.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	amt.custom_minimum_size = Vector2(120, 0)
	amt.add_theme_font_size_override("font_size", 76)
	amt.add_theme_color_override("font_color", Color(1.0, 0.86, 0.42))
	show.add_child(amt)
	amt.pivot_offset = Vector2(40, 45)
	var have := HudStyle.label(tr("You have %d coins") % coins, 18, Color(HudStyle.BONE, 0.85), HudStyle.SERIF)
	have.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	have.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(have)
	var set_amt := func(n: int) -> void:
		_auc_amount = clampi(n, mini(min_bid, coins), coins)
		amt.text = str(_auc_amount)
		var t := amt.create_tween()
		t.tween_property(amt, "scale", Vector2(1.12, 1.12), 0.05)
		t.tween_property(amt, "scale", Vector2.ONE, 0.1)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	for d in [-5, -1, 1, 5]:
		var bt := _gold_button(("+%d" % d) if d > 0 else str(d), Vector2(74, 54))
		bt.add_theme_font_override("font", AUC_NUM_FONT)
		bt.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		bt.set_meta("sfx", "tick")
		bt.pressed.connect(func() -> void: set_amt.call(_auc_amount + d))
		row.add_child(bt)
	var all := _gold_button("ALL IN", Vector2(110, 54), 20)
	all.set_meta("sfx", "coins")
	all.pressed.connect(func() -> void: set_amt.call(coins))
	row.add_child(all)
	var row2 := HBoxContainer.new()
	row2.alignment = BoxContainer.ALIGNMENT_CENTER
	row2.add_theme_constant_override("separation", 16)
	box.add_child(row2)
	var pass_b := _gold_button(tr("PASS"), Vector2(170, 62), 20)
	(pass_b.get_theme_stylebox("normal") as StyleBoxFlat).bg_color = Color(HudStyle.INK, 0.9)
	pass_b.set_meta("sfx", "back")
	pass_b.pressed.connect(func() -> void: _auc_bid = 0)
	row2.add_child(pass_b)
	var bid_b := _gold_button("BID", Vector2(200, 62), 28)
	bid_b.set_meta("sfx", "snap")
	bid_b.pressed.connect(func() -> void: _auc_bid = _auc_amount)
	row2.add_child(bid_b)
	set_amt.call(mini(maxi(5, min_bid), coins))
	_idle_begin()
	while _auc_bid < 0 and is_inside_tree():
		if _idle_up():
			_auc_bid = 0
		amt.text = str(_auc_amount)
		await get_tree().process_frame
	_idle_end()
	for c in box.get_children():
		c.queue_free()
	return _auc_bid


## CPU 가 거는 값: 아이템 값어치를 지금 사정에 맞춰 조금 흔들고, 가진 코인 안에서
func _cpu_bid(q: Dictionary, item: String) -> int:
	var coins := int(q["coins"])
	if coins <= 0 or (q.get("items", []) as Array).size() >= Rules.BAG_SIZE:
		return 0
	var val := float(Rules.ITEMS[item]["price"])
	var hp := int(q.get("hearts", Rules.HEARTS_MAX))
	match item:
		"mermaid_tear":
			val *= 1.6 if hp <= 2 else (0.4 if hp >= Rules.HEARTS_MAX - 1 else 1.0)
		"diving_bell":
			val *= 1.4 if hp <= 2 else 1.0
		"kraken_horn":
			val *= 1.2 if hp >= 4 else 1.0
	# 못 사도 돈이 사라지므로: 가끔은 아예 안 걸고, 걸 땐 가진 돈의 6 할까지만
	if _rng.randf() < 0.25:
		return 0
	return clampi(int(round(val * _rng.randf_range(0.35, 1.05))), 0, int(coins * 0.6))


# ══ 특수 아이템 효과 ═══════════════════════════════════════════
## 잠수종: 다음 내 차례까지 아무 피해도 안 받음 (말 위에 종이 덮임)
func _bell_on(p: Dictionary) -> void:
	p["bell"] = true
	var node: Node3D = p["node"]
	var bell := ItemModels.make("diving_bell")
	bell.scale = Vector3.ONE * 0.05
	node.add_child(bell)
	p["bell_node"] = bell
	var t := create_tween()
	t.tween_property(bell, "scale", Vector3.ONE * 1.45, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Audio.play("equip")
	world.bubbles_at(node.position + Vector3(0, 1.0, 0), 24, 0.7, true)
	_float_text(p, tr("SAFE!"), Color("ffe08a"), ITEM_TEX["diving_bell"])


func _bell_off(p: Dictionary) -> void:
	if not p.has("bell"):
		return
	p.erase("bell")
	var bell = p.get("bell_node")
	p.erase("bell_node")
	if bell is Node3D and is_instance_valid(bell):
		var t := create_tween()
		t.tween_property(bell, "scale", Vector3.ONE * 0.05, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		t.tween_callback(bell.queue_free)


## 황금 주사위: 1~6 중 고르기
func _pick_number(p: Dictionary, prompt: String) -> int:
	var dlg := _rule_dialog(prompt, "")
	var row := dlg.add_row(12)
	_dialog_choice = -1
	for k in 6:
		var b := RuleDialog.plate_button(str(k + 1), Vector2(84, 84), 40)
		row.add_child(b)
		dlg.bind_key(b)
		var n := k + 1
		b.pressed.connect(func() -> void: _dialog_choice = n)
	_dialog_open = true
	if _ctl(p) != "me":
		_block(dlg, p)
	if _is_remote(p):
		_dialog_choice = int(await _get_dec(p, 3, false))
	elif _is_auto(p):
		await get_tree().create_timer(1.0, false).timeout
		var keep := _use_aux(p)
		_dialog_choice = _rng.randi_range(3, 6)
		_rng = keep
	_idle_begin()
	while _dialog_choice < 0:
		if _idle_up():
			_dialog_choice = 6
		await get_tree().process_frame
	_idle_end()
	if not _is_remote(p):
		_put_dec(p, _dialog_choice)
	_dialog_open = false
	dlg.close()
	return _dialog_choice


## 크라켄 뿔피리: 고른 사람 칸에 촉수가 바로 내려침 (그 칸에 선 사람 모두 하트 -1)
func _kraken_horn(p: Dictionary) -> void:
	var cands := _others(p)
	if cands.is_empty():
		return
	var target: Dictionary = await _pick_player(p, cands, tr("Pick a player to call the kraken on!"), "hearts")
	var tile := int(target["tile"])
	# 내 말이 뿔피리를 붊 → 바다가 울림
	await _closeup(p, 0.5)
	var horn := ItemModels.make("kraken_horn")
	horn.scale = Vector3.ONE * 0.05
	var hd := _closeup_dir(p)
	var hs := Vector3(hd.z, 0, -hd.x)
	horn.position = (p["node"] as Node3D).position - hs * 0.55 + hd * 0.3 + Vector3(0, 1.3, 0)
	horn.rotation.y = atan2(hd.x, hd.z) + PI * 0.5
	add_child(horn)
	var ht := create_tween()
	ht.tween_property(horn, "scale", Vector3.ONE * 0.75, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	ht.tween_property(horn, "rotation:z", 0.5, 0.25)
	await ht.finished
	Audio.play("roar")
	_shake_camera(0.35, 0.9)
	world.bubbles_at(horn.position, 20, 0.8, true)
	shot_hint = "70_horn"
	await get_tree().create_timer(1.2, false).timeout
	var hg := create_tween()
	hg.tween_property(horn, "scale", Vector3.ONE * 0.02, 0.25)
	hg.tween_callback(horn.queue_free)
	_cinematic(Vector3.ZERO, Vector3.ZERO, 0.0, 0.4)
	_follow = null
	_move_camera((world.spaces[tile]["pos"] as Vector3) + Vector3(0, 0.8, 0), 1.6, 0.7)
	await get_tree().create_timer(0.7, false).timeout
	Audio.play("kraken_rise")
	world.tentacle_strike(tile)
	await world.tentacle_slammed
	Audio.play("kraken_slam")
	_shake_camera(0.55, 0.4)
	for q in _pawns:
		if bool(q.get("alive", true)) and int(q["tile"]) == tile:
			await _damage(q, 1)
	await get_tree().create_timer(0.5, false).timeout


## 해적 갈고리: 고른 사람 가방에서 아이템 하나를 무작위로 훔침 (가방이 비었으면 코인)
func _pirate_hook(p: Dictionary) -> void:
	var cands := _others(p)
	if cands.is_empty():
		return
	var target: Dictionary = await _pick_player(p, cands, tr("Pick a player to hook!"), "coins")
	var their: Array = target.get("items", [])
	if their.is_empty():
		var n := mini(Rules.HOOK_COINS, int(target["coins"]))
		var pile := ItemModels.make("coin")
		pile.scale = Vector3.ONE * 0.5
		await _hook_snatch(p, target, pile)
		_add_coins(target, -n)
		_add_coins(p, n)
		await get_tree().create_timer(0.8, false).timeout
		await _end_cine()
		return
	var k := _rng.randi() % their.size()
	var id := String(their[k])
	var loot := ItemModels.make(id)
	loot.scale = Vector3.ONE * 0.45
	await _hook_snatch(p, target, loot)
	their.remove_at(k)
	_refresh_chip(target)
	if (p["items"] as Array).size() < Rules.BAG_SIZE:
		(p["items"] as Array).append(id)
	_refresh_chip(p)
	_pop(p["chip"])
	Audio.play("snap")
	_float_text(target, tr("STOLEN!"), Color("ff9f6b"), ITEM_TEX.get(id, COIN_TEX))
	await get_tree().create_timer(0.5, false).timeout
	_float_text(p, "+" + tr(String(Rules.ITEMS[id]["title"])), GOLD, ITEM_TEX.get(id, COIN_TEX))
	await get_tree().create_timer(0.8, false).timeout
	await _end_cine()
