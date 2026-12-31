extends Node
## 점검용 가짜 플레이어: 자동 진행을 켜지 않고, 화면에 보이는 버튼 · 칸을 진짜 마우스 / 키보드처럼 누름.
## (자동 진행은 사람이 누르는 길을 지나지 않아서 온라인에서만 나는 오류를 못 잡았음)

var rng := RandomNumberGenerator.new()
var tag := "?"
var _t := 0.6
var _held := []
var _hold_t := 0.0
var pace := 0.45
var _say := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.randomize()
	get_window().size = Vector2i(1920, 1080)
	Net.chatted.connect(func(from: int, d: Dictionary) -> void: print("CHATGOT %s from=%d %s" % [tag, from, d]))


func _process(delta: float) -> void:
	_hold_t -= delta
	if _hold_t <= 0.0:
		for k in _held:
			_key(k, false)
		_held.clear()
	_t -= delta
	if _t > 0.0:
		return
	_t = pace * rng.randf_range(0.5, 1.8)
	var sc := get_tree().current_scene
	if sc == null or GameState.rejoin.visible:      # 다시 들어가는 화면의 [그만두기] 는 누르지 않음
		return
	if Net.typing:      # 채팅창이 열렸으면 글을 쓰고 보냄 (SPACE · 숫자 · W 가 게임으로 새지 않는지도 같이)
		var wait0 = sc.get("_awaiting_roll")
		for ch in "w 1 안녕 %d" % (Time.get_ticks_msec() / 1000):
			_type(ch)
		await get_tree().process_frame
		if Net.typing and wait0 != sc.get("_awaiting_roll"):
			print("CHATLEAK ", tag)
		_key(KEY_ENTER, true)
		_key(KEY_ENTER, false)
		_t = 0.3
		return
	# 가끔 감정 표현 (모두의 화면에 똑같이 보이는지 "EMOTE" 기록으로 비교)
	if "_emotes" in sc and sc._emotes != null and rng.randf() < 0.06 and sc._emotes.ready_now():
		sc._emotes._mine(GameState.EMOTES[rng.randi() % GameState.EMOTES.size()])
	# 움직이는 미니게임: 아무 방향으로 달리기 · 뛰기
	if _held.is_empty():
		for k in [[KEY_W, KEY_S], [KEY_A, KEY_D]]:
			if rng.randf() < 0.7:
				_held.append(k[rng.randi() % 2])
		if rng.randf() < 0.35:
			_held.append(KEY_SPACE)
		for k in _held:
			_key(k, true)
		_hold_t = rng.randf_range(0.3, 1.1)
	if "_picking_tile" in sc and sc._picking_tile:
		_pick_tile(sc)
		return
	if sc.name == "MainMenu" and OS.get_environment("REMATCH") != "":      # 대기실에서 새 판을 또 시작하지 않게
		return
	if Net.is_host() and is_instance_valid(sc.get("_result")) and GameState.debug_again < int(OS.get_environment("REMATCH")):      # 시험: 방장은 꼭 [다시 하기]
		_click(_center(sc._again_btn))
		return
	var bs := []
	_buttons(get_tree().root, bs)
	_say += 1
	if _say % 40 == 0:      # 막혔을 때 어디서 막혔는지 보기
		var info := []
		for n in get_tree().root.find_children("*", "Control", true, false):
			if n.get("_ready_state") != null:
				info.append(str(n._ready_state))
		print("MONKEY %s buttons=%s intro=%s dec=%s peers=%s" % [tag, bs.map(func(x): return (String(x.get("text")) if "text" in x else String(x.name)) + str(_center(x))), info, sc.get("_dec_q"), Net.peers])
	if not bs.is_empty():
		_click(_center(bs[rng.randi() % bs.size()]))
	elif rng.randf() < 0.25:
		var k: int = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_ENTER][rng.randi() % 5]
		_key(k, true)
		_key(k, false)
	else:
		_click(Vector2(rng.randf(), rng.randf()) * get_viewport().get_visible_rect().size)


func _center(c: Control) -> Vector2:
	return c.get_global_transform_with_canvas() * (c.size * 0.5)


func _buttons(n: Node, out: Array) -> void:
	if n is CanvasItem and not (n as CanvasItem).visible:
		return
	if n is CanvasLayer and not (n as CanvasLayer).visible:
		return
	if n is SubViewport:
		return
	if n is BaseButton and not (n as BaseButton).disabled and (n as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
		var w := String(n.get("text")) if "text" in n else ""
		if not (w in ["EXIT", "LEAVE", "QUIT", "BACK", "MENU", "LOBBY"]) and not n.name.to_lower().contains("exit"):
			out.append(n)
	for c in n.get_children():
		_buttons(c, out)


func _pick_tile(sc: Node) -> void:
	var ids := []
	for i in sc.world.spaces.size():
		if i == sc.world.start_index or not sc.world.in_play(i) or i in sc._pick_block or (not sc._pick_allowed.is_empty() and not i in sc._pick_allowed):
			continue
		var wp: Vector3 = sc.world.spaces[i]["pos"]
		if sc._camera.is_position_behind(wp):
			continue
		var at: Vector2 = sc._camera.unproject_position(wp)
		if get_viewport().get_visible_rect().grow(-20).has_point(at):
			ids.append(at)
	if not ids.is_empty():
		_click(ids[rng.randi() % ids.size()])


func _type(ch: String) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = KEY_SPACE if ch == " " else OS.find_keycode_from_string(ch.to_upper())
		e.physical_keycode = e.keycode
		e.unicode = ch.unicode_at(0)
		e.pressed = down
		Input.parse_input_event(e)


func _key(k: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)


func _click(at: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = at
	m.global_position = at
	get_viewport().push_input(m, true)
	for down in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = down
		b.position = at
		b.global_position = at
		get_viewport().push_input(b, true)
