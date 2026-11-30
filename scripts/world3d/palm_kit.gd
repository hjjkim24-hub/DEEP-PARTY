extends RefCounted
## 야자수 (보드 · 미니게임 공용): 마디 있는 휜 줄기 + 갈라진 잎(나무 한 그루 잎은 한 덩어리) + 코코넛.
##   PalmKit.palm(parent, base, height, lean_dir, rng)  /  PalmKit.bush(parent, at, rng)

static var _leaf_mat: StandardMaterial3D
static var _trunk_mat: ShaderMaterial
static var _nut_mat: StandardMaterial3D


static func _res() -> void:
	if _leaf_mat != null:
		return
	_leaf_mat = StandardMaterial3D.new()
	_leaf_mat.albedo_texture = _leaf_tex()
	_leaf_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_leaf_mat.alpha_scissor_threshold = 0.5
	_leaf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_leaf_mat.roughness = 0.75
	_leaf_mat.backlight_enabled = true
	_leaf_mat.backlight = Color(0.25, 0.35, 0.1)
	_trunk_mat = ShaderMaterial.new()
	_trunk_mat.shader = _trunk_shader()
	_nut_mat = StandardMaterial3D.new()
	_nut_mat.albedo_color = Color(0.33, 0.3, 0.14)
	_nut_mat.roughness = 0.7


## 잎 무늬: 가운데 잎맥에서 비스듬히 갈라진 작은 잎 (사이는 뚫림), 끝으로 갈수록 좁고 누렇게
static func _leaf_tex() -> ImageTexture:
	var W := 64
	var H := 256
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for y in H:
		var v := float(y) / H
		var width := sin(v * PI * 0.92 + 0.1) * 0.5
		for x in W:
			var u := (float(x) / W - 0.5) * 2.0
			var a := 0.0
			if absf(u) < width:
				var k := fmod(v * 46.0 + absf(u) * 2.2, 1.0)
				a = 1.0 if k < 0.8 or absf(u) < 0.05 else 0.0
				if absf(u) > width * 0.92 and fmod(v * 46.0, 1.0) > 0.5:
					a = 0.0
			var g := Color(0.22, 0.42, 0.13).lerp(Color(0.5, 0.55, 0.2), v * 0.7)
			if absf(u) < 0.05:
				g = Color(0.55, 0.55, 0.3)
			g = g.darkened((1.0 - absf(u)) * 0.12)
			img.set_pixel(x, y, Color(g.r, g.g, g.b, a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _trunk_shader() -> Shader:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
// 야자 줄기: 잎이 떨어진 자리마다 고리 마디 + 세로 섬유 결
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float n(vec2 x) { vec2 i = floor(x); vec2 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	float ring = fract(UV.x * 5.5 + n(vec2(UV.y * 6.0, UV.x * 2.0)) * 0.15);
	float band = smoothstep(0.0, 0.12, ring) * smoothstep(1.0, 0.72, ring);
	float fib = n(vec2(UV.y * 40.0, UV.x * 3.0));
	vec3 c = mix(vec3(0.32, 0.26, 0.19), vec3(0.58, 0.5, 0.4), band * 0.8 + fib * 0.2);
	c *= mix(0.9, 1.05, n(vec2(UV.x * 0.8, UV.y * 2.0)));
	ALBEDO = c;
	ROUGHNESS = 0.95;
	NORMAL = normalize(NORMAL + (TANGENT * (ring < 0.12 ? -0.4 : 0.0)));
}
"""
	return sh


static func _tube(pts: Array, radii: Array, seg: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var nrm := PackedVector3Array()
	var tan := PackedFloat32Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var acc := 0.0
	for i in pts.size():
		var p: Vector3 = pts[i]
		var fwd: Vector3 = ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		var side := fwd.cross(Vector3.FORWARD if absf(fwd.z) < 0.9 else Vector3.RIGHT).normalized()
		var up := side.cross(fwd).normalized()
		if i > 0:
			acc += p.distance_to(pts[i - 1])
		for j in seg + 1:
			var a := float(j) / seg * TAU
			var d := side * cos(a) + up * sin(a)
			v.append(p + d * float(radii[i]))
			nrm.append(d)
			tan.append_array([fwd.x, fwd.y, fwd.z, 1.0])
			uv.append(Vector2(acc, float(j) / seg))
	for i in pts.size() - 1:
		for j in seg:
			var a0 := i * (seg + 1) + j
			var b0 := a0 + seg + 1
			idx.append_array([a0, a0 + 1, b0, a0 + 1, b0 + 1, b0])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_TANGENT] = tan
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am


## 잎 하나: 줄기 끝에서 뻗어 나가 아치를 그리며 처지는 띠 (가운데가 살짝 접힘)
static func _frond(origin: Vector3, dir: Vector3, length: float, droop: float, st: SurfaceTool) -> void:
	var side := dir.cross(Vector3.UP).normalized()
	var n := 12
	var width := length * 0.36
	var rows := []
	for i in n + 1:
		var t := float(i) / n
		var p := origin + dir * length * t + Vector3(0, length * (0.32 * t - droop * t * t), 0)
		var fold := 0.12 * width
		var row := []
		for k in 3:
			var u := float(k) - 1.0
			row.append([p + side * u * width * 0.5 + Vector3(0, -absf(u) * fold + (0.0 if k != 1 else 0.02), 0), Vector2(float(k) / 2.0, t)])
		rows.append(row)
	for i in n:
		for k in 2:
			for q: Array in [[i, k], [i + 1, k], [i, k + 1], [i, k + 1], [i + 1, k], [i + 1, k + 1]]:
				var vv: Array = rows[int(q[0])][int(q[1])]
				st.set_normal(Vector3.UP)
				st.set_uv(vv[1])
				st.add_vertex(vv[0])


static func _leaves(st: SurfaceTool, parent: Node3D) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _leaf_mat
	parent.add_child(mi)


static func palm(parent: Node3D, base: Vector3, h: float, lean: Vector3, rr: RandomNumberGenerator) -> Node3D:
	_res()
	var root := Node3D.new()
	parent.add_child(root)
	var pts := []
	var rad := []
	var n := 14
	for i in n:
		var t := float(i) / (n - 1)
		pts.append(base + Vector3(0, h * t, 0) + lean * h * 0.3 * t * t)
		rad.append(lerpf(0.21, 0.13, t) * (1.15 if i == 0 else 1.0))
	var tm := MeshInstance3D.new()
	tm.mesh = _tube(pts, rad, 10)
	tm.material_override = _trunk_mat
	root.add_child(tm)
	var top: Vector3 = pts[n - 1]
	var nf := rr.randi_range(9, 12)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in nf:
		var a := float(k) / nf * TAU + rr.randf_range(-0.2, 0.2)
		var d := Vector3(cos(a), rr.randf_range(-0.1, 0.45), sin(a)).normalized()
		_frond(top, d, rr.randf_range(2.3, 3.2), rr.randf_range(0.7, 1.1), st)
	for k in 2:
		var a := rr.randf() * TAU
		_frond(top + Vector3(0, -0.15, 0), Vector3(cos(a), -0.7, sin(a)).normalized(), 1.8, 0.3, st)
	_leaves(st, root)
	for k in rr.randi_range(3, 5):
		var a := rr.randf() * TAU
		var s := SphereMesh.new()
		s.radius = 0.13
		s.height = 0.26
		s.radial_segments = 10
		s.rings = 5
		var mi := MeshInstance3D.new()
		mi.mesh = s
		mi.material_override = _nut_mat
		mi.position = top + Vector3(cos(a) * 0.18, -0.2 - rr.randf() * 0.1, sin(a) * 0.18)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	return root


static func bush(parent: Node3D, p: Vector3, rr: RandomNumberGenerator) -> Node3D:
	_res()
	var root := Node3D.new()
	parent.add_child(root)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in rr.randi_range(6, 9):
		var a := rr.randf() * TAU
		_frond(p + Vector3(0, 0.05, 0), Vector3(cos(a), rr.randf_range(0.6, 1.2), sin(a)).normalized(), rr.randf_range(1.0, 1.6), 1.1, st)
	_leaves(st, root)
	return root
