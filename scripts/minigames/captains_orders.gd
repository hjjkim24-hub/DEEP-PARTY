extends "res://scripts/minigames/minigame_3d.gd"
## 선장의 명령 (방향키 · WASD): 선장 앵무새가 "돛 올려! 엎드려! 좌현! 우현!" 순서를 외쳐요.
## 다 외치면 그 순서대로 방향키를 눌러 따라 하기. 판마다 명령이 하나씩 늘어나고(앞부분은 그대로),
## 틀리거나 시간이 지나면 바다로 풍덩 탈락. 마지막까지 남은 사람이 승리 (같은 판에 함께 떨어지면 공동 순위).

const START_LEN := 3
const MAX_LEN := 11
const DIRS := ["up", "down", "left", "right"]
const WORDS := {"up": "HOIST!", "down": "DUCK!", "left": "PORT!", "right": "STARBOARD!"}
const ARROWS := {"up": "↑", "down": "↓", "left": "←", "right": "→"}
const PARROT_Y := 2.26

var _phase := "idle"          ## idle · show · input · judge · done
var _seq: Array = []
var _len := 0
var _prog := {}               ## slot → 이번 판에 맞게 누른 수
var _done_round := {}         ## slot → 이번 판을 다 맞힘
var _out := {}                ## slot → 떨어진 판 * 100 + 맞힌 수 (공동 순위 판정)
var _input_left := 0.0
var _rows := {}               ## slot → {pawn, x}
var _parrot: Node3D
var _wing_l: Node3D
var _wing_r: Node3D
var _bubble: Label
var _seq_bar: HBoxContainer
var _timer_bar: ProgressBar
var _cpu := {}                ## slot → 다음 누를 시각
var _clock := 0.0


func _init() -> void:
	auto_bake = true
	title = "CAPTAIN'S ORDERS"
	how_to = "The captain's parrot shouts a string of orders - watch closely! Then repeat them in the same order with the arrow keys. Every round adds one more order. One wrong move or too slow and you're overboard. Last sailor on deck wins!"
	goal = "Be the last sailor on deck!"
	controls = "ROWS"
	control_rows = [[[["↑", "↓", "←", "→"], ["W", "S", "A", "D"]], "Repeat the orders"]]
	duration = 999.0
	show_timer = false


# ── 무대: 해 질 녘 갑판, 돛대 위 앵무새 ─────────────────────
func _build_stage() -> void:
	env_sea_day()
	sun.rotation_degrees = Vector3(-24, 205, 0)
	sun.light_color = Color(1.0, 0.82, 0.62)
	ocean(-1.6, 220.0, 0.0)
	cam.fov = 46.0
	cam.position = Vector3(0, 3.0, 8.0)
	cam.look_at(Vector3(0, 1.75, -1.0))
	# 갑판 (가로 널빤지) + 앞 난간 + 뒤 난간
	var deck := box(Vector3(17, 0.4, 8), wood_mat(Color(0.5, 0.35, 0.21), Vector3(1, 0, 0), 0.05), Vector3(0, -0.2, 0))
	deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rail_m := wood_mat(Color(0.38, 0.24, 0.13), Vector3(1, 0, 0), 0.05)
	for z: float in [-3.8]:
		box(Vector3(17, 0.12, 0.16), rail_m, Vector3(0, 1.0, z))
		for k in 13:
			box(Vector3(0.12, 1.0, 0.12), rail_m, Vector3(-8.0 + k * 1.333, 0.5, z))
	# 돛대 + 활대 + 접힌 돛
	var mast := CylinderMesh.new()
	mast.top_radius = 0.16
	mast.bottom_radius = 0.22
	mast.height = 9.0
	add_mesh(mast, wood_mat(Color(0.42, 0.28, 0.16), Vector3(0, 1, 0), 0.05), Vector3(0, 4.3, -2.6))
	var yard := CylinderMesh.new()
	yard.top_radius = 0.09
	yard.bottom_radius = 0.09
	yard.height = 7.0
	add_mesh(yard, wood_mat(Color(0.42, 0.28, 0.16), Vector3(0, 1, 0), 0.05), Vector3(0, 6.4, -2.6), Basis(Vector3.FORWARD, PI / 2))
	var furl := CylinderMesh.new()
	furl.top_radius = 0.26
	furl.bottom_radius = 0.26
	furl.height = 6.4
	add_mesh(furl, std_mat(Color(0.88, 0.84, 0.74), 0.95), Vector3(0, 6.15, -2.45), Basis(Vector3.FORWARD, PI / 2))
	# 앵무새 횃대 (돛대 앞 가로대)
	var perch := CylinderMesh.new()
	perch.top_radius = 0.05
	perch.bottom_radius = 0.05
	perch.height = 1.4
	add_mesh(perch, wood_mat(Color(0.5, 0.33, 0.18), Vector3(0, 1, 0), 0.0), Vector3(0, 2.2, -2.25), Basis(Vector3.FORWARD, PI / 2))
	_parrot = _make_parrot()
	_parrot.scale = Vector3.ONE * 1.8
	_parrot.position = Vector3(0, PARROT_Y, -2.15)
	# 양옆 통 · 밧줄 더미 · 등불
	for sd: float in [-1.0, 1.0]:
		barrel(world3, Vector3(sd * 7.0, 0, -2.6), 0.4, 0.95, Color(0.4, 0.26, 0.15))
		barrel(world3, Vector3(sd * 6.2, 0, -3.1), 0.36, 0.85, Color(0.36, 0.23, 0.13))
		lantern(world3, Vector3(sd * 5.0, 0, -3.4))
	island(Vector3(-30, -1.2, -60), 9.0, 5.0, 3)
	gulls(4, Vector3(0, 0, -16), 14.0, 8.0, 6)
	sky_clouds(10, 90.0, 26.0, Vector3.ZERO, Vector2(-PI * 0.9, -PI * 0.1))


## 앵무새: 초록 몸 · 붉은 날개 끝 · 노란 부리 · 작은 해적 모자
func _make_parrot() -> Node3D:
	var root := Node3D.new()
	world3.add_child(root)
	var green := std_mat(Color(0.18, 0.62, 0.25), 0.6)
	var red := std_mat(Color(0.85, 0.18, 0.12), 0.6)
	var yellow := std_mat(Color(1.0, 0.78, 0.2), 0.4)
	var black := std_mat(Color(0.05, 0.05, 0.06), 0.5)
	var white := std_mat(Color(0.97, 0.97, 0.95), 0.4)
	var body := SphereMesh.new()
	body.radius = 0.22
	body.height = 0.56
	add_mesh(body, green, Vector3(0, 0.3, 0), Basis(Vector3.RIGHT, 0.25), root)
	var head := SphereMesh.new()
	head.radius = 0.15
	head.height = 0.3
	add_mesh(head, green, Vector3(0, 0.66, 0.05), Basis(), root)
	var beak := CylinderMesh.new()
	beak.top_radius = 0.0
	beak.bottom_radius = 0.06
	beak.height = 0.14
	add_mesh(beak, yellow, Vector3(0, 0.62, 0.21), Basis(Vector3.RIGHT, PI / 2 + 0.5), root)
	for sd: float in [-1.0, 1.0]:
		var eye := SphereMesh.new()
		eye.radius = 0.04
		eye.height = 0.08
		add_mesh(eye, white, Vector3(sd * 0.08, 0.7, 0.14), Basis(), root)
		add_mesh(eye, black, Vector3(sd * 0.09, 0.7, 0.17), Basis().scaled(Vector3.ONE * 0.55), root)
	var tail := BoxMesh.new()
	tail.size = Vector3(0.12, 0.42, 0.04)
	add_mesh(tail, red, Vector3(0, 0.02, -0.18), Basis(Vector3.RIGHT, 0.5), root)
	for sd: float in [-1.0, 1.0]:
		var wing := Node3D.new()
		wing.position = Vector3(sd * 0.2, 0.42, 0)
		root.add_child(wing)
		var wm := BoxMesh.new()
		wm.size = Vector3(0.05, 0.34, 0.24)
		add_mesh(wm, green, Vector3(0, -0.14, 0), Basis(), wing)
		var tip := BoxMesh.new()
		tip.size = Vector3(0.05, 0.12, 0.2)
		add_mesh(tip, red, Vector3(0, -0.32, -0.02), Basis(), wing)
		if sd < 0:
			_wing_l = wing
		else:
			_wing_r = wing
	# 작은 삼각 해적 모자
	var hat := CylinderMesh.new()
	hat.top_radius = 0.1
	hat.bottom_radius = 0.2
	hat.height = 0.1
	hat.radial_segments = 3
	add_mesh(hat, black, Vector3(0, 0.83, 0.02), Basis(), root)
	var skull := SphereMesh.new()
	skull.radius = 0.025
	skull.height = 0.05
	add_mesh(skull, white, Vector3(0, 0.85, 0.15), Basis(), root)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


func _setup_game() -> void:
	var n := players.size()
	for i in n:
		var p: Dictionary = players[i]
		var s := int(p["slot"])
		scores[s] = 0
		var x := (float(i) - (n - 1) * 0.5) * 2.4
		var pawn := make_pawn(p)
		pawn.position = Vector3(x, 0, 1.2)
		_rows[s] = {"pawn": pawn, "x": x}


## 화면: 앵무새 말풍선 · 명령 순서 줄 · 남은 시간 막대 (화면 글씨판이 생긴 뒤에 만듦)
func _ensure_ui() -> void:
	if _bubble != null or _overlay == null:
		return
	_bubble = outlined("", 64)
	_bubble.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bubble.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_bubble.position.y += 90
	_bubble.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_overlay.add_child(_bubble)
	_seq_bar = HBoxContainer.new()
	_seq_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_seq_bar.add_theme_constant_override("separation", 10)
	_seq_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_seq_bar.position.y += 170
	_seq_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_overlay.add_child(_seq_bar)
	_timer_bar = ProgressBar.new()
	_timer_bar.show_percentage = false
	_timer_bar.custom_minimum_size = Vector2(520, 16)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.45)
	bg.set_corner_radius_all(8)
	var fg := StyleBoxFlat.new()
	fg.bg_color = Color(1.0, 0.82, 0.35)
	fg.set_corner_radius_all(8)
	_timer_bar.add_theme_stylebox_override("background", bg)
	_timer_bar.add_theme_stylebox_override("fill", fg)
	_timer_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_timer_bar.position.y += 235
	_timer_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_timer_bar.visible = false
	_overlay.add_child(_timer_bar)


# ── 진행 (방장) ──────────────────────────────────────────────
func _start_game() -> void:
	_ensure_ui()
	if not is_client():
		_run()


func _is_done() -> bool:
	return _phase == "done"


func _alive_slots() -> Array:
	var out := []
	for p in players:
		if not _out.has(int(p["slot"])):
			out.append(int(p["slot"]))
	return out


func _run() -> void:
	_seq = []
	for k in START_LEN - 1:
		_seq.append(DIRS[rng.randi() % 4])
	var r := 0
	while true:
		_seq.append(DIRS[rng.randi() % 4])
		net_call("_co_round", [r, _seq.duplicate()])
		await _show_seq(r)
		if not is_inside_tree():
			return
		# 따라 하기: 명령 하나당 0.9 초 + 여유 1.5 초
		var limit := 1.5 + _seq.size() * 0.9
		net_call("_co_input", [limit])
		_plan_cpu()
		while _input_left > 0.0:
			var all_done := true
			for s in _alive_slots():
				if not _done_round.has(s):
					all_done = false
			if all_done:
				break
			await get_tree().process_frame
		# 다 못 한 사람은 시간 초과로 탈락
		var fell := []
		for s in _alive_slots():
			if not _done_round.has(s):
				fell.append(s)
		for s in fell:
			net_call("_co_out", [s, r, int(_prog.get(s, 0)), "time"])
		net_call("_set_phase", ["judge"])
		await get_tree().create_timer(1.4, false).timeout
		if _alive_slots().size() <= 1 or _seq.size() >= MAX_LEN:
			break
		r += 1
	# 끝까지 남은 사람 = 1점 (순위는 떨어진 순서로)
	for s in _alive_slots():
		scores[s] = 1
	net_call("_set_phase", ["done"])


func _set_phase(ph: String) -> void:
	_phase = ph
	if ph != "input":
		_timer_bar.visible = false


func _co_round(r: int, seq: Array) -> void:
	_ensure_ui()
	_seq = seq
	_len = seq.size()
	_prog.clear()
	_done_round.clear()
	for c in _seq_bar.get_children():
		c.queue_free()
	_bubble.text = ""
	if is_client():
		_show_seq(r)


## 앵무새가 하나씩 외침 (판이 갈수록 빠르게). 외친 명령은 위 줄에 차례로 쌓였다가, 따라 할 땐 가려짐
func _show_seq(r: int) -> void:
	_phase = "show"
	await _big_text(tr("ROUND %d") % (r + 1), 0.5)
	var gap := clampf(0.78 - r * 0.045, 0.42, 0.78)
	for i in _seq.size():
		if not is_inside_tree():
			return
		var d: String = _seq[i]
		_bubble.text = ARROWS[d] + "  " + tr(WORDS[d])
		_bubble.pivot_offset = _bubble.size * 0.5
		_bubble.scale = Vector2.ONE * 1.25
		create_tween().tween_property(_bubble, "scale", Vector2.ONE, 0.15)
		_flap()
		sfx("gull")
		var chip := outlined(ARROWS[d], 46)
		_seq_bar.add_child(chip)
		await get_tree().create_timer(gap, false).timeout
		_bubble.text = ""
		await get_tree().create_timer(0.1, false).timeout
	_bubble.text = tr("YOUR TURN!")


func _flap() -> void:
	for w: Node3D in [_wing_l, _wing_r]:
		var sd := -1.0 if w == _wing_l else 1.0
		var t := create_tween()
		t.tween_property(w, "rotation:z", sd * 1.1, 0.08)
		t.tween_property(w, "rotation:z", 0.0, 0.14)
	var hop := create_tween()
	hop.tween_property(_parrot, "position:y", PARROT_Y + 0.25, 0.08)
	hop.tween_property(_parrot, "position:y", PARROT_Y, 0.12)


func _co_input(limit: float) -> void:
	_phase = "input"
	_input_left = limit
	_timer_bar.max_value = limit
	_timer_bar.value = limit
	_timer_bar.visible = true
	# 외친 순서는 가림 (기억해서 따라 하기)
	for c in _seq_bar.get_children():
		(c as Label).text = "?"
	sfx("tick")


# ── 입력 ─────────────────────────────────────────────────────
func _input(e: InputEvent) -> void:
	if not playing or demo or _phase != "input":
		return
	var k := e as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	var d := ""
	match k.physical_keycode:
		KEY_UP, KEY_W:
			d = "up"
		KEY_DOWN, KEY_S:
			d = "down"
		KEY_LEFT, KEY_A:
			d = "left"
		KEY_RIGHT, KEY_D:
			d = "right"
	var me := local_slot()
	if d != "" and me >= 0 and not _out.has(me) and not _done_round.has(me):
		net_input("key", [_len, d])


func _net_input(slot: int, action: String, args: Array) -> void:
	if action != "key" or args.size() < 2 or _phase != "input" or int(args[0]) != _len:
		return
	_key(slot, String(args[1]))


## 방장: 한 사람의 한 번 누름을 판정
func _key(s: int, d: String) -> void:
	if _out.has(s) or _done_round.has(s):
		return
	var i := int(_prog.get(s, 0))
	if i >= _seq.size():
		return
	if d == String(_seq[i]):
		_prog[s] = i + 1
		net_call("_co_pose", [s, d, i + 1])
		if i + 1 >= _seq.size():
			_done_round[s] = true
	else:
		net_call("_co_pose", [s, d, -1])
		net_call("_co_out", [s, _len - START_LEN, i, "wrong"])


## 모두: 말이 명령대로 움직임 (점프 · 엎드림 · 좌우로 한 걸음)
func _co_pose(s: int, d: String, count: int) -> void:
	if not _rows.has(s):
		return
	_prog[s] = maxi(int(_prog.get(s, 0)), count)
	var pawn: Node3D = _rows[s]["pawn"]
	var x0 := float(_rows[s]["x"])
	var t := create_tween()
	match d:
		"up":
			t.tween_property(pawn, "position:y", 0.7, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			t.tween_property(pawn, "position:y", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		"down":
			t.tween_property(pawn, "scale:y", PAWN_SCALE * 0.55, 0.08)
			t.tween_property(pawn, "scale:y", PAWN_SCALE, 0.2).set_trans(Tween.TRANS_BACK)
		"left", "right":
			var dx := -0.45 if d == "left" else 0.45
			t.tween_property(pawn, "position:x", x0 + dx, 0.1)
			t.parallel().tween_property(pawn, "rotation:z", -dx * 0.6, 0.1)
			t.tween_property(pawn, "position:x", x0, 0.16)
			t.parallel().tween_property(pawn, "rotation:z", 0.0, 0.16)
	sfx("step")
	if count > 0 and count >= _seq.size():
		var p := player_by_slot(s)
		float_at(pawn.position + Vector3(0, 2.2, 0), "✓", Color(p["color"]).lightened(0.4), 54)
		sfx("toggle_on")
	if s == local_slot() and count > 0:
		var chips := _seq_bar.get_children()
		if count - 1 < chips.size():
			var c := chips[count - 1] as Label
			c.text = ARROWS[d]
			c.add_theme_color_override("font_color", Color(0.6, 1.0, 0.65))


## 탈락: 휘청이다가 난간 너머 바다로 풍덩
func _co_out(s: int, r: int, got: int, why: String) -> void:
	if _out.has(s):
		return
	_out[s] = r * 100 + got
	_done_round.erase(s)
	if not _rows.has(s):
		return
	var pawn: Node3D = _rows[s]["pawn"]
	float_at(pawn.position + Vector3(0, 2.3, 0), tr("TOO SLOW!") if why == "time" else tr("WRONG!"), Color(1.0, 0.45, 0.4), 40)
	sfx("toggle_off")
	var from := pawn.position
	var to := Vector3(from.x * 1.15, -2.4, -6.0)
	var t := create_tween()
	t.tween_interval(0.35)
	t.tween_method(func(f: float) -> void:
		pawn.position = from.lerp(to, f) + Vector3(0, sin(f * PI) * 2.6, 0)
		pawn.rotation.x = -f * TAU * 1.2, 0.0, 1.0, 1.0)
	t.tween_callback(func() -> void:
		splash(Vector3(to.x, -1.6, to.z), 40, 1.0)
		sfx("splash")
		pawn.visible = false)


# ── CPU (방장) ───────────────────────────────────────────────
## 판마다: 사람처럼 조금 생각했다가 일정한 박자로 누름. 길수록 · 실력이 낮을수록 가끔 헷갈림
func _plan_cpu() -> void:
	_cpu.clear()
	for p in players:
		var s := int(p["slot"])
		if is_human(p) or _out.has(s):
			continue
		_cpu[s] = rng.randf_range(0.5, 0.9)


func _cpu_step(delta: float) -> void:
	for s in _cpu.keys():
		if _out.has(s) or _done_round.has(s):
			_cpu.erase(s)
			continue
		_cpu[s] = float(_cpu[s]) - delta
		if float(_cpu[s]) > 0.0:
			continue
		var p := player_by_slot(int(s))
		var miss := (0.012 + 0.011 * _seq.size()) * (1.45 - skill(p) * 0.5)
		var i := int(_prog.get(s, 0))
		var d: String = _seq[i]
		if rng.randf() < miss:
			d = DIRS[(DIRS.find(d) + 1 + rng.randi() % 3) % 4]
		_key(int(s), d)
		_cpu[s] = rng.randf_range(0.28, 0.5) * (1.2 - skill(p) * 0.15)


func _tick(delta: float) -> void:
	_clock += delta
	if _phase == "input":
		_input_left -= delta
		_timer_bar.value = maxf(_input_left, 0.0)
		if not is_client():
			_cpu_step(delta)
	# 앵무새가 고개를 갸웃
	if _parrot:
		_parrot.rotation.y = sin(_clock * 1.3) * 0.35
	# 남은 사람들은 긴장해서 살짝 들썩
	for s in _rows:
		if _out.has(s):
			continue
		var pawn: Node3D = _rows[s]["pawn"]
		pawn.rotation.y = sin(_clock * 2.0 + float(s)) * 0.08


func _ranking() -> Array:
	var order := players.duplicate()
	order.shuffle()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _key_of(a) > _key_of(b))
	return order


func _key_of(p: Dictionary) -> float:
	var s := int(p["slot"])
	return float(_out[s]) if _out.has(s) else 100000.0


## 같은 판에서 같은 만큼 맞히고 떨어지면 공동 순위 · 끝까지 남은 사람들도 공동 1등
func _tie_key(p: Dictionary) -> float:
	return _key_of(p)


func _score_text(p: Dictionary) -> String:
	return "✕" if _out.has(int(p["slot"])) else "⚓"


func _net_state() -> Dictionary:
	return {"il": _input_left}


func _net_apply(st: Dictionary) -> void:
	_input_left = float(st.get("il", _input_left))
