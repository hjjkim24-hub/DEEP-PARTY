extends "res://scripts/minigames/minigame_3d.gd"
## 결투의 아침 (스페이스 · 클릭): 새벽 바닷가, 모두 권총을 들고 앞의 병을 노려요.
## 바다 쪽 깃대에 해골 깃발(진짜 신호)이 오르는 순간 가장 먼저 쏜 사람이 1점.
## 가짜 깃발(흰 깃발 · 물고기 깃발)에 쏘면 그 판은 실격. 5판. 점수가 같으면 반응 시간 합이 짧은 쪽이 위.

const ROUNDS := 5
const WINDOW := 1.6          ## 진짜 깃발이 오른 뒤 쏠 수 있는 시간
const FLAG_KINDS := ["real", "white", "fish", "gull"]

var _phase := "idle"         ## idle · wait · fire · result · done
var _round := 0
var _flag_t := 0.0           ## 진짜 깃발이 오른 시각 (이 PC 의 시계)
var _shot := {}              ## slot → 반응 시간 (-1 = 부정 출발). 판마다 비움
var _time_sum := {}          ## slot → 이긴 판들의 반응 시간 합 (동점 가르기)
var _rows := {}              ## slot → {pawn, gun, bottle, crate_top}
var _flag: MeshInstance3D
var _flag_mats := {}
var _flag_y0 := 0.0
var _flag_y1 := 0.0
var _cpu_plan := {}          ## slot → 쏠 시각 (게임 시간, 방장만)
var _clock := 0.0
var _fake_on := false


func _init() -> void:
	auto_bake = true
	title = "QUICK DRAW"
	how_to = "Dawn on the beach. When the red skull flag shoots up the flagpole, fire first to break your bottle! White and fish flags are tricks - fire at one and you're out for that round. 5 rounds."
	goal = "Fastest draw on the beach wins!"
	controls = "ROWS"
	control_rows = [[[["SPACE"], "MOUSE"], "Fire when the skull flag goes up!"]]
	duration = 999.0
	show_timer = false


# ── 무대: 새벽 해변 ──────────────────────────────────────────
func _build_stage() -> void:
	env_sea_day()
	# 새벽: 낮고 붉은 해, 살짝 어둑한 하늘
	sun.rotation_degrees = Vector3(-14, 160, 0)
	sun.light_color = Color(1.0, 0.72, 0.5)
	sun.light_energy = 1.25
	env.ambient_light_energy = 0.55
	if env.sky and env.sky.sky_material is ProceduralSkyMaterial:
		var sk := env.sky.sky_material as ProceduralSkyMaterial
		sk.sky_top_color = Color(0.32, 0.36, 0.6)
		sk.sky_horizon_color = Color(1.0, 0.62, 0.42)
		sk.ground_horizon_color = Color(0.9, 0.6, 0.45)
	ocean(-0.75, 220.0, 0.0)
	# 모래사장 (바다 쪽으로 기울며 물에 잠김)
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 26)
	pm.subdivide_width = 30
	pm.subdivide_depth = 12
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/mg_sand.gdshader")
	sm.set_shader_parameter("sand_albedo", kit._mip_tex(load("res://textures/seabed/sand_albedo.png")))
	sm.set_shader_parameter("sand_normal", kit._mip_tex(load("res://textures/seabed/sand_normal.png")))
	add_mesh(pm, sm, Vector3(0, 0.2, 6.0), Basis(Vector3.RIGHT, 0.035))
	cam.fov = 48.0
	cam.position = Vector3(0, 3.4, 8.4)
	cam.look_at(Vector3(0, 1.6, -5.0))
	var rr := RandomNumberGenerator.new()
	rr.seed = 21
	# 양옆 바위 · 야자수 그림자 대신 바위 · 부서진 통 · 갈매기
	for sd: float in [-1.0, 1.0]:
		for k in 3:
			reef("rock", Vector3(sd * (7.5 + k * 1.8), -0.2, 2.0 - k * 2.2 + rr.randf_range(-0.6, 0.6)), Color(0.95, 0.88, 0.8), rr.randf_range(1.2, 2.0))
		barrel(world3, Vector3(sd * 6.2, 0, 4.8), 0.36, 0.8, Color(0.42, 0.28, 0.16))
	island(Vector3(-26, -0.4, -46), 7.0, 4.0, 5)
	island(Vector3(31, -0.4, -58), 9.0, 5.0, 9)
	sailboat(Color(0.9, 0.86, 0.78), world3).position = Vector3(18, -0.3, -30)
	gulls(5, Vector3(0, 0, -14), 14.0, 7.0, 3)
	sky_clouds(10, 90.0, 26.0, Vector3.ZERO, Vector2(-PI * 0.9, -PI * 0.1))
	# 바다에 박힌 깃대 (돛대처럼 굵은 기둥 + 꼭대기 쇠고리 + 밧줄)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.09
	pole.bottom_radius = 0.14
	pole.height = 7.0
	var pole_x := 0.0
	var pole_z := -7.5
	add_mesh(pole, wood_mat(Color(0.4, 0.27, 0.16), Vector3(0, 1, 0), 0.1), Vector3(pole_x, 3.1, pole_z))
	var cap := SphereMesh.new()
	cap.radius = 0.16
	cap.height = 0.32
	add_mesh(cap, std_mat(Color(0.85, 0.65, 0.25), 0.3, 0.8), Vector3(pole_x, 6.65, pole_z))
	splash(Vector3(pole_x, -0.6, pole_z), 10, 0.4)
	# 깃발 (위아래로 오르내림)
	_flag_mats = {}
	for k in FLAG_KINDS:
		var m := StandardMaterial3D.new()
		m.albedo_texture = _flag_tex(k)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.9
		_flag_mats[k] = m
	var q := QuadMesh.new()
	q.size = Vector2(1.9, 1.2)
	_flag_y0 = 0.8
	_flag_y1 = 6.0
	_flag = add_mesh(q, _flag_mats["real"], Vector3(pole_x + 0.98, _flag_y0, pole_z + 0.02))
	_flag.visible = false
	# 새벽빛에 반짝이는 등불 둘
	lantern(world3, Vector3(-5.2, 0, 3.8))
	lantern(world3, Vector3(5.2, 0, 3.8))


## 깃발 그림 (실제 천처럼 가장자리를 살짝 해지게)
func _flag_tex(kind: String) -> ImageTexture:
	var w := 192
	var h := 120
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var bg: Color = {"real": Color(0.72, 0.08, 0.07), "white": Color(0.95, 0.94, 0.9), "fish": Color(0.12, 0.38, 0.7), "gull": Color(0.95, 0.78, 0.2)}[kind]
	img.fill(bg)
	var rr := RandomNumberGenerator.new()
	rr.seed = hash(kind)
	# 천 결 · 얼룩
	for i in 900:
		var x := rr.randi() % w
		var y := rr.randi() % h
		img.set_pixel(x, y, bg.darkened(rr.randf_range(0.02, 0.12)))
	var ink := Color(0.97, 0.95, 0.9) if kind == "real" else Color(0.1, 0.1, 0.12)
	var disc := func(cx: float, cy: float, r: float, c: Color) -> void:
		for y in range(int(cy - r), int(cy + r) + 1):
			for x in range(int(cx - r), int(cx + r) + 1):
				if x >= 0 and y >= 0 and x < w and y < h and Vector2(x - cx, y - cy).length() <= r:
					img.set_pixel(x, y, c)
	var line := func(a: Vector2, b: Vector2, t: float, c: Color) -> void:
		var n := int(a.distance_to(b))
		for i in n + 1:
			var p := a.lerp(b, float(i) / maxf(n, 1))
			disc.call(p.x, p.y, t, c)
	match kind:
		"real":
			# 해골 + 엇갈린 뼈
			line.call(Vector2(60, 92), Vector2(132, 30), 5.0, ink)
			line.call(Vector2(60, 30), Vector2(132, 92), 5.0, ink)
			disc.call(96, 52, 24, ink)
			disc.call(96, 76, 13, ink)
			disc.call(86, 50, 6, bg)
			disc.call(106, 50, 6, bg)
			disc.call(96, 64, 3, bg)
		"fish":
			# 물고기 한 마리
			for y in range(36, 86):
				for x in range(56, 138):
					if pow((x - 96.0) / 40.0, 2) + pow((y - 61.0) / 22.0, 2) <= 1.0:
						img.set_pixel(x, y, Color(1.0, 0.75, 0.3))
			line.call(Vector2(136, 61), Vector2(162, 40), 6.0, Color(1.0, 0.75, 0.3))
			line.call(Vector2(136, 61), Vector2(162, 82), 6.0, Color(1.0, 0.75, 0.3))
			disc.call(74, 56, 4, Color(0.1, 0.1, 0.12))
		"gull":
			# 갈매기 실루엣
			line.call(Vector2(50, 70), Vector2(96, 50), 5.0, ink)
			line.call(Vector2(96, 50), Vector2(142, 70), 5.0, ink)
			disc.call(96, 54, 7, ink)
		_:
			pass
	# 해진 끝단
	for y in h:
		var cut := int(rr.randf_range(0, 6) + sin(y * 0.4) * 2.0)
		for x in range(w - cut, w):
			img.set_pixel(x, y, Color(0, 0, 0, 0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# ── 사람들 · 병 ──────────────────────────────────────────────
func _setup_game() -> void:
	var n := players.size()
	for i in n:
		var p: Dictionary = players[i]
		var s := int(p["slot"])
		scores[s] = 0
		_time_sum[s] = 0.0
		var x := (float(i) - (n - 1) * 0.5) * 2.6
		var pawn := make_pawn(p)
		pawn.position = Vector3(x, 0, 2.6)
		pawn.rotation.y = PI
		# 앞쪽 나무 상자 위의 유리병 (과녁)
		var crate := box(Vector3(0.7, 0.7, 0.7), wood_mat(Color(0.5, 0.34, 0.2), Vector3(1, 0, 0), 0.05), Vector3(x, 0.35, -2.2))
		crate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var gun := _pistol()
		gun.position = Vector3(x + 0.28, 0.95, 2.15)
		_rows[s] = {"pawn": pawn, "gun": gun, "x": x, "bottle": null}
		_new_bottle(s)


## 권총 (나무 손잡이 + 쇠 총열 + 놋쇠 띠). 앞 = -z
func _pistol() -> Node3D:
	var root := Node3D.new()
	world3.add_child(root)
	var iron := std_mat(Color(0.2, 0.2, 0.22), 0.35, 0.85)
	var brass := std_mat(Color(0.85, 0.62, 0.28), 0.3, 0.9)
	var wood := wood_mat(Color(0.42, 0.25, 0.13), Vector3(0, 0, 1), 0.0)
	var barrel_m := CylinderMesh.new()
	barrel_m.top_radius = 0.035
	barrel_m.bottom_radius = 0.042
	barrel_m.height = 0.42
	add_mesh(barrel_m, iron, Vector3(0, 0.04, -0.2), Basis(Vector3.RIGHT, PI / 2), root)
	var band := CylinderMesh.new()
	band.top_radius = 0.05
	band.bottom_radius = 0.05
	band.height = 0.03
	add_mesh(band, brass, Vector3(0, 0.04, -0.06), Basis(Vector3.RIGHT, PI / 2), root)
	box(Vector3(0.07, 0.08, 0.18), wood, Vector3(0, 0.02, 0.02), Basis(), root)
	box(Vector3(0.065, 0.2, 0.08), wood, Vector3(0, -0.08, 0.1), Basis(Vector3.RIGHT, -0.45), root)
	var muzzle := Node3D.new()
	muzzle.name = "Muzzle"
	muzzle.position = Vector3(0, 0.04, -0.42)
	root.add_child(muzzle)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


func _new_bottle(s: int) -> void:
	var row: Dictionary = _rows[s]
	if row["bottle"] is Node3D and is_instance_valid(row["bottle"]):
		(row["bottle"] as Node3D).queue_free()
	var b := Node3D.new()
	world3.add_child(b)
	b.position = Vector3(float(row["x"]), 0.7, -2.2)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.25, 0.55, 0.3, 0.55)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	glass.metallic_specular = 1.0
	glass.rim_enabled = true
	var body := CylinderMesh.new()
	body.top_radius = 0.1
	body.bottom_radius = 0.11
	body.height = 0.34
	add_mesh(body, glass, Vector3(0, 0.17, 0), Basis(), b)
	var neck := CylinderMesh.new()
	neck.top_radius = 0.035
	neck.bottom_radius = 0.09
	neck.height = 0.16
	add_mesh(neck, glass, Vector3(0, 0.42, 0), Basis(), b)
	var cork := CylinderMesh.new()
	cork.top_radius = 0.032
	cork.bottom_radius = 0.032
	cork.height = 0.05
	add_mesh(cork, std_mat(Color(0.6, 0.45, 0.28), 0.9), Vector3(0, 0.52, 0), Basis(), b)
	row["bottle"] = b


# ── 진행 (방장) ──────────────────────────────────────────────
func _start_game() -> void:
	if not is_client():
		_run_rounds()


func _is_done() -> bool:
	return _phase == "done"


func _run_rounds() -> void:
	for r in ROUNDS:
		await _play_round(r)
		if not is_inside_tree():
			return
	_phase = "done"


func _play_round(r: int) -> void:
	net_call("_qd_round", [r])
	await _big_text(tr("ROUND %d") % (r + 1), 0.6)
	await get_tree().create_timer(0.5, false).timeout
	net_call("_set_phase", ["wait"])
	# 긴장: 기다리는 동안 가짜 깃발이 0~2 번
	var total := rng.randf_range(1.8, 4.2) + r * 0.3
	var fakes := 0 if r == 0 else rng.randi_range(0, mini(2, r))
	var times := []
	for k in fakes:
		times.append(rng.randf_range(0.5, total - 0.9))
	times.sort()
	var t := 0.0
	for ft: float in times:
		await get_tree().create_timer(maxf(0.05, ft - t), false).timeout
		t = ft
		var kind: String = FLAG_KINDS[1 + rng.randi() % 3]
		net_call("_qd_fake", [kind, true])
		_cpu_fake_presses(r)
		await get_tree().create_timer(0.85, false).timeout
		t += 0.85
		net_call("_qd_fake", [kind, false])
	await get_tree().create_timer(maxf(0.2, total - t), false).timeout
	# 진짜 깃발!
	net_call("_qd_fire", [r])
	_cpu_real_presses(r)
	var waited := 0.0
	while waited < WINDOW and _shot.size() < players.size():
		await get_tree().process_frame
		waited += get_process_delta_time()
	net_call("_qd_result", [r, _shot.duplicate()])
	await get_tree().create_timer(2.3, false).timeout


func _set_phase(ph: String) -> void:
	_phase = ph


func _qd_round(r: int) -> void:
	_round = r
	_shot.clear()
	_cpu_plan.clear()
	_fake_on = false
	_pressed_local = false
	for s in _rows:
		_new_bottle(int(s))
		(_rows[s]["pawn"] as Node3D).rotation.z = 0.0
	_flag.visible = false
	if is_client():
		_big_text(tr("ROUND %d") % (r + 1), 0.6)


## 가짜 깃발 올림 / 내림
func _qd_fake(kind: String, up: bool) -> void:
	_fake_on = up
	_flag.material_override = _flag_mats[kind]
	_raise_flag(up, 0.22)
	if up:
		sfx("whoosh")


func _qd_fire(r: int) -> void:
	_round = r
	_phase = "fire"
	_flag_t = Time.get_ticks_msec() / 1000.0
	_flag.material_override = _flag_mats["real"]
	_raise_flag(true, 0.16)
	sfx("start")
	shake(0.15)


func _raise_flag(up: bool, time: float) -> void:
	_flag.visible = true
	var t := create_tween()
	t.tween_property(_flag, "position:y", _flag_y1 if up else _flag_y0, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT if up else Tween.EASE_IN)
	if not up:
		t.tween_callback(func() -> void: _flag.visible = false)


# ── 쏘기 ─────────────────────────────────────────────────────
func _input(e: InputEvent) -> void:
	if not playing or demo:
		return
	var k := e as InputEventKey
	if k and k.pressed and not k.echo and k.physical_keycode == KEY_SPACE:
		_press()


func _gui_input(e: InputEvent) -> void:
	if not playing or demo:
		return
	var mb := e as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		_press()


## 이 PC 사람이 쏨: 진짜 깃발 전이면 부정 출발(-1), 아니면 이 PC 시계로 잰 반응 시간
func _press() -> void:
	var me := local_slot()
	if me < 0 or _shot.has(me) or _pressed_local:
		return
	if _phase == "wait":
		_pressed_local = true
		net_input("shot", [_round, -1.0])
	elif _phase == "fire":
		_pressed_local = true
		net_input("shot", [_round, Time.get_ticks_msec() / 1000.0 - _flag_t])


var _pressed_local := false


func _net_input(slot: int, action: String, args: Array) -> void:
	if action != "shot" or args.size() < 2 or int(args[0]) != _round or _shot.has(slot):
		return
	if _phase != "wait" and _phase != "fire":
		return
	var rt := float(args[1])
	if rt >= 0.0 and _phase != "fire":
		rt = -1.0
	_shot[slot] = rt
	net_call("_qd_shot_fx", [slot, rt >= 0.0])


## 누가 쏘는 즉시 총소리 · 연기 (부정 출발이면 허공에 쏨)
func _qd_shot_fx(s: int, ok: bool) -> void:
	if not _rows.has(s):
		return
	var row: Dictionary = _rows[s]
	var gun: Node3D = row["gun"]
	var mz: Vector3 = (gun.get_node("Muzzle") as Node3D).global_position
	sfx("cannon")
	_flash(mz)
	debris(mz, Color(0.75, 0.72, 0.68), 6)
	var rec := create_tween()
	rec.tween_property(gun, "rotation:x", 0.5, 0.05)
	rec.tween_property(gun, "rotation:x", 0.0, 0.25).set_trans(Tween.TRANS_BACK)
	if not ok:
		float_at(Vector3(float(row["x"]), 2.4, 2.6), tr("FALSE START!"), Color(1.0, 0.4, 0.35), 34)
		var pawn: Node3D = row["pawn"]
		var sl := create_tween()
		sl.tween_property(pawn, "rotation:z", 0.25, 0.2)


func _flash(at: Vector3) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.75, 0.4)
	l.light_energy = 6.0
	l.omni_range = 4.0
	l.position = at
	world3.add_child(l)
	var t := create_tween()
	t.tween_property(l, "light_energy", 0.0, 0.18)
	t.tween_callback(l.queue_free)


## 판 결과: 가장 빠른 사람 +1, 병이 깨짐
func _qd_result(_r: int, shots: Dictionary) -> void:
	_phase = "result"
	_pressed_local = false
	var best := -1
	var best_t := 99.0
	for s in shots:
		var t := float(shots[s])
		if t >= 0.0 and t < best_t:
			best_t = t
			best = int(s)
	for s in shots:
		var t := float(shots[s])
		if t < 0.0 or not _rows.has(int(s)):
			continue
		var row: Dictionary = _rows[int(s)]
		var b = row["bottle"]
		if int(s) == best and b is Node3D and is_instance_valid(b):
			var bp: Vector3 = (b as Node3D).global_position + Vector3(0, 0.3, 0)
			debris(bp, Color(0.35, 0.7, 0.45), 18)
			sfx("snap")
			(b as Node3D).queue_free()
			row["bottle"] = null
		float_at(Vector3(float(row["x"]), 2.3, 2.6), "%.3f" % t, Color(1, 1, 1) if int(s) != best else Color(1.0, 0.85, 0.3), 30 if int(s) != best else 40)
	if best >= 0:
		if not is_client():
			scores[best] = int(scores[best]) + 1
			_time_sum[best] = float(_time_sum[best]) + best_t
		var p := player_by_slot(best)
		float_at(Vector3(float(_rows[best]["x"]), 3.0, 2.6), tr("FASTEST!"), Color(p["color"]).lightened(0.35), 46)
		sfx("trophy")
	else:
		_big_text(tr("NOBODY!"), 0.5)
	_raise_flag(false, 0.4)


# ── CPU (방장) ───────────────────────────────────────────────
## 가짜 깃발: 실력이 낮을수록 가끔 속아서 쏨
func _cpu_fake_presses(r: int) -> void:
	for p in players:
		if is_human(p):
			continue
		var s := int(p["slot"])
		var fool := 0.16 - skill(p) * 0.06
		if not _shot.has(s) and rng.randf() < fool:
			_cpu_shoot_later(s, r, rng.randf_range(0.18, 0.4), true)


func _cpu_real_presses(r: int) -> void:
	for p in players:
		if is_human(p):
			continue
		var s := int(p["slot"])
		if _shot.has(s):
			continue
		var base := lerpf(0.52, 0.27, skill(p) / 2.0)
		_cpu_shoot_later(s, r, base + rng.randf_range(-0.05, 0.14), false)


func _cpu_shoot_later(s: int, r: int, delay: float, fake: bool) -> void:
	await get_tree().create_timer(delay, false).timeout
	if not is_inside_tree() or _round != r or _shot.has(s):
		return
	if fake and _phase == "wait":
		_net_input(s, "shot", [r, -1.0])
	elif not fake and _phase == "fire":
		_net_input(s, "shot", [r, delay])


func _tick(delta: float) -> void:
	_clock += delta
	# 깃발이 바람에 펄럭
	if _flag and _flag.visible:
		_flag.rotation.y = sin(_clock * 6.0) * 0.12
		_flag.rotation.z = sin(_clock * 4.3) * 0.03
	# 기다리는 동안 숨죽인 듯 살짝 흔들
	for s in _rows:
		var pawn: Node3D = _rows[s]["pawn"]
		if _phase == "wait" or _phase == "fire":
			pawn.position.y = absf(sin(_clock * 3.0 + float(s))) * 0.01


func _ranking() -> Array:
	var order := players.duplicate()
	order.shuffle()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa := int(a["slot"])
		var sb := int(b["slot"])
		if int(scores[sa]) != int(scores[sb]):
			return int(scores[sa]) > int(scores[sb])
		return float(_time_sum[sa]) < float(_time_sum[sb]))
	return order


func _score_text(p: Dictionary) -> String:
	return "%d/%d" % [int(scores[int(p["slot"])]), ROUNDS]


## 온라인: 손님은 점수 · 단계만 받으면 됨 (깃발 · 총소리는 net_call 로)
func _net_state() -> Dictionary:
	return {"ph": _phase, "rd": _round}


func _net_apply(st: Dictionary) -> void:
	_round = int(st.get("rd", _round))
