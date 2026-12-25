extends RefCounted
## 그래픽 준비 미리 끝내기.
## 그래픽카드는 어떤 물체 · 효과를 "처음" 그리는 순간 준비하느라 잠깐 멈춤 (주사위가 처음 뜰 때 · 폭발이 처음 터질 때 툭 끊기던 이유).
## 그래서 화면이 까만 동안 재질마다 하나씩, 카메라 정면 아주 먼 곳에 아주 작게(안 보이게) 몇 프레임 그려 둠.

const FRAMES := 8


## root 아래 모든 물체의 재질 + fx (따로 만든 효과 노드들, 여기로 옮겨 와서 같이 지움)
static func run(root: Node3D, cam: Camera3D, fx: Array = [], common := false) -> void:
	if DisplayServer.get_name() == "headless" or OS.get_environment("NOWARM") != "" or not is_instance_valid(root) or not root.is_inside_tree() or not is_instance_valid(cam):
		return
	var tree := root.get_tree()
	var hold := Node3D.new()
	root.add_child(hold)
	var seen := {}
	for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
		if fx.has(n) or n.get_parent() == hold:
			continue
		var g := n as GeometryInstance3D
		var key := ""
		var dup: GeometryInstance3D = null
		if g is MeshInstance3D and (g as MeshInstance3D).mesh != null:
			var mi := g as MeshInstance3D
			key = "m%d" % int(mi.cast_shadow)
			for i in mi.mesh.get_surface_count():
				var sm := mi.material_override if mi.material_override else mi.get_active_material(i)
				key += "," + _kind(sm) + _format(mi.mesh, i)
			if seen.has(key):
				continue
			var d := MeshInstance3D.new()
			d.mesh = mi.mesh
			d.material_override = mi.material_override
			for i in mi.mesh.get_surface_count():
				d.set_surface_override_material(i, mi.get_surface_override_material(i))
			dup = d
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null:
			var mm := (g as MultiMeshInstance3D).multimesh
			if mm.mesh == null:
				continue
			key = "mm%s%s%s,%s" % [mm.use_colors, mm.use_custom_data, _kind(g.material_override if g.material_override else mm.mesh.surface_get_material(0)), _format(mm.mesh, 0)]
			if seen.has(key):
				continue
			var d := MultiMeshInstance3D.new()
			d.multimesh = mm
			d.material_override = g.material_override
			dup = d
		elif g is CPUParticles3D and (g as CPUParticles3D).mesh != null:
			var cp := g as CPUParticles3D
			key = "p%s,%s" % [_kind(cp.material_override if cp.material_override else cp.mesh.surface_get_material(0)), _format(cp.mesh, 0)]
			if seen.has(key):
				continue
			var d := cp.duplicate(0) as CPUParticles3D
			for c in d.get_children():
				c.free()
			d.one_shot = false
			d.local_coords = true
			d.emitting = true
			dup = d
		else:
			continue
		seen[key] = true
		dup.visible = true
		hold.add_child(dup)
	if common:
		_common(hold)
	if OS.get_environment("MG_DEBUG") != "":
		print("PREWARM %d" % hold.get_child_count())
	for c: Node in fx:
		if is_instance_valid(c):
			c.reparent(hold, false)
	var t0 := Time.get_ticks_msec()
	for f in FRAMES:
		if OS.get_environment("MG_DEBUG") != "":
			print("PREWARM frame %d at %dms" % [f, Time.get_ticks_msec() - t0])
		if not is_instance_valid(hold) or not is_instance_valid(cam):
			return
		hold.global_transform = cam.global_transform * Transform3D(Basis().scaled(Vector3.ONE * 0.002), Vector3(0, 0, -minf(cam.far * 0.5, 500.0)))
		await tree.process_frame
	if is_instance_valid(hold):
		hold.queue_free()


## 그래픽 준비는 재질 하나하나가 아니라 "셰이더 종류 + 메시 자료 형식" 마다 한 번이면 됨 → 같은 종류는 하나만 그림
const _FLAGS := ["transparency", "blend_mode", "cull_mode", "depth_draw_mode", "no_depth_test", "shading_mode", "diffuse_mode", "specular_mode",
	"vertex_color_use_as_albedo", "vertex_color_is_srgb", "emission_enabled", "emission_operator", "normal_enabled", "rim_enabled", "clearcoat_enabled",
	"billboard_mode", "billboard_keep_scale", "uv1_triplanar", "texture_filter", "texture_repeat", "grow", "proximity_fade_enabled", "distance_fade_mode",
	"ao_enabled", "heightmap_enabled", "subsurf_scatter_enabled", "backlight_enabled", "refraction_enabled", "detail_enabled", "use_point_size", "fixed_size",
	"disable_receive_shadows", "disable_fog", "roughness_texture_channel", "metallic_texture_channel"]

static func _kind(m: Material) -> String:
	if m == null:
		return "0"
	if m is ShaderMaterial:
		return "s%d" % ((m as ShaderMaterial).shader.get_rid().get_id() if (m as ShaderMaterial).shader else 0)
	var parts := PackedStringArray([m.get_class()])
	if m is BaseMaterial3D:
		for f in _FLAGS:
			parts.append(str(m.get(f)))
	return "|".join(parts) + (_kind(m.next_pass) if m.next_pass else "")


static func _format(mesh: Mesh, i: int) -> String:
	if mesh is ArrayMesh:
		return "f%d" % (mesh as ArrayMesh).surface_get_format(i)
	return "f-prim"


## 보드에서 그때그때 만들어 쓰는 효과(빛줄기 · 고리 · 폭발 · 색종이 · 동전 …)의 재질 종류
static func _common(hold: Node3D) -> void:
	var mats: Array = []
	for add in [false, true]:
		for bill in [BaseMaterial3D.BILLBOARD_DISABLED, BaseMaterial3D.BILLBOARD_ENABLED, BaseMaterial3D.BILLBOARD_PARTICLES]:
			for vc in [false, true]:
				for cull in [BaseMaterial3D.CULL_BACK, BaseMaterial3D.CULL_DISABLED]:
					var m := StandardMaterial3D.new()
					m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if add else BaseMaterial3D.BLEND_MODE_MIX
					m.billboard_mode = bill
					m.vertex_color_use_as_albedo = vc
					m.cull_mode = cull
					mats.append(m)
	for em in [false, true]:
		for al in [false, true]:
			var m := StandardMaterial3D.new()
			m.emission_enabled = em
			if al:
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mats.append(m)
	var un := StandardMaterial3D.new()
	un.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mats.append(un)
	var sp := SphereMesh.new()
	sp.radial_segments = 6
	sp.rings = 3
	for m in mats:
		var mi := MeshInstance3D.new()
		mi.mesh = sp
		mi.material_override = m
		hold.add_child(mi)
		var mm := MultiMesh.new()            # 물보라 · 색종이는 여러 개를 한꺼번에 그리는 방식
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = sp
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D())
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = m
		hold.add_child(mmi)
