extends CanvasLayer
## 끊긴 판으로 다시 들어가기 (GameState.rejoin).
##   손님: 연결이 끊기면 begin(방 코드) → 메뉴 뒤에서 같은 방에 다시 접속 → 방장이 내 자리를 찾아 줌("re_ok")
##        → 보드를 다시 열고, 방장이 남겨 둔 기록을 아주 빠르게 다시 진행해서 따라잡음 (board_session.gd 의 _replay)
##        → 차례가 바뀌는 순간 내 말을 돌려받음. 그동안 이 화면이 가려 줌
##   게임을 껐다 켠 경우도 같음 (메인화면이 물어봄 · 방 코드를 직접 넣어도 됨)

const MAIN_MENU := "res://scenes/main_menu.tscn"
const GIVE_UP_MS := 90000       ## 이만큼 다시 두드려도 안 되면 그만
const ANSWER_MS := 25000        ## 방에는 들어갔는데 방장이 대답이 없음

var busy := false
var _no := 0
var _got := ""                  ## 이번 두드림의 결과
var _joined_at := 0
var _tries: Array = []          ## 다시 시작한 때들 (끝없이 되풀이하지 않게)
var _scr: Control
var _quit: Button


func _ready() -> void:
	layer = 125
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_scr = load("res://scripts/ui/loading_screen.gd").new()
	add_child(_scr)
	_quit = RuleDialog.plate_button(tr("Stop rejoining"), Vector2(230, 56), 20)
	add_child(_quit)
	_quit.pressed.connect(cancel)
	Net.message.connect(_on_msg)
	Net.failed.connect(func(why: String) -> void: _got = why)
	Net.joined.connect(func(_c: String, _i: int) -> void: _joined_at = Time.get_ticks_msec())
	Net.disconnected.connect(func() -> void: _got = "lost")
	Net.room_closed.connect(func() -> void: _got = "closed")


func _process(_d: float) -> void:
	if visible:
		var v := get_viewport().get_visible_rect().size
		_quit.position = Vector2((v.x - _quit.size.x) * 0.5, v.y - 130.0)


func _open(note: String) -> void:
	if not visible:
		_scr.open(tr("REJOINING"))
	_scr.note = note
	_quit.text = tr("Stop rejoining")
	_quit.visible = true
	visible = true


## 보드가 따라잡는 동안 (0 ~ 1)
func follow(p: float, note: String) -> void:
	if not busy:
		return
	_open(note)
	_scr.progress = p


## 따라잡음 · 방으로 돌아옴 · 그만둠
func done() -> void:
	_no += 1
	busy = false
	visible = false


func cancel() -> void:
	Audio.play("back")
	_give_up("")


func _give_up(msg: String) -> void:
	done()
	if msg != "" and OS.is_debug_build():
		print("REJOIN gave up: ", msg)
	Settings.set_last_room("")
	Net.leave()
	GameState.restore_offline()
	GameState.rejoining = false
	GameState.board_online = false
	var sc := get_tree().current_scene
	if sc != null and sc.name == "MainMenu" and not Net.hold:
		if msg != "":
			sc._toast(tr(msg))
		if String(sc._current) != "main":
			sc._show_page("main")
		return
	GameState.return_to = "toast:" + msg if msg != "" else ""
	GameState.goto_scene(MAIN_MENU)


## 같은 방에 다시 들어가기. 부르는 쪽이 메인화면으로 보내고 있거나 이미 메인화면이어야 함
func begin(code: String) -> void:
	if code == "":
		return
	var now := Time.get_ticks_msec()
	_tries = _tries.filter(func(t: int) -> bool: return now - t < 240000)
	_tries.append(now)
	_no += 1
	var my := _no
	busy = true
	_open(tr("Connecting…"))
	_scr.progress = 0.05
	if OS.is_debug_build():
		print("REJOIN begin ", code)
	var tree := get_tree()
	while my == _no:
		var sc := tree.current_scene
		if sc != null and sc.name == "MainMenu" and not Net.hold and sc.get("_busy") == false:
			break
		await tree.process_frame
	if my != _no:
		return
	if _tries.size() > 5:
		_give_up("Lost connection to the server.")
		return
	var m := tree.current_scene
	m._open_join_page()
	m._join_edit.text = code
	var t0 := Time.get_ticks_msec()
	while my == _no:
		_got = ""
		_joined_at = 0
		GameState.my_profile = GameState.profile(0)
		Net.join_room(code)
		while my == _no and _got == "":
			if _joined_at > 0 and Time.get_ticks_msec() - _joined_at > ANSWER_MS:
				_got = "silent"
			await tree.process_frame
		if my != _no:
			return
		if OS.is_debug_build():
			print("REJOIN answer ", _got)
		match _got:
			"ok":
				return      # 보드가 이어서 follow · done 을 부름
			"lobby":
				done()
				return
			"wait":
				_got = ""      # 판이 끝나기를 기다림 → 로비 소식이 오거나 방이 닫히면 이어짐
				while my == _no and _got == "":
					await tree.process_frame
				if _got == "lobby":
					done()
					return
			"no_room", "closed", "playing", "old_ver", "silent":
				_give_up({"no_room": "That room is gone.", "closed": "The host closed the room.", "playing": "That game has already started.",
					"old_ver": "The host has a different version of the game. You both need the same DeepParty.exe.", "silent": "The host isn't answering."}[_got])
				return
		if my != _no:
			return
		if Time.get_ticks_msec() - t0 > GIVE_UP_MS:
			_give_up("That room is full." if _got == "full" else "Lost connection to the server.")
			return
		Net.leave()
		await tree.create_timer(3.0, true, false, true).timeout      # 자리가 아직 안 비었거나(서버가 옛 연결을 정리하는 중) 연결이 안 됨 → 잠깐 뒤 다시


func _on_msg(_from: int, d: Dictionary) -> void:
	if not Net.is_guest():
		return
	match String(d.get("k", "")):
		"re_ok", "re_hall":
			_got = "ok"
			_no += 1 if not busy else 0
			busy = true
			_open(tr("Catching up with your friends…"))
			var ps: Array = d.get("players", [])
			for i in GameState.MAX_PLAYERS:
				GameState.players[i] = GameState.clean_slot(ps[i]) if i < ps.size() and typeof(ps[i]) == TYPE_DICTIONARY else {}
			GameState.my_slot = int(d.get("slot", 1))
			GameState.set_mode(int(d.get("mode", 0)))
			if String(d["k"]) == "re_hall":
				Settings.set_last_room(Net.code)
				GameState.goto_scene("res://scenes/minigame_hall.tscn")
				done()
				return
			GameState.selected_board = String(d.get("board", "sunken_island"))
			GameState.board_seed = int(d.get("seed", 1))
			GameState.board_online = true
			if int(d.get("lim", 0)) > 0:
				GameState.debug_round_limit = int(d["lim"])
			GameState.rejoining = true
			GameState.goto_scene(String(d.get("scene", "res://scenes/board.tscn")), GameState.selected_board)
		"re_wait":
			_got = "wait"
			if busy:
				_open(tr("This game is almost over. You'll join the room when it ends."))
		"lobby", "playing", "old_ver", "full":
			_got = String(d["k"])
		"go_board":      # 판이 끝나기를 기다리는 사이 방장이 [다시 하기] → 새 판으로 바로 (메뉴 · 보드가 이어받음)
			if busy:
				done()
