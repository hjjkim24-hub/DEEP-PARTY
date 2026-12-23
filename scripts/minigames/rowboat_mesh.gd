class_name RowboatMesh
extends RefCounted
## 속이 파인 나무 나룻배. 앞(뱃머리) = -Z. 길이 3.7 · 폭 1.4
##   shell(): 바깥 · 안쪽 널판   rail(): 뱃전 테 (팀 색)   floor_y: 안쪽 바닥 높이

const BOW := -1.95
const STERN := 1.75
const N := 18          ## 앞뒤로 나눈 수
const S := 12          ## 단면을 나눈 수


static func _w(t: float) -> float:
	var a := 1.0 - minf(t / 0.55, 1.0)
	var w := 0.7 * pow(maxf(1.0 - a * a, 0.0), 0.75)
	if t > 0.55:
		w *= 1.0 - 0.28 * pow((t - 0.55) / 0.45, 2.0)
	return maxf(w, 0.02)


static func _top(t: float) -> float:
	return 0.44 + 0.26 * pow(1.0 - minf(t / 0.5, 1.0), 2.0) + 0.07 * pow(maxf(t - 0.6, 0.0) / 0.4, 2.0)


static func _bot(t: float) -> float:
	return -0.16 + 0.34 * pow(1.0 - minf(t / 0.32, 1.0), 2.0)


static func _pt(t: float, s: float, inset: float) -> Vector3:
	var w := maxf(_w(t) - inset, 0.004)
	var b := _bot(t) + inset * 1.6
	var y := lerpf(b, _top(t), pow(absf(s), 2.4))
	return Vector3(signf(s) * pow(absf(s), 0.75) * w, y, lerpf(BOW + inset * 1.5, STERN - inset, t))


## 바깥에서 봤을 때 앞면이 되게 감는 방향을 맞춰 네모 하나
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length() < 0.000001:
		n = (c - a).cross(d - a)
	if n.length() < 0.000001:
		return
	n = n.normalized()
	var order := [a, b, c, a, c, d]
	if n.dot(out) > 0.0:
		order = [a, c, b, a, d, c]
	else:
		n = -n
	for v: Vector3 in order:
		st.set_normal(n)
		st.set_uv(Vector2(v.z, v.y))
		st.add_vertex(v)


static func shell() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for inner: bool in [false, true]:
		var k := 0.055 if inner else 0.0
		for i in N:
			for j in S:
				var t0 := float(i) / N
				var t1 := float(i + 1) / N
				var s0 := -1.0 + 2.0 * j / S
				var s1 := -1.0 + 2.0 * (j + 1) / S
				var a := _pt(t0, s0, k)
				var c := _pt(t1, s1, k)
				var mid := (a + c) * 0.5
				var out := (mid - Vector3(0, 0.55, mid.z)).normalized() * (-1.0 if inner else 1.0)
				_quad(st, a, _pt(t0, s1, k), c, _pt(t1, s0, k), out)
	# 뒤판 (안팎)
	for j in S / 2:
		var s0 := float(j) / (S / 2)
		var s1 := float(j + 1) / (S / 2)
		for z: float in [0.0, 0.055]:
			var a := _pt(1.0, -s0, 0.0) - Vector3(0, 0, z)
			var b := _pt(1.0, s0, 0.0) - Vector3(0, 0, z)
			var c := _pt(1.0, s1, 0.0) - Vector3(0, 0, z)
			var d := _pt(1.0, -s1, 0.0) - Vector3(0, 0, z)
			_quad(st, a, b, c, d, Vector3(0, 0, 1.0 if z == 0.0 else -1.0))
	return st.commit()


static func rail() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sd: float in [-1.0, 1.0]:
		for i in N:
			var r := []
			for t: float in [float(i) / N, float(i + 1) / N]:
				var p := _pt(t, sd, 0.0)
				var o := Vector3(sd * 0.045, 0, 0)
				var n := Vector3(-sd * minf(0.075, absf(p.x)), 0, 0)
				r.append([p + o + Vector3(0, 0.035, 0), p + n + Vector3(0, 0.035, 0), p + o + Vector3(0, -0.06, 0), p + n + Vector3(0, -0.06, 0)])
			_quad(st, r[0][0], r[0][1], r[1][1], r[1][0], Vector3.UP)
			_quad(st, r[0][0], r[0][2], r[1][2], r[1][0], Vector3(sd, 0, -0.2))
			_quad(st, r[0][1], r[0][3], r[1][3], r[1][1], Vector3(-sd, 0, 0))
	var a := _pt(1.0, -1.0, 0.0)
	var b := _pt(1.0, 1.0, 0.0)
	for q in [[Vector3(0, 0.035, 0.04), Vector3(0, 0.035, -0.09), Vector3.UP], [Vector3(0, 0.035, 0.04), Vector3(0, -0.06, 0.04), Vector3.BACK], [Vector3(0, 0.035, -0.09), Vector3(0, -0.06, -0.09), Vector3.FORWARD]]:
		_quad(st, a + q[0], b + q[0], b + q[1], a + q[1], q[2])
	return st.commit()
