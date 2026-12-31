extends Node
## 게임패드. 게임은 키보드 · 마우스로만 만들어져 있어서, 패드를 누르면 같은 일을 하는 키 · 마우스로 바꿔서 넣어 줌
## (화면마다 따로 손대지 않아도 되고, 새 화면 · 새 미니게임도 저절로 됨).
##
##   메뉴 · 보드     왼쪽 스틱 = 손가락(커서)  A = 누르기 / 주사위  B = 뒤로 · 메뉴(ESC)  십자 = 고르기
##                   X = 가방(E)  Y = 팀원 돕기(H)  LB = 감정 표현(누르고 스틱)  RB = 내 말  오른쪽 스틱 = 둘러보기  LT/RT = 멀리/가까이  START = 메뉴
##   키 미니게임     왼쪽 스틱 · 십자 = WASD  A = 스페이스  X · B = E  LB/RB = 왼쪽/오른쪽 (번갈아 누르기)
##   마우스 미니게임  왼쪽 스틱 = 커서  A · RT = 누르기 / 물총: 오른쪽 스틱 = 겨누기, RT · RB = 쏘기
##
## 화면에 보이는 [SPACE] 같은 키 글자는 패드를 쓰는 동안 [A] 처럼 바뀜 (HudStyle.keycap)

signal changed            ## 패드 ↔ 키보드 · 마우스로 바뀜

const DEAD := 0.22
const SPEED := 1250.0     ## 커서 빠르기 (화면 높이 1080 기준 px/초)
const NAMES := {"SPACE": "A", "E": "X", "H": "Y", "TAB": "RB", "T": "LB", "ESC": "B", "RIGHT DRAG": "R-STICK", "G": "Y"}

var on := false           ## 지금 패드로 하는 중
var game: Node = null     ## 진행 중인 미니게임 (minigame_base 가 알려 줌)

var _axis := {}           ## 축 → 값
var _keys := {}           ## 누르고 있는 가짜 키 → true
var _nav := ""            ## "cursor" 스틱으로 커서를 옮긴 뒤 / "focus" 십자로 고르는 중 / ""
var _pos := Vector2.ZERO
var _sent: Array = []     ## 넣은 가짜 입력 [표시, 때]
var _trail: Array = []    ## 최근에 옮겨 놓은 커서 자리들 (화면이 버벅일 때 늦게 오는 마우스 소식을 알아보려고)
var _fake_at := 0         ## 마지막으로 가짜 입력을 넣은 때
var _click := false
var _moved_at := 0        ## 마지막으로 스틱 커서를 움직인 때
var _trig := {}           ## 방아쇠 → 눌림
var _zoom_t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -50
	# 왼쪽 스틱이 메뉴 고르기까지 같이 움직이지 않게 (고르기는 십자만)
	for a in ["ui_left", "ui_right", "ui_up", "ui_down"]:
		for e in InputMap.action_get_events(a):
			if e is InputEventJoypadMotion:
				InputMap.action_erase_event(a, e)
	Input.joy_connection_changed.connect(func(_d: int, there: bool) -> void:
		if not there and Input.get_connected_joypads().is_empty():
			_let_go()
			_set_on(false))


## 화면의 키 글자 → 패드 단추 이름
func key_name(key: String) -> String:
	return String(NAMES.get(key, key)) if on else key


func rumble(power: float, time: float) -> void:
	if on:
		for d in Input.get_connected_joypads():
			Input.start_joy_vibration(d, clampf(power * 0.8, 0.0, 1.0), clampf(power, 0.0, 1.0), time)


func _set_on(v: bool) -> void:
	if v == on:
		return
	on = v
	if not v:
		_nav = ""
	for k in get_tree().get_nodes_in_group("keycap"):
		(k as Label).text = key_name(String(k.get_meta("key")))
	changed.emit()


# ── 지금 어떤 화면인지 ───────────────────────────────────────
func _blocked() -> bool:
	return Net.menu_open or get_tree().paused


func _in_game() -> bool:
	return is_instance_valid(game) and game.is_inside_tree() and bool(game.playing) and not _blocked()


func _key_game() -> bool:
	return _in_game() and not String(game.controls) in ["MOUSE", "MOUSE_MOVE"]


func _wheel() -> Node:
	var sc := get_tree().current_scene
	var l = sc.get("_emotes") if sc else null
	return l.wheel if l is Node and l.wheel.visible else null


## 십자로 단추를 골라 다니는 화면 (메인 메뉴 · ESC 메뉴)
func _focus_screen() -> bool:
	var sc := get_tree().current_scene
	return _blocked() or (sc != null and sc.name == "MainMenu")


# ── 단추 ─────────────────────────────────────────────────────
func _input(e: InputEvent) -> void:
	if e is InputEventJoypadMotion:
		_axis[e.axis] = e.axis_value
		if absf(e.axis_value) > 0.4:
			_set_on(true)
		if e.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
			var down: bool = e.axis_value > (0.35 if _trig.get(e.axis, false) else 0.55)
			if down != bool(_trig.get(e.axis, false)):
				_trig[e.axis] = down
				_trigger(e.axis == JOY_AXIS_TRIGGER_RIGHT, down)
		get_viewport().set_input_as_handled()
		return
	var b := e as InputEventJoypadButton
	if b == null:
		# 진짜 키보드 · 마우스를 쓰면 되돌림. 방금 내가 넣은 가짜 입력은 빼고 (장치 번호를 따로 붙이면 ui_accept 같은 기본 동작이 못 알아들음)
		if not on or _is_mine(e) or Time.get_ticks_msec() - _fake_at < 150:
			return
		var mm := e as InputEventMouseMotion
		if e is InputEventKey or e is InputEventMouseButton or (mm and mm.relative.length() > 2.0 and not _trail.any(func(q: Vector2) -> bool: return q.distance_to(mm.position) < 6.0)):      # 내가 옮긴 커서 자리에서 늦게 온 소식은 빼고
			_set_on(false)
		return
	_set_on(true)
	if _button(b.button_index, b.pressed):
		get_viewport().set_input_as_handled()


## 내가 넣은 가짜 키 · 클릭이 돌아온 것인지 (화면이 버벅이면 한참 뒤에 오기도 함)
func _is_mine(e: InputEvent) -> bool:
	var tag := _tag(e)
	if tag == "":
		return false
	var now := Time.get_ticks_msec()
	_sent = _sent.filter(func(a: Array) -> bool: return now - int(a[1]) < 5000)
	for i in _sent.size():
		if _sent[i][0] == tag:
			_sent.remove_at(i)
			return true
	return false


func _tag(e: InputEvent) -> String:
	if e is InputEventKey:
		return "k%d%s" % [(e as InputEventKey).keycode, e.pressed]
	if e is InputEventMouseButton:
		return "m%d%s" % [(e as InputEventMouseButton).button_index, e.pressed]
	return ""


## 다뤘으면 true (false 면 고도가 원래대로: 십자로 단추 고르기)
func _button(i: int, down: bool) -> bool:
	if Net.typing:
		if i == JOY_BUTTON_B and down:
			_tap(KEY_ESCAPE)
		return true
	var keys := _key_game()
	match i:
		JOY_BUTTON_A:
			if _wheel():
				if down and _wheel().hot >= 0:
					_wheel().choose(_wheel().hot)
				return true
			if keys:
				_key(KEY_SPACE, down)
				return true
			# 커서를 쓰던 중이면 누르기, 아니면 스페이스 (주사위 · 다음 · 메뉴에서 고른 단추 누르기)
			if not down:
				if _click:
					_mouse(false)
				_key(KEY_SPACE, false)
			elif _in_game() or _pointing():
				_mouse(true)
			else:
				_key(KEY_SPACE, true)
			return true
		JOY_BUTTON_B:
			if keys:
				_key(KEY_E, down)
			elif down:
				_tap(KEY_ESCAPE)
			return true
		JOY_BUTTON_X:
			_key(KEY_E, down)
			return true
		JOY_BUTTON_Y:
			if down:
				_tap(KEY_H)
				_tap(KEY_G)
			return true
		JOY_BUTTON_START:
			if down:
				_tap(KEY_ESCAPE)
			return true
		JOY_BUTTON_LEFT_SHOULDER:
			_key(KEY_A if keys else KEY_T, down)
			return true
		JOY_BUTTON_RIGHT_SHOULDER:
			if keys and String(game.controls) == "KEYS_MOUSE":
				_mouse(down)
			elif keys:
				_key(KEY_D, down)
			elif down:
				_tap(KEY_TAB)
			return true
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN:
			if _focus_screen():
				if down:
					_nav = "focus"
					_first_focus()
				return false
			_nav = ""
			_key({JOY_BUTTON_DPAD_LEFT: KEY_LEFT, JOY_BUTTON_DPAD_RIGHT: KEY_RIGHT, JOY_BUTTON_DPAD_UP: KEY_UP, JOY_BUTTON_DPAD_DOWN: KEY_DOWN}[i], down)
			return true
	return true


## 커서로 뭔가를 가리키는 중인지: 단추 위에 있거나, 방금(2.5 초 안에) 스틱으로 옮겼으면.
## 아니면 A 는 스페이스 (한참 전에 쓰던 커서가 엉뚱한 데 놓여 있어도 주사위 · 준비 완료가 눌리게)
func _pointing() -> bool:
	if _nav != "cursor":
		return false
	var h := get_viewport().gui_get_hovered_control()
	return (h is BaseButton and not (h as BaseButton).disabled) or Time.get_ticks_msec() - _moved_at < 2500


func _trigger(right: bool, down: bool) -> void:
	if _in_game():
		if right:
			_mouse(down)
		elif _key_game():
			_key(KEY_SPACE, down)


## 십자를 눌렀는데 아무 단추도 안 골라져 있으면 하나 골라 줌
func _first_focus() -> void:
	var f := get_viewport().gui_get_focus_owner()
	if f != null and f.is_visible_in_tree():
		return
	var root: Node = get_tree().current_scene
	if root and root.get("_pause") is Control and (root.get("_pause") as Control).visible:
		root = root.get("_pause")
	for c in root.find_children("*", "BaseButton", true, false):
		var b := c as BaseButton
		if b.is_visible_in_tree() and not b.disabled and b.focus_mode != Control.FOCUS_NONE:
			b.grab_focus()
			return


# ── 스틱 ─────────────────────────────────────────────────────
func _stick(x: int, y: int) -> Vector2:
	var v := Vector2(float(_axis.get(x, 0.0)), float(_axis.get(y, 0.0)))
	var n := v.length()
	return Vector2.ZERO if n < DEAD else v / n * minf((n - DEAD) / (1.0 - DEAD), 1.0)


func _process(delta: float) -> void:
	delta = minf(delta / maxf(Engine.time_scale, 0.01), 0.05)      # 잠깐 멈칫해도 커서가 휙 튀지 않게
	if not on:
		if not _keys.is_empty():
			_let_go()
		return
	var l := _stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
	var r := _stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
	var w := _wheel()
	if w:
		if l.length() > 0.4:      # 스틱을 놓아도 마지막으로 가리킨 칸은 그대로
			w.aim(l)
		return
	if _key_game():
		_walk(l)
		if String(game.controls) == "KEYS_MOUSE" and r.length() > 0.25 and game.has_method("pad_origin"):
			_warp(game.pad_origin() + r.normalized() * 300.0)
		return
	_walk(Vector2.ZERO)
	if l != Vector2.ZERO:
		_nav = "cursor"
		_moved_at = Time.get_ticks_msec()
		var here := get_viewport().get_mouse_position()
		if here.distance_to(_pos) > 3.0:
			_pos = here
		var slow := 1.0
		var hov := get_viewport().gui_get_hovered_control()
		if hov is BaseButton:      # 단추 위에서는 천천히 (지나치지 않게)
			slow = 0.5
		_warp(_pos + l * l.length() * SPEED * slow * delta)
	var sc := get_tree().current_scene
	if sc == null or _blocked() or _in_game() or not sc.has_method("_cam_wheel"):
		return
	if r != Vector2.ZERO:
		if sc._cam_turns():
			sc._cam_orbit(r * delta * 620.0)
		else:
			sc._cam_pan(-r * delta * 900.0)
	var z := float(_axis.get(JOY_AXIS_TRIGGER_RIGHT, 0.0)) - float(_axis.get(JOY_AXIS_TRIGGER_LEFT, 0.0))
	if absf(z) > 0.3:
		_zoom_t -= delta
		if _zoom_t <= 0.0:
			_zoom_t = 0.09
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_WHEEL_UP if z > 0.0 else MOUSE_BUTTON_WHEEL_DOWN
			ev.pressed = true
			sc._cam_wheel(ev)


## 스틱 → WASD (여덟 방향)
func _walk(v: Vector2) -> void:
	for k: Array in [[KEY_A, -v.x], [KEY_D, v.x], [KEY_W, -v.y], [KEY_S, v.y]]:
		var held: bool = _keys.has([k[0], 1])
		var want: bool = float(k[1]) > (0.3 if held else 0.42)
		if want != held:
			if want:
				_keys[[k[0], 1]] = true
			else:
				_keys.erase([k[0], 1])
			_send(k[0], want)


# ── 가짜 입력 ────────────────────────────────────────────────
func _send(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	_fake_at = Time.get_ticks_msec()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	_sent.append([_tag(e), Time.get_ticks_msec()])
	Input.parse_input_event(e)


func _key(code: Key, down: bool) -> void:
	if down == _keys.has(code):
		return
	if down:
		_keys[code] = true
	else:
		_keys.erase(code)
	_send(code, down)


func _tap(code: Key) -> void:
	_send(code, true)
	_send(code, false)


func _let_go() -> void:
	for k in _keys.keys():
		_send(k[0] if typeof(k) == TYPE_ARRAY else k, false)
	_keys.clear()
	if _click:
		_mouse(false)


func _mouse(down: bool) -> void:
	if down == _click:
		return
	_click = down
	var e := InputEventMouseButton.new()
	_fake_at = Time.get_ticks_msec()
	e.button_index = MOUSE_BUTTON_LEFT
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	e.pressed = down
	e.position = get_viewport().get_final_transform() * get_viewport().get_mouse_position()
	e.global_position = e.position
	_sent.append([_tag(e), Time.get_ticks_msec()])
	Input.parse_input_event(e)


func _warp(p: Vector2) -> void:
	var vs := get_viewport().get_visible_rect().size
	_pos = p.clamp(Vector2(2, 2), vs - Vector2(2, 2))
	_fake_at = Time.get_ticks_msec()
	_trail.append(_pos)
	if _trail.size() > 8:
		_trail.pop_front()
	get_viewport().warp_mouse(_pos)
