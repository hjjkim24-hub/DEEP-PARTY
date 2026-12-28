extends RefCounted
## 점검용: 화면에 실제로 그려진 것(칸 그림 · 색 · 표시 · 말 자리)을 글로 바꿔서 두 PC 가 똑같이 보이는지 비교


static func _mat(m: Material) -> String:
	if m == null:
		return "-"
	if m is ShaderMaterial:
		var sm := m as ShaderMaterial
		var out := [sm.shader.resource_path.get_file() if sm.shader else "?"]
		for u in ["icon_tex", "tile_color", "ink_color"]:
			var v = sm.get_shader_parameter(u)
			out.append(v.resource_path.get_file() if v is Texture2D else (v.to_html() if v is Color else str(v)))
		return "/".join(out)
	if m is BaseMaterial3D:
		return "col" + (m as BaseMaterial3D).albedo_color.to_html(false)
	return m.get_class()


static func sig(b: Node) -> Dictionary:
	var w = b.world
	var tiles := []
	for i in w.spaces.size():
		var sp: Dictionary = w.spaces[i]
		var s := String(sp["kind"]) + "|" + String(b._tile_mods.get(i, ""))
		if sp.has("top_mi"):
			var top := sp["top_mi"] as MeshInstance3D
			var body := sp["body_mi"] as MeshInstance3D
			s += "|%s|%s|%s%s|%s" % [_mat(top.material_override), _mat(body.material_override), top.is_visible_in_tree(), body.is_visible_in_tree(), str((sp["pos"] as Vector3).snapped(Vector3.ONE * 0.1))]
			var kind := String(b._tile_mods.get(i, sp["kind"]))
			if top.material_override != w._tile_top_mat(kind, sp.get("ship", false)):
				s += "|WRONG(%s)" % kind      # 칸이 하는 일과 그림이 다름
		s += "|badge" if w.coin_badges.has(i) else ""
		s += "|danger" if w._dangers.has(i) else ""
		tiles.append(s)
	var pawns := []
	for p in b._pawns:
		var n := p["node"] as Node3D
		pawns.append([int(p["slot"]), snappedf(n.position.x, 0.01), snappedf(n.position.z, 0.01), n.visible, bool(p.get("netted", false))])
	var pearls := []
	for t in b._pearl_marks:
		pearls.append([int(t), int(b._pearl_pot.get(t, 0)), str((b._pearl_marks[t][2] as Node).get("text")) if b._pearl_marks[t].size() > 2 and is_instance_valid(b._pearl_marks[t][2]) else ""])
	return {"tiles": tiles, "pawns": pawns, "pearls": pearls, "ship": w.on_ship, "vis": w.visible, "round": b._round, "label": b._round_label.text}


## 다른 것들 (빈 배열 = 똑같음)
static func diff(mine: Dictionary, host: Dictionary) -> Array:
	var out := []
	for i in (host["tiles"] as Array).size():
		if mine["tiles"][i] != host["tiles"][i]:
			out.append("tile %d: %s <> %s" % [i, mine["tiles"][i], host["tiles"][i]])
	for i in (host["pawns"] as Array).size():
		var a: Array = mine["pawns"][i]
		var h: Array = host["pawns"][i]
		if Vector2(a[1] - h[1], a[2] - h[2]).length() > 0.25 or a[3] != h[3] or a[4] != h[4]:
			out.append("pawn %s <> %s" % [a, h])
	for k in ["pearls", "ship", "vis", "round", "label"]:
		if str(mine[k]) != str(host[k]):
			out.append("%s: %s <> %s" % [k, str(mine[k]).left(160), str(host[k]).left(160)])
	return out


static func wrong(s: Dictionary) -> Array:
	var out := []
	for i in (s["tiles"] as Array).size():
		if "WRONG" in String(s["tiles"][i]):
			out.append("%d: %s" % [i, s["tiles"][i]])
	return out
