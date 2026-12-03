class_name ItemModels
## 상점 아이템 3D 모델 (실물처럼: 유리 · 나무 · 쇠 · 상아 · 양피지 · 조개 · 밧줄 재질)
## 판 위 연출(사용할 때 말 머리 위에 떠오름, 그물 던지기)과 아이콘 그림(tools/render_item_icons.gd) 둘 다 이걸 씀.
## 크기: 대략 높이 1 m 안팎, 원점 = 바닥 가운데

const ORDER := ["potion", "shield", "dice", "scroll", "conch", "oxygen", "net",
	"bear_trap", "golden_dice", "diving_bell", "kraken_horn", "mermaid_tear", "pirate_hook"]   ## 뒤 다섯 = 경매 특수 아이템


static func make(id: String) -> Node3D:
	match id:
		"potion":
			return _potion()
		"shield":
			return _shield()
		"dice":
			return _dice()
		"scroll":
			return _scroll()
		"conch":
			return _conch()
		"oxygen":
			return _oxygen()
		"net":
			return _net_bundle()
		"bear_trap":
			return CardModels.bear_trap()
		"golden_dice":
			return _golden_dice()
		"diving_bell":
			return _diving_bell()
		"kraken_horn":
			return _kraken_horn()
		"mermaid_tear":
			return _mermaid_tear()
		"pirate_hook":
			return _pirate_hook()
		"coin":
			return _coin_stack(false)
		"coin_bad":
			return _coin_stack(true)
	return Node3D.new()


## 금화 한 닢 (반지름 r, 원점 = 동전 가운데, 납작한 면이 위아래).
## 앞뒤 = 양각 텍스처(닻 · 밧줄 · 둘레 글자 · 구슬 테, 노멀맵 + 거칠기 맵), 옆면 = 톱니(리딩).
## 메시 · 재질은 한 번만 만들어 공유 (판 위에 동전이 수십 개 떠도 가벼움). bad = 검게 그을리고 녹슨 저주받은 동전
static var _coin_cache := {}

static func coin(r: float = 0.3, bad: bool = false) -> Node3D:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = _coin_mesh()
	mi.set_surface_override_material(0, _coin_mat("face", bad))
	mi.set_surface_override_material(1, _coin_mat("rim", bad))
	mi.scale = Vector3.ONE * r
	root.add_child(mi)
	return root


static func _coin_mat(part: String, bad: bool) -> StandardMaterial3D:
	var key := part + ("_bad" if bad else "_gold")
	if _coin_cache.has(key):
		return _coin_cache[key]
	var m := StandardMaterial3D.new()
	var nm := "bad" if bad else "gold"
	if part == "face":
		m.albedo_texture = load("res://textures/models/coin_%s_albedo.png" % nm)
		m.roughness_texture = load("res://textures/models/coin_%s_rough.png" % nm)
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.roughness = 1.0
		m.normal_enabled = true
		m.normal_texture = load("res://textures/models/coin_normal.png")
		m.normal_scale = 1.0
	else:
		m.albedo_color = Color(0.93, 0.7, 0.3) if not bad else Color(0.2, 0.19, 0.17)
		m.roughness = 0.3 if not bad else 0.65
	# 물속 푸른 빛만 비치면 금이 초록빛으로 보여서, 금속감은 조금 낮추고 금빛을 살짝 스스로 냄
	m.metallic = 0.8 if not bad else 0.55
	m.metallic_specular = 0.7
	if not bad:
		m.emission_enabled = true
		m.emission = Color(0.55, 0.36, 0.08)
		m.emission_energy_multiplier = 0.6
		if part == "face":
			m.emission_texture = m.albedo_texture
	_coin_cache[key] = m
	return m


## 반지름 1 · 두께 0.15 동전 메시: 면 0 = 앞뒤 원판(UV 가 텍스처 원에 딱 맞음), 면 1 = 톱니 옆면 + 모서리 깎임
static func _coin_mesh() -> ArrayMesh:
	if _coin_cache.has("mesh"):
		return _coin_cache["mesh"]
	var am := ArrayMesh.new()
	var th := 0.075
	var bev := 0.965   # 면 가장자리가 살짝 안으로 깎여 들어감
	var seg := 64
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sgn in [1.0, -1.0]:
		var n := Vector3(0, sgn, 0)
		for k in seg:
			var a0 := TAU * k / seg
			var a1 := TAU * (k + 1) / seg
			var tri := [Vector3.ZERO, Vector3(cos(a0) * bev, 0, sin(a0) * bev), Vector3(cos(a1) * bev, 0, sin(a1) * bev)]
			if sgn > 0:
				tri = [tri[0], tri[2], tri[1]]
			for q in tri:
				var v: Vector3 = q
				st.set_normal(n)
				st.set_tangent(Plane(Vector3(1, 0, 0), 1.0 if sgn > 0 else -1.0))
				# 뒷면은 좌우를 뒤집어 글자가 바로 읽힘
				st.set_uv(Vector2(0.5 + v.x * 0.5 * sgn * 0.98, 0.5 + v.z * 0.5 * 0.98))
				st.add_vertex(Vector3(v.x, th * sgn, v.z))
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
	# 옆면: 톱니 (반지름이 번갈아 1 / 0.985) + 위아래 깎인 모서리
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	var teeth := 120
	var ring := []
	for k in teeth * 2:
		var a := TAU * k / (teeth * 2)
		var rr := 1.0 if k % 2 == 0 else 0.982
		ring.append(Vector2(cos(a), sin(a)) * rr)
	ring.append(ring[0])
	var rows := [[bev, th], [1.0, th * 0.62], [1.0, -th * 0.62], [bev, -th]]
	for i in rows.size() - 1:
		var ra: Array = rows[i]
		var rb: Array = rows[i + 1]
		for k in ring.size() - 1:
			var c0: Vector2 = ring[k]
			var c1: Vector2 = ring[k + 1]
			var sa: float = ra[0]
			var sb: float = rb[0]
			# 톱니는 가운데 띠에만, 깎인 모서리는 매끈하게
			var f0 := c0 if (sa == 1.0) else c0.normalized()
			var f1 := c1 if (sa == 1.0) else c1.normalized()
			var g0 := c0 if (sb == 1.0) else c0.normalized()
			var g1 := c1 if (sb == 1.0) else c1.normalized()
			var p00 := Vector3(f0.x * sa, ra[1], f0.y * sa)
			var p01 := Vector3(f1.x * sa, ra[1], f1.y * sa)
			var p10 := Vector3(g0.x * sb, rb[1], g0.y * sb)
			var p11 := Vector3(g1.x * sb, rb[1], g1.y * sb)
			for q in [p00, p01, p11, p00, p11, p10]:
				st2.set_uv(Vector2(float(k) / ring.size(), float(i) / 3.0))
				st2.add_vertex(q)
	st2.generate_normals()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st2.commit_to_arrays())
	_coin_cache["mesh"] = am
	return am


static func _coin_stack(bad: bool) -> Node3D:
	var root := Node3D.new()
	for k in 3:
		var c := coin(0.32, bad)
		c.position = Vector3(k * 0.03 - 0.03, 0.06 + k * 0.055, k * 0.02)
		c.rotation.y = k * 0.7
		root.add_child(c)
	var top := coin(0.32, bad)
	top.position = Vector3(0.12, 0.42, 0.0)
	top.rotation = Vector3(1.15, 0.2, 0.0)
	root.add_child(top)
	return root


# ── 재질 ────────────────────────────────────────────────────
static func _mat(c: Color, rough: float, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


## 결이 있는 재질: 노이즈로 색 얼룩 + 울퉁불퉁한 노멀 (나무 · 양피지 · 밧줄 · 녹슨 쇠)
static func _grain(c: Color, rough: float, freq: Vector2, contrast: float, bump: float, metal: float = 0.0, seed_: int = 1) -> StandardMaterial3D:
	var m := _mat(c, rough, metal)
	var n := FastNoiseLite.new()
	n.seed = seed_
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.02
	n.fractal_octaves = 4
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.noise = n
	var g := Gradient.new()
	g.set_color(0, c.darkened(contrast))
	g.set_color(1, c.lightened(contrast * 0.6))
	tex.color_ramp = g
	m.albedo_color = Color.WHITE
	m.albedo_texture = tex
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	nt.as_normal_map = true
	nt.bump_strength = 4.0 * bump
	nt.noise = n
	m.normal_enabled = true
	m.normal_texture = nt
	m.normal_scale = bump
	m.uv1_scale = Vector3(freq.x, freq.y, 1.0)
	return m


static func _glass(tint: Color) -> StandardMaterial3D:
	var m := _mat(Color(tint, 0.38), 0.04)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	m.metallic_specular = 0.9
	m.rim_enabled = true
	m.rim = 0.6
	m.rim_tint = 0.2
	m.cull_mode = BaseMaterial3D.CULL_BACK
	return m


static func _mi(mesh: Mesh, mat: Material, pos: Vector3, parent: Node3D, basis := Basis()) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = Transform3D(basis, pos)
	parent.add_child(mi)
	return mi


static func _cyl(r_top: float, r_bot: float, h: float, seg := 24) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func _sph(r: float, h: float = -1.0, seg := 24) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = h if h > 0 else r * 2.0
	s.radial_segments = seg
	s.rings = seg / 2
	return s


static func _torus(r_in: float, r_out: float, seg := 32) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = r_in
	t.outer_radius = r_out
	t.rings = seg
	t.ring_segments = 10
	return t


## 회전체 (profile = [반지름, 높이] 아래→위)
static func _lathe(profile: Array, seg := 32) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in profile.size() - 1:
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[i + 1]
		for k in seg:
			var t0 := TAU * k / seg
			var t1 := TAU * (k + 1) / seg
			var p00 := Vector3(cos(t0) * a.x, a.y, sin(t0) * a.x)
			var p01 := Vector3(cos(t1) * a.x, a.y, sin(t1) * a.x)
			var p10 := Vector3(cos(t0) * b.x, b.y, sin(t0) * b.x)
			var p11 := Vector3(cos(t1) * b.x, b.y, sin(t1) * b.x)
			var u0 := float(k) / seg
			var u1 := float(k + 1) / seg
			var v0 := float(i) / (profile.size() - 1)
			var v1 := float(i + 1) / (profile.size() - 1)
			# 윤곽을 아래→위로 주면 바깥을 보는 면이 되도록 감는 순서
			for q in [[p00, u0, v0], [p11, u1, v1], [p10, u0, v1], [p00, u0, v0], [p01, u1, v0], [p11, u1, v1]]:
				st.set_uv(Vector2(q[1], q[2]))
				st.add_vertex(q[0])
	st.generate_normals()
	return st.commit()


# ── 물약: 둥근 바닥 유리 플라스크 + 붉은 약 + 코르크 마개 + 목에 감은 끈 ─────
static func _potion() -> Node3D:
	var root := Node3D.new()
	var prof := []
	for k in 13:
		var a := -PI * 0.5 + PI * 0.86 * k / 12.0
		prof.append(Vector2(cos(a) * 0.3, 0.3 + sin(a) * 0.3))
	prof.append(Vector2(0.075, 0.68))
	prof.append(Vector2(0.075, 0.86))
	prof.append(Vector2(0.095, 0.88))
	prof.append(Vector2(0.095, 0.9))
	_mi(_lathe(prof), _glass(Color(0.85, 0.95, 0.95)), Vector3.ZERO, root)
	# 약: 반쯤 찬 붉은 액체 (속이 살짝 빛남) + 수면
	var liq := _mat(Color(0.75, 0.05, 0.12), 0.15)
	liq.emission_enabled = true
	liq.emission = Color(0.6, 0.02, 0.08)
	liq.emission_energy_multiplier = 0.5
	var lp := []
	for k in 8:
		var a := -PI * 0.5 + (PI * 0.5 + 0.35) * k / 7.0
		lp.append(Vector2(cos(a) * 0.285, 0.3 + sin(a) * 0.285))
	lp.append(Vector2(0.0, 0.3 + sin(0.35) * 0.285))
	_mi(_lathe(lp), liq, Vector3.ZERO, root)
	# 코르크 + 끈
	_mi(_cyl(0.088, 0.07, 0.14, 16), _grain(Color(0.62, 0.45, 0.28), 0.9, Vector2(3, 3), 0.35, 0.8, 0.0, 3), Vector3(0, 0.93, 0), root)
	_mi(_torus(0.074, 0.092, 24), _grain(Color(0.7, 0.62, 0.45), 0.95, Vector2(8, 1), 0.3, 0.6, 0.0, 5), Vector3(0, 0.74, 0), root)
	# 바닥 빛 반사 (유리 속 하이라이트)
	return root


# ── 따개비 방패: 판자를 이은 둥근 나무 방패 + 쇠테 · 가운데 쇠 돌기 + 따개비가 다닥다닥 ─────
static func _shield() -> Node3D:
	var root := Node3D.new()
	var face := Node3D.new()
	face.rotation.x = PI * 0.5 - 0.25        # 거의 세워서 앞(+Z)을 봄
	face.position = Vector3(0, 0.5, 0)
	root.add_child(face)
	var wood := _grain(Color(0.4, 0.27, 0.16), 0.85, Vector2(1, 6), 0.45, 1.0, 0.0, 11)
	_mi(_cyl(0.48, 0.48, 0.06, 40), wood, Vector3.ZERO, face)
	# 판자 다섯 장: 이음매 홈이 방패 끝에서 끝까지 (원 모양에 맞춰 길이가 다름)
	var dark := _mat(Color(0.12, 0.08, 0.05), 0.9)
	for x in [-0.288, -0.096, 0.096, 0.288]:
		var h := 2.0 * sqrt(maxf(0.465 * 0.465 - x * x, 0.0))
		var bm := BoxMesh.new()
		bm.size = Vector3(0.014, 0.064, h)
		_mi(bm, dark, Vector3(x, 0.0, 0), face)
	var iron := _grain(Color(0.33, 0.3, 0.28), 0.55, Vector2(4, 4), 0.4, 0.8, 0.75, 21)
	_mi(_torus(0.45, 0.52, 48), iron, Vector3.ZERO, face, Basis.from_scale(Vector3(1, 0.5, 1)))
	_mi(_sph(0.13, 0.12), iron, Vector3(0, 0.03, 0), face)
	for a in 8:   # 테두리 징
		var t := TAU * a / 8
		_mi(_sph(0.022), iron, Vector3(cos(t) * 0.42, 0.04, sin(t) * 0.42), face)
	# 따개비: 실제처럼 '군락'으로 붙음 — 물에 늘 잠기는 아래쪽 테두리와 판자 이음매를 따라
	# 가운데에 오래된 큰 것, 바깥으로 갈수록 작은 것이 빽빽하게 서로 기대어 자라고 바깥쪽으로 기움.
	# 군락 밑에는 갈색 물때 얼룩, 떨어져 나간 자리엔 하얀 밑판 자국
	var bmesh := _barnacle_mesh()
	var shells := [_grain(Color(0.6, 0.57, 0.5), 0.9, Vector2(2, 2), 0.35, 1.0, 0.0, 31),
		_grain(Color(0.5, 0.48, 0.43), 0.9, Vector2(2, 2), 0.4, 1.0, 0.0, 32),
		_grain(Color(0.68, 0.65, 0.58), 0.85, Vector2(2, 2), 0.3, 1.0, 0.0, 33)]
	var crater := _mat(Color(0.08, 0.07, 0.06), 0.9)
	var stain := _mat(Color(0.26, 0.21, 0.13, 0.22), 0.95)
	stain.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var placed := []
	# 군락 중심 (얼굴 기준 좌표 x, z: z+ 가 화면 아래쪽). 아래 테두리에 크게, 이음매 따라 작게
	var colonies := [[Vector2(-0.1, 0.33), 0.17, 0.064], [Vector2(0.2, 0.3), 0.14, 0.058], [Vector2(0.34, 0.08), 0.1, 0.05],
		[Vector2(-0.33, 0.14), 0.11, 0.05], [Vector2(-0.096, -0.12), 0.07, 0.038], [Vector2(0.096, 0.16), 0.06, 0.034]]
	for col in colonies:
		var c: Vector2 = col[0]
		var R: float = col[1]
		var big: float = col[2]
		# 군락 밑 물때
		for e in 4:
			var o := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * R * 0.4
			_mi(_cyl(R * rng.randf_range(0.45, 0.75), R * rng.randf_range(0.45, 0.75), 0.002, 18), stain,
				Vector3(c.x + o.x, 0.031 + e * 0.0005, c.y + o.y), face, Basis.from_scale(Vector3(1.0, 1.0, rng.randf_range(0.6, 1.0))))
		var tries := 0
		var n_here := 0
		while tries < 900 and n_here < int(R * 260):
			tries += 1
			var d := sqrt(rng.randf()) * R
			var a := rng.randf() * TAU
			var pos2 := c + Vector2(cos(a), sin(a)) * d
			if pos2.length() > 0.445 or pos2.length() < 0.15:
				continue
			# 가운데일수록 크고, 가장자리로 갈수록 작음 (+ 들쭉날쭉)
			var sz := big * pow(1.0 - d / R, 0.6) * rng.randf_range(0.7, 1.05) + 0.008
			var ok := true
			for q in placed:
				if pos2.distance_to(q[0]) < (sz + float(q[1])) * 0.78:
					ok = false
					break
			if not ok:
				continue
			placed.append([pos2, sz])
			n_here += 1
			var lean := (pos2 - c).normalized() * clampf(d / R, 0.0, 1.0) * 0.35 if d > 0.001 else Vector2.ZERO
			var bs := Basis(Vector3(lean.y, 0, -lean.x).normalized() if lean.length() > 0.01 else Vector3.RIGHT, lean.length()) \
				* Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(sz, sz * rng.randf_range(0.8, 1.25), sz * rng.randf_range(0.85, 1.0)))
			_mi(bmesh, shells[rng.randi() % shells.size()], Vector3(pos2.x, 0.03, pos2.y), face, bs)
			_mi(_cyl(sz * 0.32, sz * 0.32, 0.004, 7), crater, Vector3(pos2.x, 0.03, pos2.y) + bs * Vector3(0, 0.62, 0), face, bs.orthonormalized())
	# 떨어져 나간 자리: 하얀 밑판 자국 몇 개
	var scar := _mat(Color(0.88, 0.86, 0.8), 0.8)
	for k in 5:
		var a := rng.randf_range(0.2, 2.9)
		var r := rng.randf_range(0.3, 0.42)
		_mi(_cyl(0.02, 0.02, 0.002, 10), scar, Vector3(cos(a) * r, 0.031, sin(a) * r), face)
	return root


## 따개비 하나 (반지름 1 · 높이 1 기준): 넓은 밑동 · 가파른 옆면(7 조각 판) · 꼭대기 분화구
static func _barnacle_mesh() -> ArrayMesh:
	return _lathe([Vector2(1.0, 0.0), Vector2(0.97, 0.18), Vector2(0.8, 0.5), Vector2(0.55, 0.82), Vector2(0.42, 0.95),
		Vector2(0.36, 0.98), Vector2(0.3, 0.9), Vector2(0.22, 0.66), Vector2(0.0, 0.6)], 7)


# ── 추가 주사위: 손때 묻은 상아 주사위 (1 · 2 · 3 눈이 두 번씩), 모서리 둥글게 ─────
static func _dice() -> Node3D:
	var root := Node3D.new()
	var cube := Node3D.new()
	cube.position = Vector3(0, 0.3, 0)
	cube.rotation = Vector3(0.35, 0.6, 0.1)
	root.add_child(cube)
	var ivory := _grain(Color(0.86, 0.8, 0.66), 0.42, Vector2(2, 2), 0.22, 0.3, 0.0, 41)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 0.5, 0.5)
	_mi(bm, ivory, Vector3.ZERO, cube)
	# 둥근 모서리 흉내: 모서리마다 살짝 큰 원기둥
	for ax in 3:
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				var c := _cyl(0.035, 0.035, 0.5, 10)
				var p := Vector3.ZERO
				var b := Basis()
				match ax:
					0:
						p = Vector3(0, sx * 0.232, sy * 0.232)
						b = Basis(Vector3(0, 0, 1), PI * 0.5)
					1:
						p = Vector3(sx * 0.232, 0, sy * 0.232)
					2:
						p = Vector3(sx * 0.232, sy * 0.232, 0)
						b = Basis(Vector3(1, 0, 0), PI * 0.5)
				_mi(c, ivory, p, cube, b)
	var pip := _mat(Color(0.45, 0.06, 0.05), 0.5)
	var faces := [[Vector3(0, 1, 0), 1], [Vector3(0, -1, 0), 1], [Vector3(1, 0, 0), 2], [Vector3(-1, 0, 0), 2], [Vector3(0, 0, 1), 3], [Vector3(0, 0, -1), 3]]
	for f in faces:
		var n: Vector3 = f[0]
		var u := n.cross(Vector3(0, 0, 1) if absf(n.z) < 0.9 else Vector3(1, 0, 0)).normalized()
		var v := n.cross(u)
		var spots := []
		match int(f[1]):
			1:
				spots = [Vector2.ZERO]
			2:
				spots = [Vector2(-0.12, -0.12), Vector2(0.12, 0.12)]
			3:
				spots = [Vector2(-0.13, -0.13), Vector2.ZERO, Vector2(0.13, 0.13)]
		for s in spots:
			var pos: Vector3 = n * 0.245 + u * s.x + v * s.y
			_mi(_sph(0.045, 0.03, 12), pip, pos, cube, Basis(Quaternion(Vector3.UP, n)))
	return root


# ── 순간이동서: 돌돌 만 양피지 + 나무 축 손잡이 + 끈 · 붉은 밀랍 봉인 ─────
static func _scroll() -> Node3D:
	var root := Node3D.new()
	var body := Node3D.new()
	body.position = Vector3(0, 0.2, 0)
	body.rotation = Vector3(0, 0.5, PI * 0.5)
	root.add_child(body)
	var parch := _grain(Color(0.78, 0.66, 0.46), 0.9, Vector2(2, 3), 0.3, 0.6, 0.0, 51)
	_mi(_cyl(0.15, 0.15, 0.78, 32), parch, Vector3.ZERO, body)
	# 겉장이 살짝 풀려 겹친 자국
	_mi(_cyl(0.156, 0.156, 0.76, 32), _grain(Color(0.8, 0.68, 0.48), 0.9, Vector2(2, 3), 0.35, 0.6, 0.0, 52), Vector3(0.006, 0, 0.004), body)
	var wood := _grain(Color(0.32, 0.2, 0.12), 0.6, Vector2(1, 3), 0.4, 0.6, 0.0, 53)
	for y in [-0.43, 0.43]:
		_mi(_cyl(0.05, 0.05, 0.12, 16), wood, Vector3(0, y, 0), body)
		_mi(_sph(0.065), wood, Vector3(0, y * 1.2, 0), body)
	# 끈 + 밀랍 봉인
	var cord := _grain(Color(0.55, 0.12, 0.1), 0.9, Vector2(6, 1), 0.3, 0.5, 0.0, 54)
	_mi(_torus(0.15, 0.17, 32), cord, Vector3.ZERO, body)
	var wax := _mat(Color(0.62, 0.05, 0.06), 0.35)
	_mi(_cyl(0.075, 0.08, 0.03, 20), wax, Vector3(0.17, 0, 0), body, Basis(Vector3(0, 0, 1), -PI * 0.5))
	_mi(_cyl(0.035, 0.035, 0.012, 16), _mat(Color(0.5, 0.03, 0.05), 0.4), Vector3(0.188, 0, 0), body, Basis(Vector3(0, 0, 1), -PI * 0.5))
	return root


# ── 덫 탐지 소라: 진짜 소라껍데기 (뾰족한 나선탑 · 어깨 돌기 · 넓게 벌어진 분홍 입구)
##    꼭대기에 묶은 꼰 끈이 늘어져 놋쇠 고리에 이어짐
static func _conch() -> Node3D:
	var root := Node3D.new()
	var body := Node3D.new()
	body.rotation = Vector3(0.0, 0.25, 1.22)     # 해변에 누운 소라: 나선탑은 왼쪽 위, 분홍 입구는 비스듬히
	body.position = Vector3(0.1, 0.12, 0)
	root.add_child(body)
	var turns := 5.0
	var U := turns * TAU
	var b := log(1.8) / TAU          # 한 바퀴에 1.8 배씩 커짐 → 나선탑이 뾰족하게 높이 솟음
	var su := 140
	var sv := 28
	var pos_at := func(u: float, v: float, inner: bool) -> Vector3:
		var g := exp(b * (u - U))
		var flare := 1.0 + smoothstep(U - TAU * 0.4, U, u) * 0.12   # 마지막 반 바퀴: 입구가 살짝 벌어짐
		var R := 0.12 * g
		var rho := 0.15 * g * flare * (0.97 if inner else 1.0)
		var cy := 0.9 - 0.85 * g
		var radial := Vector3(cos(u), 0, sin(u))
		# 단면: 바깥쪽 위 어깨가 각진 물방울 모양 + 어깨 돌기
		var bump := 0.0
		if not inner:
			# 어깨의 뿔 돌기: 한 바퀴에 여러 개, 아래 큰 몸통일수록 뚜렷
			bump = maxf(0.0, cos(v - 1.05)) ** 8.0 * (0.12 + 0.6 * maxf(0.0, sin(u * 3.0)) ** 6.0)
		var rr := rho * (1.0 + bump)
		return Vector3(0, cy, 0) + radial * (R + rr * cos(v)) + Vector3(0, rr * 1.35 * sin(v), 0)
	var col_at := func(u: float, v: float) -> Color:
		var cream := Color(0.86, 0.78, 0.63)
		var brown := Color(0.6, 0.36, 0.2)
		# 가는 나선 줄무늬 + 성장선 (얼룩 대신)
		var cords := smoothstep(0.75, 0.95, sin(v * 16.0))
		var growth := smoothstep(0.85, 0.98, sin(u * 11.0 + sin(v * 3.0) * 0.6))
		var c := cream.lerp(brown, cords * 0.35 + growth * 0.4)
		c = c.lerp(Color(0.86, 0.72, 0.52), smoothstep(0.3, 1.0, sin(v * 2.0 + u * 0.3)) * 0.35)
		c = c.lerp(Color(0.9, 0.6, 0.52), smoothstep(U - TAU * 0.25, U, u) * smoothstep(-0.2, -1.2, cos(v)))
		return c
	for layer in 2:
		var inner := layer == 1
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var u0 := 0.0 if not inner else U - TAU * 0.55
		for i in su:
			var ua := lerpf(u0, U, float(i) / su)
			var ub := lerpf(u0, U, float(i + 1) / su)
			for k in sv:
				var va := TAU * k / sv
				var vb := TAU * (k + 1) / sv
				var quad := [[ua, va], [ub, va], [ub, vb], [ua, va], [ub, vb], [ua, vb]]
				if inner:
					quad = [[ua, va], [ub, vb], [ub, va], [ua, va], [ua, vb], [ub, vb]]
				for q in quad:
					st.set_color(Color(0.95, 0.6, 0.52) if inner else col_at.call(q[0], q[1]))
					st.set_uv(Vector2(q[1] / TAU, q[0] / TAU))
					st.add_vertex(pos_at.call(q[0], q[1], inner))
		st.generate_normals()
		var m := _mat(Color.WHITE, 0.3 if inner else 0.45)
		m.vertex_color_use_as_albedo = true
		if not inner:
			var n := FastNoiseLite.new()
			n.seed = 9
			n.frequency = 0.06
			var nt := NoiseTexture2D.new()
			nt.width = 256
			nt.height = 256
			nt.seamless = true
			nt.as_normal_map = true
			nt.bump_strength = 2.0
			nt.noise = n
			m.normal_enabled = true
			m.normal_texture = nt
			m.normal_scale = 0.18
			m.uv1_scale = Vector3(3, 2, 1)
		else:
			# 입구 안쪽: 매끈한 살구빛 자개 — 그늘 속에서도 보이게 은은하게 빛을 머금음
			m.clearcoat_enabled = true
			m.clearcoat = 0.5
			m.emission_enabled = true
			m.emission = Color(0.85, 0.45, 0.38)
			m.emission_energy_multiplier = 0.55
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = m
		body.add_child(mi)
	# 꼰 끈: 나선탑 꼭대기에 감겨서 늘어지다가 놋쇠 고리로
	var cord := _grain(Color(0.45, 0.3, 0.18), 0.95, Vector2(12, 1), 0.35, 0.8, 0.0, 91)
	_mi(_torus(0.03, 0.05, 20), cord, Vector3(0, 0.89, 0), body)
	# 끈과 고리는 바깥(root) 기준: 꼭대기에서 화면 오른쪽 앞으로 늘어져 바닥의 고리로
	var top := body.transform * Vector3(0, 0.93, 0)
	var ring_c := Vector3(-0.3, 0.0, 0.3)
	var p0 := top + Vector3(0.04, 0.0, 0.0)
	var c1 := top + Vector3(-0.15, 0.1, 0.15)
	var c2 := ring_c + Vector3(0.0, 0.3, 0.0)
	var p3 := ring_c + Vector3(-0.02, 0.17, 0.0)
	var prev := p0
	for k in range(1, 25):
		var t := float(k) / 24
		var q := p0 * pow(1 - t, 3) + c1 * 3 * t * pow(1 - t, 2) + c2 * 3 * t * t * (1 - t) + p3 * pow(t, 3)
		var v := q - prev
		_mi(_cyl(0.014, 0.014, v.length() * 1.2, 6), cord, prev + v * 0.5, root, Basis(Quaternion(Vector3.UP, v.normalized())))
		prev = q
	var brass := _grain(Color(0.78, 0.6, 0.3), 0.3, Vector2(3, 3), 0.25, 0.4, 1.0, 92)
	_mi(_torus(0.12, 0.155, 40), brass, ring_c + Vector3(0, 0.02, 0), root, Basis(Vector3(1, 0, 0), PI * 0.5 - 0.15) * Basis(Vector3.UP, 0.0))
	return root


# ── 산소통: 진짜 스쿠버 탱크 — 노란 도장 강철 실린더(둥근 어깨) · 흰 라벨 띠 · 검은 고무 부츠
##    꼭대기엔 크롬 밸브(검은 손잡이 바퀴) · 1단 레귤레이터에서 나온 호스가 바닥의 압력 게이지로
static func _oxygen() -> Node3D:
	var root := Node3D.new()
	var tank := Node3D.new()
	tank.rotation = Vector3(0, 0.0, 0.0)
	root.add_child(tank)
	var paint := _grain(Color(0.95, 0.72, 0.06), 0.32, Vector2(2, 2), 0.12, 0.2, 0.35, 61)
	paint.clearcoat_enabled = true
	paint.clearcoat = 0.6
	paint.clearcoat_roughness = 0.25
	var R := 0.2
	var prof := [Vector2(0.0, 0.03), Vector2(0.14, 0.03), Vector2(0.185, 0.05), Vector2(R, 0.1), Vector2(R, 0.74)]
	for k in 10:   # 둥근 어깨 → 목
		var a := PI * 0.5 * (k + 1) / 10.0
		prof.append(Vector2(lerpf(R, 0.06, sin(a)) , 0.74 + 0.15 * sin(a) + 0.0 * k))
	prof.append(Vector2(0.06, 0.92))
	prof.append(Vector2(0.05, 0.94))
	_mi(_lathe(prof, 48), paint, Vector3.ZERO, tank)
	# 흰 라벨 띠 (OXYGEN · 200 BAR)
	var label := _mat(Color.WHITE, 0.5)
	label.albedo_texture = load("res://textures/ui/items/tank_label.png")
	label.uv1_scale = Vector3(-1, -1, 1)     # 회전체 UV 방향에 맞춰 글씨를 바로 세움
	var lb := _lathe([Vector2(R + 0.0015, 0.36), Vector2(R + 0.0015, 0.52)], 48)
	_mi(lb, label, Vector3.ZERO, tank, Basis(Vector3.UP, PI * 0.55))
	# 검은 고무 부츠 (바닥) + 물 빠지는 구멍
	var rubber := _grain(Color(0.07, 0.07, 0.08), 0.85, Vector2(4, 4), 0.25, 0.6, 0.0, 62)
	_mi(_lathe([Vector2(0.0, 0.0), Vector2(R + 0.018, 0.0), Vector2(R + 0.018, 0.13), Vector2(R + 0.006, 0.15)], 8), rubber, Vector3.ZERO, tank, Basis(Vector3.UP, PI / 8))
	var hole := _mat(Color(0.0, 0.0, 0.0), 1.0)
	for k in 8:
		var a := TAU * k / 8 + PI / 8
		_mi(_cyl(0.015, 0.015, 0.01, 8), hole, Vector3(cos(a) * (R + 0.017), 0.06, sin(a) * (R + 0.017)), tank, Basis(Quaternion(Vector3.UP, Vector3(cos(a), 0, sin(a)))))
	# 크롬 밸브: 목 나사부 · 몸통 · 출구 · 손잡이 바퀴
	var chrome := _mat(Color(0.88, 0.89, 0.92), 0.08, 1.0)
	_mi(_cyl(0.05, 0.055, 0.06, 20), chrome, Vector3(0, 0.97, 0), tank)
	var vb := BoxMesh.new()
	vb.size = Vector3(0.1, 0.11, 0.09)
	_mi(vb, chrome, Vector3(0, 1.05, 0), tank)
	_mi(_cyl(0.035, 0.035, 0.1, 18), chrome, Vector3(0.09, 1.06, 0), tank, Basis(Vector3(0, 0, 1), PI * 0.5))
	_mi(_cyl(0.02, 0.02, 0.08, 14), chrome, Vector3(0, 1.14, 0), tank)
	var knob := _mat(Color(0.05, 0.05, 0.06), 0.55)
	_mi(_cyl(0.055, 0.055, 0.035, 24), knob, Vector3(0, 1.19, 0), tank)
	for k in 12:   # 손잡이 바퀴의 미끄럼 방지 돌기
		var a := TAU * k / 12
		_mi(_cyl(0.008, 0.008, 0.036, 6), knob, Vector3(cos(a) * 0.056, 1.19, sin(a) * 0.056), tank)
	# 1단 레귤레이터 (출구에 물린 무광 은색 덩어리)
	var steel := _mat(Color(0.55, 0.56, 0.58), 0.35, 0.9)
	_mi(_cyl(0.05, 0.05, 0.09, 20), steel, Vector3(0.18, 1.06, 0), tank, Basis(Vector3(0, 0, 1), PI * 0.5))
	_mi(_sph(0.045, 0.06, 14), steel, Vector3(0.22, 1.06, 0), tank)
	# 호스: 레귤레이터에서 늘어져 바닥의 압력 게이지까지 (검은 고무 호스)
	var hose := _mat(Color(0.06, 0.06, 0.07), 0.6)
	var p0 := Vector3(0.24, 1.04, 0.0)
	var c1 := Vector3(0.45, 0.95, 0.05)
	var c2 := Vector3(0.48, 0.15, 0.25)
	var p3 := Vector3(0.36, 0.05, 0.36)
	var prev := p0
	for k in range(1, 30):
		var t := float(k) / 29
		var q := p0 * pow(1 - t, 3) + c1 * 3 * t * pow(1 - t, 2) + c2 * 3 * t * t * (1 - t) + p3 * pow(t, 3)
		var v := q - prev
		_mi(_cyl(0.017, 0.017, v.length() * 1.15, 10), hose, prev + v * 0.5, tank, Basis(Quaternion(Vector3.UP, v.normalized())))
		prev = q
	# 압력 게이지 (콘솔): 검은 고무 테 · 흰 눈금판 · 빨간 구역 · 바늘 · 유리
	var g := Node3D.new()
	g.position = Vector3(0.36, 0.05, 0.42)
	g.rotation = Vector3(-1.15, 0.35, 0)
	tank.add_child(g)
	_mi(_cyl(0.085, 0.09, 0.05, 28), hose, Vector3.ZERO, g)
	var face_m := _mat(Color(0.96, 0.96, 0.93), 0.4)
	_mi(_cyl(0.07, 0.07, 0.004, 28), face_m, Vector3(0, 0.026, 0), g)
	var red := _mat(Color(0.85, 0.1, 0.08), 0.5)
	for k in 5:   # 빨간 구역 (아래쪽 끝)
		var a := -2.2 - k * 0.12
		var bm := BoxMesh.new()
		bm.size = Vector3(0.012, 0.003, 0.016)
		_mi(bm, red, Vector3(cos(a) * 0.055, 0.029, sin(a) * 0.055), g, Basis(Vector3.UP, -a))
	var tick := _mat(Color(0.1, 0.1, 0.1), 0.5)
	for k in 9:
		var a := -2.2 + k * 0.55
		var bm := BoxMesh.new()
		bm.size = Vector3(0.004, 0.003, 0.014)
		_mi(bm, tick, Vector3(cos(a) * 0.057, 0.029, sin(a) * 0.057), g, Basis(Vector3.UP, -a + PI * 0.5))
	var nd := BoxMesh.new()
	nd.size = Vector3(0.006, 0.004, 0.055)
	_mi(nd, red, Vector3(0.012, 0.032, -0.012), g, Basis(Vector3.UP, 0.8))
	_mi(_cyl(0.071, 0.071, 0.004, 28), _glass(Color.WHITE), Vector3(0, 0.034, 0), g)
	# 쓸린 자국 (칠이 벗겨진 금속)
	var bare := _mat(Color(0.6, 0.6, 0.62), 0.35, 0.9)
	for k in 6:
		var bm := BoxMesh.new()
		bm.size = Vector3(0.003, 0.03 + (k % 3) * 0.025, 0.01)
		var a := k * 1.05 + 0.3
		_mi(bm, bare, Vector3(cos(a) * (R + 0.001), 0.22 + k * 0.07, sin(a) * (R + 0.001)), tank, Basis(Vector3.UP, -a) * Basis(Vector3(1, 0, 0), 0.3 * (k % 2)))
	return root


# ── 그물 (상점 · 가방): 장대에 널어 말리는 진짜 고기잡이 그물
##    마름모 그물코 · 주름지며 늘어진 그물 · 위쪽 뜸줄의 코르크 찌 · 아래 발줄의 납추가 바닥에 쌓임
static func _net_bundle() -> Node3D:
	var root := Node3D.new()
	var rope := _grain(Color(0.68, 0.6, 0.44), 0.95, Vector2(10, 1), 0.3, 0.7, 0.0, 71)
	var thick := _grain(Color(0.5, 0.4, 0.26), 0.95, Vector2(14, 1), 0.35, 0.8, 0.0, 73)
	var W := 1.0
	var H := 0.95
	# 그물 면: s (가로 0~1) · t (위 0 → 아래 1). 장대에 걸려 아래로 늘어지며 주름, 아래 끝은 바닥에 쌓여 앞으로 접힘
	var surf := func(s_: float, t: float) -> Vector3:
		var x := (s_ - 0.5) * W * (1.0 - 0.12 * t)
		var y := 1.0 - t * H
		var z := 0.07 * sin(s_ * 5.5 * PI) * (0.3 + t) + 0.05 * sin(s_ * 13.0 + t * 4.0) * t
		if y < 0.12:
			z += (0.12 - y) * 1.6
			y = 0.12 - (0.12 - y) * 0.15
		return Vector3(x, y, z)
	var lines := 13
	var samples := 18
	for dir in [1.0, -1.0]:
		for k in range(-lines, lines + 1):
			var c := float(k) / lines
			var prev = null
			for q in samples + 1:
				var t := float(q) / samples
				var s_: float = c + dir * t * 0.9 * 0.5 + 0.5 - 0.25 * dir
				if s_ < 0.0 or s_ > 1.0:
					prev = null
					continue
				var p: Vector3 = surf.call(s_, t)
				if prev != null:
					var v: Vector3 = p - prev
					if v.length() > 0.001:
						_mi(_cyl(0.006, 0.006, v.length() * 1.05, 4), rope, prev + v * 0.5, root, Basis(Quaternion(Vector3.UP, v.normalized())))
				prev = p
	# 장대 (뜸줄이 감김) + 찌
	var wood := _grain(Color(0.42, 0.3, 0.18), 0.8, Vector2(1, 6), 0.4, 0.8, 0.0, 74)
	_mi(_cyl(0.03, 0.03, W + 0.35, 12), wood, Vector3(0, 1.02, 0), root, Basis(Vector3(0, 0, 1), PI * 0.5))
	_mi(_cyl(0.014, 0.014, W, 8), thick, Vector3(0, 0.995, 0.0), root, Basis(Vector3(0, 0, 1), PI * 0.5))
	var cork := _grain(Color(0.8, 0.5, 0.24), 0.9, Vector2(3, 3), 0.35, 0.9, 0.0, 72)
	var paint := _mat(Color(0.82, 0.15, 0.08), 0.6)
	for k in 5:
		var x := -0.4 + k * 0.2
		_mi(_cyl(0.045, 0.045, 0.11, 14), cork, Vector3(x, 0.97, 0.03), root, Basis(Vector3(0, 0, 1), PI * 0.5))
		if k % 2 == 0:
			_mi(_cyl(0.047, 0.047, 0.03, 14), paint, Vector3(x, 0.97, 0.03), root, Basis(Vector3(0, 0, 1), PI * 0.5))
	# 발줄 납추 (바닥에 쌓인 그물 끝)
	var lead := _mat(Color(0.36, 0.37, 0.4), 0.45, 0.7)
	for k in 6:
		var p: Vector3 = surf.call(0.08 + k * 0.17, 1.0)
		_mi(_sph(0.03, 0.05, 10), lead, p + Vector3(0, 0.01, 0.02), root, Basis(Vector3(0, 0, 1), PI * 0.5))
	return root


## 던지는 그물 (펼쳐진 반구 모양): 날실 · 씨실 + 아래 둘레에 찌
static func spread_net(radius: float = 0.85, height: float = 1.5) -> Node3D:
	var root := Node3D.new()
	var rope := _grain(Color(0.72, 0.62, 0.44), 0.95, Vector2(10, 1), 0.3, 0.7, 0.0, 81)
	var meridians := 14
	var segs := 7
	var pt := func(m: int, s: int) -> Vector3:
		var a := TAU * m / meridians
		var f := float(s) / segs
		var r := radius * sin(f * PI * 0.5)
		return Vector3(cos(a) * r, height * cos(f * PI * 0.5), sin(a) * r)
	for m in meridians:
		for s in segs:
			var p0: Vector3 = pt.call(m, s)
			var p1: Vector3 = pt.call(m, s + 1)
			var v := p1 - p0
			var L := v.length()
			if L < 0.001:
				continue
			_mi(_cyl(0.012, 0.012, L, 5), rope, p0 + v * 0.5, root, Basis(Quaternion(Vector3.UP, v / L)))
	for s in range(1, segs + 1):
		var f := float(s) / segs
		var r := radius * sin(f * PI * 0.5)
		_mi(_torus(r - 0.012, r + 0.012, 40), rope, Vector3(0, height * cos(f * PI * 0.5), 0), root)
	# 투망: 둘레에 납추가 촘촘히 달려 펼쳐지며 떨어짐 + 꼭대기에 손잡이 줄
	var lead := _mat(Color(0.36, 0.37, 0.4), 0.45, 0.7)
	for m in meridians * 2:
		var a := TAU * m / (meridians * 2)
		_mi(_sph(0.04, 0.07, 8), lead, Vector3(cos(a) * radius, 0.0, sin(a) * radius), root)
	_mi(_cyl(0.015, 0.015, 0.6, 6), rope, Vector3(0, height + 0.3, 0), root)
	return root



# ── 경매 특수 아이템 ─────────────────────────────────────────────
## 황금 주사위: 반짝이는 금 주사위 + 검은 홈 눈 (모서리 둥글게)
static func _golden_dice() -> Node3D:
	var root := Node3D.new()
	var gold := _mat(Color(0.95, 0.7, 0.22), 0.26, 0.7)
	gold.emission_enabled = true
	gold.emission = Color(0.5, 0.32, 0.05)
	gold.emission_energy_multiplier = 0.22
	var bm := BoxMesh.new()
	bm.size = Vector3(0.56, 0.56, 0.56)
	_mi(bm, gold, Vector3(0, 0.34, 0), root)
	var c := Vector3(0, 0.34, 0)
	var pip := _mat(Color(0.08, 0.05, 0.03), 0.4)
	var faces := [[Vector3(0, 0, 1), 1], [Vector3(1, 0, 0), 3], [Vector3(0, 1, 0), 5]]
	for f in faces:
		var n: Vector3 = f[0]
		var count: int = f[1]
		var u := Vector3(1, 0, 0) if absf(n.x) < 0.5 else Vector3(0, 0, 1)
		var w := n.cross(u)
		var spots := []
		match count:
			1:
				spots = [Vector2.ZERO]
			3:
				spots = [Vector2(-0.15, -0.15), Vector2.ZERO, Vector2(0.15, 0.15)]
			_:
				spots = [Vector2(-0.15, -0.15), Vector2(0.15, -0.15), Vector2.ZERO, Vector2(-0.15, 0.15), Vector2(0.15, 0.15)]
		for sp: Vector2 in spots:
			_mi(_sph(0.055, 0.04, 12), pip, c + n * 0.282 + u * sp.x + w * sp.y, root, Basis(Quaternion(Vector3.UP, n)))
	return root


## 잠수종: 놋쇠 종 몸통 + 둥근 유리창 셋 + 리벳 띠 + 꼭대기 고리
static func _diving_bell() -> Node3D:
	var root := Node3D.new()
	var brass := _mat(Color(0.82, 0.6, 0.3), 0.32, 0.9)
	var dark := _mat(Color(0.35, 0.24, 0.12), 0.4, 0.8)
	var prof := []
	for k in 14:
		var t := k / 13.0
		prof.append(Vector2(0.42 - 0.16 * pow(t, 1.6), t * 0.78))
	prof.append(Vector2(0.18, 0.86))
	prof.append(Vector2(0.0, 0.9))
	_mi(_lathe(prof), brass, Vector3.ZERO, root)
	_mi(_torus(0.39, 0.46), dark, Vector3(0, 0.04, 0), root)
	_mi(_torus(0.3, 0.36), dark, Vector3(0, 0.6, 0), root)
	for k in 3:
		var a := k * TAU / 3.0 + 0.5
		var n := Vector3(sin(a), 0, cos(a))
		var pos := n * 0.355 + Vector3(0, 0.36, 0)
		var b := Basis(Quaternion(Vector3.UP, n.normalized()))
		_mi(_cyl(0.1, 0.1, 0.05, 20), dark, pos, root, b)
		_mi(_cyl(0.075, 0.075, 0.06, 20), _glass(Color(0.55, 0.85, 0.95)), pos + n * 0.01, root, b)
	for k in 16:
		var a := k * TAU / 16.0
		_mi(_sph(0.018, 0.03, 8), dark, Vector3(sin(a) * 0.43, 0.1, cos(a) * 0.43), root)
	_mi(_torus(0.06, 0.1), dark, Vector3(0, 0.95, 0), root, Basis(Vector3(1, 0, 0), PI / 2))
	return root


## 크라켄 뿔피리: 휘어진 상아 뿔 (끝으로 갈수록 가늘게 · 짙은 띠) + 금 마우스피스
static func _kraken_horn() -> Node3D:
	var root := Node3D.new()
	var ivory := _mat(Color(0.93, 0.86, 0.7), 0.45)
	var band := _mat(Color(0.25, 0.4, 0.33), 0.5)
	var gold := _mat(Color(1.0, 0.78, 0.32), 0.25, 1.0)
	var n := 12
	var prev := Vector3(-0.36, 0.22, 0)
	for k in n:
		var t := float(k + 1) / n
		var p := Vector3(-0.36 + t * 0.7, 0.22 + sin(t * PI * 0.9) * 0.42, 0)
		var r0 := lerpf(0.2, 0.04, float(k) / n)
		var r1 := lerpf(0.2, 0.04, t)
		var d := p - prev
		_mi(_cyl(r1, r0, d.length() * 1.05, 18), band if k % 3 == 2 else ivory, (p + prev) * 0.5, root, Basis(Quaternion(Vector3.UP, d.normalized())))
		prev = p
	_mi(_cyl(0.05, 0.035, 0.1, 14), gold, prev + Vector3(0.03, -0.04, 0), root, Basis(Vector3(0, 0, 1), -2.2))
	_mi(_torus(0.17, 0.22), gold, Vector3(-0.37, 0.2, 0), root, Basis(Vector3(0, 0, 1), -0.35) * Basis(Vector3(1, 0, 0), PI / 2) * Basis(Vector3(0, 0, 1), PI / 2))
	return root


## 인어의 눈물: 빛나는 물방울 모양 수정 + 은 고리
static func _mermaid_tear() -> Node3D:
	var root := Node3D.new()
	var prof := []
	for k in 16:
		var a := -PI * 0.5 + PI * k / 15.0
		var r := 0.24 * cos(a) * (1.0 - 0.45 * maxf(0.0, sin(a)))
		var y := 0.24 + 0.24 * sin(a) + maxf(0.0, sin(a)) * 0.22
		prof.append(Vector2(maxf(r, 0.0), y))
	prof.append(Vector2(0.0, 0.72))
	var crystal := _mat(Color(0.2, 0.75, 0.95), 0.08, 0.1)
	crystal.emission_enabled = true
	crystal.emission = Color(0.15, 0.7, 1.0)
	crystal.emission_energy_multiplier = 0.9
	crystal.rim_enabled = true
	crystal.rim = 0.8
	_mi(_lathe(prof), crystal, Vector3.ZERO, root)
	_mi(_sph(0.05, 0.1, 16), _mat(Color(0.9, 1.0, 1.0), 0.0, 0.0), Vector3(-0.08, 0.32, 0.17), root)
	var silver := _mat(Color(0.85, 0.88, 0.92), 0.2, 1.0)
	_mi(_torus(0.04, 0.065), silver, Vector3(0, 0.76, 0), root, Basis(Vector3(1, 0, 0), PI / 2))
	_mi(_cyl(0.035, 0.05, 0.06, 12), silver, Vector3(0, 0.7, 0), root)
	return root


## 해적 갈고리: 굽은 쇠 갈고리 + 가죽 감은 나무 손잡이 + 쇠 고리
static func _pirate_hook() -> Node3D:
	var root := Node3D.new()
	var iron := _mat(Color(0.55, 0.57, 0.6), 0.3, 1.0)
	var wood := _grain(Color(0.45, 0.28, 0.15), 0.8, Vector2(1, 8), 0.4, 0.8)
	var leather := _mat(Color(0.32, 0.18, 0.1), 0.85)
	_mi(_cyl(0.1, 0.12, 0.36, 18), wood, Vector3(0, 0.18, 0), root)
	for k in 4:
		_mi(_torus(0.1, 0.13), leather, Vector3(0, 0.06 + k * 0.08, 0), root)
	_mi(_cyl(0.13, 0.13, 0.05, 18), iron, Vector3(0, 0.38, 0), root)
	_mi(_cyl(0.035, 0.035, 0.26, 12), iron, Vector3(0, 0.52, 0), root)
	# 갈고리: 반원을 조각으로 (끝이 점점 가늘고 뾰족)
	var c := Vector3(0.16, 0.66, 0)
	var n := 12
	var prev := Vector3(0, 0.64, 0)
	for k in n:
		var a := PI + (k + 1) * (PI * 1.15) / n
		var p := c + Vector3(cos(a) * 0.16, -sin(a) * 0.16 * -1.0, 0)
		var d := p - prev
		var r := lerpf(0.035, 0.012, float(k) / n)
		_mi(_cyl(r * 0.85, r, d.length() * 1.08, 10), iron, (p + prev) * 0.5, root, Basis(Quaternion(Vector3.UP, d.normalized())))
		prev = p
	return root
