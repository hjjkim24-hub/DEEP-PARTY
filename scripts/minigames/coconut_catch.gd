extends "res://scripts/minigames/beach_dig.gd"
## 코코넛 받기 (WASD 이동 · 스페이스 = 몸통 박치기): 해변 무대는 보물찾기와 같은 것을 빌려 씀.
## 머리에 인 바구니로 하늘에서 떨어지는 코코넛을 받기. 떨어질 자리에 그림자가 점점 진해짐.
## 코코넛 1점 · 황금 코코넛 3점. 게가 떨어지기도 함: 받으면 2점을 잃고 잠깐 꼼짝 못 함.
## 스페이스 = 앞으로 돌진해 부딪히기 → 맞은 사람은 밀려나고 바구니에서 코코넛 하나를 흘림.
## 40초 동안 가장 많이 받은 사람이 승리.

const CATCH_R := 0.95
const BASKET_Y := 0.9            ## 말 머리 위 (말 크기 기준)
const FALL_H := 9.5
const DASH_CD := 1.3
const DASH_T := 0.28
const GAME_T := 40.0
const DROP_KINDS := {
	"nut": {"val": 1, "w": 78},
	"gold": {"val": 3, "w": 9},
	"crab": {"val": -2, "w": 13},
}

var _drops: Array = []          ## {id, kind, at Vector3, t, fall, node, shadow, smat}
var _next_drop := 1.0
var _dash := {}                 ## slot → 남은 돌진 시간
var _dash_cd := {}
var _frozen := {}               ## slot → 꼼짝 못 하는 남은 시간 (게)
var _baskets := {}              ## slot → 바구니 노드
var _nut_mat: StandardMaterial3D
var _gold_mat: StandardMaterial3D
var _wick_mat: StandardMaterial3D
var _shadow_tex: GradientTexture2D


func _init() -> void:
	title = "COCONUT CATCH"
	how_to = "Coconuts drop from the palms - stand under the darkening shadow to catch them in the basket on your head. Golden coconuts are worth 3! Watch out for falling crabs: catching one costs 2 and pins you in place for a moment. Press SPACE to dash into a rival and knock a coconut out of their basket."
	goal = "Catch the most coconuts!"
	controls = "ROWS"
	control_rows = [[[["W", "A", "S", "D"], ["↑", "←", "↓", "→"]], "Move"], [[["SPACE"]], "Dash and bump!"]]
	duration = GAME_T
	show_timer = true


func _build_stage() -> void:
	super()
	_nut_mat = StandardMaterial3D.new()
	_nut_mat.albedo_color = Color(0.36, 0.23, 0.13)
	_nut_mat.roughness = 0.95
	_gold_mat = StandardMaterial3D.new()
	_gold_mat.albedo_color = Color(0.95, 0.75, 0.3)
	_gold_mat.metallic = 0.85
	_gold_mat.roughness = 0.3
	_gold_mat.emission_enabled = true
	_gold_mat.emission = Color(0.9, 0.62, 0.2)
	_gold_mat.emission_energy_multiplier = 0.5
	_wick_mat = StandardMaterial3D.new()
	_wick_mat.albedo_color = Color(0.66, 0.5, 0.3)
	_wick_mat.roughness = 1.0
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 1))
	g.set_color(1, Color(0, 0, 0, 0))
	_shadow_tex = GradientTexture2D.new()
	_shadow_tex.gradient = g
	_shadow_tex.fill = GradientTexture2D.FILL_RADIAL
	_shadow_tex.fill_from = Vector2(0.5, 0.5)
	_shadow_tex.fill_to = Vector2(1.0, 0.5)
	_shadow_tex.width = 64
	_shadow_tex.height = 64


func _setup_game() -> void:
	walk_radius = 999.0
	var spots := [Vector2(-5, -2.5), Vector2(5, 2.5), Vector2(5, -2.5), Vector2(-5, 2.5)]
	for i in players.size():
		var p: Dictionary = players[i]
		var s := int(p["slot"])
		var sp: Vector2 = spots[i % 4]
		var w := add_walker(p, Vector3(sp.x, 0, sp.y), WALK)
		w["face"] = atan2(-sp.x, -sp.y)
		_baskets[s] = _make_basket(w["node"])
		_dash[s] = 0.0
		_dash_cd[s] = 0.0
		_frozen[s] = 0.0
		_ai[s] = {"t": 0.0, "goal": Vector3(sp.x, 0, sp.y), "aim": -1, "dash_t": 1.0}
		scores[s] = 0


## 머리 위 바구니 (엮은 대나무)
func _make_basket(pawn: Node3D) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(0, BASKET_Y, 0)
	root.scale = Vector3.ONE * 0.55
	pawn.add_child(root)
	var bowl := CylinderMesh.new()
	bowl.top_radius = 0.36
	bowl.bottom_radius = 0.24
	bowl.height = 0.24
	bowl.radial_segments = 14
	add_mesh(bowl, _wick_mat, Vector3(0, 0.12, 0), Basis(), root)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.33
	rim.outer_radius = 0.4
	add_mesh(rim, _wick_mat, Vector3(0, 0.24, 0), Basis(), root)
	# 엮은 줄무늬
	var band_m := StandardMaterial3D.new()
	band_m.albedo_color = Color(0.48, 0.34, 0.18)
	for k in 2:
		var band := TorusMesh.new()
		band.inner_radius = 0.26 + k * 0.05
		band.outer_radius = 0.29 + k * 0.05
		add_mesh(band, band_m, Vector3(0, 0.07 + k * 0.08, 0), Basis(), root)
	return root


func _nut_node(kind: String) -> Node3D:
	if kind == "crab":
		var c := _crab_node()
		c.scale = Vector3.ONE * 1.5
		return c
	var root := Node3D.new()
	world3.add_child(root)
	var sm := SphereMesh.new()
	sm.radius = 0.2
	sm.height = 0.36
	add_mesh(sm, _gold_mat if kind == "gold" else _nut_mat, Vector3.ZERO, Basis(), root)
	# 코코넛 꼭지의 세 눈
	if kind == "nut":
		var dot := std_mat(Color(0.18, 0.11, 0.06), 0.9)
		for k in 3:
			var e := SphereMesh.new()
			e.radius = 0.03
			e.height = 0.05
			var a := k * TAU / 3.0
			add_mesh(e, dot, Vector3(cos(a) * 0.05, 0.17, sin(a) * 0.05), Basis(), root)
	return root


# ── 진행 (방장) ──────────────────────────────────────────────
func _start_game() -> void:
	_elapsed = 0.0
	_next_drop = 0.6


func _is_done() -> bool:
	return time_left <= 0.0 and _drops.is_empty()


func _spawn_tick(delta: float) -> void:
	if time_left <= 0.6:
		return
	_next_drop -= delta
	if _next_drop > 0.0:
		return
	var f := clampf(_elapsed / GAME_T, 0.0, 1.0)
	_next_drop = lerpf(0.75, 0.36, f) * rng.randf_range(0.7, 1.3)
	var total := 0
	for k in DROP_KINDS:
		total += int(DROP_KINDS[k]["w"])
	var r := rng.randi() % total
	var kind := "nut"
	for k in DROP_KINDS:
		r -= int(DROP_KINDS[k]["w"])
		if r < 0:
			kind = k
			break
	var x := rng.randf_range(-AX + 0.8, AX - 0.8)
	var z := rng.randf_range(AZ0 + 0.8, AZ1 - 0.8)
	var fall := rng.randf_range(1.6, 2.1) * lerpf(1.0, 0.85, f)
	_next_id += 1
	net_call("_cc_spawn", [_next_id, kind, x, z, fall])


func _cc_spawn(id: int, kind: String, x: float, z: float, fall: float) -> void:
	var node := _nut_node(kind)
	node.position = Vector3(x, FALL_H, z)
	var sh := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.5, 1.5)
	q.orientation = PlaneMesh.FACE_Y
	sh.mesh = q
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_texture = _shadow_tex
	var tint := {"nut": Color(0.1, 0.07, 0.04), "gold": Color(0.55, 0.38, 0.05), "crab": Color(0.45, 0.06, 0.03)}
	sm.albedo_color = Color(tint[kind], 0.0)
	sh.material_override = sm
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sh.position = Vector3(x, 0.03, z)
	world3.add_child(sh)
	# 떨어질 자리 표시 고리 (그림자와 함께 진해짐)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.5
	tm.outer_radius = 0.56
	ring.mesh = tm
	var rm := sm.duplicate() as StandardMaterial3D
	rm.albedo_texture = null
	ring.material_override = rm
	ring.scale = Vector3(1, 0.05, 1)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sh.add_child(ring)
	_drops.append({"id": id, "kind": kind, "at": Vector3(x, 0, z), "t": 0.0, "fall": fall, "node": node, "shadow": sh, "smat": sm, "rmat": rm, "spin": rng.randf_range(-6, 6)})


func _step_drops(delta: float) -> void:
	for i in range(_drops.size() - 1, -1, -1):
		var d: Dictionary = _drops[i]
		if bool(d.get("done", false)):
			continue
		d["t"] = float(d["t"]) + delta
		var f := clampf(float(d["t"]) / float(d["fall"]), 0.0, 1.0)
		var n: Node3D = d["node"]
		var at: Vector3 = d["at"]
		# 처음엔 천천히, 갈수록 빨리 (떨어지는 느낌)
		n.position = Vector3(at.x, lerpf(FALL_H, 1.45, f * f), at.z)
		n.rotation.x += float(d["spin"]) * delta
		var sh: MeshInstance3D = d["shadow"]
		sh.scale = Vector3.ONE * lerpf(1.25, 0.55, f)
		var sm: StandardMaterial3D = d["smat"]
		sm.albedo_color.a = lerpf(0.05, 0.7, f)
		(d["rmat"] as StandardMaterial3D).albedo_color.a = lerpf(0.15, 0.6, f)
		if f >= 1.0 and not is_client():
			d["done"] = true
			net_call("_cc_land", [int(d["id"]), _catcher(at)])


## 떨어지는 자리에 가장 가까운 바구니 (땅에 있거나 살짝 뛴 정도)
func _catcher(at: Vector3) -> int:
	var best := -1
	var bd := CATCH_R
	for s in walkers:
		var w: Dictionary = walkers[s]
		var p: Vector3 = w["pos"]
		var dd := Vector2(p.x - at.x, p.z - at.z).length()
		if dd < bd:
			bd = dd
			best = int(s)
	return best




func _cc_land(id: int, who: int) -> void:
	var d := {}
	for x in _drops:
		if int(x["id"]) == id:
			d = x
	if d.is_empty():
		return
	_drops.erase(d)
	var node: Node3D = d["node"]
	(d["shadow"] as Node3D).queue_free()
	var kind := String(d["kind"])
	var at: Vector3 = d["at"]
	if who >= 0 and walkers.has(who):
		var w: Dictionary = walkers[who]
		var pos: Vector3 = w["pos"]
		if kind == "crab":
			# 게가 바구니로 쏙 → 꼬집힘: 2점 잃고 잠깐 꼼짝 못 함
			node.position = pos + Vector3(0, 1.45, 0)
			var t := create_tween()
			t.tween_property(node, "position", pos + Vector3(rng.randf_range(-1.5, 1.5), 0.0, 1.4), 0.45).set_ease(Tween.EASE_IN)
			t.tween_callback(func() -> void: _crabs.append({"node": node, "vel": Vector3(rng.randf_range(-1, 1), 0, 1.2).normalized() * 2.2, "t": 0.0}))
			_frozen[who] = 1.1
			sfx("snap", 0.05)
			float_at(pos + Vector3(0, 2.4, 0), "-2", Color(1.0, 0.45, 0.4), 34)
			if not is_client():
				scores[who] = maxi(0, int(scores[who]) - 2)
			_shake_basket(who, 0.35)
		else:
			node.queue_free()
			var v := int(DROP_KINDS[kind]["val"])
			sfx("coins" if kind == "gold" else "add", 0.04)
			float_at(pos + Vector3(0, 2.4, 0), "+%d" % v, Color(1.0, 0.85, 0.35) if kind == "gold" else Color(1, 1, 1), 34)
			if not is_client():
				scores[who] = int(scores[who]) + v
			_shake_basket(who, 0.15)
	else:
		# 아무도 못 받음: 모래에 떨어져 튀고 사라짐 (게는 도망감)
		node.position = at + Vector3(0, 0.18, 0)
		debris(at, Color(0.86, 0.74, 0.55), 6)
		sfx("thud", 0.08)
		if kind == "crab":
			_crabs.append({"node": node, "vel": Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() * 2.0, "t": 0.0})
		else:
			var t2 := create_tween()
			var roll := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() * 0.8
			t2.tween_property(node, "position", node.position + roll + Vector3(0, 0.35, 0), 0.18).set_ease(Tween.EASE_OUT)
			t2.tween_property(node, "position", node.position + roll * 1.6, 0.2).set_ease(Tween.EASE_IN)
			t2.tween_interval(0.8)
			t2.tween_property(node, "scale", Vector3.ONE * 0.01, 0.3)
			t2.tween_callback(node.queue_free)


func _shake_basket(s: int, amt: float) -> void:
	var b: Node3D = _baskets.get(s)
	if b == null:
		return
	var t := create_tween()
	t.tween_property(b, "position:y", BASKET_Y - amt * 0.3, 0.06)
	t.tween_property(b, "position:y", BASKET_Y, 0.18).set_trans(Tween.TRANS_BACK)


# ── 조작 ────────────────────────────────────────────────────
func _input(e: InputEvent) -> void:
	if not playing or demo:
		return
	var k := e as InputEventKey
	if k and k.pressed and not k.echo and k.physical_keycode == KEY_SPACE:
		net_input("dash")


func _net_input(slot: int, action: String, _args: Array) -> void:
	if action == "dash" and playing:
		_try_dash(slot)


func _try_dash(s: int) -> void:
	if not walkers.has(s) or float(_dash_cd.get(s, 0.0)) > 0.0 or float(_frozen.get(s, 0.0)) > 0.0:
		return
	_dash_cd[s] = DASH_CD
	net_call("_cc_dash", [s])


func _cc_dash(s: int) -> void:
	if not walkers.has(s):
		return
	var w: Dictionary = walkers[s]
	var f := float(w["face"])
	_dash[s] = DASH_T
	if not w.has("net_pos"):
		w["push"] = Vector3(sin(f), 0, cos(f)) * 10.0
	sfx("whoosh", 0.05)
	debris(w["pos"], Color(0.86, 0.74, 0.55), 4)


## 방장: 돌진 중 부딪힘 → 밀려나고 바구니에서 코코넛 하나가 튀어나감
func _dash_hits() -> void:
	for s in _dash:
		if float(_dash[s]) <= 0.0:
			continue
		var w: Dictionary = walkers[s]
		for o in walkers:
			if o == s:
				continue
			var d: Vector3 = (walkers[o]["pos"] as Vector3) - (w["pos"] as Vector3)
			d.y = 0.0
			if d.length() < 0.95:
				_dash[s] = 0.0
				net_call("_cc_bump", [int(s), int(o), d.normalized().x, d.normalized().z])
				break


func _cc_bump(s: int, o: int, dx: float, dz: float) -> void:
	_dash[s] = 0.0
	var v: Dictionary = walkers.get(o, {})
	if v.is_empty():
		return
	if not v.has("net_pos"):
		v["push"] = Vector3(dx, 0, dz) * 7.5
		v["slow"] = 0.6
	sfx("thud", 0.05)
	var pos: Vector3 = v["pos"]
	shake(0.12)
	if int(scores.get(o, 0)) > 0:
		if not is_client():
			scores[o] = int(scores[o]) - 1
		float_at(pos + Vector3(0, 2.4, 0), "-1", Color(1.0, 0.6, 0.5), 30)
		# 튀어나간 코코넛
		var nut := _nut_node("nut")
		nut.position = pos + Vector3(0, 1.45, 0)
		var land := pos + Vector3(dx, 0, dz) * 1.6 + Vector3(0, 0.18, 0)
		var t := create_tween()
		t.tween_property(nut, "position", (nut.position + land) * 0.5 + Vector3(0, 1.0, 0), 0.22).set_ease(Tween.EASE_OUT)
		t.tween_property(nut, "position", land, 0.22).set_ease(Tween.EASE_IN)
		t.tween_interval(0.7)
		t.tween_property(nut, "scale", Vector3.ONE * 0.01, 0.3)
		t.tween_callback(nut.queue_free)
	_shake_basket(o, 0.3)


# ── 매 프레임 ────────────────────────────────────────────────
func _tick(delta: float) -> void:
	_elapsed += delta
	for s in _dash_cd:
		_dash_cd[s] = maxf(0.0, float(_dash_cd[s]) - delta)
		_dash[s] = maxf(0.0, float(_dash[s]) - delta)
	# 게에 물리면 꼼짝 못 함
	for s in _frozen:
		_frozen[s] = maxf(0.0, float(_frozen[s]) - delta)
		var w: Dictionary = walkers[s]
		w["speed"] = 0.0 if float(_frozen[s]) > 0.0 else WALK
	if not is_client():
		_spawn_tick(delta)
		_think(delta)
		_dash_hits()
	step_walkers(delta)
	_keep_in_area()
	_step_drops(delta)
	_update_fx(delta)


## CPU: 곧 떨어질 코코넛 중 닿을 수 있는 것 (황금은 더 원함), 게는 피함. 가끔 근처 상대에게 돌진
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
		a["dash_t"] = float(a["dash_t"]) - delta
		if float(a["t"]) <= 0.0:
			a["t"] = lerpf(0.55, 0.18, sk) * rng.randf_range(0.8, 1.2)
			var best := {}
			var bs := -INF
			var danger := Vector3.INF
			for d: Dictionary in _drops:
				if bool(d.get("done", false)):
					continue
				var at: Vector3 = d["at"]
				var left := float(d["fall"]) - float(d["t"])
				var dist := Vector2(at.x - pos.x, at.z - pos.z).length()
				if String(d["kind"]) == "crab":
					if dist < 1.4 and left < 1.0:
						danger = at
					continue
				var reach := dist / WALK
				if reach > left + lerpf(0.05, 0.25, sk):
					continue
				var val := 3.0 if String(d["kind"]) == "gold" else 1.0
				var sc := val * lerpf(0.6, 1.6, sk) - dist * 0.35 - left * 0.4
				# 다른 사람이 더 가까우면 덜 매력적
				for o in walkers:
					if o != s:
						var od := Vector2(at.x - (walkers[o]["pos"] as Vector3).x, at.z - (walkers[o]["pos"] as Vector3).z).length()
						if od < dist - 0.5:
							sc -= 0.8
				if sc > bs:
					bs = sc
					best = d
			if danger != Vector3.INF and rng.randf() < lerpf(0.4, 0.95, sk):
				var away := pos - danger
				away.y = 0.0
				a["goal"] = pos + (away.normalized() if away.length() > 0.01 else Vector3.RIGHT) * 2.0
			elif not best.is_empty():
				var err := lerpf(0.6, 0.1, sk)
				a["goal"] = (best["at"] as Vector3) + Vector3(rng.randf_range(-err, err), 0, rng.randf_range(-err, err))
				a["aim"] = int(best["id"])
			elif rng.randf() < 0.3:
				a["goal"] = Vector3(rng.randf_range(-AX * 0.6, AX * 0.6), 0, rng.randf_range(AZ0 * 0.6, AZ1 * 0.6))
		w["target"] = a["goal"]
		# 돌진: 가까운 상대가 내가 노리는 자리 쪽에 있으면
		if float(a["dash_t"]) <= 0.0 and float(_dash_cd[s]) <= 0.0:
			a["dash_t"] = rng.randf_range(0.6, 1.4)
			for o in walkers:
				if o == s:
					continue
				var d2: Vector3 = (walkers[o]["pos"] as Vector3) - pos
				d2.y = 0.0
				if d2.length() < 2.0 and int(scores.get(o, 0)) > 0 and rng.randf() < lerpf(0.15, 0.6, sk):
					w["face"] = atan2(d2.x, d2.z)
					_try_dash(int(s))
					break


func _ranking() -> Array:
	var order := players.duplicate()
	order.shuffle()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(scores.get(int(a["slot"]), 0)) > int(scores.get(int(b["slot"]), 0)))
	return order


func _net_state() -> Dictionary:
	return {"el": _elapsed}


func _net_apply(st: Dictionary) -> void:
	_elapsed = net_clock(_elapsed, float(st.get("el", _elapsed)))


func _score_text(p: Dictionary) -> String:
	return "%d" % int(scores.get(int(p["slot"]), 0))
