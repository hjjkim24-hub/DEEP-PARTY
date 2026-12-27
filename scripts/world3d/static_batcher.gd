extends RefCounted
## 움직이지 않는 장식 메시를 재질별 · 구역별로 하나로 합쳐서 그리기 호출을 확 줄여요.
## (섬 하나에 MeshInstance3D 가 9천 개 넘게 있어서, 그림자까지 치면 프레임마다 2만 번 가까이 그렸음)
##
##   StaticBatcher.batch(root, owner_script_obj, cell)
##     root 의 바로 아래 자식 MeshInstance3D 중 안전한 것만 합침:
##       · 스크립트/자식 없음, 보임, 투명도·보이는 거리·인스턴스 셰이더 값 없음
##       · 재질이 StandardMaterial3D 이거나, vertex() 로 모양을 움직이지 않는 ShaderMaterial
##       · owner 의 스크립트 변수(배열 · 사전 포함)가 붙잡고 있지 않음 (나중에 움직이거나 바꾸는 것)
##     합친 메시는 원점에 놓으므로 월드 좌표를 쓰는 셰이더도 그대로 맞음.

const MIN_GROUP := 2


static var _rej := {}

static func batch(root: Node3D, owners: Array, cell: float = 18.0) -> Dictionary:
	var keep := {}
	for ow in owners:
		_collect_refs(ow, keep)
	var groups := {}       # key → [MeshInstance3D …]
	var mats := {}         # key → Material
	var shadow := {}       # key → cast_shadow
	var cand := 0
	var boxes: Array[AABB] = []      # 눈앞을 가릴 만한 소품 자리 (카메라가 피해 감)
	var found: Array = []      # [MeshInstance3D, root 기준 변환]
	_gather(root, Transform3D.IDENTITY, keep, found)
	for f in found:
		var mi: MeshInstance3D = f[0]
		var rx: Transform3D = f[1]
		var mesh: Mesh = mi.mesh
		var bb: AABB = rx * mesh.get_aabb()
		if bb.size.y > 0.35 and bb.get_longest_axis_size() < 7.0:
			boxes.append(bb)
		for si in mesh.get_surface_count():
			var mat: Material = mi.material_override
			if mat == null:
				mat = mi.get_surface_override_material(si)
			if mat == null:
				mat = mesh.surface_get_material(si)
			if mat == null or not _mat_ok(mat):
				var why := "null" if mat == null else (mat.get_class() + ":" + ((mat as ShaderMaterial).shader.resource_path if mat is ShaderMaterial and (mat as ShaderMaterial).shader else ""))
				_rej[why] = int(_rej.get(why, 0)) + 1
				continue
			var o := rx.origin
			var key := "%s|%d|%d|%d|%d" % [_sig(mat), int(mi.cast_shadow), mi.layers, floori(o.x / cell), floori(o.z / cell)]
			if not groups.has(key):
				groups[key] = []
				mats[key] = _shared_mat(mat)
				shadow[key] = mi.cast_shadow
			(groups[key] as Array).append([mi, si, mat, rx])
		cand += 1
	var merged := {}     # MeshInstance3D → 합쳐진 면 수
	var made := 0
	# 메시 자료는 여기(주 스레드)서 꺼내 두고, 무거운 합치기 계산은 여러 스레드로 나눠서 (로딩 단축)
	var jobs: Array = []
	var arr_cache := {}
	for key in groups:
		var items: Array = groups[key]
		if items.size() < MIN_GROUP:
			continue
		for it in items:
			it.append(_arrays_of((it[0] as MeshInstance3D).mesh, int(it[1]), arr_cache))
		jobs.append([key, items, []])
	var task := WorkerThreadPool.add_group_task(func(i: int) -> void:
		(jobs[i][2] as Array).append(_merge(jobs[i][1])), jobs.size(), -1, true, "batch merge")
	WorkerThreadPool.wait_for_group_task_completion(task)
	for jb in jobs:
		var key: String = jb[0]
		var items: Array = jb[1]
		var res = (jb[2] as Array)[0] if not (jb[2] as Array).is_empty() else null
		if res == null:
			continue
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, res[0], [], {}, res[1])
		var out := MeshInstance3D.new()
		out.mesh = am
		out.material_override = mats[key]
		out.cast_shadow = shadow[key]
		out.name = "Batched"
		root.add_child(out)
		made += 1
		for it in items:
			merged[it[0]] = int(merged.get(it[0], 0)) + 1
	# 모든 면이 합쳐진 것만 지움. 일부 면만 합쳐진 것은 합친 쪽에서 그 면을 빼야 하는데,
	# 그런 경우는 드물어서 _ok 단계에서 면이 하나인 것만 받도록 함
	var gone := 0
	var parents := {}
	for c in merged:
		var mi := c as MeshInstance3D
		if int(merged[c]) >= mi.mesh.get_surface_count():
			var par := mi.get_parent()
			if par != root:
				parents[par] = true
			par.remove_child(mi)
			mi.queue_free()
			gone += 1
	# 비어 버린 빈 껍데기 Node3D 정리
	for par in parents:
		var nd := par as Node
		while nd != root and is_instance_valid(nd) and nd.get_child_count() == 0:
			var up := nd.get_parent()
			up.remove_child(nd)
			nd.queue_free()
			nd = up
	var single := 0
	var sk := {}
	for key in groups:
		if (groups[key] as Array).size() < MIN_GROUP:
			single += 1
			var m0: Material = (groups[key] as Array)[0][2]
			var nm := m0.get_class() + ":" + ((m0 as ShaderMaterial).shader.resource_path if m0 is ShaderMaterial else "")
			sk[nm] = int(sk.get(nm, 0)) + 1
	return {"candidates": cand, "batches": made, "removed": gone, "meshes": arr_cache.size(), "boxes": boxes}


## 메시 자료 꺼내기. 그래픽카드에 올라간 걸 되읽는 일은 매번 그리기를 멈추고 기다려야 해서 아주 느림
## (장식 수천 개를 하나씩 되읽으면 맵 여는 데 몇 초씩 더 걸림)
##   · 같은 메시는 한 번만 읽음
##   · 상자 · 공 · 원기둥은 표준 크기 하나만 읽어 두고, 크기만 다르게 계산 → [표준 자료, 종류, 크기 값]
static func _arrays_of(mesh: Mesh, si: int, cache: Dictionary) -> Array:
	var cls := mesh.get_class()
	var key := ""
	var kind := ""
	var par := []
	var make := Callable()
	if cls == "BoxMesh":
		var b := mesh as BoxMesh
		if not b.add_uv2 and not b.flip_faces:
			key = "box%d,%d,%d" % [b.subdivide_width, b.subdivide_height, b.subdivide_depth]
			kind = "box"
			par = [b.size]
			make = func() -> Mesh:
				var u := BoxMesh.new()
				u.size = Vector3.ONE
				u.subdivide_width = b.subdivide_width
				u.subdivide_height = b.subdivide_height
				u.subdivide_depth = b.subdivide_depth
				return u
	elif cls == "SphereMesh":
		var b := mesh as SphereMesh
		if not b.add_uv2 and not b.flip_faces and not b.is_hemisphere:
			key = "sph%d,%d" % [b.radial_segments, b.rings]
			kind = "sph"
			par = [b.radius, b.height]
			make = func() -> Mesh:
				var u := SphereMesh.new()
				u.radius = 1.0
				u.height = 2.0
				u.radial_segments = b.radial_segments
				u.rings = b.rings
				return u
	elif cls == "CylinderMesh":
		var b := mesh as CylinderMesh
		if not b.add_uv2 and not b.flip_faces and b.height > 0.0:
			var ct := b.cap_top and b.top_radius > 0.0
			var cb := b.cap_bottom and b.bottom_radius > 0.0
			key = "cyl%d,%d,%s,%s" % [b.radial_segments, b.rings, ct, cb]
			kind = "cyl"
			par = [b.top_radius, b.bottom_radius, b.height, b.rings + 2, b.radial_segments + 1]
			make = func() -> Mesh:
				var u := CylinderMesh.new()
				u.top_radius = 1.0
				u.bottom_radius = 1.0
				u.height = 1.0
				u.radial_segments = b.radial_segments
				u.rings = b.rings
				u.cap_top = ct
				u.cap_bottom = cb
				return u
	if key == "":
		key = "%d:%d" % [mesh.get_instance_id(), si]
		if mesh is PrimitiveMesh:      # 다른 기본 도형은 설정 값이 같으면 같은 모양
			key = cls
			for p in mesh.get_property_list():
				if int(p["usage"]) & PROPERTY_USAGE_STORAGE and not _SKIP.has(p["name"]) and p["name"] != "material":
					key += "|" + str(mesh.get(p["name"]))
	if not cache.has(key):
		cache[key] = (make.call() as Mesh if make.is_valid() else mesh).surface_get_arrays(0 if make.is_valid() else si)
	return [cache[key], kind, par]


## 표준 크기 자료 → 원래 크기 자료 (작업 스레드에서)
static func _resize(src: Array) -> Array:
	var a: Array = src[0]
	var kind: String = src[1]
	if kind == "":
		return a
	var par: Array = src[2]
	var out := a.duplicate()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	if kind == "box":
		out[Mesh.ARRAY_VERTEX] = Transform3D(Basis.from_scale(par[0]), Vector3.ZERO) * v
	elif kind == "sph":
		var sc := Vector3(par[0], float(par[1]) * 0.5, par[0])
		out[Mesh.ARRAY_VERTEX] = Transform3D(Basis.from_scale(sc), Vector3.ZERO) * v
		if absf(sc.x - sc.y) > 0.0001:
			var n: PackedVector3Array = (a[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
			var inv := Vector3.ONE / sc
			for k in n.size():
				n[k] = (n[k] * inv).normalized()
			out[Mesh.ARRAY_NORMAL] = n
	elif kind == "cyl":
		var rt: float = par[0]
		var rb: float = par[1]
		var h: float = par[2]
		var side: int = int(par[3]) * int(par[4])      # 앞쪽 점들이 옆면, 그 뒤가 뚜껑
		var nv := v.duplicate()
		var n: PackedVector3Array = (a[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
		var ny := (rb - rt) / h
		for k in nv.size():
			var p := nv[k]
			var r := lerpf(rb, rt, p.y + 0.5)
			nv[k] = Vector3(p.x * r, p.y * h, p.z * r)
			if k < side and ny != 0.0:
				n[k] = Vector3(p.x, ny, p.z).normalized()
		out[Mesh.ARRAY_VERTEX] = nv
		out[Mesh.ARRAY_NORMAL] = n
	return out


## root 아래로 내려가며 후보 모으기. 중간 부모는 스크립트 없는 맨 Node3D 이고 아무도 붙잡고 있지 않을 때만 안으로 들어감
static func _gather(node: Node, xf: Transform3D, keep: Dictionary, out: Array) -> void:
	for c in node.get_children():
		if c is MeshInstance3D:
			if _ok(c as MeshInstance3D, keep):
				out.append([c, xf * (c as Node3D).transform])
		elif c.get_class() == "Node3D" and c.get_script() == null and not keep.has(c) \
				and (c as Node3D).visible and not (c as Node3D).top_level:
			_gather(c, xf * (c as Node3D).transform, keep, out)


static func _ok(mi: MeshInstance3D, keep: Dictionary) -> bool:
	if keep.has(mi) or mi.get_script() != null or mi.get_child_count() > 0 or not mi.visible or mi.top_level:
		return false
	if mi.mesh == null or mi.transparency > 0.0 or mi.visibility_range_end > 0.0 or mi.visibility_range_begin > 0.0:
		return false
	if mi.custom_aabb.size != Vector3.ZERO or mi.skeleton != NodePath("") and mi.skin != null:
		return false
	if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).get_blend_shape_count() > 0:
		return false
	# 면이 하나인 것만 (여러 면짜리는 일부만 합쳐져 두 번 그려질 수 있음)
	if mi.mesh.get_surface_count() != 1:
		return false
	if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES:
		return false
	return true


static var _shader_ok := {}

static func _mat_ok(m: Material) -> bool:
	if m.next_pass != null:
		return false
	if m is StandardMaterial3D:
		var sm := m as StandardMaterial3D
		return sm.billboard_mode == BaseMaterial3D.BILLBOARD_DISABLED and not sm.use_point_size
	if m is ShaderMaterial:
		var sh: Shader = (m as ShaderMaterial).shader
		if sh == null:
			return false
		var id := sh.get_instance_id()
		if not _shader_ok.has(id):
			var code := sh.code
			if code.find("uniform bool batched") >= 0:
				_shader_ok[id] = true
				return true
			# vertex() 가 있어도 VERTEX 를 바꾸지 않으면(월드 좌표만 계산) 괜찮음
			var vtx := ""
			var vi := code.find("void vertex")
			if vi >= 0:
				var fi := code.find("void fragment")
				vtx = code.substr(vi, (fi - vi) if fi > vi else -1)
			var re := RegEx.new()
			re.compile("\\b(VERTEX|POSITION|MODELVIEW_MATRIX|NORMAL)(\\.[xyzw]+)?\\s*[-+*/]?=[^=]")
			var moves := re.search(vtx) != null or vtx.find("INSTANCE_CUSTOM") >= 0
			# 로컬 좌표(VERTEX)를 그대로 무늬·색에 쓰면 합친 뒤 달라짐 → 월드 좌표로 바꾸는 것만 허용
			var rest := vtx.replace("MODEL_MATRIX * vec4(VERTEX, 1.0)", "").replace("MODEL_MATRIX*vec4(VERTEX,1.0)", "") \
					.replace("mat3(MODEL_MATRIX) * NORMAL", "").replace("MODEL_MATRIX * vec4(NORMAL, 0.0)", "")
			var ok := not moves and rest.find("VERTEX") < 0 and rest.find("NORMAL") < 0
			for bad in ["instance uniform", "NODE_POSITION", "skip_vertex_transform", "world_vertex_coords", "billboard"]:
				if code.find(bad) >= 0:
					ok = false
			_shader_ok[id] = ok
		return _shader_ok[id]
	return false


static var _sig_cache := {}
const _SKIP := {"albedo_color": true, "resource_name": true, "resource_path": true, "resource_local_to_scene": true,
	"script": true, "vertex_color_use_as_albedo": true, "vertex_color_is_srgb": true}

## 같은 모양으로 그려지는 재질끼리 같은 값. StandardMaterial3D 는 색(albedo_color)만 다른 건 같은 걸로 침 (색은 꼭짓점 색으로 구움)
static func _sig(m: Material) -> String:
	var id := m.get_instance_id()
	if _sig_cache.has(id):
		return _sig_cache[id]
	var parts := PackedStringArray([m.get_class()])
	if m is ShaderMaterial:
		parts.append(str((m as ShaderMaterial).shader.get_instance_id()))
		var pvb := _per_vertex_base(m)
		for u in RenderingServer.get_shader_parameter_list((m as ShaderMaterial).shader.get_rid()):
			var v = (m as ShaderMaterial).get_shader_parameter(u["name"])
			# 바탕색 · 축 방향 나뭇결은 꼭짓점 색으로 구우니 모양 비교에서 뺌
			if pvb and (u["name"] == "base" or (u["name"] == "grain" and _grain_code(v) >= 0.0)):
				continue
			parts.append("%s=%s" % [u["name"], str(v.get_instance_id()) if v is Object else str(v)])
	else:
		for p in m.get_property_list():
			if not (int(p["usage"]) & PROPERTY_USAGE_STORAGE) or _SKIP.has(p["name"]):
				continue
			var v = m.get(p["name"])
			parts.append("%s=%s" % [p["name"], str(v.get_instance_id()) if v is Object else str(v)])
		# 꼭짓점 색을 쓰는 재질인지는 구울 때 따로 처리하므로 모양에는 안 넣음
	var sg := str(hash("|".join(parts)))
	_sig_cache[id] = sg
	return sg


## 합친 메시가 쓸 재질: StandardMaterial3D 면 색을 꼭짓점 색으로 받도록 복사본
static func _batchable_shader(m: Material) -> bool:
	return m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.code.find("uniform bool batched") >= 0


## 바탕색 · 나뭇결을 꼭짓점 색으로 받을 수 있는 셰이더인지 (structure.gdshader)
static func _per_vertex_base(m: Material) -> bool:
	return _batchable_shader(m) and (m as ShaderMaterial).shader.code.find("uniform bool per_vertex_base") >= 0


## 축 방향 나뭇결이면 0.1 x / 0.5 y / 0.9 z, 아니면 -1
static func _grain_code(v: Variant) -> float:
	if v == null:
		return 0.9
	var g: Vector3 = (v as Vector3).normalized().abs()
	if g.x > 0.999:
		return 0.1
	if g.y > 0.999:
		return 0.5
	if g.z > 0.999:
		return 0.9
	return -1.0


static func _shared_mat(m: Material) -> Material:
	if _batchable_shader(m):
		var b := (m as ShaderMaterial).duplicate() as ShaderMaterial
		b.set_shader_parameter("batched", true)
		if _per_vertex_base(m):
			b.set_shader_parameter("per_vertex_base", true)
			b.set_shader_parameter("base_srgb", RenderingServer.get_rendering_device() == null)   # 호환 방식은 RenderingDevice 가 없음
		return b
	if not (m is StandardMaterial3D):
		return m
	var d := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
	d.albedo_color = Color.WHITE
	d.vertex_color_use_as_albedo = true
	d.vertex_color_is_srgb = true
	return d


## 원래 재질로 그렸을 때와 같은 색이 나오게 꼭짓점 색 계산 (sRGB 로 저장)
static func _bake_col(m: Material, vc: Variant) -> Color:
	var sm := m as StandardMaterial3D
	var lin := sm.albedo_color.srgb_to_linear()
	if sm.vertex_color_use_as_albedo and vc != null:
		var c: Color = vc
		var cl := c.srgb_to_linear() if sm.vertex_color_is_srgb else c
		lin = Color(lin.r * cl.r, lin.g * cl.g, lin.b * cl.b, lin.a * cl.a)
	var out := lin.linear_to_srgb()
	out.a = lin.a
	return out


## 여러 메시를 하나로 (계산만 함: 작업 스레드에서 돌아감) → [배열, 플래그] / 없으면 null
static func _merge(items: Array) -> Variant:
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var T := PackedFloat32Array()
	var C := PackedColorArray()
	var U := PackedVector2Array()
	var I := PackedInt32Array()
	var any_col := false
	var any_tan := false
	var any_uv := false
	var parts := []
	var std: bool = items[0][2] is StandardMaterial3D
	var bat: bool = _batchable_shader(items[0][2])
	var pvb: bool = _per_vertex_base(items[0][2])
	var U2 := PackedVector2Array()
	var C0 := PackedFloat32Array()
	var C1 := PackedFloat32Array()
	var C2 := PackedFloat32Array()
	var C3 := PackedFloat32Array()
	for it in items:
		var mi: MeshInstance3D = it[0]
		var a: Array = _resize(it[4])
		parts.append([it[3], a, it[2]])
		any_col = any_col or a[Mesh.ARRAY_COLOR] != null or std
		any_tan = any_tan or a[Mesh.ARRAY_TANGENT] != null
		any_uv = any_uv or a[Mesh.ARRAY_TEX_UV] != null
	for pt in parts:
		var xf: Transform3D = pt[0]
		var a: Array = pt[1]
		var nb := xf.basis.inverse().transposed()
		var flip := xf.basis.determinant() < 0.0
		var base := V.size()
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n = a[Mesh.ARRAY_NORMAL]
		V.append_array(xf * v)   # 한 번에 (엔진 안에서) 옮김 — 한 점씩 돌리면 느림
		var cnt := v.size()
		if n != null:
			var sc := xf.basis.get_scale()
			if absf(sc.x - sc.y) < 0.0005 and absf(sc.y - sc.z) < 0.0005 and absf(sc.x) > 0.00001:
				# 고르게 늘린 경우: 한 번에 돌리고 크기만 맞춤 (빠름)
				N.append_array(Transform3D(nb * absf(sc.x), Vector3.ZERO) * (n as PackedVector3Array))
			else:
				for k in cnt:
					N.append((nb * (n as PackedVector3Array)[k]).normalized())
		else:
			var up := PackedVector3Array()
			up.resize(cnt)
			up.fill(Vector3.UP)
			N.append_array(up)
		if any_tan:
			var t = a[Mesh.ARRAY_TANGENT]
			for k in v.size():
				if t != null:
					var tv := Vector3(t[k * 4], t[k * 4 + 1], t[k * 4 + 2])
					tv = (xf.basis * tv).normalized()
					T.append_array([tv.x, tv.y, tv.z, t[k * 4 + 3]])
				else:
					T.append_array([1.0, 0.0, 0.0, 1.0])
		if pvb:
			# 물체마다의 바탕색(sRGB 정수) + 나뭇결 축 → UV2
			var sm0 := pt[2] as ShaderMaterial
			var bv = sm0.get_shader_parameter("base")
			var bc0: Color = bv if bv is Color else Color(0.7, 0.68, 0.6)
			var gc := _grain_code(sm0.get_shader_parameter("grain"))
			var ax := 0 if gc < 0.3 and gc >= 0.0 else (1 if gc < 0.7 and gc >= 0.0 else 2)
			var u2 := Vector2(float(bc0.r8 * 256 + bc0.g8), float(bc0.b8 * 4 + ax))
			var u2a := PackedVector2Array()
			u2a.resize(cnt)
			u2a.fill(u2)
			U2.append_array(u2a)
		if any_col:
			var col = a[Mesh.ARRAY_COLOR]
			if std:
				var m0: Material = pt[2]
				if col == null:
					var bca := PackedColorArray()
					bca.resize(cnt)
					bca.fill(_bake_col(m0, null))
					C.append_array(bca)
				else:
					for k in v.size():
						C.append(_bake_col(m0, (col as PackedColorArray)[k]))
			elif col != null:
				C.append_array(col as PackedColorArray)
			else:
				var wa := PackedColorArray()
				wa.resize(cnt)
				wa.fill(Color.WHITE)
				C.append_array(wa)
		if any_uv:
			var uv = a[Mesh.ARRAY_TEX_UV]
			if uv != null:
				U.append_array(uv as PackedVector2Array)
			else:
				var za := PackedVector2Array()
				za.resize(cnt)
				U.append_array(za)
		if bat:
			var o := xf.origin
			var oid := fposmod(sin(o.dot(Vector3(12.9898, 78.233, 37.719))) * 43758.5453, 1.0)
			var bx := xf.basis.x
			var by := xf.basis.y
			var bz := xf.basis.z
			var b0 := C0.size()
			C0.resize(b0 + cnt * 4)
			C1.resize(b0 + cnt * 4)
			C2.resize(b0 + cnt * 4)
			C3.resize(b0 + cnt * 4)
			var nn: PackedVector3Array = n if n != null else PackedVector3Array()
			for k in cnt:
				var j := b0 + k * 4
				var vk := v[k]
				var ln: Vector3 = nn[k] if n != null else Vector3.UP
				C0[j] = vk.x; C0[j + 1] = vk.y; C0[j + 2] = vk.z; C0[j + 3] = oid
				C1[j] = bx.x; C1[j + 1] = bx.y; C1[j + 2] = bx.z; C1[j + 3] = ln.x
				C2[j] = by.x; C2[j + 1] = by.y; C2[j + 2] = by.z; C2[j + 3] = ln.y
				C3[j] = bz.x; C3[j + 1] = bz.y; C3[j + 2] = bz.z; C3[j + 3] = ln.z
		var idx = a[Mesh.ARRAY_INDEX]
		if idx != null:
			var ii: PackedInt32Array = idx
			if flip:
				for k in range(0, ii.size(), 3):
					I.append_array([base + ii[k], base + ii[k + 2], base + ii[k + 1]])
			elif base == 0:
				I.append_array(ii)
			else:
				var off := ii.duplicate()
				for k in off.size():
					off[k] += base
				I.append_array(off)
		else:
			for k in range(0, v.size(), 3):
				if flip:
					I.append_array([base + k, base + k + 2, base + k + 1])
				else:
					I.append_array([base + k, base + k + 1, base + k + 2])
	if V.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_NORMAL] = N
	if any_tan:
		arr[Mesh.ARRAY_TANGENT] = T
	if any_col:
		arr[Mesh.ARRAY_COLOR] = C
	if any_uv:
		arr[Mesh.ARRAY_TEX_UV] = U
	if pvb:
		arr[Mesh.ARRAY_TEX_UV2] = U2
	arr[Mesh.ARRAY_INDEX] = I
	var flags := 0
	if bat:
		arr[Mesh.ARRAY_CUSTOM0] = C0
		arr[Mesh.ARRAY_CUSTOM1] = C1
		arr[Mesh.ARRAY_CUSTOM2] = C2
		arr[Mesh.ARRAY_CUSTOM3] = C3
		var f := Mesh.ARRAY_CUSTOM_RGBA_FLOAT
		flags = (f << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (f << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) \
				| (f << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT) | (f << Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT)
	return [arr, flags]


## owner 의 스크립트 변수들이 붙잡고 있는 노드는 합치지 않음 (나중에 움직이거나 재질을 바꿀 수 있으니)
static func _collect_refs(owner: Object, out: Dictionary) -> void:
	for p in owner.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			_walk(owner.get(p["name"]), out, 0)


static func _walk(v: Variant, out: Dictionary, depth: int) -> void:
	if depth > 4:
		return
	if typeof(v) == TYPE_OBJECT and not is_instance_valid(v):
		return   # 이미 지워진 노드를 가리키던 변수
	if v is Node:
		out[v] = true
	elif v is Array:
		for e in v:
			_walk(e, out, depth + 1)
	elif v is Dictionary:
		for k in v:
			_walk(k, out, depth + 1)
			_walk(v[k], out, depth + 1)
