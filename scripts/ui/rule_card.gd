class_name RuleCard
extends Control
## 규칙 안내 카드: 가방 아이템 카드와 같은 모양 (바다빛 바탕 · 놋쇠 두 겹 테 · 모서리 꺾쇠 · 그림 · 이름 · 작은 설명)
## 화면 가운데보다 조금 위에 한 장 떠올랐다가 사라짐. 마우스는 막지 않음.

const CW := 330.0
const CH := 360.0

var _card: Control


func setup(icon: Texture2D, title: String, body: String) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card = Control.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.size = Vector2(CW, CH)
	_card.pivot_offset = _card.size * 0.5
	_card.draw.connect(_draw_card)
	add_child(_card)
	if icon:
		var art := HudStyle.tex(icon, Vector2(150, 150))
		art.position = Vector2((CW - 150) * 0.5, 36)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_card.add_child(art)
	var nm := HudStyle.label(title, 27, HudStyle.BONE_HI, HudStyle.SERIF)
	nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.size = Vector2(CW - 16, 36)
	nm.position = Vector2(8, 212)
	_card.add_child(nm)
	var sh := HudStyle.label(body, 20, Color(HudStyle.BONE, 0.85), HudStyle.SERIF)
	sh.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	sh.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sh.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sh.size = Vector2(CW - 36, 80)
	sh.position = Vector2(18, 262)
	_card.add_child(sh)


func _ready() -> void:
	_layout()
	resized.connect(_layout)
	modulate.a = 0.0
	_card.scale = Vector2.ONE * 0.85
	var t := create_tween().set_parallel()
	t.tween_property(self, "modulate:a", 1.0, 0.18)
	t.tween_property(_card, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _layout() -> void:
	_card.position = Vector2((size.x - CW) * 0.5, size.y * 0.37 - CH * 0.5)


func fade_out() -> void:
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.25)
	await t.finished
	queue_free()


func _draw_card() -> void:
	var c := _card
	var r := Rect2(Vector2.ZERO, c.size)
	for i in 5:
		c.draw_rect(r.grow(3.0 + i * 4.0), Color(HudStyle.BRASS, 0.05), true)
	var top := Color(0.06, 0.16, 0.18, 0.96)
	var bot := Color(0.02, 0.055, 0.065, 0.97)
	c.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, 0), r.end, Vector2(0, r.end.y)]), PackedColorArray([top, top, bot, bot]))
	var ctr := Vector2(c.size.x * 0.5, 110)
	for i in 6:
		c.draw_circle(ctr, 90.0 - i * 12.0, Color(0.35, 0.6, 0.62, 0.035 + i * 0.012))
	c.draw_line(Vector2(30, 202), Vector2(c.size.x - 30, 202), Color(HudStyle.BRASS, 0.35), 1.0)
	var m := Vector2(c.size.x * 0.5, 202)
	c.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -3), m + Vector2(3, 0), m + Vector2(0, 3), m + Vector2(-3, 0)]), Color(HudStyle.BRASS, 0.8))
	c.draw_rect(r, HudStyle.BRASS_HI, false, 1.5)
	c.draw_rect(r.grow(-5.0), Color(HudStyle.BRASS_HI, 0.35), false, 1.0)
	for q in [[Vector2(-4, -4), 1.0, 1.0], [Vector2(c.size.x + 4, -4), -1.0, 1.0], [Vector2(-4, c.size.y + 4), 1.0, -1.0], [Vector2(c.size.x + 4, c.size.y + 4), -1.0, -1.0]]:
		var p: Vector2 = q[0]
		c.draw_line(p, p + Vector2(q[1] * 20.0, 0), HudStyle.BRASS_HI, 2.0)
		c.draw_line(p, p + Vector2(0, q[2] * 20.0), HudStyle.BRASS_HI, 2.0)
