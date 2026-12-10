class_name RuleCard
extends Control
## 규칙 안내: 2:2 팀전 가방 창과 같은 모양.
##   화면 아래쪽 그라데이션 막 → 하단에 자간 넓은 제목 · 카드 한 장(그림 · 이름 · 짧은 설명 · 아래 금빛 글씨) · 그 아래 설명 한 줄.
##   아래에서 올라왔다가 사라짐. 마우스는 막지 않음.

const CW := 196.0     ## 가방 카드와 같은 크기
const CH := 262.0

var _shelf: Control
var _card: Control


func setup(icon: Texture2D, title: String, name_: String, short: String, foot: String, desc: String) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dim := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.01, 0.03, 0.04, 0.0))
	g.set_color(1, Color(0.01, 0.03, 0.04, 0.92))
	g.add_point(0.45, Color(0.01, 0.03, 0.04, 0.55))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 256
	dim.texture = gt
	dim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dim.stretch_mode = TextureRect.STRETCH_SCALE
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shelf = Control.new()
	_shelf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shelf)
	var t := HudStyle.label(title, 26, HudStyle.BONE_HI, HudStyle.SERIF)
	t.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var fv := FontVariation.new()
	fv.base_font = HudStyle.SERIF
	fv.spacing_glyph = 10
	t.add_theme_font_override("font", fv)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.name = "Title"
	_shelf.add_child(t)
	_card = Control.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.size = Vector2(CW, CH)
	_card.draw.connect(_draw_card)
	_shelf.add_child(_card)
	if icon:
		var art := HudStyle.tex(icon, Vector2(108, 108))
		art.position = Vector2((CW - 108) * 0.5, 26)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_card.add_child(art)
	var nm := HudStyle.label(name_, 17, HudStyle.BONE_HI, HudStyle.SERIF)
	nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.size = Vector2(CW - 16, 24)
	nm.position = Vector2(8, 142)
	_card.add_child(nm)
	var sh := HudStyle.label(short, 13, Color(HudStyle.BONE, 0.78), HudStyle.SERIF)
	sh.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	sh.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sh.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sh.size = Vector2(CW - 24, 40)
	sh.position = Vector2(12, 172)
	_card.add_child(sh)
	var wh := HudStyle.label(foot, 12, Color(HudStyle.BRASS_HI, 0.85), HudStyle.SERIF)
	wh.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	wh.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wh.size = Vector2(CW - 16, 18)
	wh.position = Vector2(8, CH - 30)
	_card.add_child(wh)
	var d := HudStyle.label(desc, 16, Color(HudStyle.BONE, 0.85), HudStyle.SERIF)
	d.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.name = "Desc"
	_shelf.add_child(d)


func _ready() -> void:
	_layout()
	resized.connect(_layout)
	_shelf.position.y += 120.0
	modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "modulate:a", 1.0, 0.16)
	tw.tween_property(_shelf, "position:y", _shelf.position.y - 120.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _layout() -> void:
	var vs := size
	_shelf.size = Vector2(vs.x, 430)
	_shelf.position = Vector2(0, vs.y - 474 + 52)      # 가방 창보다 버튼 줄만큼 아래 (버튼 없음)
	var t: Label = _shelf.get_node("Title")
	t.size = Vector2(vs.x, 34)
	t.position = Vector2(0, 0)
	_card.position = Vector2((vs.x - CW) * 0.5, 58 - 16.0)
	var d: Label = _shelf.get_node("Desc")
	d.size = Vector2(minf(820.0, vs.x - 80.0), 48)
	d.position = Vector2((vs.x - d.size.x) * 0.5, 58 + CH + 12)
	_card.queue_redraw()


func fade_out() -> void:
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.25)
	await tw.finished
	queue_free()


## 가방에서 고른 카드와 같은 그림: 바다빛 → 먹색 바탕 · 그림 뒤 둥근 빛 · 놋쇠 줄과 마름모 · 두 겹 테 · 모서리 꺾쇠
func _draw_card() -> void:
	var c := _card
	var r := Rect2(Vector2.ZERO, c.size)
	for i in 5:
		c.draw_rect(r.grow(3.0 + i * 4.0), Color(HudStyle.BRASS, 0.05), true)
	var top := Color(0.06, 0.16, 0.18, 0.96)
	var bot := Color(0.02, 0.055, 0.065, 0.97)
	c.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, 0), r.end, Vector2(0, r.end.y)]), PackedColorArray([top, top, bot, bot]))
	var ctr := Vector2(c.size.x * 0.5, 80)
	for i in 6:
		c.draw_circle(ctr, 64.0 - i * 9.0, Color(0.35, 0.6, 0.62, 0.035 + i * 0.012))
	c.draw_line(Vector2(24, 138), Vector2(c.size.x - 24, 138), Color(HudStyle.BRASS, 0.35), 1.0)
	var m := Vector2(c.size.x * 0.5, 138)
	c.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -3), m + Vector2(3, 0), m + Vector2(0, 3), m + Vector2(-3, 0)]), Color(HudStyle.BRASS, 0.8))
	c.draw_rect(r, HudStyle.BRASS_HI, false, 1.5)
	c.draw_rect(r.grow(-5.0), Color(HudStyle.BRASS_HI, 0.35), false, 1.0)
	for q in [[Vector2(-4, -4), 1.0, 1.0], [Vector2(c.size.x + 4, -4), -1.0, 1.0], [Vector2(-4, c.size.y + 4), 1.0, -1.0], [Vector2(c.size.x + 4, c.size.y + 4), -1.0, -1.0]]:
		var p: Vector2 = q[0]
		c.draw_line(p, p + Vector2(q[1] * 14.0, 0), HudStyle.BRASS_HI, 2.0)
		c.draw_line(p, p + Vector2(0, q[2] * 14.0), HudStyle.BRASS_HI, 2.0)
