extends "res://scripts/minigames/minigame_3d.gd"
## 화약통 넘기기 (마우스로 걷기): 뗏목 위, 심지가 타들어 가는 화약통을 든 사람이 술래.
## 다른 사람에게 닿으면 화약통이 넘어가요 (넘겨받은 사람은 잠깐 못 넘김). 펑! 터지면 든 사람이 탈락.
## 마지막까지 남은 사람이 승리. 터질 때마다 다음 심지는 더 짧아져요.

const RAFT_R := 6.6
const PASS_R := 0.9

var _holder := -1
var _fuse := 0.0
var _fuse_max := 0.0
var _no_pass := 0.0
var _out_at := {}
var _order := 0
var _keg: Node3D
var _spark: CPUParticles3D
var _keg_light: OmniLight3D
var _ai := {}
var _wait := 0.0
var _raft: Node3D


func _init() -> void:
	title = "POWDER KEG"
	how_to = "Someone is holding a lit powder keg! Bump into another player to pass it on. It blows up at a random moment - whoever holds it is out. Last one standing wins!"
	goal = "Don't be holding it when it blows!"
	controls = "KEYS"
	duration = 999.0
	show_timer = false


func _build_stage() -> void:
	env_sea_day()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	var sea := ocean(-0.55, 180.0, RAFT_R + 1.5)
	(sea.material_override as ShaderMaterial).set_shader_parameter("crest_foam", 0.6)
	cam.fov = 46.0
	cam.position = Vector3(0, 12.8, 11.6)
	cam.look_at(Vector3(0, 0, 0.6))
	_raft = Node3D.new()
	world3.add_child(_raft)
	build_raft(_raft, RAFT_R, 31)
	deck_clutter(_raft, [Vector3(-3.9, 0, -3.4), Vector3(4.3, 0, 2.6), Vector3(-4.6, 0, 1.9), Vector3(2.6, 0, -4.6)], 9)
	bake_static.call_deferred(_raft)   # 뗏목 조각 합치기 (뗏목은 통째로 출렁)
	sea_debris(7, RAFT_R + 3.0, RAFT_R + 9.0, -0.45, 8)
	gulls(4, Vector3(0, 0, -16), 12.0, 5.0, 4)
	# 가장자리 화약통 더미 · 횃불 기둥
	for a: float in [0.6, 2.2, 3.7, 5.1]:
		var p := Vector3(cos(a), 0, sin(a)) * (RAFT_R - 0.6)
		barrel(_raft, p, 0.32, 0.75, Color(0.36, 0.22, 0.12))
	for k in 4:
		var a := TAU * (k + 0.125) / 4.0
		torch(_raft, Vector3(cos(a), 0, sin(a)) * (RAFT_R - 0.3), 1.8)


func _setup_game() -> void:
	walk_radius = RAFT_R - 0.8
	var n := players.size()
	for i in n:
		var p: Dictionary = players[i]
		var a := TAU * float(i) / n + PI * 0.25
		var w := add_walker(p, Vector3(cos(a), 0, sin(a)) * 3.2, 5.0)
		(w["node"] as Node3D).reparent(_raft, false)
		_ai[int(p["slot"])] = {"t": 0.0, "goal": w["pos"]}
		scores[int(p["slot"])] = 1
	# 머리 위에 드는 화약통 + 심지 불꽃
	_keg = Node3D.new()
	world3.add_child(_keg)
	barrel(_keg, Vector3.ZERO, 0.32, 0.62, Color(0.26, 0.15, 0.08))
	# 화약 표시: 붉은 칠 띠
	var band := CylinderMesh.new()
	band.top_radius = 0.325
	band.bottom_radius = 0.325
	band.height = 0.09
	add_mesh(band, std_mat(Color(0.6, 0.08, 0.05), 0.7), Vector3(0, 0.31, 0), Basis(), _keg)
	# 심지: 뚜껑 가운데서 구불구불 올라온 꼰 줄
	var fuse := std_mat(Color(0.22, 0.17, 0.12), 0.95)
	var fp := [Vector3(0.05, 0.58, 0.0), Vector3(0.08, 0.68, 0.03), Vector3(0.04, 0.76, 0.06), Vector3(0.0, 0.82, 0.03)]
	for k in fp.size() - 1:
		var a: Vector3 = fp[k]
		var b: Vector3 = fp[k + 1]
		var d := b - a
		var c := CylinderMesh.new()
		c.top_radius = 0.018
		c.bottom_radius = 0.018
		c.height = d.length()
		c.radial_segments = 6
		var y := d.normalized()
		var x := y.cross(Vector3(0, 0, 1)).normalized()
		add_mesh(c, fuse, (a + b) * 0.5, Basis(x, y, x.cross(y)), _keg)
	_spark = CPUParticles3D.new()
	_spark.amount = 30
	_spark.lifetime = 0.5
	_spark.direction = Vector3.UP
	_spark.spread = 60.0
	_spark.initial_velocity_min = 1.0
	_spark.initial_velocity_max = 2.5
	_spark.gravity = Vector3(0, -4, 0)
	var sm := SphereMesh.new()
	sm.radius = 0.03
	sm.height = 0.06
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(1.0, 0.75, 0.3)
	sm.material = smat
	_spark.mesh = sm
	_spark.position = Vector3(0, 0.83, 0.03)
	_keg.add_child(_spark)
	_keg_light = OmniLight3D.new()
	_keg_light.light_color = Color(1.0, 0.6, 0.25)
	_keg_light.light_energy = 2.5
	_keg_light.omni_range = 4.0
	_keg_light.position = Vector3(0, 0.9, 0)
	_keg.add_child(_keg_light)
	_keg.scale = Vector3.ONE * 1.15


func _start_game() -> void:
	_new_round()


func _alive() -> Array:
	return walkers.keys().filter(func(s: int) -> bool: return not walkers[s]["out"])


func _new_round() -> void:
	if is_client():
		return
	var alive := _alive()
	if alive.size() <= 1:
		return
	# 15 ~ 25초 사이 아무 때나 터짐 (아무도 모름)
	net_call("_round_do", [alive[rng.randi() % alive.size()], rng.randf_range(15.0, 25.0)])


func _round_do(holder: int, fuse_max: float) -> void:
	_holder = holder
	_fuse_max = fuse_max
	_fuse = _fuse_max
	_no_pass = 0.8
	_keg.visible = true
	sfx("toast")


func _tick(delta: float) -> void:
	_t3 += delta
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0:
			_new_round()
		step_walkers(delta)
		return
	if _holder < 0:
		return
	_fuse -= delta
	_no_pass = maxf(0.0, _no_pass - delta)
	_think(delta)
	# 든 사람은 조금 느림, 쫓는 게 아니라 쫓기는 쪽은 빠름
	for s in walkers:
		walkers[s]["speed"] = 5.4 if s == _holder else 5.0   # 화약통을 든 사람이 조금 더 빠름 (쫓아가서 넘기기 쉽게)
	step_walkers(delta)
	var hw: Dictionary = walkers[_holder]
	var hp: Vector3 = (hw["node"] as Node3D).global_position
	_keg.global_position = hp + Vector3(0, 1.75 + sin(_t3 * 14.0) * 0.03, 0)
	_keg.rotation.y += delta * 2.0
	# 언제 터질지 알 수 없게: 늘 같은 빠르기로 지글지글 · 깜빡
	_keg_light.light_energy = 3.0 + sin(_t3 * 11.0) * 1.2
	_keg.scale = Vector3.ONE * (1.15 + sin(_t3 * 9.0) * 0.03)
	if fmod(_t3, 0.5) < delta:
		sfx("tick", 40)
	# 넘기기: 손님 화면에서 닿았으면 손님이 알려 줌 (방장이 조금 너그럽게 확인)
	if _no_pass <= 0.0 and is_client() and walkers.has(net_me) and _alive().has(net_me):
		var mw: Dictionary = walkers[net_me]
		for s in _alive():
			if s == net_me or (s != _holder and net_me != _holder):
				continue
			var dm: Vector3 = (walkers[s].get("vis", walkers[s]["pos"]) as Vector3) - (mw["pos"] as Vector3)
			dm.y = 0.0
			if dm.length() < PASS_R and _claim_t <= 0.0:
				_claim_t = 0.25
				net_input("tp", [_holder, s if net_me == _holder else net_me])
				break
	_claim_t = maxf(0.0, _claim_t - delta)
	# 넘기기: 닿으면 (방장 PC 가 판정)
	if _no_pass <= 0.0 and not is_client():
		for s in _alive():
			if s == _holder:
				continue
			var d: Vector3 = (walkers[s]["pos"] as Vector3) - (hw["pos"] as Vector3)
			d.y = 0.0
			if d.length() < PASS_R:
				net_call("_pass", [s])
				break
	if _fuse <= 0.0 and not is_client():
		net_call("_boom")


var _claim_t := 0.0


## 손님: "내 화면에선 닿았어" → 방장이 지금도 화약통 주인이 같고 가까우면 넘김
func _net_input(_slot: int, action: String, args: Array) -> void:
	if action != "tp" or args.size() < 2 or _holder < 0 or _no_pass > 0.0:
		return
	var from := int(args[0])
	var to := int(args[1])
	if from != _holder or to == _holder or not walkers.has(to) or not (to in _alive()):
		return
	var d: Vector3 = (walkers[to]["pos"] as Vector3) - (walkers[from]["pos"] as Vector3)
	d.y = 0.0
	if d.length() < PASS_R * 2.2:
		net_call("_pass", [to])


func _pass(to: int) -> void:
	var from := _holder
	_holder = to
	_no_pass = 0.6
	sfx("thud", 50)
	var d: Vector3 = (walkers[to]["pos"] as Vector3) - (walkers[from]["pos"] as Vector3)
	if d.length() > 0.01:
		net_push(to, d.normalized() * 3.0)
	float_at((walkers[to]["pos"] as Vector3) + Vector3(0, 2.8, 0), "!", Color(1.0, 0.5, 0.3), 54)


func _boom() -> void:
	var s := _holder
	if s < 0:
		return
	_holder = -1
	var w: Dictionary = walkers[s]
	var at: Vector3 = _keg.global_position
	_keg.visible = false
	sfx("explode")
	shake(0.9)
	debris(at, Color(0.35, 0.22, 0.12), 26)
	# 불덩이
	var fb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.6
	sm.height = 1.2
	fb.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.65, 0.25, 0.95)
	fb.material_override = m
	fb.position = at
	world3.add_child(fb)
	var t := create_tween().set_parallel(true)
	t.tween_property(fb, "scale", Vector3.ONE * 4.0, 0.35).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t.tween_property(m, "albedo_color", Color(0.3, 0.2, 0.15, 0.0), 0.5)
	t.chain().tween_callback(fb.queue_free)
	# 터진 사람은 바다로 날아감
	w["out"] = true
	_out_at[s] = _order
	_order += 1
	scores[s] = 0
	var n: Node3D = w["node"]
	var from := n.position
	var flat := Vector2(from.x, from.z)
	var dir := flat.normalized() if flat.length() > 0.3 else Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
	var to := Vector3(dir.x, 0, dir.y) * (RAFT_R + 4.0) + Vector3(0, -0.9, 0)
	var tw := create_tween()
	tw.tween_method(func(f: float) -> void:
		n.position = from.lerp(to, f) + Vector3(0, sin(f * PI) * 6.0, 0)
		n.rotation.x = f * TAU * 2.0, 0.0, 1.0, 1.0)
	tw.tween_callback(func() -> void:
		splash(n.global_position + Vector3(0, 0.4, 0), 50, 1.1)
		sfx("splash")
		n.rotation = Vector3(0.9, rng.randf() * TAU, 0.3))
	_wait = 1.8


## CPU: 든 사람은 가장 가까운 사람을 쫓고, 나머지는 든 사람에게서 멀어짐 (벽에 몰리지 않게)
func _think(delta: float) -> void:
	for s in _alive():
		var w: Dictionary = walkers[s]
		var p: Dictionary = w["p"]
		if is_human(p):
			continue
		var a: Dictionary = _ai[s]
		a["t"] = float(a["t"]) - delta
		var sk := skill(p)
		if float(a["t"]) <= 0.0:
			a["t"] = lerpf(0.4, 0.12, sk / 2.0) + rng.randf_range(0.0, 0.12)
			var pos: Vector3 = w["pos"]
			if s == _holder:
				var best := pos
				var bd := INF
				for o in _alive():
					if o == s:
						continue
					var op: Vector3 = walkers[o]["pos"]
					var d := op.distance_to(pos)
					if d < bd:
						bd = d
						best = op + (walkers[o]["vel"] as Vector3) * lerpf(0.0, 0.35, sk / 2.0)
				a["goal"] = best
			else:
				var hp: Vector3 = walkers[_holder]["pos"]
				var away := pos - hp
				away.y = 0.0
				var best := pos
				var bv := -INF
				for k in 16:
					var ang := TAU * k / 16.0
					var c := pos + Vector3(cos(ang), 0, sin(ang)) * 2.0
					var cr := Vector2(c.x, c.z).length()
					if cr > RAFT_R - 1.0:
						continue
					var v := c.distance_to(hp) - cr * 0.35 + rng.randf_range(0.0, lerpf(2.0, 0.4, sk / 2.0))
					if v > bv:
						bv = v
						best = c
				a["goal"] = best
		w["target"] = a["goal"]


func _is_done() -> bool:
	return _alive().size() <= 1 and _wait <= 0.0


func _ranking() -> Array:
	var order := players.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(_out_at.get(int(a["slot"]), 99)) > int(_out_at.get(int(b["slot"]), 99)))
	return order


## 한 번에 함께 터지면 공동 순위
func _tie_key(p: Dictionary) -> float:
	var s := int(p["slot"])
	return float(_out_at[s]) if _out_at.has(s) else NAN


## 온라인: 누가 들고 있는지 (방장 → 손님, 혹시 놓친 신호 보정)
func _net_state() -> Dictionary:
	return {"h": _holder, "f": _fuse}


func _net_apply(st: Dictionary) -> void:
	var h := int(st.get("h", _holder))
	if h >= 0 and _wait <= 0.0:
		_holder = h
		_keg.visible = true
	_fuse = float(st.get("f", _fuse))


func _score_text(p: Dictionary) -> String:
	var s := int(p["slot"])
	if walkers.has(s) and walkers[s]["out"]:
		return "✕"
	return tr("KEG!") if s == _holder else tr("Safe")
