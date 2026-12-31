extends Node
## 점검용: 가짜 게임패드 입력으로 메뉴 → 보드 → 미니게임까지 실제로 되는지 (진짜 패드와 같은 이벤트를 넣음)

var bad := 0
var _last_h := ""


func ok(what: String, yes: bool, info: Variant = "") -> void:
	print("PADTEST %s %s %s" % ["OK  " if yes else "FAIL", what, info])
	if not yes:
		bad += 1


func btn(i: int, hold := 0.06) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = i
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().create_timer(hold, true, false, true).timeout


func hold(i: int, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = i
	e.pressed = down
	Input.parse_input_event(e)
	await get_tree().process_frame


func stick(x: float, y: float, right := false) -> void:
	for k in [[JOY_AXIS_RIGHT_X if right else JOY_AXIS_LEFT_X, x], [JOY_AXIS_RIGHT_Y if right else JOY_AXIS_LEFT_Y, y]]:
		var e := InputEventJoypadMotion.new()
		e.axis = k[0]
		e.axis_value = k[1]
		Input.parse_input_event(e)


func sec(t: float) -> void:
	await get_tree().create_timer(t, true, false, true).timeout
	for i in 4:      # 화면을 띄운 시험은 아주 느려서 (초당 1~2 장)
		await get_tree().process_frame


## 스틱으로 커서를 그 단추까지 (사람처럼 방향을 보며)
func cursor_to(at: Vector2, limit := 60.0) -> float:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < limit * 1000.0:
		var d := at - get_viewport().get_mouse_position()
		if d.length() < 9.0:
			break
		var v := d.normalized() * clampf(d.length() / 220.0, 0.36, 1.0)
		stick(v.x, v.y)
		await get_tree().process_frame
	stick(0, 0)
	await sec(0.1)
	return (at - get_viewport().get_mouse_position()).length()


func run() -> int:
	var tree := get_tree()
	tree.change_scene_to_file("res://scenes/main_menu.tscn")
	while tree.current_scene == null or tree.current_scene.name != "MainMenu":
		await tree.process_frame
	var m: Node = tree.current_scene
	while m._busy or m._current != "main":
		await tree.process_frame
	await sec(1.0)
	# 십자로 고르고 A
	await btn(JOY_BUTTON_DPAD_DOWN)
	ok("십자 아래 = 두 번째 단추", m._main_buttons[1].has_focus())
	ok("패드로 바뀜", Pad.on)
	await btn(JOY_BUTTON_DPAD_UP)
	await btn(JOY_BUTTON_A)
	await sec(1.2)
	ok("A = 플레이", m._current == "mode", m._current)
	await btn(JOY_BUTTON_B)
	await sec(1.2)
	ok("B = 뒤로", m._current == "main", m._current)
	await btn(JOY_BUTTON_A)
	await sec(1.2)
	await btn(JOY_BUTTON_DPAD_DOWN)
	ok("십자로 2대2", m._mode_buttons[1].has_focus())
	await btn(JOY_BUTTON_DPAD_DOWN)
	ok("협동전은 건너뜀", not m._mode_buttons[2].has_focus() and m._mode_buttons[2].disabled)
	await btn(JOY_BUTTON_DPAD_UP)
	await btn(JOY_BUTTON_DPAD_UP)
	await btn(JOY_BUTTON_A)
	await sec(1.2)
	ok("개인전 대기실", m._current == "lobby" and GameState.selected_mode == 0, m._current)
	# 스틱 커서로 단추 누르기 (화면이 있을 때만: 창 없는 실행에서는 커서가 안 움직임)
	if DisplayServer.get_name() != "headless":
		var add: Control = null
		for b in m._pages["lobby"].find_children("*", "Button", true, false):
			if String(b.text) == "+ ADD CPU" and b.is_visible_in_tree():
				add = b
				break
		ok("CPU 추가 단추가 있음", add != null)
		if add:
			var off := await cursor_to(add.get_global_rect().get_center())
			ok("스틱으로 커서 옮기기", off < 14.0, off)
			await btn(JOY_BUTTON_A)
			await sec(0.5)
			ok("커서 + A = 누르기", GameState.filled_count() == 2, GameState.filled_count())
	else:
		m._lobby_add_cpu(1)
	m._lobby_add_cpu(2)
	GameState.set_mode(0)
	GameState.selected_board = "palm_shore"
	GameState.goto_scene("res://scenes/beach_race.tscn", "palm_shore")
	while tree.current_scene == null or not ("rig_minigame" in tree.current_scene):
		await tree.process_frame
	if OS.get_environment("MG_ID") != "":
		tree.current_scene.rig_minigame = OS.get_environment("MG_ID")
	var g: Node = null
	while g == null or not ("_intro_done" in g) or not g._intro_done:
		await tree.process_frame
		g = tree.current_scene
	# 감정 표현: LB 누르고 스틱 → 놓기
	var t0 := Time.get_ticks_msec()
	while not g._emotes.ready_now() and Time.get_ticks_msec() - t0 < 60000:
		await tree.process_frame
	await hold(JOY_BUTTON_LEFT_SHOULDER, true)
	await sec(0.1)
	ok("LB = 감정 표현 바퀴", g._emotes.wheel.visible)
	stick(1.0, 0.5)
	await sec(0.2)
	ok("스틱으로 칸 고르기", g._emotes.wheel.hot == 2, g._emotes.wheel.hot)
	stick(0, 0)
	await sec(0.35)
	print("PADTEST   before ", [g._emotes.wheel.visible, g._emotes.wheel._by_hold, g._emotes.wheel.slots, g._emotes._last, Time.get_ticks_msec()])
	await hold(JOY_BUTTON_LEFT_SHOULDER, false)
	await sec(0.1)
	ok("놓으면 표현함", g._emotes._on.has(0) and not g._emotes.wheel.visible, [g._emotes._on, g._emotes.ready_now(), g._emotes._key, g._emotes.wheel.hot, Pad._keys])
	# 미니게임: 소개 → 준비 → 스틱으로 움직이기
	t0 = Time.get_ticks_msec()
	while Pad.game == null and Time.get_ticks_msec() - t0 < 120000:
		var intro := _intro()
		if intro and intro.get("_ready_state") != null and not bool(intro._ready_state.get(0, true)):
			await btn(JOY_BUTTON_A)
			print("PADTEST   ready? ", [intro._ready_state, Pad._nav, Pad._in_game(), g.shot_hint, Net.typing])
		await sec(0.4)
		if String(g.shot_hint) != _last_h:
			_last_h = String(g.shot_hint)
			print("PADTEST   hint ", _last_h, " ", (Time.get_ticks_msec() - t0) / 1000.0, " ", Pad.game)
	ok("미니게임 시작", Pad.game != null, Pad.game.game_id if Pad.game and "game_id" in Pad.game else "")
	if Pad.game and Pad._key_game():
		stick(-1.0, 0.0)
		await sec(0.3)
		ok("스틱 왼쪽 = A 키", Input.is_physical_key_pressed(KEY_A) and not Input.is_physical_key_pressed(KEY_D))
		stick(0.7, 0.7)
		await sec(0.3)
		ok("스틱 대각선 = D + S", Input.is_physical_key_pressed(KEY_D) and Input.is_physical_key_pressed(KEY_S) and not Input.is_physical_key_pressed(KEY_A))
		stick(0, 0)
		await sec(0.2)
		ok("놓으면 멈춤", not Input.is_physical_key_pressed(KEY_D) and not Input.is_physical_key_pressed(KEY_S))
		await hold(JOY_BUTTON_A, true)
		ok("A = 스페이스", Input.is_physical_key_pressed(KEY_SPACE))
		await hold(JOY_BUTTON_A, false)
		ok("A 놓기", not Input.is_physical_key_pressed(KEY_SPACE))
	if DisplayServer.get_name() != "headless" and Pad.game and "controls" in Pad.game:
		var mg: Node = Pad.game
		if String(mg.controls) == "KEYS_MOUSE":
			var got := []
			for v: Vector2 in [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)]:
				stick(v.x, v.y, true)
				await sec(1.2)
				got.append((get_viewport().get_mouse_position() - mg.pad_origin()).normalized().dot(v))
			stick(0, 0, true)
			ok("오른쪽 스틱 = 겨누기", got.all(func(x: float) -> bool: return x > 0.9), got)
			var am := int(mg._ammo.get(0, 0))
			await btn(JOY_BUTTON_A)
			await sec(0.6)
			print("PADTEST   펌프 ", am, " → ", mg._ammo.get(0, 0))
		elif String(mg.controls) == "MOUSE":
			var at := get_viewport().get_visible_rect().size * Vector2(0.3, 0.6)
			var off := await cursor_to(at)
			ok("미니게임에서 커서 옮기기", off < 14.0, off)
			await hold(JOY_BUTTON_A, true)
			await sec(0.05)
			ok("A = 마우스 누름", Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
			await hold(JOY_BUTTON_A, false)
			await sec(0.05)
			ok("떼면 놓음", not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
	await btn(JOY_BUTTON_START)
	await sec(0.3)
	print("PADTEST done bad=%d" % bad)
	return bad


func _intro() -> Node:
	for n in get_tree().root.find_children("*", "Control", true, false):
		if n.get("_ready_state") != null:
			return n
	return null
