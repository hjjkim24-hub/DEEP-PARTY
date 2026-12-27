extends RefCounted
## 바나나 껍질: 꼭지를 위로 하고 네 갈래로 벌어진 껍질 (겉은 노랑 · 안은 크림색)


static func make() -> Node3D:
	var root := Node3D.new()
	for inner in [false, true]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 4:
			_flap(st, k * TAU / 4.0 + (0.18 if k % 2 == 0 else -0.12), 0.78 if k % 2 == 0 else 0.66, 0.82 if inner else 1.0, -0.016 if inner else 0.0)
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.9, 0.5) if inner else Color(1.0, 0.78, 0.06)
		m.emission_enabled = true      # 그늘진 쪽도 회색이 아니라 노랗게 보이도록 살짝 밝힘
		m.emission = m.albedo_color
		m.emission_energy_multiplier = 0.45
		m.roughness = 0.55
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		root.add_child(mi)
	# 꼭지
	var stem := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 0.045
	cy.bottom_radius = 0.1
	cy.height = 0.24
	cy.radial_segments = 10
	stem.mesh = cy
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.86, 0.68, 0.12)
	sm.roughness = 0.6
	stem.material_override = sm
	stem.position = Vector3(0.02, 0.4, 0)
	stem.rotation.z = -0.18
	root.add_child(stem)
	var tip := MeshInstance3D.new()
	var ty := CylinderMesh.new()
	ty.top_radius = 0.05
	ty.bottom_radius = 0.05
	ty.height = 0.05
	ty.radial_segments = 10
	tip.mesh = ty
	var tm := StandardMaterial3D.new()
	tm.albedo_color = Color(0.3, 0.2, 0.08)
	tip.material_override = tm
	tip.position = Vector3(0.045, 0.53, 0)
	tip.rotation.z = -0.18
	root.add_child(tip)
	return root


## 껍질 한 갈래: 가운데 위에서 솟았다가 바깥으로 휘어 바닥에 닿고 끝이 살짝 들림
static func _flap(st: SurfaceTool, ang: float, reach: float, wide: float, lift: float) -> void:
	var rows := 10
	var cols := 4
	var pts := []
	for i in rows + 1:
		var t := float(i) / rows
		var r := 0.05 + reach * (t * 1.15 - 0.15 * t * t)
		var y := 0.32 * pow(1.0 - t, 1.5) + 0.03 + 0.07 * maxf(0.0, t - 0.75) * 4.0 * maxf(0.0, t - 0.75) * 4.0
		var w := (0.03 + 0.135 * pow(sin(PI * (0.12 + 0.88 * t)), 0.8)) * wide      # 끝은 뾰족하게
		var row := []
		for j in cols + 1:
			var s := float(j) / cols * 2.0 - 1.0
			row.append(Vector3(r, y - 0.05 * s * s * (1.0 - t * 0.5) + lift, w * s).rotated(Vector3.UP, ang))
		pts.append(row)
	for i in rows:
		for j in cols:
			for v: Vector3 in [pts[i][j], pts[i + 1][j], pts[i + 1][j + 1], pts[i][j], pts[i + 1][j + 1], pts[i][j + 1]]:
				st.add_vertex(v)
