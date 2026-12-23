extends "res://scripts/minigames/minigame_3d.gd"
## 촉수 피하기 (마우스): 폭풍 치는 바다 한가운데 둥근 뗏목. 크라켄 촉수가 붉은 원을 노리고 내려쳐요.
## 말은 마우스 쪽으로 걸어가요. 하트 3개 — 다 잃으면 바다로 튕겨 나가 탈락. 30초 버티기.
## 순위: 살아남은 사람(하트 많은 순) → 늦게 탈락한 순

const RAFT_R := 7.0
const HIT_R := 1.45
const STRIPE_W := 1.6    ## 촉수가 눕는 직사각형의 폭
const HEARTS := 1       ## 한 번 맞으면 바로 탈락 (2026-12-04)
const LOW_H := 0.58      ## 낮은 상자 줄 높이 (점프로 올라서거나 넘음)
const TALL_H := 1.5      ## 높은 더미 (점프로 못 넘음 · 돌아가야 함)
const BODY := 0.3

var _hearts := {}       ## slot → 하트
var _out_at := {}       ## slot → 탈락한 시각
var _inv := {}          ## slot → 무적 남은 시간
var _ai := {}           ## slot → {t, wander}
var _rings: Array = []  ## {pos, r, t_hit, mark}
var _elapsed := 0.0
var _next_attack := 1.2
var _raft: Node3D
var _obs: Array = []     ## 구조물 {node, kind "box"/"c", c Vector2, half Vector2, yaw, r, h, alive}
var _layout := ""
var _dip := 0.0          ## 쾅 맞은 뗏목이 물에 잠겼다 떠오름
var _dip_v := 0.0
var _tilt := Vector2.ZERO


func _init() -> void:
	title = "TENTACLE DODGE"
	how_to = "The kraken slams the red zones! Run out of the way - cargo blocks your path. SPACE jumps onto and over low crates, but tall stacks must be run around. One hit and you're sent flying - last one on the raft wins!"
	goal = "Last one on the raft wins!"
	controls = "KEYS_JUMP"
	duration = 30.0


func _build_stage() -> void:
	env_sea_day()
	var sea := ocean(-0.55, 180.0, RAFT_R + 1.5)
	sea_debris(7, RAFT_R + 3.0, RAFT_R + 9.0, -0.45, 5)
	gulls(4, Vector3(0, 0, -16), 12.0, 5.0, 2)
	(sea.material_override as ShaderMaterial).set_shader_parameter("crest_foam", 0.6)
	cam.position = Vector3(0, 13.2, 12.0)
	cam.look_at(Vector3(0, 0, 0.6))
	_raft = Node3D.new()
	world3.add_child(_raft)
	_build_raft()
	_build_layout()
	bake_static.call_deferred(_raft)   # 뗏목 조각들을 뗏목 안에서 합침 (뗏목은 통째로 출렁)


func _build_raft() -> void:
	var rr := RandomNumberGenerator.new()
	rr.seed = 11
	build_raft(_raft, RAFT_R, 11)
	deck_clutter(_raft, [Vector3(-4.6, 0, -3.6), Vector3(4.9, 0, -2.6), Vector3(-5.1, 0, 2.3), Vector3(3.6, 0, 4.4)], 3)
	# 널을 묶은 밧줄 · 테두리 기둥 · 등불
	var rope := std_mat(Color(0.66, 0.55, 0.38), 0.9)
	var post := wood_mat(Color(0.36, 0.25, 0.16), Vector3(0, 1, 0), 0.3)
	var metal := std_mat(Color(0.18, 0.17, 0.16), 0.45, 0.8)
	for k in 6:
		var a := TAU * (k + 0.5) / 6.0
		var p := Vector3(cos(a), 0, sin(a)) * (RAFT_R - 0.35)
		var c := CylinderMesh.new()
		c.top_radius = 0.11
		c.bottom_radius = 0.13
		c.height = 1.5
		add_mesh(c, post, p + Vector3(0, 0.6, 0), Basis(), _raft)
		var tor := TorusMesh.new()
		tor.inner_radius = 0.1
		tor.outer_radius = 0.17
		add_mesh(tor, rope, p + Vector3(0, 0.15, 0), Basis(), _raft)
		lantern(_raft, p + Vector3(0, 1.35, 0))
	# 밧줄 난간 (기둥 사이)
	for k in 6:
		var a0 := TAU * (k + 0.5) / 6.0
		var a1 := TAU * (k + 1.5) / 6.0
		var p0 := Vector3(cos(a0), 0, sin(a0)) * (RAFT_R - 0.35) + Vector3(0, 0.95, 0)
		var p1 := Vector3(cos(a1), 0, sin(a1)) * (RAFT_R - 0.35) + Vector3(0, 0.95, 0)
		for s in 6:
			var f0 := float(s) / 6.0
			var f1 := float(s + 1) / 6.0
			var q0 := p0.lerp(p1, f0) - Vector3(0, sin(f0 * PI) * 0.22, 0)
			var q1 := p0.lerp(p1, f1) - Vector3(0, sin(f1 * PI) * 0.22, 0)
			var d := q1 - q0
			var cy := CylinderMesh.new()
			cy.top_radius = 0.03
			cy.bottom_radius = 0.03
			cy.height = d.length()
			cy.radial_segments = 6
			var y := d.normalized()
			var x := y.cross(Vector3.UP).normalized()
			add_mesh(cy, rope, (q0 + q1) * 0.5, Basis(x, y, x.cross(y)), _raft)
	# 나무통 (가장자리 장식)
	for a: float in [0.9, 2.4, 4.1, 5.3]:
		barrel(_raft, Vector3(cos(a), 0, sin(a)) * (RAFT_R - 0.9), 0.34, 0.82)


# ── 구조물 배치 ─────────────────────────────────────────────
## 짜인 배치 다섯 가지 중 하나 + 90° 회전 · 좌우 뒤집기. 낮은 상자 줄(점프로 넘음) + 높은 더미(돌아감).
## 조각: ["low", 가운데, 반크기, 각도] 낮은 상자 줄 · ["tall", 가운데, 반크기, 각도] 2단 상자 더미 ·
##       ["barrels", 가운데] 통 무더기 · ["mast", 가운데] 부러진 돛대 그루터기
const LAYOUTS := {
	"cross": [   # 십자 화물: 가운데 광장 둘레에 낮은 상자 줄 넷, 마주 보는 귀퉁이에 통 무더기
		["low", Vector2(0, -3.2), Vector2(0.31, 0.9), 0.0], ["low", Vector2(0, 3.2), Vector2(0.31, 0.9), 0.0],
		["low", Vector2(-3.2, 0), Vector2(0.9, 0.31), 0.0], ["low", Vector2(3.2, 0), Vector2(0.9, 0.31), 0.0],
		["barrels", Vector2(3.4, -3.4)], ["barrels", Vector2(-3.4, 3.4)],
	],
	"ring": [    # 돛대 진지: 가운데 부러진 돛대, 둘레에 낮은 상자 줄 셋 (한쪽은 트임) · 트인 쪽 양옆에 더미
		["mast", Vector2(0, 0)],
		["low", Vector2(0, -3.3), Vector2(1.0, 0.31), 0.0],
		["low", Vector2(-3.3, 0), Vector2(0.31, 1.0), 0.0], ["low", Vector2(3.3, 0), Vector2(0.31, 1.0), 0.0],
		["barrels", Vector2(2.9, 3.0)], ["tall", Vector2(-2.9, 3.0), Vector2(0.45, 0.45), 0.6],
	],
	"lanes": [   # 엇갈린 통로: 긴 상자 줄 둘이 엇갈려 놓이고 끝마다 높은 더미 · 통 무더기
		["low", Vector2(-1.3, -1.7), Vector2(1.3, 0.31), 0.0], ["low", Vector2(1.3, 1.7), Vector2(1.3, 0.31), 0.0],
		["tall", Vector2(2.6, -1.7), Vector2(0.5, 0.5), 0.0], ["barrels", Vector2(-2.7, 1.7)],
		["tall", Vector2(0, 4.2), Vector2(0.8, 0.45), 0.0], ["barrels", Vector2(0, -4.2)],
	],
	"corners": [ # 귀퉁이 진지: 마주 보는 ㄱ자 낮은 담 둘 + 나머지 두 귀퉁이에 높은 더미 + 가운데 통 무더기
		["low", Vector2(-2.6, -3.7), Vector2(0.95, 0.31), 0.0], ["low", Vector2(-3.7, -2.6), Vector2(0.31, 0.95), 0.0],
		["low", Vector2(2.6, 3.7), Vector2(0.95, 0.31), 0.0], ["low", Vector2(3.7, 2.6), Vector2(0.31, 0.95), 0.0],
		["barrels", Vector2(0, 0)],
		["tall", Vector2(2.9, -2.9), Vector2(0.5, 0.5), 0.785], ["tall", Vector2(-2.9, 2.9), Vector2(0.5, 0.5), 0.785],
	],
	"hold": [    # 화물칸: 낮은 상자 넷이 지그재그, 앞뒤로 높은 더미 하나 · 통 무더기 하나
		["low", Vector2(1.7, -4.0), Vector2(0.62, 0.31), 0.0], ["low", Vector2(-1.7, -2.0), Vector2(0.62, 0.31), 0.0], ["low", Vector2(1.7, 0.0), Vector2(0.62, 0.31), 0.0],
		["low", Vector2(-1.7, 2.0), Vector2(0.62, 0.31), 0.0],
		["tall", Vector2(3.6, -2.4), Vector2(0.5, 0.75), 0.0], ["barrels", Vector2(-3.4, 3.8)],
	],
}


func _build_layout() -> void:
	var keys := LAYOUTS.keys()
	_layout = String(keys[rng.randi() % keys.size()])
	if OS.get_environment("TD_LAYOUT") != "":
		_layout = OS.get_environment("TD_LAYOUT")
	if OS.get_environment("MG_DEBUG") != "":
		print("TD layout ", _layout)
	if _layout == "none":
		return
	var rot := float(rng.randi() % 4) * PI * 0.5
	var flip := -1.0 if rng.randf() < 0.5 else 1.0
	var tr := func(v: Vector2) -> Vector2: return Vector2(v.x * flip, v.y).rotated(rot)
	var seed_ := 40
	for piece: Array in LAYOUTS.get(_layout, []):
		var kind := String(piece[0])
		var c: Vector2 = tr.call(piece[1])
		seed_ += 1
		match kind:
			"low", "tall":
				var half: Vector2 = piece[2]
				var yaw := float(piece[3]) * flip + rot
				_ob_crates(c, half, -yaw, kind == "tall", seed_)
			"barrels":
				_ob_barrels(c, seed_)
			"mast":
				_ob_mast(c)


func _ob_node(c: Vector2, yaw: float) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(c.x, 0, c.y)
	n.rotation.y = yaw
	_raft.add_child(n)
	return n


## 상자 줄 (낮으면 1단 · 높으면 2단, 위에 작은 상자 하나 더)
func _ob_crates(c: Vector2, half: Vector2, yaw: float, tall: bool, seed_: int) -> void:
	var rr := RandomNumberGenerator.new()
	rr.seed = seed_
	var n := _ob_node(c, yaw)
	var along_x := half.x >= half.y
	var L := (half.x if along_x else half.y) * 2.0
	var cnt := maxi(1, int(round(L / 0.62)))
	var sz := L / cnt
	var wm := wood_mat(Color(0.56, 0.43, 0.28), Vector3(1, 0, 0), 0.12)
	var dark := wood_mat(Color(0.47, 0.35, 0.22), Vector3(1, 0, 0), 0.15)
	var edge := wood_mat(Color(0.36, 0.26, 0.17), Vector3(0, 1, 0), 0.12)
	var cs := LOW_H
	for k in cnt:
		var t := -L * 0.5 + (k + 0.5) * sz
		var lp := Vector3(t if along_x else 0.0, 0, 0.0 if along_x else t)
		var tiers := 2 if tall else 1
		for tier in tiers:
			var s := cs * (1.0 if tier == 0 else 0.95)
			var off := Vector3(rr.randf_range(-0.03, 0.03), cs * tier * 0.98, rr.randf_range(-0.03, 0.03))
			var cn := Node3D.new()
			cn.position = lp + off
			cn.rotation.y = rr.randf_range(-0.06, 0.06)
			n.add_child(cn)
			var w := minf(sz * 0.96, 0.62) if along_x else 0.62
			var d := 0.62 if along_x else minf(sz * 0.96, 0.62)
			box(Vector3(w, s, d), wm if (k + tier) % 2 == 0 else dark, Vector3(0, s * 0.5, 0), Basis(), cn)
			for sx: float in [-1.0, 1.0]:
				for sz2: float in [-1.0, 1.0]:
					box(Vector3(0.05, s + 0.02, 0.05), edge, Vector3(sx * w * 0.5, s * 0.5, sz2 * d * 0.5), Basis(), cn)
			box(Vector3(w + 0.02, 0.05, 0.05), edge, Vector3(0, s, d * 0.5), Basis(), cn)
			box(Vector3(w + 0.02, 0.05, 0.05), edge, Vector3(0, s, -d * 0.5), Basis(), cn)
		if tall and k == cnt / 2:
			box(Vector3(0.4, 0.34, 0.4), dark, lp + Vector3(0.05, cs * 1.95 + 0.17, 0.0), Basis(Vector3.UP, 0.4), n)
	_obs.append({"node": n, "kind": "box", "c": c, "half": half, "yaw": yaw, "h": TALL_H if tall else LOW_H, "alive": true})
	bake_static.call_deferred(n)


## 통 무더기: 세 개 + 위에 눕힌 하나 (높음)
func _ob_barrels(c: Vector2, seed_: int) -> void:
	var rr := RandomNumberGenerator.new()
	rr.seed = seed_
	var n := _ob_node(c, rr.randf() * TAU)
	for k in 3:
		var a := k * TAU / 3.0 + 0.4
		barrel(n, Vector3(cos(a), 0, sin(a)) * 0.4, 0.33, 0.9, [Color(0.42, 0.28, 0.16), Color(0.36, 0.24, 0.14), Color(0.46, 0.31, 0.18)][k])
	var tb := barrel(n, Vector3(0, 0.9 + 0.3, 0), 0.3, 0.85, Color(0.38, 0.25, 0.14))
	tb.rotation = Vector3(PI / 2, 0.7, 0)
	_obs.append({"node": n, "kind": "c", "c": c, "r": 0.78, "h": TALL_H, "alive": true})
	bake_static.call_deferred(n)


## 부러진 돛대 그루터기 + 감긴 밧줄 (높음 · 촉수도 못 부숨)
func _ob_mast(c: Vector2) -> void:
	var n := _ob_node(c, 0.0)
	var wood := wood_mat(Color(0.42, 0.3, 0.19), Vector3(0, 1, 0), 0.25)
	var m := CylinderMesh.new()
	m.top_radius = 0.3
	m.bottom_radius = 0.36
	m.height = 2.2
	add_mesh(m, wood, Vector3(0, 1.1, 0), Basis(), n)
	var top := CylinderMesh.new()     # 부러진 끝
	top.top_radius = 0.12
	top.bottom_radius = 0.3
	top.height = 0.35
	add_mesh(top, wood, Vector3(0.05, 2.36, 0), Basis(Vector3.FORWARD, 0.25), n)
	var rope := std_mat(Color(0.66, 0.55, 0.38), 0.9)
	for k in 3:
		var tor := TorusMesh.new()
		tor.inner_radius = 0.34 + k * 0.08
		tor.outer_radius = 0.46 + k * 0.08
		add_mesh(tor, rope, Vector3(0, 0.06 + k * 0.1, 0), Basis(), n)
	var band := std_mat(Color(0.2, 0.19, 0.18), 0.4, 0.8)
	for y: float in [0.6, 1.5]:
		var b := CylinderMesh.new()
		b.top_radius = 0.345
		b.bottom_radius = 0.35
		b.height = 0.08
		add_mesh(b, band, Vector3(0, y, 0), Basis(), n)
	_obs.append({"node": n, "kind": "c", "c": c, "r": 0.62, "h": 9.0, "alive": true, "solid": true})
	bake_static.call_deferred(n)


## 구조물 안쪽인지 (말 몸 반지름 r 만큼 넓혀서). 돌려줌: 밀어낼 방향 · 거리 (없으면 Vector2.ZERO)
func _ob_push(o: Dictionary, p: Vector2, r: float) -> Vector2:
	var c: Vector2 = o["c"]
	if o["kind"] == "c":
		var d := p - c
		var rr := float(o["r"]) + r
		if d.length() < rr:
			return (d.normalized() if d.length() > 0.001 else Vector2(1, 0)) * (rr - d.length())
		return Vector2.ZERO
	var lp := (p - c).rotated(-float(o["yaw"]))
	var h: Vector2 = (o["half"] as Vector2) + Vector2(r, r)
	if absf(lp.x) >= h.x or absf(lp.y) >= h.y:
		return Vector2.ZERO
	var out := Vector2.ZERO
	if h.x - absf(lp.x) < h.y - absf(lp.y):
		out = Vector2(signf(lp.x if lp.x != 0.0 else 1.0) * (h.x - absf(lp.x)), 0)
	else:
		out = Vector2(0, signf(lp.y if lp.y != 0.0 else 1.0) * (h.y - absf(lp.y)))
	return out.rotated(float(o["yaw"]))


func walker_floor(_w: Dictionary, pos: Vector3) -> float:
	var f := 0.0
	for o: Dictionary in _obs:
		if o["alive"] and float(o["h"]) <= LOW_H + 0.01 and _ob_push(o, Vector2(pos.x, pos.z), 0.05) != Vector2.ZERO:
			f = maxf(f, float(o["h"]))
	return f


func walker_collide(w: Dictionary, pos: Vector3) -> Vector3:
	var jy := walker_air(w)
	for o: Dictionary in _obs:
		if not o["alive"] or jy >= float(o["h"]) - 0.08:
			continue
		var push := _ob_push(o, Vector2(pos.x, pos.z), BODY)
		pos.x += push.x
		pos.z += push.y
	return pos


## p → q 직선이 높은 구조물을 지나는지 (CPU 길 찾기)
func _ob_blocks(p: Vector3, q: Vector3, tall_only: bool) -> bool:
	for k in 9:
		var t := p.lerp(q, float(k) / 8.0)
		for o: Dictionary in _obs:
			if not o["alive"] or (tall_only and float(o["h"]) <= LOW_H + 0.01):
				continue
			if _ob_push(o, Vector2(t.x, t.z), BODY) != Vector2.ZERO:
				return true
	return false


func _ob_inside(p: Vector3) -> bool:
	for o: Dictionary in _obs:
		if o["alive"] and _ob_push(o, Vector2(p.x, p.z), BODY + 0.1) != Vector2.ZERO:
			return true
	return false


## 촉수가 덮치는 직사각형과 겹치는 구조물 (높은 것은 무겁게 셈)
func _ob_overlap(a: Vector3, b: Vector3) -> float:
	var sc := 0.0
	for o: Dictionary in _obs:
		if not o["alive"]:
			continue
		var c: Vector2 = o["c"]
		var r := float(o.get("r", maxf((o["half"] as Vector2).x, (o["half"] as Vector2).y) if o.has("half") else 0.6))
		if in_rect(Vector3(c.x, 0, c.y), a, b, STRIPE_W, r * 0.7):
			sc += 10.0 if float(o["h"]) > LOW_H + 0.01 else 1.0
	return sc


func _setup_game() -> void:
	walk_radius = RAFT_R - 1.0
	var n := players.size()
	for i in n:
		var p: Dictionary = players[i]
		var a := TAU * float(i) / n + PI * 0.25
		var sp := Vector3(cos(a), 0, sin(a)) * 2.6
		for tries in 30:
			if not _ob_inside(sp):
				break
			var aa := a + rng.randf_range(-0.6, 0.6)
			sp = Vector3(cos(aa), 0, sin(aa)) * rng.randf_range(1.6, 4.6)
		var w := add_walker(p, sp, 5.2)
		# 말도 뗏목과 함께 출렁이게 뗏목에 붙임
		(w["node"] as Node3D).reparent(_raft, false)
		var s := int(p["slot"])
		_hearts[s] = HEARTS
		_inv[s] = 0.0
		_ai[s] = {"t": 0.0, "goal": sp}
		scores[s] = HEARTS


func _start_game() -> void:
	_elapsed = 0.0
	_next_attack = 1.0


func _process(delta: float) -> void:
	super._process(delta)
	# 뗏목이 파도에 천천히 출렁
	if _raft:
		var t := Time.get_ticks_msec() / 1000.0
		# 쾅 맞으면 출렁 (스프링)
		# 잘게 나눠 계산: 화면이 버벅여 delta 가 커지면 값이 튀어 뗏목이 화면 밖으로 날아가던 버그
		var left := minf(delta, 0.25)
		while left > 0.0:
			var h := minf(left, 0.016)
			_dip_v += (-_dip * 90.0 - _dip_v * 9.0) * h
			_dip += _dip_v * h
			left -= h
		_dip = clampf(_dip, -0.6, 0.6)
		_tilt = _tilt.lerp(Vector2.ZERO, 1.0 - exp(-delta * 3.0))
		_raft.rotation = Vector3(sin(t * 0.83) * 0.022 + _tilt.x, 0.0, sin(t * 0.61 + 1.0) * 0.028 + _tilt.y)
		_raft.position.y = sin(t * 1.05) * 0.07 + _dip


func _tick(delta: float) -> void:
	_elapsed += delta
	_think(delta)
	step_walkers(delta)
	for s in _inv:
		_inv[s] = maxf(0.0, float(_inv[s]) - delta)
		var w: Dictionary = walkers[s]
		if not w["out"]:
			(w["node"] as Node3D).visible = float(_inv[s]) <= 0.0 or fmod(float(_inv[s]), 0.16) > 0.07
	_next_attack -= delta
	if _next_attack <= 0.0 and not is_client():
		_attack()
	for ring in _rings.duplicate():
		if _elapsed >= float(ring["t_hit"]) and not ring.get("done", false):
			ring["done"] = true
			_hit_ring(ring)


# 스페이스: 점프 (내려치는 촉수를 뛰어넘을 수 있음)
func _input(e: InputEvent) -> void:
	if not playing or demo:
		return
	var k := e as InputEventKey
	if k and k.pressed and not k.echo and k.physical_keycode == KEY_SPACE:
		for s in walkers:
			if is_local(walkers[s]["p"]):
				walker_jump(walkers[s])


func _alive() -> Array:
	return walkers.values().filter(func(w: Dictionary) -> bool: return not w["out"])


## 공격: 바다에서 촉수가 솟아 뗏목 위로 길게 쾅 눕음 (붉은 띠 = 눕는 자리). 시간이 지날수록 자주 · 여러 개 · 경고는 짧게
func _attack() -> void:
	var f := pressure()
	# 처음엔 하나씩 느긋하게 → 끝으로 갈수록 한꺼번에 · 짧은 경고 · 쉴 틈 없이
	# 후반 난이도 완화: 최대 3 개 · 경고는 넉넉히 · 숨 돌릴 틈
	var count := 1 if f < 0.3 else (2 if f < 0.7 else 3)
	var warn := lerpf(1.45, 0.95, f)
	_next_attack = lerpf(1.8, 1.05, f) + rng.randf_range(-0.12, 0.12)
	var alive := _alive()
	if alive.is_empty():
		return
	var used: Array = []
	for k in count:
		var target: Vector3
		if rng.randf() < lerpf(0.75, 0.95, f):
			var w: Dictionary = alive[(rng.randi() + k) % alive.size()]
			# 뒤로 갈수록 가는 쪽을 미리 읽고 노림
			target = (w["pos"] as Vector3) + (w["vel"] as Vector3) * lerpf(0.2, 0.35, f) + Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
		else:
			var a := rng.randf() * TAU
			target = Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, RAFT_R - 1.4)
		# 들어오는 방향: 카메라 쪽(앞)은 빼고, 앞서 고른 방향과 겹치지 않게
		var ang := 0.0
		var best_sc := INF
		for tries in 14:
			# 뿌리는 뗏목 뒤쪽 · 옆 뒤쪽 바다에서만 (카메라 앞을 가리지 않게)
			var cand := rng.randf_range(1.85, 4.43)
			var ok := true
			for u in used:
				if absf(angle_difference(cand, float(u))) < 0.7:
					ok = false
			if not ok:
				continue
			# 구조물(특히 높은 더미)을 덜 덮는 방향으로 (촉수가 짐 더미를 뚫고 눕지 않게)
			var ends := _stripe_ends(target, Vector3(sin(cand), 0, cos(cand)))
			var sc := _ob_overlap(ends[0], ends[1]) if ends.size() == 2 else 0.0
			if sc < best_sc:
				best_sc = sc
				ang = cand
			if sc == 0.0:
				break
		used.append(ang)
		_add_stripe(target, Vector3(sin(ang), 0, cos(ang)), warn + k * 0.1)
		# 후반: 피한 자리에 곧바로 한 번 더 (연타)
		if f > 0.75 and rng.randf() < lerpf(0.0, 0.2, (f - 0.75) / 0.25):
			var ang2 := ang + rng.randf_range(0.8, 1.4) * (1.0 if rng.randf() < 0.5 else -1.0)
			if cos(ang2) < -0.25:
				_add_stripe(target, Vector3(sin(ang2), 0, cos(ang2)), warn + 0.5 + k * 0.1)


## 촉수 하나: 뿌리 = 과녁에서 out 쪽 바다. 눕는 띠는 뿌리에서 0.23L ~ 0.68L (셰이더 자세로 계산한 값)
## 촉수 하나: 경고 직사각형을 먼저 정하고(뗏목 가장자리 → 과녁 너머), 촉수 길이를 그 직사각형에 딱 맞춤.
## 촉수가 바닥에 눕는 구간은 뿌리에서 0.12L ~ 0.8L (셰이더 자세로 계산한 값) → L = 직사각형 길이 / 0.68
## 과녁 · 들어오는 방향 → 촉수가 눕는 직사각형 양 끝 (너무 짧으면 [])
func _stripe_ends(target: Vector3, out: Vector3) -> Array:
	var edge := RAFT_R - 0.7
	var tp := Vector2(target.x, target.z)
	if tp.length() > edge - 0.5:
		tp = tp.normalized() * (edge - 0.5)
	var od := Vector2(out.x, out.z)
	var b := tp.dot(od)
	var c := tp.length_squared() - edge * edge
	var t_edge := -b + sqrt(maxf(b * b - c, 0.0))
	var a0v := tp + od * t_edge
	var a1v := tp - od * 2.2
	if a0v.distance_to(a1v) < 2.0:
		return []
	return [Vector3(a0v.x, 0, a0v.y), Vector3(a1v.x, 0, a1v.y)]


func _add_stripe(target: Vector3, out: Vector3, warn: float) -> void:
	var dir := -out
	var edge := RAFT_R - 0.7
	var tp := Vector2(target.x, target.z)
	if tp.length() > edge - 0.5:
		tp = tp.normalized() * (edge - 0.5)
	var od := Vector2(out.x, out.z)
	# 과녁에서 out 쪽으로 뗏목 가장자리까지 (촉수가 넘어오는 곳)
	var b := tp.dot(od)
	var c := tp.length_squared() - edge * edge
	var t_edge := -b + sqrt(maxf(b * b - c, 0.0))
	var a0v := tp + od * t_edge
	# 과녁 너머로 조금 더 뻗되 뗏목 안에서 끝남
	var dd := -od
	var b2 := tp.dot(dd)
	var c2 := tp.length_squared() - edge * edge
	var t_far := -b2 + sqrt(maxf(b2 * b2 - c2, 0.0))
	var a1v := tp + dd * minf(rng.randf_range(1.2, 3.2), t_far)
	var a0 := Vector3(a0v.x, 0, a0v.y)
	var a1 := Vector3(a1v.x, 0, a1v.y)
	if a0.distance_to(a1) < 2.0:
		return
	net_call("_stripe_do", [a0, a1, warn])


## 정해진 직사각형으로 촉수 하나 (방장이 정하고 모두 같은 자리에)
func _stripe_do(a0: Vector3, a1: Vector3, warn: float) -> void:
	var dir := (a1 - a0).normalized()
	var span := a0.distance_to(a1)
	var length := span / 0.68
	var root := a0 - dir * length * 0.12
	var mark := rect_mark(a0, a1, STRIPE_W, _raft)
	var ring := {"a": a0, "b": a1, "t_hit": _elapsed + warn, "mark": mark}
	_rings.append(ring)
	sfx("tick", 60)
	slam_tentacle(Vector3(root.x, 0, root.z), dir, length, warn, 0.0, -0.4)


func _clip_to_raft(p: Vector3, toward: Vector3) -> Vector3:
	var r := RAFT_R - 0.85
	if Vector2(p.x, p.z).length() <= r:
		return p
	# p → toward 선분에서 원 안으로 처음 들어오는 점
	for k in 40:
		var q := p.lerp(toward, float(k) / 40.0)
		if Vector2(q.x, q.z).length() <= r:
			return q
	return p


## 쾅! 뗏목이 그쪽으로 기울며 물에 푹 잠겼다 튀어 오름
func tentacle_impact(root: Vector3, dir: Vector3, length: float) -> void:
	var mid := root + dir * length * 0.45
	_dip_v -= 2.6
	_tilt += Vector2(mid.z, -mid.x).normalized() * 0.045 if Vector2(mid.x, mid.z).length() > 0.5 else Vector2.ZERO


func _hit_ring(ring: Dictionary) -> void:
	var a: Vector3 = ring["a"]
	var b: Vector3 = ring["b"]
	sfx("kraken_slam", 90)
	sfx("thud", 70)
	shake(0.85)
	for k in 5:
		var p := a.lerp(b, (k + 0.5) / 5.0)
		debris(p + Vector3(0, 0.1, 0), Color(0.42, 0.33, 0.25), 10)
		splash(p + Vector3(0, 0.1, 0), 16, 0.8)
	# 촉수가 내리치는 순간 붉은 경고 띠는 바로 사라짐 (화면이 어지럽지 않게)
	var mark: MeshInstance3D = ring["mark"]
	if is_instance_valid(mark):
		mark.queue_free()
	_rings.erase(ring)
	_smash_under(a, b)
	if is_client():
		return
	for s in walkers:
		var w: Dictionary = walkers[s]
		if w["out"] or float(_inv[s]) > 0.0:
			continue
		var pos: Vector3 = w["pos"]
		# 붉은 직사각형 안에 (말 몸 반지름만큼 걸쳐도) 있으면 맞음
		if in_rect(pos, a, b, STRIPE_W, 0.25):
			var cl := Geometry3D.get_closest_point_to_segment(Vector3(pos.x, 0, pos.z), a, b)
			var away := Vector3(pos.x, 0, pos.z) - cl
			if away.length() <= 0.05:
				away = Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1))
			net_call("_hurt", [int(s), away])


## 촉수가 덮친 상자 · 통은 부서짐 (돛대는 그대로). 모두 같은 촉수 자리로 계산 → 온라인도 똑같이 부서짐
func _smash_under(a: Vector3, b: Vector3) -> void:
	for o: Dictionary in _obs:
		if not o["alive"] or o.get("solid", false):
			continue
		var c: Vector2 = o["c"]
		var r := float(o["r"]) if o["kind"] == "c" else minf((o["half"] as Vector2).x, (o["half"] as Vector2).y)
		if not in_rect(Vector3(c.x, 0, c.y), a, b, STRIPE_W, r * 0.6):
			continue
		o["alive"] = false
		if OS.get_environment("MG_DEBUG") != "":
			print("TD smash %s t=%.1f" % [o["kind"], _elapsed])
		var n: Node3D = o["node"]
		var at := _raft.global_transform * Vector3(c.x, 0.4, c.y)
		debris(at, Color(0.5, 0.37, 0.23), 26)
		debris(at + Vector3(0, 0.4, 0), Color(0.4, 0.29, 0.18), 14)
		sfx("thud", 40)
		var t := create_tween()
		t.tween_property(n, "scale", Vector3(1.15, 0.05, 1.15), 0.12)
		t.tween_callback(n.queue_free)


func _hurt(s: int, away: Vector3) -> void:
	var w: Dictionary = walkers[s]
	_hearts[s] = int(_hearts[s]) - 1
	if OS.get_environment("MG_DEBUG") != "":
		print("TD hit s=%d hearts=%d t=%.1f" % [s, int(_hearts[s]), _elapsed])
	scores[s] = float(_hearts[s])
	_inv[s] = 1.3
	var dir := away.normalized() if away.length() > 0.05 else Vector3(1, 0, 0)
	if net == "host":
		net_push(s, dir * 7.0, 0.5)
	w["push"] = dir * 7.0
	w["slow"] = 0.5
	sfx("thud")
	if is_local(w["p"]):
		shake(0.8)
	if int(_hearts[s]) <= 0:
		_knock_out(s, dir)
	else:
		float_at((w["pos"] as Vector3) + Vector3(0, 2.0, 0), "-1", Color(1.0, 0.45, 0.4), 44)


## 탈락: 촉수에 맞으면 빙글빙글 돌며 하늘 높이 아무 데로나 날아가 저 멀리 바다에 첨벙
func _knock_out(s: int, dir: Vector3) -> void:
	var w: Dictionary = walkers[s]
	w["out"] = true
	_out_at[s] = _elapsed
	scores[s] = 0.0
	var n: Node3D = w["node"]
	n.visible = true
	var from: Vector3 = n.position
	# 맞은 반대쪽을 중심으로 아무 방향이나 (크게 비틀어서), 거리도 제각각
	var base := Vector2(dir.x, dir.z).normalized() if Vector2(dir.x, dir.z).length() > 0.05 else Vector2.RIGHT
	var ang := randf_range(-1.6, 1.6)
	var land := base.rotated(ang) * randf_range(RAFT_R + 4.0, RAFT_R + 13.0)
	var to := Vector3(land.x, -0.9, land.y)
	var peak := randf_range(5.0, 9.0)
	var spin := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized() * randf_range(3.0, 5.0) * TAU
	var r0 := n.rotation
	var fly := randf_range(1.1, 1.5)
	float_at(from + Vector3(0, 2.2, 0), tr("OUT!"), Color(1.0, 0.45, 0.4), 54)
	sfx("whoosh", 80)
	var t := create_tween()
	t.tween_method(func(f: float) -> void:
		n.position = from.lerp(to, f) + Vector3(0, sin(f * PI) * peak, 0)
		n.rotation = r0 + spin * f, 0.0, 1.0, fly)
	t.tween_callback(func() -> void:
		splash(Vector3(to.x, -0.4, to.z), 60, 1.3)
		sfx("splash")
		# 물에 빠진 말은 비스듬히 둥둥 떠다님
		n.rotation = Vector3(0.9, randf() * TAU, 0.3)
		var bob := create_tween().set_loops()
		bob.tween_property(n, "position:y", -0.62, 0.9).set_trans(Tween.TRANS_SINE)
		bob.tween_property(n, "position:y", -0.85, 0.9).set_trans(Tween.TRANS_SINE))


## CPU: 붉은 원 안이면 가장 가까운 안전한 곳으로, 아니면 가끔 어슬렁 (실력에 따라 늦게 · 가끔 실수)
func _think(delta: float) -> void:
	for s in walkers:
		var w: Dictionary = walkers[s]
		if w["out"]:
			continue
		var p: Dictionary = w["p"]
		if is_human(p):
			continue
		var a: Dictionary = _ai[s]
		var sk := skill(p)
		# 가는 길 바로 앞에 낮은 상자가 있으면 뛰어 올라섬 / 넘음 — 매 프레임 확인
		var wp: Vector3 = w["pos"]
		var wv: Vector3 = w["vel"]
		if wv.length() > 1.5 and walker_air(w) <= walker_floor(w, wp) + 0.02:
			var ahead := wp + wv.normalized() * 0.75
			for o: Dictionary in _obs:
				if o["alive"] and float(o["h"]) <= LOW_H + 0.01 and _ob_push(o, Vector2(ahead.x, ahead.z), BODY) != Vector2.ZERO:
					walker_jump(w)
					break
		a["t"] = float(a["t"]) - delta
		if float(a["t"]) > 0.0:
			w["target"] = a["goal"]
			continue
		a["t"] = lerpf(0.5, 0.18, sk / 2.0) + rng.randf_range(0.0, 0.15)
		var pos: Vector3 = w["pos"]
		var danger := _in_danger(pos, 0.45)
		if danger and rng.randf() > lerpf(0.3, 0.05, sk / 2.0):
			a["goal"] = _safe_spot(pos)
		elif not danger and rng.randf() < 0.18:
			var g := pos + Vector3(rng.randf_range(-2.5, 2.5), 0, rng.randf_range(-2.5, 2.5))
			if Vector2(g.x, g.z).length() < RAFT_R - 1.6 and not _in_danger(g, 0.6) and not _ob_inside(g) and not _ob_blocks(pos, g, true):
				a["goal"] = g
		w["target"] = a["goal"]


func _in_danger(pos: Vector3, margin: float) -> bool:
	for ring in _rings:
		if ring.get("done", false):
			continue
		if in_rect(pos, ring["a"], ring["b"], STRIPE_W, margin):
			return true
	return false


func _safe_spot(pos: Vector3) -> Vector3:
	var best := pos
	var bd := INF
	for k in 24:
		var a := TAU * k / 24.0 + rng.randf() * 0.2
		for r: float in [1.6, 2.6, 3.6]:
			var c := pos + Vector3(cos(a), 0, sin(a)) * r
			if Vector2(c.x, c.z).length() > RAFT_R - 1.3:
				continue
			if _in_danger(c, 0.7) or _ob_inside(c) or _ob_blocks(pos, c, true):
				continue
			var d := c.distance_to(pos) + Vector2(c.x, c.z).length() * 0.15
			if d < bd:
				bd = d
				best = c
	return best


func _is_done() -> bool:
	if time_left <= 0.0:
		return true
	return players.size() > 1 and _alive().size() <= 1


func _ranking() -> Array:
	var order := players.duplicate()
	order.shuffle()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa := int(a["slot"])
		var sb := int(b["slot"])
		var ka := float(_hearts[sa]) * 1000.0 + (float(_out_at.get(sa, 999.0)))
		var kb := float(_hearts[sb]) * 1000.0 + (float(_out_at.get(sb, 999.0)))
		return ka > kb)
	return order


func _tie_key(p: Dictionary) -> float:
	var s := int(p["slot"])
	return float(_hearts[s]) * 1000.0 + float(_out_at.get(s, 999.0))


func _score_text(p: Dictionary) -> String:
	var h := int(_hearts.get(int(p["slot"]), 0))
	return "♥".repeat(h) if h > 0 else "✕"
