extends "res://scripts/minigames/beach_dig.gd"
## 깃발 쟁탈 (WASD 이동 · 스페이스 점프): 해변 무대는 보물찾기와 같은 것을 빌려 씀.
## 해변 한가운데 꽂힌 깃발을 먼저 잡고, 들고 있는 동안 1초에 1점씩 쌓임.
## 깃발을 든 사람에게 부딪히면 깃발을 빼앗음 (빼앗은 직후 1초는 안전). 깃발을 들면 조금 느려짐.
## 점프로 쫓아오는 상대를 피하거나 떠밀려 온 통나무를 넘을 수 있음 (바위는 못 넘음).
## 40초 뒤 점수가 가장 높은 사람이 승리.

const GAME_T := 40.0
const STEAL_R := 0.85
const GRACE := 1.0
const HOLD_SLOW := 0.82
const FLAG_Y := 1.6
## 걸림돌: [종류, x, z, 방향(라디안), 길이 · 반지름]
const OBST := [
	["log", -4.2, -2.6, 0.5, 2.6], ["log", 4.6, 1.8, -0.35, 2.4], ["log", 0.6, 3.6, 1.45, 2.2],
	["rock", -5.6, 2.9, 0.0, 0.85], ["rock", 5.4, -3.3, 0.0, 0.9],
]

var _holder := -1
var _grace := 0.0
var _held := {}                 ## slot → 들고 있던 시간 (초)
var _flag: Node3D
var _cloth: MeshInstance3D
var _cloth_mat: StandardMaterial3D
var _hold_ring: MeshInstance3D
var _hold_ring_mat: StandardMaterial3D
var _flag_fly := 0.0            ## 빼앗길 때 날아가는 중 (0~1)
var _fly_from := Vector3.ZERO
var _last_sec := {}


func _init() -> void:
	touch_r = STEAL_R
	title = "FLAG GRAB"
	how_to = "Grab the flag in the middle of the beach and hold on to it - you earn 1 point for every second you carry it. Bump into the carrier to steal it (the new carrier is safe for a moment). Carrying the flag slows you down. Jump to dodge a tackle or hop over driftwood. Most points after 40 seconds wins!"
	goal = "Hold the flag the longest!"
	controls = "ROWS"
	control_rows = [[[["W", "A", "S", "D"], ["↑", "←", "↓", "→"]], "Move"], [[["SPACE"]], "Jump"]]
	duration = GAME_T
	show_timer = true


func _build_stage() -> void:
	super()
	var drift := wood_mat(Color(0.6, 0.55, 0.48), Vector3(0, 1, 0), 0.0)
	var rock := stone_mat(Color(0.47, 0.44, 0.4), "stone", 0.15)
	for o in OBST:
		if String(o[0]) == "log":
			var cm := CylinderMesh.new()
			cm.top_radius = 0.24
			cm.bottom_radius = 0.28
			cm.height = float(o[4])
			var b := Basis(Vector3.UP, float(o[3])) * Basis(Vector3.FORWARD, PI * 0.5)
			add_mesh(cm, drift, Vector3(float(o[1]), 0.2, float(o[2])), b)
			# 잘린 가지
			var br := CylinderMesh.new()
			br.top_radius = 0.05
			br.bottom_radius = 0.08
			br.height = 0.55
			add_mesh(br, drift, Vector3(float(o[1]), 0.42, float(o[2])) + Vector3(cos(float(o[3])), 0, -sin(float(o[3]))) * 0.4, Basis(Vector3.RIGHT, 0.6))
		else:
			var s := SphereMesh.new()
			var r := float(o[4])
			s.radius = r
			s.height = r * 1.5
			add_mesh(s, rock, Vector3(float(o[1]), r * 0.25, float(o[2])), Basis(Vector3.UP, float(o[1]))).scale = Vector3(1.15, 0.85, 1.0)
	_build_flag()


func _build_flag() -> void:
	_flag = Node3D.new()
	_flag.scale = Vector3.ONE * 1.7      # 멀리서 보는 화면이라 크게
	world3.add_child(_flag)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.025
	pole.bottom_radius = 0.035
	pole.height = 1.5
	add_mesh(pole, wood_mat(Color(0.45, 0.32, 0.2)), Vector3(0, 0.75, 0), Basis(), _flag)
	var knob := SphereMesh.new()
	knob.radius = 0.06
	knob.height = 0.12
	add_mesh(knob, std_mat(Color(0.85, 0.68, 0.3), 0.35, 0.8), Vector3(0, 1.52, 0), Basis(), _flag)
	_cloth_mat = StandardMaterial3D.new()
	_cloth_mat.albedo_color = Color(0.92, 0.9, 0.84)
	_cloth_mat.roughness = 0.85
	_cloth_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var q := BoxMesh.new()
	q.size = Vector3(0.7, 0.44, 0.02)
	_cloth = MeshInstance3D.new()
	_cloth.mesh = q
	_cloth.material_override = _cloth_mat
	_cloth.position = Vector3(0.37, 1.24, 0)
	_flag.add_child(_cloth)
	# 깃발 든 사람 발밑 고리
	_hold_ring_mat = StandardMaterial3D.new()
	_hold_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hold_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hold_ring_mat.albedo_color = Color(1, 1, 1, 0.0)
	var tm := TorusMesh.new()
	tm.inner_radius = 0.55
	tm.outer_radius = 0.82
	_hold_ring = MeshInstance3D.new()
	_hold_ring.mesh = tm
	_hold_ring.material_override = _hold_ring_mat
	_hold_ring.scale = Vector3(1, 0.08, 1)
	_hold_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world3.add_child(_hold_ring)


func _setup_game() -> void:
	walk_radius = 999.0
	var spots := [Vector2(-7, -4), Vector2(7, 4), Vector2(7, -4), Vector2(-7, 4)]
	for i in players.size():
		var p: Dictionary = players[i]
		var s := int(p["slot"])
		var sp: Vector2 = spots[i % 4]
		var w := add_walker(p, Vector3(sp.x, 0, sp.y), WALK)
		w["face"] = atan2(-sp.x, -sp.y)
		_held[s] = 0.0
		_last_sec[s] = 0
		_ai[s] = {"t": 0.0, "goal": Vector3.ZERO, "jump_t": 0.0}
		scores[s] = 0
	_flag.position = Vector3(0, 0, 0)


func _start_game() -> void:
	_elapsed = 0.0


func _is_done() -> bool:
	return time_left <= 0.0


# ── 걸림돌: 통나무는 뛰어서 넘고, 바위는 돌아가야 함 ───────────
func walker_collide(w: Dictionary, pos: Vector3) -> Vector3:
	var air := walker_air(w)
	for o in OBST:
		var c := Vector3(float(o[1]), 0, float(o[2]))
		if String(o[0]) == "log":
			if air > 0.38:
				continue
			var dir := Vector3(cos(float(o[3])), 0, -sin(float(o[3])))
			var half := float(o[4]) * 0.5
			var rel := pos - c
			rel.y = 0.0
			var t := clampf(rel.dot(dir), -half, half)
			var near := c + dir * t
			var d := pos - near
			d.y = 0.0
			var r := 0.62
			if d.length() < r:
				pos = near + (d.normalized() if d.length() > 0.001 else Vector3.FORWARD) * r + Vector3(0, pos.y, 0)
		else:
			var d2 := pos - c
			d2.y = 0.0
			var r2 := float(o[4]) * 1.05 + 0.35
			if d2.length() < r2:
				pos = c + (d2.normalized() if d2.length() > 0.001 else Vector3.RIGHT) * r2 + Vector3(0, pos.y, 0)
	return pos


# ── 조작 ────────────────────────────────────────────────────
func _input(e: InputEvent) -> void:
	if not playing or demo:
		return
	var k := e as InputEventKey
	if k and k.pressed and not k.echo and k.physical_keycode == KEY_SPACE:
		for s in walkers:
			if is_local(walkers[s]["p"]):
				walker_jump(walkers[s], 0.9 if int(s) == _holder else 1.0)


func _net_input(_slot: int, _action: String, _args: Array) -> void:
	pass


# ── 빼앗기 (방장) ────────────────────────────────────────────
func _check_grab() -> void:
	if _holder < 0:
		# 꽂힌 깃발: 먼저 닿는 사람
		for s in walkers:
			var p: Vector3 = walkers[s]["pos"]
			if Vector2(p.x - _flag.position.x, p.z - _flag.position.z).length() < 0.8:
				net_call("_fg_take", [int(s), -1])
				return
		return
	if _grace > 0.0 or not walkers.has(_holder):
		return
	var hw: Dictionary = walkers[_holder]
	var hp: Vector3 = hw["pos"]
	for s in walkers:
		if int(s) == _holder:
			continue
		var w: Dictionary = walkers[s]
		var p: Vector3 = w["pos"]
		if (Vector2(p.x - hp.x, p.z - hp.z).length() < STEAL_R and absf(walker_air(w) - walker_air(hw)) < 0.55) or (net != "" and touching(int(s), _holder, STEAL_R)):
			net_call("_fg_take", [int(s), _holder])
			return


func _fg_take(s: int, from: int) -> void:
	if _holder >= 0 and walkers.has(_holder):
		walkers[_holder]["speed"] = WALK
	_fly_from = _flag.global_position
	_flag_fly = 0.0 if from >= 0 else 1.0
	_holder = s
	_grace = GRACE
	if walkers.has(s):
		walkers[s]["speed"] = WALK * HOLD_SLOW
		var p := walkers[s]["p"] as Dictionary
		_cloth_mat.albedo_color = Color(p["color"]).lightened(0.15)
		_hold_ring_mat.albedo_color = Color(Color(p["color"]).lightened(0.3), 0.75)
	if from >= 0 and walkers.has(from):
		var fw: Dictionary = walkers[from]
		var d: Vector3 = (fw["pos"] as Vector3) - (walkers[s]["pos"] as Vector3)
		d.y = 0.0
		if not fw.has("net_pos"):
			fw["push"] = (d.normalized() if d.length() > 0.01 else Vector3.RIGHT) * 6.0
			fw["slow"] = 0.5
		sfx("thud", 0.05)
		shake(0.1)
	sfx("add", 0.05)


# ── 매 프레임 ────────────────────────────────────────────────
func _tick(delta: float) -> void:
	_elapsed += delta
	_grace = maxf(0.0, _grace - delta)
	if not is_client():
		_think(delta)
	step_walkers(delta)
	_keep_in_area()
	if not is_client() and playing:
		_check_grab()
	# 점수: 들고 있는 동안 1초에 1점
	if _holder >= 0 and playing:
		_held[_holder] = float(_held.get(_holder, 0.0)) + delta
		var sec := int(_held[_holder])
		if not is_client():
			scores[_holder] = sec
		if sec > int(_last_sec.get(_holder, 0)):
			_last_sec[_holder] = sec
			var hp: Vector3 = walkers[_holder]["pos"]
			float_at(hp + Vector3(0, 2.5, 0), "+1", Color(1.0, 0.9, 0.55), 26)
			sfx("tick", 0.05)
	_pose_flag(delta)
	_update_fx(delta)


func _pose_flag(delta: float) -> void:
	var t := _elapsed
	_cloth.rotation.y = sin(t * 5.0) * 0.18
	_cloth.scale.x = 1.0 + sin(t * 7.3) * 0.04
	if _holder >= 0 and walkers.has(_holder):
		var n: Node3D = walkers[_holder]["node"]
		var want := n.position + Vector3(0, 0.95, 0)
		if _flag_fly < 1.0:
			_flag_fly = minf(1.0, _flag_fly + delta / 0.22)
			var f := _flag_fly
			_flag.position = _fly_from.lerp(want, f) + Vector3(0, sin(f * PI) * 0.9, 0)
		else:
			_flag.position = want
		_flag.rotation.y = float(walkers[_holder]["face"]) + PI * 0.5
		_hold_ring.visible = true
		_hold_ring.position = Vector3(n.position.x, 0.04, n.position.z)
		# 빼앗긴 직후 안전한 동안은 고리가 깜빡임
		var a := 0.9 if _grace <= 0.0 else (0.25 + 0.6 * absf(sin(t * 18.0)))
		_hold_ring_mat.albedo_color.a = a
	else:
		_hold_ring.visible = false


## CPU: 깃발이 없으면 쫓아가고, 들고 있으면 가장 가까운 상대 반대쪽으로 도망 (가까우면 점프)
func _think(delta: float) -> void:
	for s in walkers:
		var w: Dictionary = walkers[s]
		var p: Dictionary = w["p"]
		if is_human(p):
			continue
		var a: Dictionary = _ai[s]
		var sk := clampf(skill(p) / 2.0, 0.0, 1.0)
		var pos: Vector3 = w["pos"]
		a["t"] = float(a["t"]) - delta
		a["jump_t"] = float(a["jump_t"]) - delta
		if _holder < 0:
			a["goal"] = _flag.position
		elif int(s) == _holder:
			if float(a["t"]) <= 0.0:
				a["t"] = lerpf(0.5, 0.2, sk)
				var flee := Vector3.ZERO
				var nearest := INF
				for o in walkers:
					if o == s:
						continue
					var d: Vector3 = pos - (walkers[o]["pos"] as Vector3)
					d.y = 0.0
					nearest = minf(nearest, d.length())
					flee += d.normalized() / maxf(d.length(), 0.5)
				flee.y = 0.0
				var g := pos + flee.normalized() * 3.0
				# 구석에 몰리지 않게 가운데 쪽으로 조금
				g = g.lerp(Vector3.ZERO, 0.25)
				g.x = clampf(g.x, -AX + 0.8, AX - 0.8)
				g.z = clampf(g.z, AZ0 + 0.8, AZ1 - 0.8)
				a["goal"] = g
			for o in walkers:
				if o == s:
					continue
				var d2: Vector3 = (walkers[o]["pos"] as Vector3) - pos
				d2.y = 0.0
				if d2.length() < lerpf(1.0, 1.6, sk) and float(a["jump_t"]) <= 0.0 and walker_air(walkers[o]) < 0.2:
					a["jump_t"] = lerpf(1.2, 0.6, sk)
					if rng.randf() < lerpf(0.2, 0.75, sk):
						walker_jump(w, 0.9)
					break
		else:
			var hw: Dictionary = walkers[_holder]
			var hv: Vector3 = hw["vel"]
			a["goal"] = (hw["pos"] as Vector3) + hv * lerpf(0.1, 0.45, sk)
			# 깃발 든 사람이 뛰면 같이 뛰어 잡기
			var dh: Vector3 = (hw["pos"] as Vector3) - pos
			dh.y = 0.0
			if walker_air(hw) > 0.3 and dh.length() < 1.3 and float(a["jump_t"]) <= 0.0:
				a["jump_t"] = 0.8
				if rng.randf() < lerpf(0.15, 0.7, sk):
					walker_jump(w)
		# 통나무 앞이면 점프로 넘기
		if float(a["jump_t"]) <= 0.0:
			var to: Vector3 = (a["goal"] as Vector3) - pos
			to.y = 0.0
			if to.length() > 0.5:
				var ahead := pos + to.normalized() * 0.9
				for o in OBST:
					if String(o[0]) == "log" and Vector2(ahead.x - float(o[1]), ahead.z - float(o[2])).length() < float(o[4]) * 0.5 + 0.2:
						var dir := Vector3(cos(float(o[3])), 0, -sin(float(o[3])))
						var rel := ahead - Vector3(float(o[1]), 0, float(o[2]))
						var near := Vector3(float(o[1]), 0, float(o[2])) + dir * clampf(rel.dot(dir), -float(o[4]) * 0.5, float(o[4]) * 0.5)
						if Vector2(ahead.x - near.x, ahead.z - near.z).length() < 0.7:
							a["jump_t"] = 0.6
							walker_jump(w, 0.9 if int(s) == _holder else 1.0)
							break
		w["target"] = a["goal"]


func _ranking() -> Array:
	var order := players.duplicate()
	order.shuffle()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(_held.get(int(a["slot"]), 0.0)) > float(_held.get(int(b["slot"]), 0.0)))
	return order


func _net_state() -> Dictionary:
	return {"el": _elapsed, "h": _holder, "hd": _held}


func _net_apply(st: Dictionary) -> void:
	_elapsed = net_clock(_elapsed, float(st.get("el", _elapsed)))
	var hd: Dictionary = st.get("hd", {})
	for s in hd:
		_held[int(s)] = float(hd[s])


func _score_text(p: Dictionary) -> String:
	return "%d" % int(scores.get(int(p["slot"]), 0))
