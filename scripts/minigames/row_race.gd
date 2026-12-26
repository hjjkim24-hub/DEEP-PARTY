extends "res://scripts/minigames/minigame_3d.gd"
## 2:2 노 젓기 경주 (스페이스 / 혼자 탄 배는 A · D): 팀마다 작은 나룻배 한 척. 한 사람은 왼쪽 노, 한 사람은 오른쪽 노.
## 둘이 박자를 맞춰 동시에 저으면 쭉 나아가고, 한쪽만 저으면 배가 빙글 돌아요. 부표 줄에 부딪히면 느려져요.
## 먼저 결승선을 지나는 팀이 승리 (같은 팀은 같은 순위). 2:2 가 아니면 1·2P 대 3·4P, 혼자인 팀은 A · D 로 양쪽 노를 번갈아.

const LENGTH := 64.0          ## 출발선 → 결승선
const LANE_X := 3.4           ## 두 물길의 가운데 x
const LANE_HALF := 2.1        ## 물길 반폭 (부표 줄까지)
const STROKE_CD := 0.34       ## 한 번 저은 뒤 다음까지
const SYNC_WIN := 0.16        ## 이 안에 둘 다 저으면 박자 보너스
const FREEBOARD := 0.44        ## 배를 물 위로 띄우는 높이 (선체가 물에 잠겨 안 보이지 않게)

var _teams: Array = []        ## [{slots: [s, s?], boat, oars: [L, R], x, z, yaw, v, w, done, time, last: [tL, tR], pawns}]
var _seat := {}               ## slot → [팀 번호, 노 (0 왼쪽 · 1 오른쪽 · -1 양쪽)]
var _elapsed := 0.0
var _finished := 0
var _cpu := {}                ## slot → {t}
var _cam_z := 0.0


func _init() -> void:
	auto_bake = true
	title = "ROW RACE"
	how_to = "Two to a boat! One of you rows the left oar, the other the right. Row together in rhythm to shoot forward - if only one side rows, the boat turns. Bumping the buoy ropes slows you down. First boat over the finish line wins! (Rowing alone? A and D work both oars.)"
	goal = "Row in sync and cross the line first!"
	controls = "ROWS"
	control_rows = [[[["SPACE"]], "Row your oar"], [[["A", "D"]], "Rowing alone: left · right oar"]]
	duration = 70.0
	show_timer = true


# ── 무대: 잔잔한 만, 부표 줄 두 물길 ─────────────────────────
func _build_stage() -> void:
	env_sea_day()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	ocean(0.0, 260.0, 0.0)
	cam.fov = 52.0
	cam.position = Vector3(0, 7.5, 12.0)
	cam.look_at(Vector3(0, 0, -6.0))
	var red := std_mat(Color(0.9, 0.2, 0.15), 0.4)
	var white := std_mat(Color(0.95, 0.95, 0.92), 0.4)
	var rope := std_mat(Color(0.85, 0.8, 0.6), 0.9)
	# 부표 줄: 가운데 하나 + 바깥 둘
	for lx: float in [-LANE_X - LANE_HALF, 0.0, LANE_X + LANE_HALF]:
		var z := 4.0
		var k := 0
		while z > -LENGTH - 10.0:
			var b := SphereMesh.new()
			b.radius = 0.2
			b.height = 0.4
			add_mesh(b, red if k % 2 == 0 else white, Vector3(lx, 0.05, z))
			z -= 2.5
			k += 1
		var rm := CylinderMesh.new()
		rm.top_radius = 0.02
		rm.bottom_radius = 0.02
		rm.height = LENGTH + 14.0
		add_mesh(rm, rope, Vector3(lx, 0.08, 4.0 - (LENGTH + 14.0) * 0.5), Basis(Vector3.RIGHT, PI / 2))
	# 출발선 · 결승선 (양쪽 장대 + 바둑판 깃발)
	for zz: float in [0.0, -LENGTH]:
		for sx: float in [-LANE_X - LANE_HALF - 0.6, LANE_X + LANE_HALF + 0.6]:
			var pole := CylinderMesh.new()
			pole.top_radius = 0.07
			pole.bottom_radius = 0.09
			pole.height = 4.0
			add_mesh(pole, wood_mat(Color(0.4, 0.27, 0.15), Vector3(0, 1, 0), 0.1), Vector3(sx, 1.6, zz))
		if zz >= 0.0:
			_start_bunting()
			continue
		var banner := QuadMesh.new()
		banner.size = Vector2((LANE_X + LANE_HALF + 0.6) * 2.0, 0.7)
		var bm := StandardMaterial3D.new()
		bm.albedo_texture = _checker()
		bm.cull_mode = BaseMaterial3D.CULL_DISABLED
		add_mesh(banner, bm, Vector3(0, 3.3, zz))
	island(Vector3(-24, -0.4, -LENGTH - 26), 10.0, 6.0, 7)
	island(Vector3(28, -0.4, -LENGTH - 10), 7.0, 4.0, 2)
	island(Vector3(-30, -0.4, -20), 6.0, 3.0, 12)
	gulls(6, Vector3(0, 0, -LENGTH * 0.5), 20.0, 8.0, 7)
	sky_clouds(12, 110.0, 30.0, Vector3(0, 0, -30), Vector2(-PI * 0.95, -PI * 0.05))
	sea_debris(8, 12.0, 30.0, 0.0, 4, Vector3(0, 0, -30))


## 출발선: 두 장대 사이로 늘어진 줄 + 세모 깃발들. 출발하면 위로 걷혀서 뒤따르는 카메라를 가리지 않음
var _bunting: Node3D


func _start_bunting() -> void:
	_bunting = Node3D.new()
	world3.add_child(_bunting)
	var half := LANE_X + LANE_HALF + 0.6
	var cols := [Color(0.62, 0.16, 0.14), Color(0.86, 0.8, 0.66), Color(0.14, 0.34, 0.42), Color(0.78, 0.6, 0.28)]
	var n := 22
	var prev := Vector3(-half, 3.45, 0)
	for k in n:
		var f := float(k + 1) / n
		var q := Vector3(lerpf(-half, half, f), 3.45 - sin(f * PI) * 0.4, 0)
		var seg := CylinderMesh.new()
		seg.top_radius = 0.015
		seg.bottom_radius = 0.015
		seg.height = prev.distance_to(q)
		var y := (q - prev).normalized()
		add_mesh(seg, std_mat(Color(0.7, 0.6, 0.42), 0.9), (prev + q) * 0.5, Basis(y.cross(Vector3.BACK), y, Vector3.BACK), _bunting)
		var fl := PrismMesh.new()
		fl.size = Vector3(0.3, 0.42, 0.012)
		add_mesh(fl, std_mat(cols[k % 4], 0.85), (prev + q) * 0.5 - Vector3(0, 0.22, 0), Basis(Vector3.BACK, PI), _bunting)
		prev = q


func _checker() -> ImageTexture:
	var img := Image.create(256, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 256:
			var on := ((x / 16) + (y / 16)) % 2 == 0
			img.set_pixel(x, y, Color(0.08, 0.08, 0.08) if on else Color(0.96, 0.96, 0.96))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# ── 팀 · 배 ──────────────────────────────────────────────────
func _setup_game() -> void:
	# 팀 나누기: 보드의 팀(2:2)이 있으면 그대로, 없으면 앞 절반 대 뒤 절반
	var groups := {}
	var has_team := false
	for p in players:
		if String(p.get("team", "")) != "":
			has_team = true
	var sorted := players.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["slot"]) < int(b["slot"]))
	for i in sorted.size():
		var p: Dictionary = sorted[i]
		var key := String(p["team"]) if has_team else ("A" if i < int(ceil(sorted.size() / 2.0)) else "B")
		if not groups.has(key):
			groups[key] = []
		groups[key].append(p)
	var keys := groups.keys()
	keys.sort()
	for ti in keys.size():
		var members: Array = groups[keys[ti]]
		var lx := -LANE_X if ti == 0 else LANE_X
		var team := {"slots": [], "x": lx, "z": 2.0, "yaw": 0.0, "v": 0.0, "w": 0.0, "done": false, "time": 0.0,
			"last": [-9.0, -9.0], "ready": [0.0, 0.0], "pawns": [], "boat": null, "oars": []}
		for mi in members.size():
			var s := int(members[mi]["slot"])
			team["slots"].append(s)
			_seat[s] = [ti, -1 if members.size() == 1 else mi]
			scores[s] = 0
		_teams.append(team)
		_make_boat(team, members)


func _make_boat(team: Dictionary, members: Array) -> void:
	var root := Node3D.new()
	world3.add_child(root)
	root.position = Vector3(float(team["x"]), FREEBOARD, float(team["z"]))
	var col: Color = Color(members[0]["color"])
	# 속이 파인 나룻배 + 팀 색 뱃전 + 앉는 널 셋 + 바닥 널
	add_mesh(RowboatMesh.shell(), wood_mat(Color(0.46, 0.3, 0.17), Vector3(0, 0, 1), 0.1), Vector3.ZERO, Basis(), root)
	add_mesh(RowboatMesh.rail(), std_mat(col.darkened(0.15), 0.55), Vector3.ZERO, Basis(), root)
	var plank := wood_mat(Color(0.56, 0.39, 0.23), Vector3(1, 0, 0), 0.0)
	for z: float in [-0.75, 0.15, 1.05]:
		box(Vector3(RowboatMesh._w((z - RowboatMesh.BOW) / 3.7) * 2.0 - 0.14, 0.05, 0.26), plank, Vector3(0, 0.3, z), Basis(), root)
	for k in 3:
		box(Vector3(0.24, 0.03, 2.5), wood_mat(Color(0.4, 0.27, 0.16), Vector3(0, 0, 1), 0.1), Vector3(-0.27 + k * 0.27, 0.05, 0.15), Basis(), root)
	# 노 두 자루 (노걸이에서 돎)
	var oars := []
	for sd: float in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(sd * 0.7, 0.5, 0.1)
		root.add_child(pivot)
		var shaft := CylinderMesh.new()
		shaft.top_radius = 0.03
		shaft.bottom_radius = 0.03
		shaft.height = 2.2
		add_mesh(shaft, wood_mat(Color(0.55, 0.4, 0.24), Vector3(0, 1, 0), 0.0), Vector3(sd * 0.75, -0.15, 0), Basis(Vector3.FORWARD, sd * 1.25), pivot)
		box(Vector3(0.05, 0.42, 0.16), wood_mat(Color(0.55, 0.4, 0.24), Vector3(0, 1, 0), 0.0), Vector3(sd * 1.6, -0.62, 0), Basis(Vector3.FORWARD, sd * 1.25), pivot)
		oars.append(pivot)
	team["oars"] = oars
	team["boat"] = root
	# 앉은 말 (둘이면 앞뒤, 혼자면 가운데)
	for mi in members.size():
		var pawn := make_pawn(members[mi])
		pawn.reparent(root, false)
		pawn.position = Vector3(0, 0.1, 0.6 - mi * 0.9 if members.size() > 1 else 0.15)
		pawn.scale = Vector3.ONE * PAWN_SCALE * 0.8
		team["pawns"].append(pawn)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _start_game() -> void:
	_elapsed = 0.0
	if _bunting:
		var t := create_tween()
		t.tween_property(_bunting, "position:y", 5.0, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		t.tween_callback(func() -> void: _bunting.visible = false)


func _is_done() -> bool:
	if time_left <= 0.0:
		return true
	for t: Dictionary in _teams:
		if t["done"]:
			return true   # 두 팀 경주: 먼저 도착하면 바로 끝 (남은 팀을 기다리지 않음)
	return false


# ── 젓기 ─────────────────────────────────────────────────────
func _input(e: InputEvent) -> void:
	if not playing or demo:
		return
	var k := e as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	var me := local_slot()
	if me < 0 or not _seat.has(me):
		return
	var side := int(_seat[me][1])
	match k.physical_keycode:
		KEY_SPACE:
			if side >= 0:
				net_input("row", [side])
		KEY_A, KEY_LEFT:
			net_input("row", [0 if side < 0 else side])
		KEY_D, KEY_RIGHT:
			net_input("row", [1 if side < 0 else side])


func _net_input(slot: int, action: String, args: Array) -> void:
	if action != "row" or args.is_empty() or not _seat.has(slot):
		return
	var seat: Array = _seat[slot]
	var side := int(args[0])
	if int(seat[1]) >= 0:
		side = int(seat[1])
	_stroke(int(seat[0]), clampi(side, 0, 1))


## 방장: 한쪽 노를 한 번 저음 (쉬는 시간 안이면 무시)
func _stroke(ti: int, side: int) -> void:
	if not playing:
		return
	var t: Dictionary = _teams[ti]
	if t["done"] or _elapsed < float(t["ready"][side]):
		return
	t["ready"][side] = _elapsed + STROKE_CD
	var other := 1 - side
	var synced := _elapsed - float(t["last"][other]) <= SYNC_WIN
	t["last"][side] = _elapsed
	# 앞으로 밀기 + 한쪽만 저으면 반대쪽으로 돎 (박자가 맞으면 돌던 힘을 상쇄하고 더 빠르게)
	t["v"] = float(t["v"]) + (1.25 if synced else 0.85)
	var turn := 0.34 * (1.0 if side == 0 else -1.0)
	t["w"] = float(t["w"]) + (-turn * 0.95 if synced else turn)
	net_call("_rr_oar", [ti, side, synced])


func _rr_oar(ti: int, side: int, synced: bool) -> void:
	var t: Dictionary = _teams[ti]
	var pivot: Node3D = t["oars"][side]
	var sd := -1.0 if side == 0 else 1.0
	var tw := create_tween()
	tw.tween_property(pivot, "rotation:y", -0.7 * sd, 0.12).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(pivot, "rotation:z", 0.15 * sd, 0.12)
	tw.tween_property(pivot, "rotation:y", 0.45 * sd, 0.2).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(pivot, "rotation:z", -0.1 * sd, 0.2)
	tw.tween_property(pivot, "rotation:y", 0.0, 0.1)
	tw.parallel().tween_property(pivot, "rotation:z", 0.0, 0.1)
	var boat: Node3D = t["boat"]
	var blade := boat.to_global(Vector3(sd * 2.0, 0, 0.3))
	splash(Vector3(blade.x, 0.05, blade.z), 8 if not synced else 14, 0.35 if not synced else 0.5)
	sfx("splash", 90)
	if synced:
		var p := player_by_slot(int(t["slots"][0]))
		float_at(boat.position + Vector3(0, 1.8, 0), tr("IN SYNC!"), Color(p["color"]).lightened(0.4), 30)


# ── 배 움직임 (방장) ─────────────────────────────────────────
func _tick(delta: float) -> void:
	_elapsed += delta
	if not is_client():
		_cpu_rows(delta)
		for ti in _teams.size():
			var t: Dictionary = _teams[ti]
			if t["done"]:
				continue
			var v := float(t["v"]) * exp(-delta * 0.9)
			var w := float(t["w"]) * exp(-delta * 2.4)
			var yaw := float(t["yaw"]) + w * delta
			var x := float(t["x"]) + sin(yaw) * -v * delta
			var z := float(t["z"]) - cos(yaw) * v * delta
			# 부표 줄에 닿으면 느려지고 물길 안쪽으로 밀림
			var lane := -LANE_X if ti == 0 else LANE_X
			if absf(x - lane) > LANE_HALF - 0.75:
				x = lane + signf(x - lane) * (LANE_HALF - 0.75)
				v *= 0.55
				yaw *= 0.6
				if absf(float(t["x"]) - lane) <= LANE_HALF - 0.76:
					net_call("_rr_bump", [ti])
			yaw = clampf(yaw, -1.2, 1.2)
			t["v"] = v
			t["w"] = w
			t["yaw"] = yaw
			t["x"] = x
			t["z"] = z
			if z <= -LENGTH:
				net_call("_rr_finish", [ti, _elapsed])
	for t: Dictionary in _teams:
		if t.has("smooth"):      # 손님: 방장이 보낸 자리를 매끈하게
			var sv: Array = (t["smooth"] as NetSmooth).at()
			t["x"] = (sv[0] as Vector3).x
			t["z"] = (sv[0] as Vector3).z
			t["yaw"] = float(sv[1])
		var boat: Node3D = t["boat"]
		var tt := Time.get_ticks_msec() / 1000.0
		boat.position = boat.position.lerp(Vector3(float(t["x"]), FREEBOARD + sin(tt * 1.6 + float(t["x"])) * 0.05, float(t["z"])), 1.0 - exp(-delta * 18.0))
		boat.rotation.y = lerp_angle(boat.rotation.y, float(t["yaw"]), 1.0 - exp(-delta * 18.0))
		boat.rotation.z = sin(tt * 1.3 + float(t["x"])) * 0.03
		# 뱃머리 물보라
		if float(t["v"]) > 2.5 and randf() < delta * 6.0:
			var bow := boat.to_global(Vector3(0, 0, -1.9))
			splash(Vector3(bow.x, 0.05, bow.z), 5, 0.3)
	# 카메라: 두 배를 뒤에서 따라감
	var zm := 0.0
	for t: Dictionary in _teams:
		zm += float(t["z"])
	zm /= maxf(1.0, _teams.size())
	_cam_z = lerpf(_cam_z, zm, 1.0 - exp(-delta * 3.0))
	var cp := Vector3(0, 6.2, _cam_z + 9.5)
	cam_base = Transform3D(Basis.looking_at(Vector3(0, 0, _cam_z - 5.0) - cp, Vector3.UP), cp)


func _rr_bump(ti: int) -> void:
	var t: Dictionary = _teams[ti]
	sfx("thud", 120)
	if is_local(player_by_slot(int(t["slots"][0]))) or (t["slots"].size() > 1 and is_local(player_by_slot(int(t["slots"][1])))):
		shake(0.25)


func _rr_finish(ti: int, at: float) -> void:
	var t: Dictionary = _teams[ti]
	if t["done"]:
		return
	t["done"] = true
	t["time"] = at
	_finished += 1
	sfx("trophy")
	var boat: Node3D = t["boat"]
	float_at(boat.position + Vector3(0, 2.2, 0), tr("FINISH!"), Color(1.0, 0.85, 0.35), 54)
	for s in t["slots"]:
		scores[int(s)] = 1


# ── CPU (방장) ───────────────────────────────────────────────
## 박자 맞추기: 팀원이 방금 저었으면 바로 따라 젓고, 혼자면 일정한 박자. 배가 기울면 그쪽을 더 저어 바로잡음
func _cpu_rows(delta: float) -> void:
	for p in players:
		if is_human(p):
			continue
		var s := int(p["slot"])
		if not _seat.has(s):
			continue
		var ti := int(_seat[s][0])
		var side := int(_seat[s][1])
		var t: Dictionary = _teams[ti]
		if t["done"]:
			continue
		if not _cpu.has(s):
			_cpu[s] = {"t": rng.randf_range(0.2, 0.5)}
		var c: Dictionary = _cpu[s]
		c["t"] = float(c["t"]) - delta
		var sk := skill(p)
		var period := lerpf(0.52, 0.38, sk / 2.0)
		if side < 0:
			# 혼자: 기운 쪽 반대 노를 더 자주 · 아니면 번갈아
			if float(c["t"]) <= 0.0:
				var yaw := float(t["yaw"])
				var sd := 0 if yaw < -0.05 else (1 if yaw > 0.05 else int(_elapsed / period) % 2)
				_stroke(ti, sd)
				c["t"] = period * 0.55 * rng.randf_range(0.85, 1.2)
			continue
		var other := 1 - side
		var mate_just := _elapsed - float(t["last"][other]) < 0.08 + (2.0 - sk) * 0.04
		var yaw2 := float(t["yaw"])
		# 배가 내 쪽으로 돌았으면 (내가 덜 저었으면) 조금 더 자주
		var need := (side == 0 and yaw2 < -0.1) or (side == 1 and yaw2 > 0.1)
		if mate_just or need or float(c["t"]) <= 0.0:
			if _elapsed >= float(t["ready"][side]):
				_stroke(ti, side)
				c["t"] = period * rng.randf_range(0.9, 1.25)


func _ranking() -> Array:
	var order := players.duplicate()
	order.shuffle()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _tie_key(a) > _tie_key(b))
	return order


## 같은 배 = 같은 순위 (도착했으면 빠른 순, 아니면 많이 간 순)
func _tie_key(p: Dictionary) -> float:
	var s := int(p["slot"])
	if not _seat.has(s):
		return -1.0
	var t: Dictionary = _teams[int(_seat[s][0])]
	if t["done"]:
		return 10000.0 - float(t["time"])
	return -float(t["z"])


func _score_text(p: Dictionary) -> String:
	var s := int(p["slot"])
	if not _seat.has(s):
		return ""
	var t: Dictionary = _teams[int(_seat[s][0])]
	return "%dm" % clampi(roundi(-float(t["z"])), 0, int(LENGTH))


## 온라인: 배마다 자리 · 방향 · 속도
func _net_state() -> Dictionary:
	var b := []
	for t: Dictionary in _teams:
		b.append([snappedf(float(t["x"]), 0.01), snappedf(float(t["z"]), 0.01), snappedf(float(t["yaw"]), 0.001), snappedf(float(t["v"]), 0.01), t["done"]])
	return {"b": b, "el": _elapsed}


func _net_apply(st: Dictionary) -> void:
	var b: Array = st.get("b", [])
	for i in mini(b.size(), _teams.size()):
		var t: Dictionary = _teams[i]
		if not t.has("smooth"):
			t["smooth"] = NetSmooth.new()
		(t["smooth"] as NetSmooth).push(_st_ts, [Vector3(float(b[i][0]), 0, float(b[i][1])), float(b[i][2])])
		t["v"] = float(b[i][3])
		t["done"] = bool(b[i][4])
	_elapsed = net_clock(_elapsed, float(st.get("el", _elapsed)))
