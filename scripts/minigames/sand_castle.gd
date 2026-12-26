extends "res://scripts/minigames/beach_dig.gd"
## 모래성 쌓기 (스페이스 / 마우스 클릭): 해변 무대(모래밭 · 야자수 · 바다)는 보물찾기와 같은 것을 빌려 씀.
## 내 모래성 위로 모래 틀이 좌우로 왔다 갔다 → 눌러서 떨어뜨림. 아래 층과 겹친 만큼만 남고 삐져나온 부분은 무너져 떨어짐.
## 딱 맞추면 PERFECT (조금 넓어짐). 층이 높을수록 틀이 빨라짐.
## 10 초마다 파도가 밀려와 모래성을 침: 너무 가늘어진 층(밑바닥 폭의 45% 미만)부터 위는 모두 무너짐.
## 마지막 파도가 지나간 뒤 가장 높은 모래성이 승리.

const LANE := 3.1               ## 모래성 사이 간격
const CZ := 2.6                 ## 모래성 줄 (z)
const BASE_W := 1.7             ## 밑바닥 폭
const DEPTH := 1.25             ## 층 앞뒤 두께
const LH := 0.3                 ## 층 높이
const SWING := 1.55             ## 틀이 좌우로 움직이는 폭 (가운데에서)
const WEAK := 0.45              ## 이 비율보다 가는 층은 파도에 무너짐
const PERFECT_TOL := 0.07
const WAVES := [11.0, 22.0, 33.0]
const GAME_T := 33.0

var _phase := "idle"            ## idle · play · wave · done
var _clock := 0.0
var _wave_i := 0
var _towers := {}               ## slot → [{c, w, node}]   (0 번은 밑바닥)
var _slider := {}               ## slot → {x, dir, w, node, guide, wait}
var _rows3 := {}                ## slot → {x, pawn}
var _cpu := {}                  ## slot → {cool, err}
var _sand_mat: StandardMaterial3D
var _sand_top: StandardMaterial3D
var _cam_y := 3.4
var _wave_node: Node3D
var _drop_seq := {}             ## slot → 떨어뜨린 횟수 (온라인 중복 입력 막기)


func _init() -> void:
	title = "SANDCASTLE"
	how_to = "A sand mold slides back and forth above your castle - press SPACE (or click) to drop it. Only the part that lands on the layer below stays, the rest crumbles off. Line it up exactly for a PERFECT. Every 10 seconds a wave crashes in and knocks down every layer that got too thin, along with everything above it. Tallest castle after the last wave wins!"
	goal = "Build the tallest sandcastle!"
	controls = "ROWS"
	control_rows = [[[["SPACE"], "MOUSE"], "Drop the sand"]]
	duration = GAME_T          # 시계는 마지막 파도에 0
	show_timer = true


# ── 무대: 보물찾기 해변을 바다 쪽으로 바라봄 ─────────────────
func _build_stage() -> void:
	super()
	_sand_mat = StandardMaterial3D.new()
	_sand_mat.albedo_texture = _sand_tex
	_sand_mat.albedo_color = Color(0.86, 0.72, 0.52)     # 물 먹은 모래 (단단히 다진)
	_sand_mat.uv1_triplanar = true
	_sand_mat.uv1_scale = Vector3(0.35, 0.35, 0.35)
	_sand_mat.roughness = 0.92
	_sand_top = _sand_mat.duplicate()
	_sand_top.albedo_color = Color(0.93, 0.8, 0.6)
	cam.fov = 48.0
	# 해가 카메라 뒤에서 비추게 (모래성 앞면이 밝게)
	sun.rotation_degrees = Vector3(-48, 150, 0)
	# 카메라 쪽 (뒤) 야자수 · 덤불은 치움 (화면을 가림)
	for c in world3.get_children():
		var cp := (c as Node3D).position if c is Node3D else Vector3.ZERO
		if c is Node3D and (cp.z < -3.0 or (absf(cp.x) > 8.5 and cp.z < 1.5)):
			c.queue_free()
	_set_cam(3.4)


## 카메라 뒤 · 옆 야자수와 덤불은 만들지 않음 (바다 쪽을 보는 화면을 가림)
func _hides_view(p: Vector3) -> bool:
	return p.z < -3.0 or (absf(p.x) > 8.5 and p.z < 1.5)


func _palm(base: Vector3, h: float, lean: Vector3, rr: RandomNumberGenerator) -> void:
	if _hides_view(base):
		return
	super(base, h, lean, rr)


func _bush(p: Vector3, rr: RandomNumberGenerator) -> void:
	if _hides_view(p):
		return
	super(p, rr)


func _set_cam(y: float) -> void:
	var back := 9.5 + (y - 3.4) * 0.9
	var xf := Transform3D(Basis(), Vector3(0, y, CZ - back))
	xf = xf.looking_at(Vector3(0, y * 0.62, CZ + 1.5), Vector3.UP)
	cam.transform = xf
	cam_base = xf


func _setup_game() -> void:
	walk_radius = 999.0
	var n := players.size()
	for i in n:
		var p: Dictionary = players[i]
		var s := int(p["slot"])
		scores[s] = 0
		_drop_seq[s] = 0
		# 카메라가 +z 를 보므로 화면 왼쪽 = +x
		var x := -(float(i) - (n - 1) * 0.5) * LANE
		var pawn := make_pawn(p)
		pawn.position = Vector3(x - 1.25, _ground(Vector3(x, 0, CZ - 1.0)), CZ - 1.0)
		pawn.rotation.y = PI + 0.5
		_rows3[s] = {"x": x, "pawn": pawn}
		# 밑바닥: 모래를 둥글게 다진 둔덕
		var mound := CylinderMesh.new()
		mound.top_radius = BASE_W * 0.62
		mound.bottom_radius = BASE_W * 0.95
		mound.height = 0.22
		add_mesh(mound, _sand_mat, Vector3(x, 0.06, CZ))
		_towers[s] = []
		_add_layer(s, 0.0, BASE_W, false)
		# 위에서 왔다 갔다 하는 모래 틀 + 떨어질 곳을 보여 주는 옅은 빛기둥
		var blk := _block_mesh(BASE_W, _sand_top)
		world3.add_child(blk)
		var gm := StandardMaterial3D.new()
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.albedo_color = Color(Color(p["color"]).lightened(0.3), 0.13)
		gm.cull_mode = BaseMaterial3D.CULL_DISABLED
		var guide := MeshInstance3D.new()
		var gq := BoxMesh.new()
		gq.size = Vector3(1, 1, DEPTH * 1.02)
		guide.mesh = gq
		guide.material_override = gm
		guide.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world3.add_child(guide)
		_slider[s] = {"x": -SWING if i % 2 == 0 else SWING, "dir": 1.0 if i % 2 == 0 else -1.0, "w": BASE_W,
			"node": blk, "guide": guide, "wait": 0.0}
		_cpu[s] = {"cool": rng.randf_range(0.5, 1.2), "err": 0.0}
		_pose_slider(s)


## 모래 한 층: 살짝 둥글린 상자 + 위 가장자리에 다진 자국
func _block_mesh(w: float, mat: Material) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = Vector3(1.0, LH, DEPTH)
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.material_override = mat
	mi.scale = Vector3(maxf(w, 0.02), 1, 1)
	return mi


func _layer_y(k: int) -> float:
	return 0.17 + LH * 0.5 + k * LH


var _caps := {}                 ## slot → 꼭대기 성벽 톱니 (꼭대기가 바뀔 때마다 새로)
var _deco_mats := {}


func _deco_mat(key: String, col: Color, rough := 0.9) -> StandardMaterial3D:
	if not _deco_mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = rough
		_deco_mats[key] = m
	return _deco_mats[key]


func _add_layer(s: int, c: float, w: float, anim: bool) -> void:
	var tw: Array = _towers[s]
	var k := tw.size()
	var x := float(_rows3[s]["x"])
	# 한 층 = 모래 덩어리 + (가끔) 창문 · 조개 장식. 손으로 다진 듯 살짝 비뚤게
	var root := Node3D.new()
	root.position = Vector3(x + c, _layer_y(k), CZ)
	root.rotation.y = rng.randf_range(-0.035, 0.035) if k > 0 else 0.0
	world3.add_child(root)
	var mi := _block_mesh(w, _sand_mat if k % 2 == 0 else _sand_top)
	root.add_child(mi)
	var front := -DEPTH * 0.5 - 0.012
	if k > 0 and k % 3 == 2 and w > 0.75:
		# 아치 창문 (어두운 홈)
		var dark := _deco_mat("win", Color(0.3, 0.22, 0.14))
		var wb := BoxMesh.new()
		wb.size = Vector3(0.15, 0.16, 0.03)
		add_mesh(wb, dark, Vector3(0, -0.03, front), Basis(), root)
		var arch := CylinderMesh.new()
		arch.top_radius = 0.075
		arch.bottom_radius = 0.075
		arch.height = 0.03
		add_mesh(arch, dark, Vector3(0, 0.05, front), Basis(Vector3.RIGHT, PI * 0.5), root)
	if k > 0 and rng.randf() < 0.4 and w > 0.45:
		# 조개껍데기 (흰색 · 분홍빛)
		var sh := SphereMesh.new()
		sh.radius = 0.055
		sh.height = 0.07
		var col := Color(0.96, 0.92, 0.86) if rng.randf() < 0.6 else Color(0.95, 0.72, 0.66)
		var sx := rng.randf_range(-w * 0.5 + 0.12, w * 0.5 - 0.12)
		var shell := add_mesh(sh, _deco_mat("shell%s" % col.to_html(), col, 0.55), Vector3(sx, rng.randf_range(-0.06, 0.06), front - 0.01), Basis(Vector3.RIGHT, -0.4), root)
		shell.scale = Vector3(1.0, 0.85, 0.45)
	if anim:
		root.scale.y = 1.25
		create_tween().tween_property(root, "scale:y", 1.0, 0.18).set_trans(Tween.TRANS_BACK)
	tw.append({"c": c, "w": w, "node": root})
	_update_cap(s)


## 꼭대기 층 앞 · 뒤 가장자리에 성벽 톱니
func _update_cap(s: int) -> void:
	if _caps.has(s) and is_instance_valid(_caps[s]):
		(_caps[s] as Node3D).queue_free()
	var tw: Array = _towers[s]
	if tw.size() < 2:
		return
	var top: Dictionary = tw.back()
	var w := float(top["w"])
	var cap := Node3D.new()
	(top["node"] as Node3D).add_child(cap)
	_caps[s] = cap
	var n := maxi(2, int(w / 0.3))
	var gap := w / float(n)
	var mb := BoxMesh.new()
	mb.size = Vector3(minf(0.15, gap * 0.6), 0.15, 0.17)
	for zs: float in [-1.0, 1.0]:
		for i in n:
			var mx := -w * 0.5 + gap * (i + 0.5)
			add_mesh(mb, _sand_top, Vector3(mx, LH * 0.5 + 0.075, zs * (DEPTH * 0.5 - 0.09)), Basis(), cap)


func _pose_slider(s: int) -> void:
	var sl: Dictionary = _slider[s]
	var tw: Array = _towers[s]
	var x := float(_rows3[s]["x"])
	var top_y := _layer_y(tw.size())
	var blk: MeshInstance3D = sl["node"]
	blk.visible = float(sl["wait"]) <= 0.0 and _phase in ["play", "wave", "idle"]
	blk.scale.x = maxf(float(sl["w"]), 0.02)
	blk.position = Vector3(x + float(sl["x"]), top_y + 1.15 + 0.04 * sin(_clock * 6.0), CZ)
	var g: MeshInstance3D = sl["guide"]
	g.visible = blk.visible
	g.scale = Vector3(maxf(float(sl["w"]), 0.02), 1.15, 1)
	g.position = Vector3(blk.position.x, top_y + 0.5, CZ)


# ── 진행 (방장) ──────────────────────────────────────────────
func _start_game() -> void:
	_clock = 0.0
	if not is_client():
		_run()


func _is_done() -> bool:
	return _phase == "done"


func _run() -> void:
	net_call("_set_phase", ["play"])
	for k in WAVES.size():
		while _clock < float(WAVES[k]) - 1.3:
			await get_tree().process_frame
			if not is_inside_tree():
				return
		net_call("_sc_warn", [k])
		while _clock < float(WAVES[k]):
			await get_tree().process_frame
			if not is_inside_tree():
				return
		net_call("_sc_wave", [k])
		await get_tree().create_timer(2.2, false).timeout
		if not is_inside_tree():
			return
	await get_tree().create_timer(0.6, false).timeout
	net_call("_sc_flags", [])
	await get_tree().create_timer(1.6, false).timeout
	net_call("_set_phase", ["done"])


func _set_phase(ph: String) -> void:
	_phase = ph


# ── 입력 ─────────────────────────────────────────────────────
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


func _press() -> void:
	var s := local_slot()
	if s < 0 or not _slider.has(s):
		return
	net_input("drop", [int(_drop_seq.get(s, 0)), float(_slider[s]["x"])])


func _net_input(slot: int, action: String, args: Array) -> void:
	if action != "drop" or args.size() < 2 or int(args[0]) != int(_drop_seq.get(slot, 0)):
		return
	_drop(slot, float(args[1]))


## 방장: 떨어뜨린 자리로 결과를 정해 모두에게
func _drop(s: int, x: float) -> void:
	if not (_phase in ["play", "wave"]) or not _slider.has(s) or float(_slider[s]["wait"]) > 0.0:
		return
	var tw: Array = _towers[s]
	var top: Dictionary = tw.back()
	var w := float(_slider[s]["w"])
	var tc := float(top["c"])
	var tw_ := float(top["w"])
	var lo := maxf(x - w * 0.5, tc - tw_ * 0.5)
	var hi := minf(x + w * 0.5, tc + tw_ * 0.5)
	var perfect := absf(x - tc) <= PERFECT_TOL
	var nc := (lo + hi) * 0.5
	var nw := hi - lo
	var result := "ok"
	if perfect:
		nc = tc
		nw = minf(tw_ + 0.08, BASE_W)
		result = "perfect"
	elif nw < 0.06:
		result = "miss"
	net_call("_sc_place", [s, x, w, nc, nw, result])


func _sc_place(s: int, x: float, w: float, nc: float, nw: float, result: String) -> void:
	_drop_seq[s] = int(_drop_seq.get(s, 0)) + 1
	var sl: Dictionary = _slider[s]
	var tw: Array = _towers[s]
	var lx := float(_rows3[s]["x"])
	var y := _layer_y(tw.size())
	sl["wait"] = 0.32
	var pawn: Node3D = _rows3[s]["pawn"]
	if result == "miss":
		_crumble(Vector3(lx + x, y + 0.9, CZ), w, true)
		sfx("remove")
	else:
		_add_layer(s, nc, nw, true)
		# 삐져나온 부분은 떨어져 부서짐
		var cut_l := (nc - nw * 0.5) - (x - w * 0.5)
		var cut_r := (x + w * 0.5) - (nc + nw * 0.5)
		if result != "perfect":
			if cut_l > 0.03:
				_crumble(Vector3(lx + x - w * 0.5 + cut_l * 0.5, y, CZ), cut_l, false)
			if cut_r > 0.03:
				_crumble(Vector3(lx + x + w * 0.5 - cut_r * 0.5, y, CZ), cut_r, false)
			sfx("dig_sand", 0.04)
		else:
			sfx("add", 0.04)
			float_at(Vector3(lx + nc, y + 0.9, CZ - 0.6), tr("PERFECT!"), Color(1.0, 0.9, 0.5), 34)
			_hop(pawn)
		sl["w"] = nw
	if not is_client():
		scores[s] = (_towers[s] as Array).size() - 1


## 떨어져 나간 모래 덩어리: 떨어지며 돌다가 바닥에서 부서짐
func _crumble(at: Vector3, w: float, whole: bool) -> void:
	var mi := _block_mesh(w, _sand_top)
	mi.position = at
	world3.add_child(mi)
	var side := signf(rng.randf() - 0.5)
	var t := create_tween().set_parallel(true)
	var fall_t := 0.25 + at.y * 0.06
	t.tween_property(mi, "position:y", 0.1, fall_t).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_property(mi, "position:z", at.z - 0.5, fall_t)
	t.tween_property(mi, "rotation:z", side * rng.randf_range(0.6, 1.4), fall_t)
	t.chain().tween_callback(func() -> void:
		debris(mi.position, Color(0.85, 0.72, 0.52), 10 if whole else 6)
		mi.queue_free())


func _hop(pawn: Node3D) -> void:
	var y0 := pawn.position.y
	var t := create_tween()
	t.tween_property(pawn, "position:y", y0 + 0.45, 0.12).set_ease(Tween.EASE_OUT)
	t.tween_property(pawn, "position:y", y0, 0.14).set_ease(Tween.EASE_IN)


# ── 파도 ─────────────────────────────────────────────────────
func _sc_warn(k: int) -> void:
	sfx("splash")
	_big_text(tr("FINAL WAVE!") if k == WAVES.size() - 1 else tr("WAVE!"), 0.7, Color(0.7, 0.92, 1.0))


func _sc_wave(k: int) -> void:
	_wave_i = k + 1
	_phase = "wave" if k < WAVES.size() - 1 else "done_wave"
	_wave_sheet()
	shake(0.35)
	await get_tree().create_timer(0.55, false).timeout
	for s in _towers.keys():
		_wave_hit(int(s))
	if _phase == "wave":
		_phase = "play"


## 물결이 바다에서 모래성 쪽으로 밀려왔다 빠짐
func _wave_sheet() -> void:
	if is_instance_valid(_wave_node):
		_wave_node.queue_free()
	var root := Node3D.new()
	world3.add_child(root)
	_wave_node = root
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.22, 0.52, 0.56, 0.42)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.roughness = 0.05
	wm.metallic_specular = 0.9
	var pm := PlaneMesh.new()
	pm.size = Vector2(26, 6)
	var sheet := MeshInstance3D.new()
	sheet.mesh = pm
	sheet.material_override = wm
	sheet.position = Vector3(0, 0.04, 3.0)
	root.add_child(sheet)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.95, 0.97, 0.96, 0.75)
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.roughness = 0.8
	var foam := MeshInstance3D.new()
	var fb := BoxMesh.new()
	fb.size = Vector3(26, 0.12, 0.35)
	foam.mesh = fb
	foam.material_override = fm
	foam.position = Vector3(0, 0.1, 0.0)
	root.add_child(foam)
	root.position = Vector3(0, 0, 8.5)
	var t := create_tween()
	t.tween_property(root, "position:z", CZ - 1.4, 0.75).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	t.tween_interval(0.25)
	t.tween_property(root, "position:z", 9.5, 1.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(wm, "albedo_color:a", 0.0, 1.4)
	t.parallel().tween_property(fm, "albedo_color:a", 0.0, 1.0)
	t.tween_callback(root.queue_free)
	sfx("splash")
	for s in _rows3:
		var sx := float(_rows3[s]["x"])
		splash(Vector3(sx, 0.25, CZ + 0.7), 60, 1.6)
		splash(Vector3(sx + 0.8, 0.15, CZ - 0.2), 30, 1.0)


## 파도: 가장 아래쪽 가는 층부터 위는 모두 무너짐
func _wave_hit(s: int) -> void:
	var tw: Array = _towers[s]
	var from := -1
	for k in range(1, tw.size()):
		if float(tw[k]["w"]) < BASE_W * WEAK:
			from = k
			break
	var pawn: Node3D = _rows3[s]["pawn"]
	if from < 0:
		return
	var lx := float(_rows3[s]["x"])
	for k in range(tw.size() - 1, from - 1, -1):
		var L: Dictionary = tw[k]
		var node: Node3D = L["node"]
		var dly := (tw.size() - 1 - k) * 0.03
		var t := create_tween().set_parallel(true)
		t.tween_interval(dly)
		t.chain().tween_property(node, "position:y", 0.1, 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		t.tween_property(node, "position:z", CZ - 0.8 - rng.randf() * 0.6, 0.45)
		t.tween_property(node, "rotation:z", rng.randf_range(-1.2, 1.2), 0.45)
		t.chain().tween_callback(func() -> void:
			debris(node.position, Color(0.8, 0.66, 0.46), 8)
			node.queue_free())
		tw.remove_at(k)
	var top: Dictionary = tw.back()
	_slider[s]["w"] = float(top["w"])
	_update_cap(s)
	sfx("thud", 0.05)
	float_at(Vector3(lx, _layer_y(tw.size()) + 0.8, CZ - 0.6), tr("CRUMBLED!"), Color(1.0, 0.6, 0.5), 32)
	var t2 := create_tween()
	t2.tween_property(pawn, "rotation:z", 0.35, 0.15)
	t2.tween_property(pawn, "rotation:z", 0.0, 0.4).set_trans(Tween.TRANS_ELASTIC)
	if not is_client():
		scores[s] = tw.size() - 1


## 끝: 모래성 꼭대기마다 말 색 깃발
func _sc_flags() -> void:
	for s in _towers.keys():
		var tw: Array = _towers[s]
		var top: Dictionary = tw.back()
		var lx := float(_rows3[s]["x"])
		var p := player_by_slot(int(s))
		var flag := Node3D.new()
		flag.position = Vector3(lx + float(top["c"]), _layer_y(tw.size() - 1) + LH * 0.5 + (0.15 if tw.size() > 1 else 0.0), CZ)
		world3.add_child(flag)
		var pole := CylinderMesh.new()
		pole.top_radius = 0.02
		pole.bottom_radius = 0.025
		pole.height = 0.9
		add_mesh(pole, std_mat(Color(0.5, 0.36, 0.22), 0.8), Vector3(0, 0.45, 0), Basis(), flag)
		box(Vector3(0.42, 0.26, 0.02), std_mat(Color(p["color"]), 0.7), Vector3(-0.22, 0.76, 0), Basis(), flag)
		flag.scale = Vector3.ONE * 0.05
		create_tween().tween_property(flag, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK)
	sfx("coins")


# ── 매 프레임 ────────────────────────────────────────────────
func _tick(delta: float) -> void:
	_clock += delta
	var tallest := 0
	for s in _slider:
		var sl: Dictionary = _slider[s]
		var n_layers := (_towers[s] as Array).size() - 1
		tallest = maxi(tallest, n_layers)
		if float(sl["wait"]) > 0.0:
			sl["wait"] = float(sl["wait"]) - delta
			if float(sl["wait"]) <= 0.0:
				# 새 틀은 가장자리에서 나옴
				sl["x"] = -SWING * float(sl["dir"])
		elif _phase in ["play", "wave"]:
			var sp := minf(1.6 + 0.085 * n_layers + 0.25 * heat, 4.6)
			var nx := float(sl["x"]) + float(sl["dir"]) * sp * delta
			if absf(nx) > SWING:
				nx = signf(nx) * SWING
				sl["dir"] = -float(sl["dir"])
			sl["x"] = nx
		_pose_slider(int(s))
	if not is_client() and _phase in ["play", "wave"]:
		_think(delta)
	# 카메라: 가장 높은 모래성이 보이게 천천히 올라감
	var want := 3.4 + maxf(0.0, tallest * LH - 2.2) * 0.85
	_cam_y = lerpf(_cam_y, want, 1.0 - exp(-delta * 1.6))
	_set_cam(_cam_y)
	# 바다 · 갈매기 등 무대 움직임은 원래 해변 그대로
	_update_fx(delta)


## CPU: 아래 층 가운데 (+ 실력만큼의 오차) 를 지날 때 떨어뜨림
func _think(delta: float) -> void:
	for p in players:
		if is_human(p):
			continue
		var s := int(p["slot"])
		var c: Dictionary = _cpu[s]
		var sl: Dictionary = _slider[s]
		if float(sl["wait"]) > 0.0:
			continue
		c["cool"] = float(c["cool"]) - delta
		if float(c["cool"]) > 0.0:
			continue
		var top: Dictionary = (_towers[s] as Array).back()
		if float(c.get("aim_for", -1)) != float((_towers[s] as Array).size()):
			var sk := skill(p)
			var sigma := lerpf(0.34, 0.07, clampf(sk / 1.3, 0.0, 1.0))
			c["err"] = rng.randfn(0.0, sigma)
			c["aim_for"] = float((_towers[s] as Array).size())
		var aim := float(top["c"]) + float(c["err"])
		var sp := minf(1.6 + 0.085 * ((_towers[s] as Array).size() - 1) + 0.25 * heat, 4.6)
		if absf(float(sl["x"]) - aim) <= sp * delta * 1.2:
			_drop(s, float(sl["x"]))
			c["cool"] = rng.randf_range(0.15, 0.55)


func _ranking() -> Array:
	var order := players.duplicate()
	order.shuffle()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa := int(a["slot"])
		var sb := int(b["slot"])
		if int(scores[sa]) != int(scores[sb]):
			return int(scores[sa]) > int(scores[sb])
		return _width_sum(sa) > _width_sum(sb))
	return order


func _width_sum(s: int) -> float:
	var t := 0.0
	for L in _towers.get(s, []):
		t += float(L["w"])
	return t


func _score_text(p: Dictionary) -> String:
	return "%d" % int(scores[int(p["slot"])])


## 온라인: 틀 위치만 계속 보냄 (쌓기 · 파도는 이벤트로)
func _net_state() -> Dictionary:
	var g := {}
	for s in _slider:
		g[s] = [snappedf(float(_slider[s]["x"]), 0.001), float(_slider[s]["dir"])]
	return {"g": g, "c": _clock}


func _net_apply(st: Dictionary) -> void:
	var g: Dictionary = st.get("g", {})
	for s in g:
		# 내 틀은 내 화면에서 움직인 그대로 (떨어뜨릴 때 그 자리를 방장에게 보냄). 남의 틀은 많이 어긋났을 때만 맞춤
		#   (소식이 올 때마다 자리를 바꾸면 틀이 덜덜 떨려서 맞춰 떨어뜨리기 어려웠음)
		if not _slider.has(s) or int(s) == net_me or float(_slider[s]["wait"]) > 0.0:
			continue
		var hx := float(g[s][0])
		var hd := float(g[s][1])
		var gap := hx - float(_slider[s]["x"])
		if hd == float(_slider[s]["dir"]):
			_slider[s]["x"] = float(_slider[s]["x"]) + gap * (1.0 if absf(gap) > 1.2 else 0.08)
		elif absf(gap) > 1.2:
			_slider[s]["x"] = hx
			_slider[s]["dir"] = hd
	_clock = net_clock(_clock, float(st.get("c", _clock)))
