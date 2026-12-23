class_name Gull
extends RefCounted
## 갈매기 (한 덩어리 메시 + 날개를 셰이더로 퍼덕임). 앞 = -Z, 날개 편 길이 약 1.6m
##   Gull.make(flap) : flap 0 = 활공(가끔만 까딱), 1 = 힘차게 날갯짓

const GullShader := preload("res://shaders/gull.gdshader")
const WHITE := Color(0.9, 0.9, 0.88)
const GREY := Color(0.46, 0.5, 0.55)
const BLACK := Color(0.045, 0.045, 0.055)
const BEAK := Color(0.9, 0.55, 0.08)

static var _mesh: ArrayMesh = null


static func make(flap := 1.0, speed := 8.0, phase := 0.0) -> MeshInstance3D:
	if _mesh == null:
		_mesh = _build()
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh
	var m := ShaderMaterial.new()
	m.shader = GullShader
	m.set_shader_parameter("flap", flap)
	m.set_shader_parameter("speed", speed)
	m.set_shader_parameter("phase", phase)
	mi.material_override = m
	return mi


static func _build() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 몸통: [z, 세로 반지름, 가로 반지름, 중심 높이] — 부채꼴 꽁지 → 통통한 배 → 목 → 머리
	var rings := [[0.5, 0.006, 0.12, 0.03], [0.4, 0.014, 0.085, 0.028], [0.3, 0.036, 0.055, 0.02], [0.18, 0.074, 0.078, 0.004], [0.05, 0.098, 0.1, -0.01],
		[-0.08, 0.1, 0.1, -0.008], [-0.19, 0.082, 0.082, 0.012], [-0.27, 0.062, 0.06, 0.04], [-0.33, 0.062, 0.058, 0.06], [-0.39, 0.052, 0.047, 0.064], [-0.435, 0.028, 0.024, 0.056]]
	_loft(st, rings, 14, func(z: float, up: float) -> Color:
		if z > 0.36:
			return WHITE
		return GREY if up > 0.45 and z > -0.14 and z < 0.3 else WHITE)
	# 부리: 살짝 아래로 굽음
	_loft(st, [[-0.425, 0.02, 0.016, 0.052], [-0.5, 0.014, 0.01, 0.046], [-0.545, 0.009, 0.006, 0.036], [-0.56, 0.001, 0.001, 0.024]], 8,
		func(_z: float, _up: float) -> Color: return BEAK)
	# 눈
	for sd: float in [-1.0, 1.0]:
		_loft(st, [[-0.392, 0.001, 0.001, 0.078], [-0.386, 0.008, 0.005, 0.078], [-0.376, 0.008, 0.005, 0.078], [-0.37, 0.001, 0.001, 0.078]], 6,
			func(_z: float, _up: float) -> Color: return BLACK, sd * 0.047)
	for sd: float in [-1.0, 1.0]:
		_wing(st, sd)
	return st.commit()


static func _loft(st: SurfaceTool, rings: Array, seg: int, col: Callable, cx := 0.0) -> void:
	for i in rings.size() - 1:
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		for k in seg:
			var p := []
			for q in [[a, k], [a, k + 1], [b, k + 1], [b, k]]:
				var r: Array = q[0]
				var an := TAU * float(q[1]) / seg
				var pos := Vector3(cx + cos(an) * float(r[2]), float(r[3]) + sin(an) * float(r[1]), float(r[0]))
				var n := Vector3(cos(an) / maxf(float(r[2]), 0.004), sin(an) / maxf(float(r[1]), 0.004), 0).normalized()
				p.append([pos, n, col.call(float(r[0]), sin(an))])
			for t in [0, 1, 2, 0, 2, 3]:
				st.set_normal(p[t][1])
				st.set_color(p[t][2])
				st.set_uv(Vector2(0, 0))
				st.add_vertex(p[t][0])


## 날개: 몸에서 손목까지는 앞으로, 손목부터 끝까지는 뒤로 젖혀진 뾰족한 날개. UV.x = 몸에서 잰 길이(m), UV.y = 좌우
static func _wing(st: SurfaceTool, sd: float) -> void:
	var span := 0.78
	var n := 14
	var chord_n := 5
	var pt := func(i: int, j: int, top: bool) -> Array:
		var t := float(i) / n
		var u := float(j) / chord_n                 # 0 앞날 → 1 뒷날
		var lead := lerpf(-0.13, -0.2, smoothstep(0.0, 0.42, t)) if t < 0.42 else lerpf(-0.2, 0.09, pow((t - 0.42) / 0.58, 1.25))
		var chord := lerpf(0.25, 0.215, t / 0.42) if t < 0.42 else lerpf(0.215, 0.018, pow((t - 0.42) / 0.58, 1.1))
		# 뒷날 깃털 끝이 살짝 들쭉날쭉
		if j == chord_n and t > 0.1 and t < 0.95:
			chord *= 1.0 + 0.07 * (1.0 if i % 2 == 0 else -0.4)
		var camber := sin(PI * pow(u, 0.7)) * 0.022 * (1.0 - t * 0.7)
		var thick := sin(PI * pow(u, 0.6)) * 0.012 * (1.0 - t * 0.8)
		var x := 0.05 + t * span
		var p := Vector3(x * sd, 0.045 + camber + (thick if top else -thick), lead + chord * u)
		var c := WHITE
		if t > 0.8:
			c = BLACK if not (t > 0.86 and t < 0.92 and u > 0.3) else WHITE
		elif top:
			c = WHITE if u > 0.9 else GREY
		return [p, c, Vector2(t * span, sd)]
	for top: bool in [true, false]:
		for i in n:
			for j in chord_n:
				var a: Array = pt.call(i, j, top)
				var b: Array = pt.call(i + 1, j, top)
				var c: Array = pt.call(i + 1, j + 1, top)
				var d: Array = pt.call(i, j + 1, top)
				var nn := ((c[0] as Vector3) - (a[0] as Vector3)).cross((b[0] as Vector3) - (d[0] as Vector3)).normalized()
				if (nn.y < 0.0) == top:
					nn = -nn
				for v in [a, b, c, a, c, d]:
					st.set_normal(nn)
					st.set_color(v[1])
					st.set_uv(v[2])
					st.add_vertex(v[0])
