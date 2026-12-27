extends RefCounted
## 둥근 도형(공 · 캡슐 · 원기둥)의 면 수를 실제 크기에 맞게 줄임.
## 고도의 공은 기본이 64×32 칸(삼각형 4,224 개)이라, 손톱만 한 구슬 · 따개비까지 그만큼 그려서
## 판 하나에 삼각형이 백만 개를 넘었음 (그림자까지 치면 프레임마다 4 백만). 화면에서는 차이가 안 보임.
##   · 화면에 처음 그려지기 전에 부르면 되읽기 비용이 없음
##   · 모양을 흔들거나 부풀리는 셰이더(물풀 · 천 …)를 쓰는 것은 건드리지 않음
##   · 일부러 각지게 만든 것(면 수가 이미 적은 것)은 그대로

const Batcher := preload("res://scripts/world3d/static_batcher.gd")


static func apply(root: Node) -> int:
	var big := {}        # Mesh → 가장 크게 쓰인 배율
	var skip := {}
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		var mesh: Mesh = null
		var s := 1.0
		if g is MeshInstance3D:
			mesh = (g as MeshInstance3D).mesh
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
			mesh = (g as MultiMeshInstance3D).multimesh.mesh
			s = 1.6
		elif g is CPUParticles3D:
			mesh = (g as CPUParticles3D).mesh
		if not (mesh is SphereMesh or mesh is CapsuleMesh or mesh is CylinderMesh):
			continue
		var mat: Material = g.material_override
		if mat == null and g is MeshInstance3D:
			mat = (g as MeshInstance3D).get_surface_override_material(0)
		if mat == null:
			mat = (mesh as PrimitiveMesh).material
		if mat is ShaderMaterial and not Batcher._mat_ok(mat):
			skip[mesh] = true
			continue
		var sc := g.global_transform.basis.get_scale().abs() if g.is_inside_tree() else Vector3.ONE
		big[mesh] = maxf(float(big.get(mesh, 0.0)), maxf(sc.x, maxf(sc.y, sc.z)) * s)
	var cut := 0
	for mesh in big:
		if skip.has(mesh):
			continue
		var k: float = big[mesh]
		if mesh is SphereMesh:
			var m := mesh as SphereMesh
			var seg := _segs(maxf(m.radius, m.height * 0.5) * k, 12, 30.0)
			if seg < m.radial_segments:
				m.radial_segments = seg
				cut += 1
			if seg / 2 < m.rings:
				m.rings = maxi(4, seg / (4 if m.is_hemisphere else 2))
		elif mesh is CapsuleMesh:
			var m := mesh as CapsuleMesh
			var seg := _segs(m.radius * k, 12, 34.0)
			if seg < m.radial_segments:
				m.radial_segments = seg
				cut += 1
			m.rings = mini(m.rings, clampi(seg / 4, 3, 8))
		else:
			var m := mesh as CylinderMesh
			if m.radial_segments < 10:
				continue
			var seg := _segs(maxf(m.top_radius, m.bottom_radius) * k, 12, 40.0)
			if seg < m.radial_segments:
				m.radial_segments = seg
				cut += 1
			m.rings = 0      # 옆면이 곧은 도형이라 중간 줄은 필요 없음
	return cut


## 반지름(m) → 둘레를 몇 조각으로 (4 의 배수)
static func _segs(r: float, lo: int, per_m: float) -> int:
	return clampi(int(ceil((lo + r * per_m) / 4.0)) * 4, lo, 64)
