extends "res://scripts/minigames/minigame_3d.gd"
## 몇 마리였게? (방향키 · 스페이스 / 마우스 휠 · 클릭): 바닷속 산호초 앞으로 해파리 · 물고기 · 게 떼가 지나가요.
## 다 지나가면 "해파리는 몇 마리?" — 숫자를 골라 스페이스로 확정. 딱 맞히면 3점, 1 차이 2점, 2 차이 1점. 3판.
## 점수가 같으면 틀린 개수 합이 적은 쪽이 위.

const ROUNDS := 3
const KINDS := ["jelly", "fish", "crab"]
const NAMES := {"jelly": "JELLYFISH", "fish": "FISH", "crab": "CRABS"}
const PICK_TIME := 7.0
const SPAN := 22.0            ## 무리가 지나가는 거리 (화면 왼쪽 밖 → 오른쪽 밖)

var _phase := "idle"           ## idle · parade · pick · reveal · done
var _round := 0
var _ask := "jelly"
var _answer := 0
var _picks := {}               ## slot → 고른 수
var _locked := {}              ## slot → 확정
var _err := {}                 ## slot → 틀린 개수 합
var _my_pick := 5
var _pick_left := 0.0
var _critters: Array = []      ## {node, kind, from, to, t0, dur, bob}
var _clock := 0.0
var _rows := {}                ## slot → {pawn, sign, x}
var _ui: Control
var _num: Label
var _q: Label
var _hint: Label


func _init() -> void:
	auto_bake = true
	title = "COUNT CRITTERS"
	how_to = "A parade of jellyfish, fish and crabs swims past the reef. Count carefully! Afterwards you'll be asked how many of ONE kind went by. Pick a number with the arrow keys and press SPACE. Exact answer 3 points, off by one 2, off by two 1. 3 rounds."
	goal = "Sharpest eyes win!"
	controls = "ROWS"
	control_rows = [[[["←", "→"], ["A", "D"]], "Pick a number"], [[["SPACE"], "MOUSE"], "Lock in your answer"]]
	duration = 999.0
	show_timer = false


# ── 무대: 산호초 앞 모래밭 ───────────────────────────────────
func _build_stage() -> void:
	env_underwater()
	cam.fov = 50.0
	cam.position = Vector3(0, 2.4, 9.5)
	cam.look_at(Vector3(0, 2.6, 0))
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 60)
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/mg_sand.gdshader")
	sm.set_shader_parameter("sand_albedo", kit._mip_tex(load("res://textures/seabed/sand_albedo.png")))
	sm.set_shader_parameter("sand_normal", kit._mip_tex(load("res://textures/seabed/sand_normal.png")))
	add_mesh(pm, sm, Vector3.ZERO)
	var rr := RandomNumberGenerator.new()
	rr.seed = 17
	# 뒤쪽 산호초 벽 (헤엄치는 무리의 배경)
	for k in 14:
		var x := -16.0 + k * 2.4 + rr.randf_range(-0.6, 0.6)
		reef("rock", Vector3(x, -0.3, -5.5 + rr.randf_range(-0.8, 0.8)), Color.WHITE, rr.randf_range(1.6, 2.8))
	var cols := [Color(1.0, 0.42, 0.4), Color(0.78, 0.45, 1.0), Color(1.0, 0.62, 0.3), Color(0.35, 0.85, 0.8), Color(1.0, 0.85, 0.4)]
	for k in 12:
		var x := -14.0 + k * 2.5
		reef(["coral", "anemone", "fan", "brain", "coral"][k % 5], Vector3(x + rr.randf_range(-0.5, 0.5), 0, -3.6 + rr.randf_range(-0.4, 0.4)), cols[k % 5], rr.randf_range(0.8, 1.2))
	for k in 8:
		reef("kelp", Vector3(-15.0 + k * 4.2, 0, -7.0), Color.WHITE, rr.randf_range(6.0, 8.5))
	underwater_fx(12.0, 12.0)
	env.ambient_light_energy = 0.7
	var spot := SpotLight3D.new()
	spot.light_color = Color(0.85, 1.0, 0.95)
	spot.light_energy = 4.0
	spot.spot_range = 26.0
	spot.spot_angle = 42.0
	spot.position = Vector3(0, 14.0, 4.0)
	spot.rotation_degrees = Vector3(-72, 0, 0)
	world3.add_child(spot)


func _setup_game() -> void:
	var n := players.size()
	for i in n:
		var p: Dictionary = players[i]
		var s := int(p["slot"])
		scores[s] = 0
		_err[s] = 0
		var x := (float(i) - (n - 1) * 0.5) * 2.2
		var pawn := make_pawn(p)
		pawn.position = Vector3(x, 0, 4.6)
		pawn.rotation.y = PI
		# 고른 수를 보여 줄 나무 팻말 (처음엔 숨김)
		var sign_root := Node3D.new()
		world3.add_child(sign_root)
		sign_root.position = Vector3(x, 2.0, 4.6)
		box(Vector3(0.9, 0.62, 0.06), wood_mat(Color(0.55, 0.38, 0.22), Vector3(1, 0, 0), 0.0), Vector3.ZERO, Basis(), sign_root)
		var lbl := Label3D.new()
		lbl.font_size = 96
		lbl.pixel_size = 0.004
		lbl.outline_size = 18
		lbl.position = Vector3(0, 0, 0.05)
		lbl.modulate = Color(1.0, 0.95, 0.85)
		sign_root.add_child(lbl)
		sign_root.visible = false
		_rows[s] = {"pawn": pawn, "sign": sign_root, "label": lbl, "x": x}


## 화면: 질문 · 내 숫자 고르기 (화면 글씨판이 생긴 뒤)
func _ensure_ui() -> void:
	if _ui != null or _overlay == null:
		return
	_ui = VBoxContainer.new()
	(_ui as VBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
	(_ui as VBoxContainer).add_theme_constant_override("separation", 4)
	_ui.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_ui.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_ui.grow_vertical = Control.GROW_DIRECTION_BOTH
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_ui)
	_q = outlined("", 64)
	_q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ui.add_child(_q)
	_num = outlined("", 150)
	_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_num.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	_ui.add_child(_num)
	_hint = outlined("", 30)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ui.add_child(_hint)
	_ui.visible = false


# ── 진행 (방장) ──────────────────────────────────────────────
func _start_game() -> void:
	_ensure_ui()
	if not is_client():
		_run()


func _is_done() -> bool:
	return _phase == "done"


func _run() -> void:
	for r in ROUNDS:
		# 무리 만들기: 물어볼 종류는 4~10 + 판마다 조금 더, 나머지는 섞임
		var ask: String = KINDS[rng.randi() % KINDS.size()]
		var spec := []
		var counts := {}
		for k in KINDS:
			var c := rng.randi_range(4 + r, 9 + r * 2) if k == ask else rng.randi_range(2 + r, 6 + r)
			counts[k] = c
		var dur := 8.0 + r * 0.8
		for k in KINDS:
			for i in int(counts[k]):
				var y := rng.randf_range(0.6, 4.6) if k != "crab" else 0.12
				var z := rng.randf_range(-2.4, 1.4)
				var left := rng.randf() < 0.5
				var sp := rng.randf_range(3.6, 5.0) if k != "crab" else rng.randf_range(3.0, 3.8)
				# 화면을 다 지나가는 시간 안에 끝나게 (물어볼 때는 다 지나감)
				var start := rng.randf_range(0.0, maxf(0.2, dur - SPAN / sp))
				spec.append([k, y, z, left, start, sp])
		net_call("_cc_parade", [r, ask, int(counts[ask]), spec, dur])
		await get_tree().create_timer(dur + 1.0, false).timeout
		if not is_inside_tree():
			return
		net_call("_cc_pick", [PICK_TIME])
		_cpu_guesses()
		while _pick_left > 0.0 and _locked.size() < players.size():
			await get_tree().process_frame
		net_call("_cc_reveal", [_picks.duplicate()])
		await get_tree().create_timer(3.2, false).timeout
	net_call("_set_phase", ["done"])


func _set_phase(ph: String) -> void:
	_phase = ph


## 무리가 지나감 (모두 같은 모양 · 같은 길)
func _cc_parade(r: int, ask: String, answer: int, spec: Array, _dur: float) -> void:
	_ensure_ui()
	_round = r
	_ask = ask
	_answer = answer
	_phase = "parade"
	_picks.clear()
	_locked.clear()
	_my_pick = 5
	for s in _rows:
		(_rows[s]["sign"] as Node3D).visible = false
	_ui.visible = false
	for c in _critters:
		(c["node"] as Node3D).queue_free()
	_critters.clear()
	_big_text(tr("ROUND %d") % (r + 1), 0.5)
	_big_text(tr("COUNT EVERYTHING!"), 0.6, Color(0.6, 1.0, 0.95))
	for e: Array in spec:
		var kind := String(e[0])
		var node := _critter(kind)
		var y := float(e[1])
		var z := float(e[2])
		var left := bool(e[3])
		var x0 := -SPAN * 0.5 if left else SPAN * 0.5
		node.position = Vector3(x0, y, z)
		node.rotation.y = 0.0 if left else PI
		node.visible = false
		_critters.append({"node": node, "kind": kind, "from": Vector3(x0, y, z), "to": Vector3(-x0, y, z),
			"t0": _clock + 1.0 + float(e[4]), "dur": SPAN / float(e[5]), "bob": randf() * TAU})


## 생물 모양: 반투명 해파리 · 줄무늬 물고기 · 옆걸음 게
func _critter(kind: String) -> Node3D:
	var root := Node3D.new()
	world3.add_child(root)
	match kind:
		"jelly":
			var bell := SphereMesh.new()
			bell.radius = 0.38
			bell.height = 0.5
			bell.is_hemisphere = true
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(1.0, 0.55, 0.85, 0.55)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.emission_enabled = true
			m.emission = Color(0.9, 0.4, 0.9)
			m.emission_energy_multiplier = 0.6
			m.rim_enabled = true
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			add_mesh(bell, m, Vector3.ZERO, Basis(), root)
			for k in 6:
				var a := TAU * k / 6.0
				var tc := CylinderMesh.new()
				tc.top_radius = 0.02
				tc.bottom_radius = 0.006
				tc.height = 0.75
				add_mesh(tc, m, Vector3(cos(a) * 0.22, -0.38, sin(a) * 0.22), Basis(), root)
		"fish":
			var body := SphereMesh.new()
			body.radius = 0.2
			body.height = 0.4
			var orange := std_mat(Color(1.0, 0.55, 0.15), 0.35)
			var white := std_mat(Color(0.97, 0.97, 0.95), 0.35)
			add_mesh(body, orange, Vector3.ZERO, Basis().scaled(Vector3(2.0, 1.0, 0.7)), root)
			for k in 2:
				var band := CylinderMesh.new()
				band.top_radius = 0.205
				band.bottom_radius = 0.205
				band.height = 0.07
				add_mesh(band, white, Vector3(-0.1 + k * 0.22, 0, 0), Basis(Vector3.FORWARD, PI / 2).scaled(Vector3(1.0, 1.0, 0.7)), root)
			var tail := PrismMesh.new()
			tail.size = Vector3(0.32, 0.3, 0.05)
			add_mesh(tail, orange, Vector3(-0.48, 0, 0), Basis(Vector3.FORWARD, -PI / 2), root)
			var eye := SphereMesh.new()
			eye.radius = 0.04
			eye.height = 0.08
			add_mesh(eye, std_mat(Color(0.05, 0.05, 0.06), 0.2), Vector3(0.3, 0.06, 0.1), Basis(), root)
		"crab":
			var red := std_mat(Color(0.85, 0.25, 0.15), 0.45)
			var shell := SphereMesh.new()
			shell.radius = 0.28
			shell.height = 0.3
			add_mesh(shell, red, Vector3(0, 0.18, 0), Basis().scaled(Vector3(1.0, 0.7, 0.8)), root)
			for sd: float in [-1.0, 1.0]:
				for k in 3:
					var leg := CylinderMesh.new()
					leg.top_radius = 0.025
					leg.bottom_radius = 0.02
					leg.height = 0.32
					add_mesh(leg, red, Vector3(-0.12 + k * 0.12, 0.1, sd * 0.28), Basis(Vector3.RIGHT, sd * 0.9), root)
				var claw := SphereMesh.new()
				claw.radius = 0.09
				claw.height = 0.14
				add_mesh(claw, red, Vector3(0.32, 0.22, sd * 0.18), Basis(), root)
			for sd: float in [-1.0, 1.0]:
				var eye := SphereMesh.new()
				eye.radius = 0.035
				eye.height = 0.07
				add_mesh(eye, std_mat(Color(0.05, 0.05, 0.06), 0.2), Vector3(0.2, 0.36, sd * 0.08), Basis(), root)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


## 고르기 시작: "해파리는 몇 마리?"
func _cc_pick(t: float) -> void:
	_phase = "pick"
	for c in _critters:
		(c["node"] as Node3D).queue_free()
	_critters.clear()
	_pick_left = t
	_ui.visible = true
	_q.text = tr("How many %s?") % tr(NAMES[_ask])
	_update_num()
	sfx("tick")


func _update_num() -> void:
	var me := local_slot()
	if me < 0 or demo:
		_num.text = "?"
		_hint.text = ""
		return
	_num.text = "◀  %d  ▶" % _my_pick
	_hint.text = tr("LOCKED!") if _locked.has(me) else tr("SPACE to lock in  ·  %d s") % ceili(maxf(_pick_left, 0.0))


func _input(e: InputEvent) -> void:
	if not playing or demo or _phase != "pick":
		return
	var me := local_slot()
	if me < 0 or _locked.has(me):
		return
	var k := e as InputEventKey
	if k and k.pressed:
		match k.physical_keycode:
			KEY_LEFT, KEY_A, KEY_DOWN, KEY_S:
				_change(-1)
			KEY_RIGHT, KEY_D, KEY_UP, KEY_W:
				_change(1)
			KEY_SPACE, KEY_ENTER:
				if not k.echo:
					net_input("lock", [_round, _my_pick])
					_locked[me] = true
					_update_num()
					sfx("toggle_on")
	var mb := e as InputEventMouseButton
	if mb and mb.pressed:
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_change(1)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_change(-1)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			net_input("lock", [_round, _my_pick])
			_locked[me] = true
			_update_num()
			sfx("toggle_on")


func _change(d: int) -> void:
	_my_pick = clampi(_my_pick + d, 0, 40)
	net_input("pick", [_round, _my_pick])
	sfx("tick")
	_num.pivot_offset = _num.size * 0.5
	_num.scale = Vector2.ONE * 1.1
	create_tween().tween_property(_num, "scale", Vector2.ONE, 0.1)
	_update_num()


func _net_input(slot: int, action: String, args: Array) -> void:
	if args.size() < 2 or int(args[0]) != _round or _phase != "pick" or _locked.has(slot):
		return
	if action == "pick":
		_picks[slot] = clampi(int(args[1]), 0, 40)
	elif action == "lock":
		_picks[slot] = clampi(int(args[1]), 0, 40)
		_locked[slot] = true


## 공개: 정답과 모두의 팻말
func _cc_reveal(picks: Dictionary) -> void:
	_phase = "reveal"
	_ui.visible = true
	_q.text = tr("There were %d %s!") % [_answer, tr(NAMES[_ask])]
	_num.text = str(_answer)
	_hint.text = ""
	sfx("start")
	for s in _rows:
		var row: Dictionary = _rows[s]
		var g := int(picks.get(s, -1))
		var sign_root: Node3D = row["sign"]
		sign_root.visible = true
		(row["label"] as Label3D).text = str(g) if g >= 0 else "-"
		sign_root.scale = Vector3.ONE * 0.1
		create_tween().tween_property(sign_root, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var off := absi(g - _answer) if g >= 0 else 99
		var pts := 3 if off == 0 else (2 if off == 1 else (1 if off == 2 else 0))
		if not is_client():
			scores[s] = int(scores[s]) + pts
			_err[s] = int(_err[s]) + mini(off, 20)
		var p := player_by_slot(int(s))
		if pts > 0:
			float_at(sign_root.position + Vector3(0, 0.8, 0), "+%d" % pts, Color(p["color"]).lightened(0.35), 44)
		if off == 0:
			var pawn: Node3D = row["pawn"]
			var hop := create_tween()
			hop.tween_property(pawn, "position:y", 0.6, 0.15)
			hop.tween_property(pawn, "position:y", 0.0, 0.2)


# ── CPU (방장) ───────────────────────────────────────────────
## CPU 는 정답 근처를 고름 (실력이 낮을수록 더 많이 틀림), 생각하는 시간도 제각각
func _cpu_guesses() -> void:
	for p in players:
		if is_human(p):
			continue
		var s := int(p["slot"])
		var sd := maxf(0.35, 1.9 - skill(p) * 0.75)
		var g := maxi(0, _answer + int(round(rng.randfn(0.0, sd))))
		_cpu_lock_later(s, g, rng.randf_range(1.2, 4.5))


func _cpu_lock_later(s: int, g: int, delay: float) -> void:
	var r := _round
	await get_tree().create_timer(delay, false).timeout
	if is_inside_tree() and _round == r and _phase == "pick":
		_net_input(s, "lock", [r, g])


func _tick(delta: float) -> void:
	_clock += delta
	if _phase == "pick":
		_pick_left -= delta
		if int(ceil(_pick_left)) != int(ceil(_pick_left + delta)):
			_update_num()
	# 무리 움직이기
	for c: Dictionary in _critters:
		var n: Node3D = c["node"]
		var f := (_clock - float(c["t0"])) / float(c["dur"])
		n.visible = f >= 0.0 and f <= 1.0
		if not n.visible:
			continue
		var b := float(c["bob"])
		var p: Vector3 = (c["from"] as Vector3).lerp(c["to"], f)
		match String(c["kind"]):
			"jelly":
				var pulse := sin(_clock * 4.0 + b)
				p.y += pulse * 0.25
				n.scale = Vector3(1.0 + pulse * 0.08, 1.0 - pulse * 0.1, 1.0 + pulse * 0.08)
			"fish":
				p.y += sin(_clock * 2.0 + b) * 0.2
				n.rotation.z = sin(_clock * 9.0 + b) * 0.12
			"crab":
				n.rotation.x = sin(_clock * 14.0 + b) * 0.08
		n.position = p
	# 보는 사람들은 고개를 따라 돌림
	for s in _rows:
		var pawn: Node3D = _rows[s]["pawn"]
		pawn.rotation.y = PI + sin(_clock * 0.8 + float(s)) * 0.25


func _ranking() -> Array:
	var order := players.duplicate()
	order.shuffle()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa := int(a["slot"])
		var sb := int(b["slot"])
		if int(scores[sa]) != int(scores[sb]):
			return int(scores[sa]) > int(scores[sb])
		return int(_err[sa]) < int(_err[sb]))
	return order


func _score_text(p: Dictionary) -> String:
	return "%d" % int(scores[int(p["slot"])])


func _net_state() -> Dictionary:
	return {"pl": _pick_left}


func _net_apply(st: Dictionary) -> void:
	_pick_left = float(st.get("pl", _pick_left))
