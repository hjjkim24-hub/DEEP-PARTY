extends "res://scripts/minigames/minigame_3d.gd"
## 럼통 치킨 게임 (스페이스 / 마우스 누르고 있기): 선술집 탁자 위 각자의 유리 잔에 럼을 따라요.
## 누르고 있으면 꼭지가 열리고 점점 콸콸, 떼면 멈춤 — 판마다 딱 한 번만 따를 수 있어요.
## 멈춘 뒤에도 거품이 조금 더 부풀어서, 넘치면 그 판은 0점! 가장 많이 채운 사람 3점 · 2등 2점 · 3등 1점. 3판.

const ROUNDS := 3
const ROUND_TIME := 7.0
const MUG_H := 0.9           ## 잔 높이 (채움 1.0 = 가장자리)

var _phase := "idle"          ## idle · pour · settle · result · done
var _round := 0
var _fill := {}               ## slot → 0..1
var _foam := {}               ## slot → 거품 높이 (채움 단위)
var _state := {}              ## slot → "ready" · "pouring" · "stopped" · "over"
var _held := {}               ## slot → 누른 시간
var _surge := {}              ## slot → 멈춘 뒤 거품이 더 부푸는 양 (방장이 정함)
var _total_fill := {}         ## slot → 판마다 채운 양 합 (동점 가르기)
var _round_left := 0.0
var _rows := {}               ## slot → {liquid, foam, stream, tap, x, pawn}
var _cpu_target := {}
var _clock := 0.0
var _hold_local := false


func _init() -> void:
	auto_bake = true
	title = "RUM POUR"
	how_to = "Hold SPACE to open your rum tap - the longer you hold, the faster it gushes. Let go to stop. You only get one pour per round, and the foam keeps rising a little after you stop. Fill your mug the most without spilling! Overflow scores zero. 3 rounds."
	goal = "Fill it to the brim - but don't spill!"
	controls = "ROWS"
	control_rows = [[[["SPACE"], "MOUSE"], "Hold to pour, let go to stop"]]
	duration = 999.0
	show_timer = false


# ── 무대: 배 밑 선술집 ───────────────────────────────────────
func _build_stage() -> void:
	env_stormy_dusk()
	env.ambient_light_energy = 0.35
	sun.light_energy = 0.2
	cam.fov = 50.0
	cam.position = Vector3(0, 3.4, 5.4)
	cam.look_at(Vector3(0, 1.45, -0.2))
	var plank := wood_mat(Color(0.36, 0.23, 0.13), Vector3(1, 0, 0), 0.05)
	var dark := wood_mat(Color(0.26, 0.16, 0.09), Vector3(0, 1, 0), 0.05)
	# 바닥 · 뒷벽 (배 밑 널빤지) · 천장 들보
	box(Vector3(24, 0.2, 14), plank, Vector3(0, -0.1, 0))
	box(Vector3(24, 7, 0.3), dark, Vector3(0, 3.4, -2.6))
	for k in 6:
		box(Vector3(0.3, 0.4, 14), dark, Vector3(-10.0 + k * 4.0, 5.2, 0))
	# 긴 탁자
	box(Vector3(11.5, 0.16, 2.2), wood_mat(Color(0.48, 0.3, 0.16), Vector3(1, 0, 0), 0.0), Vector3(0, 1.0, 0.2))
	for sx: float in [-5.2, 5.2]:
		for sz: float in [-0.7, 1.1]:
			box(Vector3(0.18, 1.0, 0.18), dark, Vector3(sx, 0.5, sz))
	# 뒤 선반 위 술통 · 술병, 벽 등불
	box(Vector3(11.5, 0.12, 0.8), dark, Vector3(0, 2.75, -2.1))
	var rr := RandomNumberGenerator.new()
	rr.seed = 5
	for k in 9:
		var bx := -5.0 + k * 1.25
		var bottle := CylinderMesh.new()
		bottle.top_radius = 0.06
		bottle.bottom_radius = 0.12
		bottle.height = 0.5 + rr.randf_range(-0.08, 0.12)
		var gm := StandardMaterial3D.new()
		gm.albedo_color = [Color(0.2, 0.45, 0.25, 0.75), Color(0.45, 0.25, 0.1, 0.75), Color(0.15, 0.25, 0.5, 0.75)][k % 3]
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.roughness = 0.1
		add_mesh(bottle, gm, Vector3(bx, 3.06, -2.1))
	for sx: float in [-6.5, 6.5]:
		lantern(world3, Vector3(sx, 1.08, 0.2))
	var warm := OmniLight3D.new()
	warm.light_color = Color(1.0, 0.7, 0.4)
	warm.light_energy = 2.6
	warm.omni_range = 12.0
	warm.position = Vector3(0, 4.0, 1.5)
	warm.shadow_enabled = true
	world3.add_child(warm)
	for sx: float in [-9.0, 9.0]:
		barrel(world3, Vector3(sx, 0, -1.6), 0.5, 1.2, Color(0.4, 0.26, 0.14))


func _setup_game() -> void:
	var n := players.size()
	for i in n:
		var p: Dictionary = players[i]
		var s := int(p["slot"])
		scores[s] = 0
		_total_fill[s] = 0.0
		var x := (float(i) - (n - 1) * 0.5) * 2.2
		# 탁자 뒤, 내 술통 옆에 선 말 (잔을 가리지 않게)
		var pawn := make_pawn(p)
		pawn.position = Vector3(x + 0.72, 0, -1.25)
		pawn.rotation.y = -0.35
		# 꼭지 달린 술통 (가로로 눕힘, 받침 위)
		var keg := Node3D.new()
		world3.add_child(keg)
		keg.position = Vector3(x, 2.0, -0.5)
		barrel(keg, Vector3(0, -0.45, 0), 0.4, 0.9, Color(0.45, 0.28, 0.14))
		keg.rotation.x = PI / 2
		box(Vector3(0.9, 0.12, 0.5), wood_mat(Color(0.3, 0.19, 0.1), Vector3(1, 0, 0), 0.0), Vector3(x, 1.5, -0.5))
		for sd: float in [-0.35, 0.35]:
			box(Vector3(0.1, 0.42, 0.1), wood_mat(Color(0.3, 0.19, 0.1), Vector3(0, 1, 0), 0.0), Vector3(x + sd, 1.27, -0.5))
		var brass := std_mat(Color(0.85, 0.6, 0.25), 0.25, 0.9)
		var spout := CylinderMesh.new()
		spout.top_radius = 0.035
		spout.bottom_radius = 0.035
		spout.height = 0.3
		add_mesh(spout, brass, Vector3(x, 1.92, 0.08), Basis(Vector3.RIGHT, PI / 2))
		var tap := Node3D.new()
		tap.position = Vector3(x, 2.0, 0.2)
		world3.add_child(tap)
		box(Vector3(0.05, 0.22, 0.05), brass, Vector3(0, 0.1, 0), Basis(), tap)
		# 유리 잔 (투명) + 럼(호박색) + 거품
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color(0.85, 0.95, 1.0, 0.18)
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.roughness = 0.03
		glass.metallic_specular = 1.0
		glass.rim_enabled = true
		glass.cull_mode = BaseMaterial3D.CULL_DISABLED
		var mug := CylinderMesh.new()
		mug.top_radius = 0.3
		mug.bottom_radius = 0.27
		mug.height = MUG_H
		mug.cap_top = false
		add_mesh(mug, glass, Vector3(x, 1.08 + MUG_H * 0.5, 0.25))
		var handle := TorusMesh.new()
		handle.inner_radius = 0.12
		handle.outer_radius = 0.17
		add_mesh(handle, glass, Vector3(x + 0.33, 1.08 + MUG_H * 0.5, 0.25), Basis(Vector3.RIGHT, PI / 2))
		var lm := StandardMaterial3D.new()
		lm.albedo_color = Color(0.78, 0.42, 0.1, 0.88)
		lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		lm.roughness = 0.15
		lm.emission_enabled = true
		lm.emission = Color(0.6, 0.25, 0.05)
		lm.emission_energy_multiplier = 0.25
		var liq := CylinderMesh.new()
		liq.top_radius = 0.28
		liq.bottom_radius = 0.26
		liq.height = 1.0
		var liquid := add_mesh(liq, lm, Vector3(x, 1.1, 0.25))
		liquid.scale.y = 0.001
		var fm := CylinderMesh.new()
		fm.top_radius = 0.29
		fm.bottom_radius = 0.28
		fm.height = 1.0
		var foam := add_mesh(fm, std_mat(Color(0.98, 0.93, 0.82), 0.9), Vector3(x, 1.1, 0.25))
		foam.scale.y = 0.001
		var sm := CylinderMesh.new()
		sm.top_radius = 0.025
		sm.bottom_radius = 0.03
		sm.height = 1.0
		var stream := add_mesh(sm, lm, Vector3(x, 1.5, 0.25))
		stream.visible = false
		_rows[s] = {"liquid": liquid, "foam": foam, "stream": stream, "tap": tap, "x": x, "pawn": pawn}


# ── 진행 (방장) ──────────────────────────────────────────────
func _start_game() -> void:
	if not is_client():
		_run()


func _is_done() -> bool:
	return _phase == "done"


func _run() -> void:
	for r in ROUNDS:
		var surge := {}
		for p in players:
			surge[int(p["slot"])] = rng.randf_range(0.0, 0.075)
		net_call("_rp_round", [r, surge])
		await _big_text(tr("ROUND %d") % (r + 1), 0.6)
		net_call("_set_phase", ["pour"])
		_plan_cpu()
		_round_left = ROUND_TIME
		while _round_left > 0.0:
			var busy := false
			for s in _state:
				if _state[s] == "ready" or _state[s] == "pouring":
					busy = true
			if not busy:
				break
			await get_tree().process_frame
			if not is_inside_tree():
				return
		# 시간이 다 되면 따르던 사람도 멈춤
		for s in _state.keys():
			if _state[s] == "pouring":
				_stop(int(s))
		net_call("_set_phase", ["settle"])
		await get_tree().create_timer(1.3, false).timeout
		net_call("_rp_result", [_fill.duplicate(), _foam.duplicate(), _state.duplicate()])
		await get_tree().create_timer(2.6, false).timeout
	net_call("_set_phase", ["done"])


func _set_phase(ph: String) -> void:
	_phase = ph


func _rp_round(r: int, surge: Dictionary) -> void:
	_round = r
	_hold_local = false
	for p in players:
		var s := int(p["slot"])
		_fill[s] = 0.0
		_foam[s] = 0.0
		_state[s] = "ready"
		_held[s] = 0.0
		_surge[s] = float(surge.get(s, 0.0))
		_draw_mug(s)


## 따르기 시작 / 멈춤 (방장이 판정해서 모두에게)
func _start(s: int) -> void:
	if _phase != "pour" or String(_state.get(s, "")) != "ready":
		return
	net_call("_rp_state", [s, "pouring"])


func _stop(s: int) -> void:
	if String(_state.get(s, "")) != "pouring":
		return
	net_call("_rp_state", [s, "stopped"])


func _rp_state(s: int, st: String) -> void:
	# 손님: 내 잔은 이미 내 화면에서 바꿨으니 늦게 온 같은 소식은 무시
	if is_client() and s == net_me and (String(_state.get(s, "")) == st or (st == "pouring" and String(_state.get(s, "")) == "stopped")):
		return
	_state[s] = st
	if not _rows.has(s):
		return
	var row: Dictionary = _rows[s]
	var tap: Node3D = row["tap"]
	create_tween().tween_property(tap, "rotation:x", 1.1 if st == "pouring" else 0.0, 0.12)
	(row["stream"] as Node3D).visible = st == "pouring"
	sfx("pump" if st == "pouring" else "tick")
	if st == "over":
		float_at(Vector3(float(row["x"]), 2.4, 0.3), tr("OVERFLOW!"), Color(1.0, 0.45, 0.35), 40)
		debris(Vector3(float(row["x"]), 1.1 + MUG_H, 0.25), Color(0.85, 0.5, 0.15), 14)
		sfx("splash")


# ── 입력 ─────────────────────────────────────────────────────
func _input(e: InputEvent) -> void:
	if not playing or demo:
		return
	var k := e as InputEventKey
	if k and not k.echo and k.physical_keycode == KEY_SPACE:
		_hold(k.pressed)


func _gui_input(e: InputEvent) -> void:
	if not playing or demo:
		return
	var mb := e as InputEventMouseButton
	if mb and mb.button_index == MOUSE_BUTTON_LEFT:
		_hold(mb.pressed)


func _hold(on: bool) -> void:
	if on == _hold_local:
		return
	_hold_local = on
	var me := local_slot()
	if is_client():
		# 손님: 방장 답을 기다리지 않고 내 화면에서 바로 따르고, 손을 뗀 순간까지 누른 시간을 보냄 (인터넷이 느려도 넘치지 않게)
		if on:
			if _phase != "pour" or String(_state.get(me, "")) != "ready":
				return
			_rp_state(me, "pouring")
		elif String(_state.get(me, "")) != "pouring":
			return
		else:
			_rp_state(me, "stopped")
	net_input("hold", [_round, 1 if on else 0, float(_held.get(me, 0.0))])


func _net_input(slot: int, action: String, args: Array) -> void:
	if action != "hold" or args.size() < 2 or int(args[0]) != _round:
		return
	if int(args[1]) == 1:
		_start(slot)
		return
	if _far(slot) and args.size() > 2 and String(_state.get(slot, "")) == "pouring":
		# 손님이 실제로 누른 시간만큼 다시 계산 (방장 화면에서 흐른 시간은 소식이 오가는 만큼 길어서)
		var want := clampf(float(args[2]), 0.0, 6.0)
		_held[slot] = 0.0
		_fill[slot] = 0.0
		_foam[slot] = 0.0
		while float(_held[slot]) < want:
			_pour(slot, minf(1.0 / 60.0, want - float(_held[slot]) + 0.00001))
	_stop(slot)


## 다른 PC 에서 하는 사람인지 (방장 쪽에서 볼 때)
func _far(s: int) -> bool:
	return net == "host" and s != net_me and not bool(player_by_slot(s).get("cpu", true))


## 한 순간만큼 따름. 오래 누를수록 콸콸 (처음엔 졸졸)
func _pour(s: int, delta: float) -> void:
	_held[s] = float(_held[s]) + delta
	var rate := 0.08 + 0.42 * pow(float(_held[s]), 1.35)
	_fill[s] = float(_fill[s]) + rate * delta
	_foam[s] = lerpf(float(_foam[s]), 0.03 + rate * 0.11, 1.0 - exp(-delta * 4.0))


# ── 흐름 (방장이 계산, 손님은 상태를 받음) ───────────────────
func _tick(delta: float) -> void:
	_clock += delta
	if not is_client():
		if _phase == "pour":
			_round_left -= delta
			_cpu_step(delta)
		for s in _state.keys():
			match String(_state[s]):
				"pouring":
					_pour(int(s), delta)
				"stopped":
					# 멈춘 뒤 거품이 정해진 만큼 조금 더 부풂
					var tgt := 0.03 + float(_surge[s])
					_foam[s] = lerpf(float(_foam[s]), maxf(float(_foam[s]), tgt), 1.0 - exp(-delta * 3.0))
			# 손님이 따르는 중엔 "손 뗐다"는 소식이 오는 중일 수 있어서 조금 더 기다려 줌
			var spare := 1.6 if _far(int(s)) and String(_state[s]) == "pouring" else 1.0
			if String(_state[s]) in ["pouring", "stopped"] and float(_fill[s]) + float(_foam[s]) > spare:
				_fill[s] = minf(float(_fill[s]), 1.0)
				net_call("_rp_state", [int(s), "over"])
	elif _state.get(net_me, "") == "pouring":
		_pour(net_me, delta)
		if float(_fill[net_me]) + float(_foam[net_me]) > 1.03:      # 넘침: 방장에게 알려서 판정받음
			_hold(false)
	elif _state.get(net_me, "") == "stopped" and _phase != "result":
		_foam[net_me] = lerpf(float(_foam[net_me]), maxf(float(_foam[net_me]), 0.03 + float(_surge[net_me])), 1.0 - exp(-delta * 3.0))
	for s in _rows:
		_draw_mug(int(s))


func _draw_mug(s: int) -> void:
	if not _rows.has(s):
		return
	var row: Dictionary = _rows[s]
	var f := clampf(float(_fill.get(s, 0.0)), 0.0, 1.0)
	var fo := clampf(float(_foam.get(s, 0.0)), 0.0, 0.35)
	var base := 1.1
	var lh := maxf(f * MUG_H, 0.001)
	var liquid: Node3D = row["liquid"]
	liquid.scale.y = lh
	liquid.position.y = base + lh * 0.5
	var foam: Node3D = row["foam"]
	var fh := maxf(fo * MUG_H, 0.001) if f > 0.0 else 0.001
	foam.scale.y = fh
	foam.position.y = base + lh + fh * 0.5
	# 넘치면 거품이 잔 밖으로 흘러내린 듯 살짝 넓게
	foam.scale.x = 1.12 if String(_state.get(s, "")) == "over" else 1.0
	foam.scale.z = foam.scale.x
	var stream: Node3D = row["stream"]
	if stream.visible:
		var top := 1.9
		var bot := base + lh + fh
		stream.scale.y = maxf(top - bot, 0.01)
		stream.position.y = (top + bot) * 0.5
		stream.scale.x = 0.8 + 0.4 * minf(float(_held.get(s, 0.0)), 1.5)
		stream.scale.z = stream.scale.x


## 판 결과: 넘친 사람 0, 나머지는 많이 채운 순서로 3 · 2 · 1
func _rp_result(fills: Dictionary, foams: Dictionary, states: Dictionary) -> void:
	_phase = "result"
	var ok := []
	for s in fills:
		_fill[s] = fills[s]
		_foam[s] = foams.get(s, 0.0)
		_state[s] = states.get(s, "stopped")
		if String(_state[s]) != "over" and float(_fill[s]) > 0.0:
			ok.append(int(s))
	ok.sort_custom(func(a: int, b: int) -> bool: return float(_fill[a]) > float(_fill[b]))
	for i in ok.size():
		var s: int = ok[i]
		var pts: int = [3, 2, 1, 0][mini(i, 3)]
		if not is_client():
			scores[s] = int(scores[s]) + pts
			_total_fill[s] = float(_total_fill[s]) + float(_fill[s])
		var row: Dictionary = _rows[s]
		var p := player_by_slot(s)
		float_at(Vector3(float(row["x"]), 2.5, 0.3), "%d%%  +%d" % [roundi(float(_fill[s]) * 100.0), pts], Color(p["color"]).lightened(0.35), 38)
	if not ok.is_empty():
		sfx("coins")


# ── CPU (방장) ───────────────────────────────────────────────
func _plan_cpu() -> void:
	_cpu_target.clear()
	for p in players:
		if is_human(p):
			continue
		var s := int(p["slot"])
		# 잘할수록 가장자리에 더 가깝게 노림 (그래도 거품 운은 못 피함)
		_cpu_target[s] = {"start": rng.randf_range(0.3, 1.6), "stop": lerpf(0.78, 0.9, skill(p) / 2.0) + rng.randf_range(-0.06, 0.05)}


func _cpu_step(delta: float) -> void:
	for s in _cpu_target.keys():
		var c: Dictionary = _cpu_target[s]
		match String(_state.get(s, "")):
			"ready":
				c["start"] = float(c["start"]) - delta
				if float(c["start"]) <= 0.0:
					_start(int(s))
			"pouring":
				if float(_fill[s]) + float(_foam[s]) >= float(c["stop"]):
					_stop(int(s))


func _ranking() -> Array:
	var order := players.duplicate()
	order.shuffle()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa := int(a["slot"])
		var sb := int(b["slot"])
		if int(scores[sa]) != int(scores[sb]):
			return int(scores[sa]) > int(scores[sb])
		return float(_total_fill[sa]) > float(_total_fill[sb]))
	return order


func _score_text(p: Dictionary) -> String:
	return "%d" % int(scores[int(p["slot"])])


## 온라인: 잔마다 채움 · 거품 · 상태
func _net_state() -> Dictionary:
	var g := {}
	for s in _fill:
		g[s] = [snappedf(float(_fill[s]), 0.001), snappedf(float(_foam[s]), 0.001), float(_held.get(s, 0.0))]
	return {"g": g}


func _net_apply(st: Dictionary) -> void:
	var g: Dictionary = st.get("g", {})
	for s in g:
		if int(s) == net_me and is_client():
			continue       # 내 잔은 내 화면이 정확함
		_fill[s] = float(g[s][0])
		_foam[s] = float(g[s][1])
		_held[s] = float(g[s][2])
