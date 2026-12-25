extends RefCounted
## 맵을 열 때 가장 오래 걸리는 계산(땅 높이 · 풀 심을 자리 · 석상 깎기 · 먼바다 바닥)을
## 여러 CPU 코어가 나눠서 뒤에서 미리 해 둠. 그동안 불러오는 화면은 멈추지 않고 움직임.
##
##   BoardPrep.begin(map_id)      시작 (불러오는 화면에서)
##   BoardPrep.is_ready(map_id)   끝났는지
##   BoardPrep.take(map_id)       결과 (아직이면 끝날 때까지 기다림)

static var _jobs := {}

var w                          ## 계산 함수만 빌려 쓰는 BoardWorld (화면엔 안 들어감)
var thread: Thread
var done := false
var quality := 2

var hs := PackedFloat32Array()      ## 땅 높이 격자 (nx + 1) × (nz + 1)
var gw := PackedFloat32Array()      ## 풀밭 정도 격자
var nx := 0
var nz := 0
var ground: Array = []              ## 땅 메시 자료
var outer: Array = []               ## 판 바깥 바닥 메시 자료
var path_img: Image
var statue := {}                    ## true (파랑) · false (빨강) → [메시 자료, 눈 자리, 가슴 자리]
var grass := {}                     ## 구역 → MultiMesh 버퍼
var _rows: Array = []


static func begin(id: String) -> void:
	if _jobs.has(id):
		if int(_jobs[id].quality) == Settings.gfx_quality:
			return
		_jobs[id]._finish()            # 풀 촘촘함이 그래픽 품질에 따라 달라서 다시
	var j = new()
	j.quality = Settings.gfx_quality
	j.w = load("res://scripts/world3d/board_world.gd").new()
	j.w.map_id = id
	j.w.load_cfg()
	j.w._build_spaces()
	j.w._build_grids()
	j.w.natural_height(0.0, 0.0)
	j.w.outer_height(0.0, 0.0)         # 처음 부를 때 만들어지는 것(노이즈)을 미리
	j.thread = Thread.new()
	j.thread.start(j._run)
	_jobs[id] = j


static func is_ready(id: String) -> bool:
	return _jobs.has(id) and _jobs[id].done


static func take(id: String):
	begin(id)
	var j = _jobs[id]
	j._finish()
	return j


func _finish() -> void:
	if thread and thread.is_started():
		thread.wait_to_finish()
	thread = null
	if w and is_instance_valid(w):
		w.free()
	w = null


func _group(f: Callable, n: int) -> void:
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(f, n, -1, true, "board prep"))


func _run() -> void:
	const S := 0.5                    # BoardWorld.STEP
	var hw: float = w.half_w
	var hd: float = w.half_d
	nx = int(hw * 2.0 / S)
	nz = int(hd * 2.0 / S)
	var extra: Array = [_calc_path]
	if w.surface:
		var kinds := {}
		for sp in w.spaces:
			kinds[String(sp["kind"])] = true
		if kinds.has("statue_blue"):
			extra.append(_calc_statue.bind(true))
		if kinds.has("statue_red"):
			extra.append(_calc_statue.bind(false))
	# 땅 높이 (줄마다) + 따로 도는 계산들
	_rows = []
	_rows.resize(nz + 1)
	_group(func(i: int) -> void:
		if i < extra.size():
			(extra[i] as Callable).call()
		else:
			_ground_row(i - extra.size()), nz + 1 + extra.size())
	for j in nz + 1:
		hs.append_array(_rows[j][0])
		gw.append_array(_rows[j][1])
	# 땅 메시 + 바깥 바닥 + 풀
	_rows = []
	_rows.resize(nz + 1)
	_group(_ground_mesh_row, nz + 1)
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var C := PackedColorArray()
	var U := PackedVector2Array()
	for j in nz + 1:
		V.append_array(_rows[j][0])
		N.append_array(_rows[j][1])
		C.append_array(_rows[j][2])
		U.append_array(_rows[j][3])
	var I := PackedInt32Array()
	I.resize(nx * nz * 6)
	var k := 0
	for j in nz:
		var a := j * (nx + 1)
		for i in nx:
			I[k] = a; I[k + 1] = a + 1; I[k + 2] = a + nx + 2
			I[k + 3] = a; I[k + 4] = a + nx + 2; I[k + 5] = a + nx + 1
			k += 6
			a += 1
	ground = []
	ground.resize(Mesh.ARRAY_MAX)
	ground[Mesh.ARRAY_VERTEX] = V
	ground[Mesh.ARRAY_NORMAL] = N
	if w.surface:
		ground[Mesh.ARRAY_COLOR] = C
	ground[Mesh.ARRAY_TEX_UV] = U
	ground[Mesh.ARRAY_INDEX] = I
	_calc_outer()
	if w.surface and int(w.cfg.get("bushes", 0)) > 0:
		_calc_grass()
	_rows = []
	done = true


func _ground_row(j: int) -> void:
	var h := PackedFloat32Array()
	var g := PackedFloat32Array()
	h.resize(nx + 1)
	g.resize(nx + 1)
	var z: float = -w.half_d + j * 0.5
	for i in nx + 1:
		var x: float = -w.half_w + i * 0.5
		h[i] = w.ground_height(x, z)
		if w.surface:
			g[i] = w.grass_weight(x, z)
	_rows[j] = [h, g]


func _ground_mesh_row(j: int) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	v.resize(nx + 1)
	n.resize(nx + 1)
	c.resize(nx + 1)
	u.resize(nx + 1)
	var row := j * (nx + 1)
	var up := mini(j + 1, nz) * (nx + 1)
	var dn := maxi(j - 1, 0) * (nx + 1)
	var z: float = -w.half_d + j * 0.5
	for i in nx + 1:
		var x: float = -w.half_w + i * 0.5
		v[i] = Vector3(x, hs[row + i], z)
		n[i] = Vector3(hs[row + maxi(i - 1, 0)] - hs[row + mini(i + 1, nx)], 1.0, hs[dn + i] - hs[up + i]).normalized()
		c[i] = Color(gw[row + i], 0, 0)
		u[i] = Vector2(x, z) * 0.25
	_rows[j] = [v, n, c, u]


## 격자에서 읽기 (실제로 그려지는 땅과 딱 맞음)
func _sample(a: PackedFloat32Array, x: float, z: float) -> float:
	var fx := clampf((x + float(w.half_w)) * 2.0, 0.0, nx - 0.001)
	var fz := clampf((z + float(w.half_d)) * 2.0, 0.0, nz - 0.001)
	var i := int(fx)
	var j := int(fz)
	fx -= i
	fz -= j
	var k := j * (nx + 1) + i
	return lerpf(lerpf(a[k], a[k + 1], fx), lerpf(a[k + nx + 1], a[k + nx + 2], fx), fz)


func _calc_path() -> void:
	path_img = w.path_image()


func _calc_statue(blue: bool) -> void:
	var r: Array = w._sculpt_statue(w.STATUE_H, 3.7 if blue else 7.9)
	statue[blue] = r


## 판 바깥 바닥: 2.5m 격자. 판 안쪽은 비워 둠
func _calc_outer() -> void:
	const ST := 2.5
	var surf: bool = w.surface
	var ext: float = 70.0 if surf else w.OUTER_EXT
	var hw: float = w.half_w
	var hd: float = w.half_d
	var iw := hw if surf else hw + 1.4
	var idd := hd if surf else hd + 1.4
	var ox := int((hw + ext) * 2.0 / ST)
	var oz := int((hd + ext) * 2.0 / ST)
	var eps := 0.01 if surf else 0.0
	var hrows: Array = []
	hrows.resize(oz + 1)
	_group(func(j: int) -> void:
		var r := PackedFloat32Array()
		r.resize(ox + 1)
		var z := -hd - ext + j * ST
		for i in ox + 1:
			var x := -hw - ext + i * ST
			if x > -iw + ST and x < iw - ST and z > -idd + ST and z < idd - ST:
				continue
			if surf:
				var out := maxf(absf(x) - hw, absf(z) - hd)
				r[i] = minf(w._island_height(x, z), w.WATER_Y - 0.35 - 3.0 * smoothstep(0.0, 30.0, out) - out * 0.12)
			else:
				r[i] = w.outer_height(x, z)
		hrows[j] = r, oz + 1)
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var C := PackedColorArray()
	var U := PackedVector2Array()
	for j in oz:
		var r0: PackedFloat32Array = hrows[j]
		var r1: PackedFloat32Array = hrows[j + 1]
		for i in ox:
			var x0 := -hw - ext + i * ST
			var z0 := -hd - ext + j * ST
			if x0 > -iw - ST + eps and x0 < iw - eps and z0 > -idd - ST + eps and z0 < idd - eps:
				continue
			var a := Vector3(x0, r0[i], z0)
			var b := Vector3(x0 + ST, r0[i + 1], z0)
			var c := Vector3(x0 + ST, r1[i + 1], z0 + ST)
			var d := Vector3(x0, r1[i], z0 + ST)
			var n1 := (c - a).cross(b - a).normalized()
			V.append_array([a, b, c, a, c, d])
			N.append_array([n1, n1, n1, n1, n1, n1])
			for v: Vector3 in [a, b, c, a, c, d]:
				U.append(Vector2(v.x, v.z) * 0.25)
	C.resize(V.size())
	C.fill(Color(0, 0, 0))
	outer = []
	outer.resize(Mesh.ARRAY_MAX)
	outer[Mesh.ARRAY_VERTEX] = V
	outer[Mesh.ARRAY_NORMAL] = N
	if surf:
		outer[Mesh.ARRAY_COLOR] = C
	outer[Mesh.ARRAY_TEX_UV] = U


## 풀 심을 자리: 12m 구역마다 한 덩어리 (화면 밖 · 먼 구역은 안 그림). 그래픽 품질에 따라 촘촘함이 다름
func _calc_grass() -> void:
	const CELL := 12.0
	var gap: float = [0.95, 0.55, 0.37][quality]
	var hw: float = w.half_w
	var hd: float = w.half_d
	var cols := int(hw * 2.0 / gap)
	var rows := int(hd * 2.0 / gap)
	var parts: Array = []
	parts.resize(cols)
	var pw := path_img.get_width()
	var ph := path_img.get_height()
	_group(func(ci: int) -> void:
		var rr := RandomNumberGenerator.new()      # 게임 진행 난수와 따로
		rr.seed = 7700 + ci
		var cells := {}
		for ri in rows:
			var px := -hw + (ci + rr.randf()) * gap
			var pz := -hd + (ri + rr.randf()) * gap
			var big := rr.randf()
			var yaw := rr.randf() * TAU
			var sc := rr.randf_range(0.7, 1.25)
			if _sample(gw, px, pz) < 0.62:
				continue
			var h := _sample(hs, px, pz)
			if absf(_sample(hs, px + 0.3, pz) - h) + absf(_sample(hs, px, pz + 0.3) - h) > 0.22:
				continue      # 절벽 · 비탈
			var pc := path_img.get_pixel(clampi(int((px + hw) / (hw * 2.0) * pw), 0, pw - 1), clampi(int((pz + hd) / (hd * 2.0) * ph), 0, ph - 1))
			if maxf(pc.r, pc.g) > 0.22:
				continue
			if w._in_chasm(px, pz) or w.over_river(px, pz):
				continue
			var key := Vector3i(floori(px / CELL), floori(pz / CELL), 0 if big < 0.6 else 1)
			if not cells.has(key):
				cells[key] = []
			(cells[key] as Array).append([px, h - 0.03, pz, yaw, sc])
		parts[ci] = cells, cols)
	var all := {}
	for cells: Dictionary in parts:
		for key in cells:
			if not all.has(key):
				all[key] = []
			(all[key] as Array).append_array(cells[key])
	for key: Vector3i in all:
		var list: Array = all[key]
		var mid := Vector3((key.x + 0.5) * CELL, list[0][1], (key.y + 0.5) * CELL)
		var buf := PackedFloat32Array()
		buf.resize(list.size() * 12)
		var k := 0
		for t: Array in list:
			var cs := cos(t[3]) * float(t[4])
			var sn := sin(t[3]) * float(t[4])
			buf[k] = cs; buf[k + 1] = 0.0; buf[k + 2] = sn; buf[k + 3] = float(t[0]) - mid.x
			buf[k + 4] = 0.0; buf[k + 5] = t[4]; buf[k + 6] = 0.0; buf[k + 7] = float(t[1]) - mid.y
			buf[k + 8] = -sn; buf[k + 9] = 0.0; buf[k + 10] = cs; buf[k + 11] = float(t[2]) - mid.z
			k += 12
		grass[key] = [mid, buf]
