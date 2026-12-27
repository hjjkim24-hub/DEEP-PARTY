extends "res://scripts/minigames/minigame_3d.gd"
## 대포 사격 (마우스): 배 난간에 대포 4문. 바다에서 크라켄 촉수가 불쑥불쑥 솟아요.
## 촉수를 클릭하면 내 대포가 그쪽으로 쏴요. 포탄이 닿을 때 아직 솟아 있으면 명중! 금빛 촉수는 3점.
## 같은 촉수를 여럿이 노리면 먼저 닿은 사람 점수. 30초.

const SEA_Y := -3.2              ## 바다 높이 (갑판은 0)
const RELOAD := 0.55
const BALL_SPEED := 30.0

var _cannons := {}      ## slot → {node, barrel, pos, reload, yaw, pitch}
var _targets: Array = []  ## {id, pos, gold, up_until, alive, tn, node, hit_by}
var _balls: Array = []
var _spawn := 0.0
var _elapsed := 0.0
var _next_id := 0
var _ai := {}
var _cursor: MeshInstance3D
var _scope: Control              ## 조준경 커서 (마우스 화살표 대신)
const ScopeCursor := preload("res://scripts/ui/scope_cursor.gd")


func _init() -> void:
	auto_bake = true
	title = "CANNON VOLLEY"
	how_to = "Tentacles burst out of the sea! Click one to fire your cannon at it. Golden tentacles are worth 3 points. Hit the most in 30 seconds!"
	goal = "Most hits wins!"
	controls = "MOUSE"
	duration = 30.0


func _build_stage() -> void:
	env_sea_day()
	sun.rotation_degrees = Vector3(-40, 160, 0)
	# 먼 바다가 하늘빛 안개로 스르르 이어지게
	env.fog_light_color = Color(0.66, 0.77, 0.86)
	env.fog_density = 0.0045
	env.fog_sky_affect = 0.0
	ocean(SEA_Y, 260.0)
	# 먼 바다 (파도 없는 큰 판, 수평선까지)
	var far := ocean(SEA_Y - 1.3, 5000.0)
	(far.mesh as PlaneMesh).subdivide_width = 2
	(far.mesh as PlaneMesh).subdivide_depth = 2
	(far.material_override as ShaderMaterial).set_shader_parameter("amp", 0.0)
	cam.fov = 50.0
	cam.position = Vector3(0, 6.2, 9.0)
	cam.look_at(Vector3(0, -1.0, -14.0))
	_build_deck()
	# 수평선: 구름 · 먼 바위섬
	sky_clouds(14, 260.0, 38.0, Vector3.ZERO, Vector2(-1.3, 1.3))
	var rr := RandomNumberGenerator.new()
	rr.seed = 17
	island(Vector3(-30, SEA_Y - 1.3, -230), 26.0, 16.0, 2)
	island(Vector3(40, SEA_Y - 1.3, -260), 18.0, 11.0, 5)
	island(Vector3(140, SEA_Y - 1.3, -220), 12.0, 8.0, 8)
	# 먼 바다를 지나가는 범선 두 척 · 갈매기 · 떠다니는 나무통
	for k in 2:
		var sb := sailboat(Color(0.9, 0.88, 0.8), world3, 2.6, 1.0, 0.55)
		sb.scale = Vector3.ONE * (6.5 if k == 0 else 4.5)
		sb.position = Vector3(-70.0 if k == 0 else 85.0, SEA_Y - 1.3, -140.0 if k == 0 else -175.0)
		sb.rotation.y = 0.3 if k == 0 else 2.9
	gulls(5, Vector3(0, 0, -16), 14.0, 10.0, 9)
	sea_debris(6, 26.0, 40.0, SEA_Y + 0.1, 3, Vector3(0, 0, -6))



func _build_deck() -> void:
	var rr := RandomNumberGenerator.new()
	rr.seed = 5
	var cols := [Color(0.36, 0.27, 0.19), Color(0.4, 0.3, 0.21), Color(0.33, 0.25, 0.18)]
	# 갑판 널 (앞뒤로 길게)
	for k in 26:
		var x := -13.0 + k * 1.04
		box(Vector3(1.0, 0.2, 9.0), wood_mat(cols[k % 3], Vector3(0, 0, 1), 0.05), Vector3(x, -0.1, 4.5 + rr.randf_range(-0.05, 0.05)))
	# 뱃전 (난간 벽) + 손잡이 + 기둥
	var hull := wood_mat(Color(0.28, 0.18, 0.12), Vector3(1, 0, 0), 0.2)
	var rail := wood_mat(Color(0.45, 0.31, 0.2), Vector3(1, 0, 0), 0.05)
	box(Vector3(28.0, 1.0, 0.35), hull, Vector3(0, 0.5, -0.1))
	box(Vector3(28.4, 0.16, 0.55), rail, Vector3(0, 1.08, -0.1))
	box(Vector3(28.0, 4.0, 0.4), hull, Vector3(0, -2.2, -0.35))
	for k in 15:
		box(Vector3(0.24, 1.15, 0.24), rail, Vector3(-14.0 + k * 2.0, 0.55, 0.15))
	# 대포 구멍 사이 밧줄 감개 · 나무통
	var barrel := wood_mat(Color(0.42, 0.29, 0.18), Vector3(0, 1, 0), 0.1)
	for x: float in [-9.5, 9.5]:
		var c := CylinderMesh.new()
		c.top_radius = 0.42
		c.bottom_radius = 0.42
		c.height = 1.0
		add_mesh(c, barrel, Vector3(x, 0.5, 2.2))
	# 포탄 더미 · 밧줄 감개 · 양동이
	var iron := std_mat(Color(0.07, 0.07, 0.08), 0.45, 0.8)
	var ball := SphereMesh.new()
	ball.radius = 0.1
	ball.height = 0.2
	for cx: float in [-6.2, -1.4, 1.8, 6.6]:
		var base := Vector3(cx, 0.1, 1.15)
		for i in 3:
			for j in 3 - i:
				for kk in 3 - i:
					add_mesh(ball, iron, base + Vector3((j - (2 - i) * 0.5) * 0.205, i * 0.165, (kk - (2 - i) * 0.5) * 0.205))
	var rope := std_mat(Color(0.62, 0.5, 0.33), 0.95)
	for x: float in [-11.5, 11.5]:
		for k in 4:
			var tor := TorusMesh.new()
			tor.inner_radius = 0.25 + k * 0.04
			tor.outer_radius = 0.42 + k * 0.04
			add_mesh(tor, rope, Vector3(x, 0.07 + k * 0.1, 3.0))
	# 돛대 밑동 (뒤쪽 화면 밖으로)
	var mast := CylinderMesh.new()
	mast.top_radius = 0.35
	mast.bottom_radius = 0.4
	mast.height = 14.0
	add_mesh(mast, wood_mat(Color(0.4, 0.28, 0.18), Vector3(0, 1, 0), 0.1), Vector3(-11.0, 7.0, 6.0))


func _make_cannon(p: Dictionary, x: float) -> Dictionary:
	var root := Node3D.new()
	root.position = Vector3(x, 0, 1.0)
	root.scale = Vector3.ONE * 0.85
	world3.add_child(root)
	var dark := std_mat(Color(0.08, 0.08, 0.09), 0.35, 0.85)
	var wood := wood_mat(Color(0.38, 0.24, 0.15), Vector3(0, 0, 1), 0.05)
	# 받침 (바퀴 달린 나무 수레)
	box(Vector3(1.1, 0.45, 1.6), wood, Vector3(0, 0.38, 0.1), Basis(), root)
	for sx: float in [-0.6, 0.6]:
		for sz: float in [-0.45, 0.6]:
			var wh := CylinderMesh.new()
			wh.top_radius = 0.24
			wh.bottom_radius = 0.24
			wh.height = 0.14
			add_mesh(wh, wood, Vector3(sx, 0.24, sz), Basis(Vector3(0, 0, 1), PI / 2), root)
	# 포신 (yaw → pitch 순서로 돌아가는 받침대)
	var yaw := Node3D.new()
	yaw.position = Vector3(0, 0.85, 0.1)
	root.add_child(yaw)
	var pitch := Node3D.new()
	yaw.add_child(pitch)
	var tube := CylinderMesh.new()
	tube.top_radius = 0.2
	tube.bottom_radius = 0.29
	tube.height = 2.0
	tube.radial_segments = 24
	add_mesh(tube, dark, Vector3(0, 0, -0.75), Basis(Vector3(1, 0, 0), PI / 2), pitch)
	for zz: float in [-1.7, -0.9, 0.05]:
		var ring := CylinderMesh.new()
		ring.top_radius = 0.31 if zz > -0.5 else 0.25
		ring.bottom_radius = ring.top_radius
		ring.height = 0.1
		add_mesh(ring, dark, Vector3(0, 0, zz), Basis(Vector3(1, 0, 0), PI / 2), pitch)
	var knob := SphereMesh.new()
	knob.radius = 0.2
	knob.height = 0.4
	add_mesh(knob, dark, Vector3(0, 0, 0.35), Basis(), pitch)
	# 내 색 깃발 (막대 + 천)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.035
	pole.bottom_radius = 0.035
	pole.height = 1.6
	add_mesh(pole, wood, Vector3(0.62, 1.2, 0.85), Basis(), root)
	var flag := std_mat(p["color"], 0.8)
	flag.cull_mode = BaseMaterial3D.CULL_DISABLED
	box(Vector3(0.02, 0.36, 0.55), flag, Vector3(0.63, 1.8, 0.58), Basis(), root)
	return {"node": root, "yaw": yaw, "pitch": pitch, "pos": root.position + Vector3(0, 0.72, 0.1), "reload": 0.0}


func _setup_game() -> void:
	var n := players.size()
	for i in n:
		var p: Dictionary = players[i]
		var x := (float(i) - (n - 1) * 0.5) * 3.2
		_cannons[int(p["slot"])] = _make_cannon(p, x)
		# 대포 뒤에 선 내 말
		var pawn := make_pawn(p)
		pawn.position = Vector3(x + 0.4, 0, 2.15)
		pawn.scale = Vector3.ONE * 1.05
		pawn.rotation.y = PI
		_ai[int(p["slot"])] = {"t": rng.randf_range(0.3, 1.1), "aim": -1}
		scores[int(p["slot"])] = 0
	# 내 조준점 (바다 위 동그라미)
	var q := TorusMesh.new()
	q.inner_radius = 0.55
	q.outer_radius = 0.7
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1, 1, 1, 0.8)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cursor = add_mesh(q, m, Vector3(0, SEA_Y + 0.2, -10))
	_cursor.visible = false
	if not demo:
		_scope = ScopeCursor.new()
		_scope.visible = false
		add_child(_scope)


func _start_game() -> void:
	_elapsed = 0.0
	_spawn = 0.3


func _tick(delta: float) -> void:
	_elapsed += delta
	_t3 += delta
	_spawn -= delta
	if _spawn <= 0.0 and not is_client():
		_spawn_target()
		_spawn = lerpf(0.85, 0.28, pressure()) * rng.randf_range(0.8, 1.2)
	for s in _cannons:
		_cannons[s]["reload"] = maxf(0.0, float(_cannons[s]["reload"]) - delta)
	_update_targets(delta)
	_update_balls(delta)
	_think(delta)
	_human(delta)


# ── 촉수 ─────────────────────────────────────────────────────
func _spawn_target() -> void:
	var p := pressure()
	var alive := _targets.filter(func(t: Dictionary) -> bool: return t["alive"])
	if alive.size() >= int(lerpf(5.0, 10.0, p)):
		return
	var pos := Vector3.ZERO
	for tries in 10:
		pos = Vector3(rng.randf_range(-14.0, 14.0), SEA_Y, rng.randf_range(-26.0, -7.0))
		var ok := true
		for t in alive:
			if (t["pos"] as Vector3).distance_to(pos) < 4.0:
				ok = false
		if ok:
			break
	var gold := rng.randf() < lerpf(0.16, 0.08, p)
	var length := rng.randf_range(6.0, 8.5)
	var dir := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
	var up := lerpf(2.9, 0.95, p) * rng.randf_range(0.85, 1.15)
	var phase := rng.randf() * TAU
	# 후반엔 옆으로 헤엄치며 움직임 (포탄이 날아가는 동안 비켜 감 → 앞을 내다보고 쏴야 함)
	var vel := Vector3(rng.randf_range(-1.0, 1.0), 0, rng.randf_range(-0.3, 0.3)).normalized() * (0.0 if p < 0.35 else lerpf(0.0, 4.2, (p - 0.35) / 0.65))
	net_call("_target_do", [_next_id, pos, gold, length, dir, up, phase, vel])
	_next_id += 1


## 촉수 하나 솟음 (방장이 정한 대로 모두 같게)
func _target_do(id: int, pos: Vector3, gold: bool, length: float, dir: Vector3, up: float, phase: float, vel: Vector3) -> void:
	var tn := tentacle(length, 0.85, dir)
	var node: Node3D = tn["root"]
	var m: ShaderMaterial = tn["mat"]
	m.set_shader_parameter("tip", 0.18)
	m.set_shader_parameter("pattern_scale", 1.9)
	if gold:
		m.set_shader_parameter("neon", Color(1.0, 0.82, 0.25))
		m.set_shader_parameter("deep", Color(0.35, 0.2, 0.02))
		m.set_shader_parameter("vein_col", Color(1.0, 0.95, 0.6))
		m.set_shader_parameter("bio", 1.0)
	node.position = pos + Vector3(0, -length, 0)
	var foam := MeshInstance3D.new()
	var fq := QuadMesh.new()
	fq.size = Vector2(3.2, 3.2)
	fq.orientation = PlaneMesh.FACE_Y
	foam.mesh = fq
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.95, 0.97, 1.0, 0.0)
	fm.albedo_texture = _soft_dot()
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.roughness = 0.8
	foam.material_override = fm
	foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	foam.position = pos + Vector3(0, 0.12, 0)
	world3.add_child(foam)
	var t := {"foam": foam, "id": id, "pos": pos, "gold": gold, "alive": true, "tn": tn, "node": node, "len": length,
		"up_until": _elapsed + up, "phase": phase, "rise": 0.0, "vel": vel}
	_targets.append(t)
	splash(pos + Vector3(0, 0.3, 0), 30, 1.1)
	sfx("splash", 120)


func _update_targets(delta: float) -> void:
	for t in _targets.duplicate():
		var node: Node3D = t["node"]
		if not is_instance_valid(node):
			if is_instance_valid(t.get("foam")):
				(t["foam"] as Node3D).queue_free()
			_targets.erase(t)
			continue
		var m: ShaderMaterial = (t["tn"] as Dictionary)["mat"]
		var length: float = t["len"]
		if t["alive"]:
			t["rise"] = minf(1.0, float(t["rise"]) + delta * 3.0)
			if _elapsed > float(t["up_until"]):
				t["alive"] = false
		else:
			t["rise"] = float(t["rise"]) - delta * 2.2
			if float(t["rise"]) <= 0.0:
				node.queue_free()
				if is_instance_valid(t.get("foam")):
					(t["foam"] as Node3D).queue_free()
				_targets.erase(t)
				continue
		if t["alive"]:
			var nv: Vector3 = t["vel"]
			var np: Vector3 = (t["pos"] as Vector3) + nv * delta
			if absf(np.x) > 16.0:
				t["vel"] = Vector3(-nv.x, 0, nv.z)
			t["pos"] = np
			node.position.x = np.x
			node.position.z = np.z
		var r: float = t["rise"]
		var e := 1.0 - pow(1.0 - clampf(r, 0.0, 1.0), 3.0)
		node.position.y = SEA_Y - length * (1.0 - e) - 0.4
		var foam: MeshInstance3D = t.get("foam")
		if is_instance_valid(foam):
			foam.position = Vector3(node.position.x, SEA_Y + 0.12, node.position.z)
			var fa := clampf(r, 0.0, 1.0) * (0.55 + 0.1 * sin(_t3 * 3.0 + float(t["phase"])))
			(foam.material_override as StandardMaterial3D).albedo_color.a = fa
			foam.scale = Vector3.ONE * (1.0 + 0.08 * sin(_t3 * 2.0 + float(t["phase"])))
		var ph: float = t["phase"]
		m.set_shader_parameter("pitch", sin(_t3 * 1.7 + ph) * 0.3)
		m.set_shader_parameter("curl", 1.1 + sin(_t3 * 2.3 + ph) * 0.6)
		m.set_shader_parameter("wave", 0.5)
		m.set_shader_parameter("sway", 0.6)
		m.set_shader_parameter("wtime", _t3)


## 촉수 몸통의 가운데쯤 (조준 · 맞는 자리)
func _aim_point(t: Dictionary) -> Vector3:
	return (t["pos"] as Vector3) + Vector3(0, float(t["len"]) * 0.45, 0)


# ── 사람: 클릭하면 마우스 가까운 촉수로 ──────────────────────
func _human(_delta: float) -> void:
	for p in players:
		if not is_local(p):
			continue
		var g := mouse_ground(SEA_Y)
		# 바다 위 고리는 작게 (어디 떨어질지) · 화면엔 조준경
		_cursor.visible = g != Vector3.INF and playing
		_cursor.scale = Vector3.ONE * 0.6
		if g != Vector3.INF:
			_cursor.position = g + Vector3(0, 0.15, 0)
			_cursor.rotation.x = 0.0
		if _scope:
			_scope.keep = 0.25 if playing and not demo else 0.0
			_scope.lock = playing and not _pick_under_mouse().is_empty()
			_scope.color = Color(1, 1, 1) if float((_cannons[int(p["slot"])] as Dictionary)["reload"]) <= 0.0 else Color(0.75, 0.75, 0.75, 0.6)


func _gui_input(e: InputEvent) -> void:
	if not playing or demo:
		return
	var mb := e as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	var best := _pick_under_mouse()
	if _scope and float((_cannons[GameState.my_slot] as Dictionary).get("reload", 0.0) if _cannons.has(GameState.my_slot) else 0.0) <= 0.0:
		_scope.fire()
	if not best.is_empty():
		net_input("fire", [int(best["id"]), _aim_point(best)])
	else:
		var g := mouse_ground(SEA_Y)
		if g != Vector3.INF:
			net_input("fire", [-1, g])


## 방장: 그 자리 사람이 쏨 (촉수를 골랐으면 방장 PC 의 그 촉수 자리로)
func _net_input(slot: int, action: String, args: Array) -> void:
	if action != "fire" or not playing or args.size() < 2:
		return
	var id := int(args[0])
	for t in _targets:
		if int(t["id"]) == id and t["alive"]:
			_fire(slot, t)
			return
	_fire_at(slot, args[1], -1)


func _pick_under_mouse() -> Dictionary:
	var m := mouse_vp()
	var best: Dictionary = {}
	var bd := 90.0 * (float(vp.size.y) / 1080.0)
	for t in _targets:
		if not t["alive"]:
			continue
		for f: float in [0.15, 0.45, 0.75]:
			var sp := cam.unproject_position((t["pos"] as Vector3) + Vector3(0, float(t["len"]) * f, 0))
			var d := sp.distance_to(m)
			if d < bd:
				bd = d
				best = t
	return best


# ── 대포 · 포탄 ──────────────────────────────────────────────
func _fire(s: int, t: Dictionary) -> void:
	_fire_at(s, _aim_point(t), int(t["id"]))


func _fire_at(s: int, at: Vector3, target_id: int) -> void:
	var c: Dictionary = _cannons[s]
	if float(c["reload"]) > 0.0:
		return
	net_call("_fire_do", [s, at, target_id])


## 포탄 발사 (모두 같게)
func _fire_do(s: int, at: Vector3, target_id: int) -> void:
	var c: Dictionary = _cannons[s]
	c["reload"] = RELOAD
	var from: Vector3 = c["pos"]
	var d := at - from
	(c["yaw"] as Node3D).rotation.y = atan2(-d.x, -d.z)
	var flat := Vector2(d.x, d.z).length()
	(c["pitch"] as Node3D).rotation.x = clampf(atan2(d.y, flat) + 0.12, -0.35, 0.5)
	var muzzle: Vector3 = from + (Basis(Vector3.UP, atan2(-d.x, -d.z)) * Vector3(0, 0.15, -1.8))
	var fly := clampf(muzzle.distance_to(at) / BALL_SPEED, 0.35, 1.1)
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.2
	sm.height = 0.4
	ball.mesh = sm
	ball.material_override = std_mat(Color(0.06, 0.06, 0.07), 0.4, 0.7)
	world3.add_child(ball)
	ball.position = muzzle
	_balls.append({"node": ball, "from": muzzle, "to": at, "t": 0.0, "fly": fly, "slot": s, "target": target_id})
	# 반동 · 연기 · 소리
	var pn: Node3D = c["pitch"]
	var tw := create_tween()
	tw.tween_property(pn, "position:z", 0.35, 0.05)
	tw.tween_property(pn, "position:z", 0.0, 0.3).set_trans(Tween.TRANS_SINE)
	_smoke(muzzle)
	_flash(muzzle)
	sfx("cannon", 50)
	if is_local(player_by_slot(s)):
		shake(0.3)


func _update_balls(delta: float) -> void:
	var list := _balls.duplicate()
	list.shuffle()   # 같은 순간에 닿으면 누가 먼저인지 무작위
	for b in list:
		b["t"] = float(b["t"]) + delta
		var f := clampf(float(b["t"]) / float(b["fly"]), 0.0, 1.0)
		var node: Node3D = b["node"]
		var arc := sin(f * PI) * (b["from"] as Vector3).distance_to(b["to"]) * 0.08
		node.position = (b["from"] as Vector3).lerp(b["to"], f) + Vector3(0, arc, 0)
		if f >= 1.0:
			_balls.erase(b)
			node.queue_free()
			if not is_client():
				_land(b)


func _land(b: Dictionary) -> void:
	var at: Vector3 = b["to"]
	var s: int = b["slot"]
	for t in _targets:
		# 포탄이 떨어진 자리에 아직 그 촉수가 있어야 명중 (움직이는 촉수는 비켜 갈 수 있음)
		var near := Vector2(at.x - (t["pos"] as Vector3).x, at.z - (t["pos"] as Vector3).z).length() < 1.5
		if t["alive"] and near and (int(t["id"]) == int(b["target"]) or int(b["target"]) == -1):
			net_call("_hit_do", [s, int(t["id"]), at])
			return
	# 빗나감: 물기둥
	net_call("_miss_do", [at])


func _hit_do(s: int, id: int, at: Vector3) -> void:
	for t in _targets:
		if int(t["id"]) != id:
			continue
		t["alive"] = false
		var pts := 3 if t["gold"] else 1
		if not is_client():
			scores[s] = int(scores[s]) + pts
		sfx("explode", 60)
		_burst(at, t["gold"])
		_flinch(t)
		var p := player_by_slot(s)
		float_at(at + Vector3(0, 1.2, 0), "+%d" % pts, GOLD if t["gold"] else Color(p["color"]).lightened(0.3), 48)
		return


func _miss_do(at: Vector3) -> void:
	splash(Vector3(at.x, SEA_Y + 0.2, at.z), 40, 1.5)
	sfx("splash", 60)


## 온라인: 촉수 자리 보정 (움직이는 촉수)
func _net_state() -> Dictionary:
	var tp := {}
	for t in _targets:
		if t["alive"]:
			tp[int(t["id"])] = t["pos"]
	return {"tp": tp}


func _net_apply(st: Dictionary) -> void:
	var tp: Dictionary = st.get("tp", {})
	for t in _targets:
		var id := int(t["id"])
		if tp.has(id):
			# 내 화면에서도 스스로 움직이고 있으니 아주 조금씩만 맞춤 (절반씩 당기면 소식이 올 때마다 덜컥거림)
			var off := (tp[id] as Vector3).distance_to(t["pos"])
			t["pos"] = (t["pos"] as Vector3).lerp(tp[id], 0.5 if off > 1.5 else 0.08)
		elif t["alive"] and float(t["rise"]) >= 1.0:
			t["alive"] = false


## 맞은 촉수: 확 젖혀지며 움찔 → 물속으로
func _flinch(t: Dictionary) -> void:
	var m: ShaderMaterial = (t["tn"] as Dictionary)["mat"]
	t["phase"] = float(t["phase"]) + 2.0
	m.set_shader_parameter("glow", 1.0)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("glow", v), 1.0, 0.0, 0.5)
	var n: Node3D = t["node"]
	var r0 := n.rotation
	var tw2 := create_tween()
	tw2.tween_property(n, "rotation", r0 + Vector3(-0.5, 0, 0.3), 0.08)
	tw2.tween_property(n, "rotation", r0, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	# 먹물이 퍽
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 14
	p.lifetime = 1.4
	p.explosiveness = 0.95
	p.spread = 180.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.0
	p.gravity = Vector3(0, -1.5, 0)
	p.damping_min = 1.5
	p.damping_max = 2.5
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.2
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	var sm := ShaderMaterial.new()
	sm.shader = SmokeShader
	sm.set_shader_parameter("tint", Color(0.05, 0.12, 0.04))
	sm.set_shader_parameter("opacity", 0.75)
	q.material = sm
	p.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = g
	p.position = _aim_point(t)
	world3.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


func _burst(at: Vector3, gold: bool) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 34
	p.lifetime = 0.8
	p.explosiveness = 1.0
	p.spread = 180.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 7.0
	p.gravity = Vector3(0, -9, 0)
	var s := SphereMesh.new()
	s.radius = 0.12
	s.height = 0.24
	s.radial_segments = 8
	s.rings = 4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.85, 0.3) if gold else Color(0.55, 1.0, 0.35)
	s.material = m
	p.mesh = s
	p.position = at
	world3.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)
	splash(Vector3(at.x, SEA_Y + 0.2, at.z), 40, 1.3)


## 포구 화염: 순간 번쩍이는 불덩이 + 빛
func _flash(at: Vector3) -> void:
	var fb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.35
	sm.height = 0.7
	fb.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.75, 0.35, 0.95)
	fb.material_override = m
	fb.position = at
	world3.add_child(fb)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.7, 0.35)
	l.light_energy = 6.0
	l.omni_range = 7.0
	l.position = at
	world3.add_child(l)
	var t := create_tween().set_parallel(true)
	t.tween_property(fb, "scale", Vector3.ONE * 2.2, 0.12)
	t.tween_property(m, "albedo_color:a", 0.0, 0.14)
	t.tween_property(l, "light_energy", 0.0, 0.18)
	t.chain().tween_callback(fb.queue_free)
	t.chain().tween_callback(l.queue_free)


func _smoke(at: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 18
	p.lifetime = 1.8
	p.explosiveness = 0.9
	p.direction = Vector3(0, 0.4, -1)
	p.spread = 25.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.5
	p.gravity = Vector3(0, 0.6, 0)
	p.damping_min = 1.5
	p.damping_max = 2.5
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	var m := ShaderMaterial.new()
	m.shader = SmokeShader
	m.set_shader_parameter("opacity", 0.55)
	m.set_shader_parameter("tint", Color(0.75, 0.75, 0.78))
	q.material = m
	p.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.9))
	g.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = g
	p.position = at
	world3.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


# ── CPU ──────────────────────────────────────────────────────
func _think(delta: float) -> void:
	for p in players:
		if is_human(p):
			continue
		var s := int(p["slot"])
		var a: Dictionary = _ai[s]
		a["t"] = float(a["t"]) - delta
		if float(a["t"]) > 0.0:
			continue
		var sk := skill(p)
		a["t"] = lerpf(0.75, 0.38, sk / 2.0) + rng.randf_range(0.0, 0.3)
		var cands := _targets.filter(func(t: Dictionary) -> bool: return t["alive"] and _elapsed < float(t["up_until"]) - 0.4)
		if cands.is_empty():
			continue
		# 금빛 먼저, 아니면 가까운 것 (가끔 빗맞힘)
		var c: Dictionary = (_cannons[s] as Dictionary)
		cands.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
			var dx := (x["pos"] as Vector3).distance_to(c["pos"]) - (12.0 if x["gold"] else 0.0)
			var dy := (y["pos"] as Vector3).distance_to(c["pos"]) - (12.0 if y["gold"] else 0.0)
			return dx < dy)
		var pick: Dictionary = cands[mini(rng.randi() % 3, cands.size() - 1)]
		if rng.randf() < lerpf(0.35, 0.1, sk / 2.0):
			_fire_at(s, _aim_point(pick) + Vector3(rng.randf_range(-2.5, 2.5), 0, rng.randf_range(-2.0, 2.0)), -1)
		else:
			# 움직이는 촉수는 실력만큼 앞을 내다보고 쏨
			var lead: float = (_aim_point(pick).distance_to(c["pos"]) / BALL_SPEED) * lerpf(0.3, 0.95, sk / 2.0)
			_fire_at(s, _aim_point(pick) + (pick["vel"] as Vector3) * lead, int(pick["id"]))


func _score_text(p: Dictionary) -> String:
	return str(int(scores[int(p["slot"])]))


## 끝나거나 나가면 마우스 화살표를 되돌림
func _exit_tree() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	super._exit_tree()
