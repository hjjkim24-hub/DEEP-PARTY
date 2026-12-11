class_name RuleCard
extends Control
## 규칙 안내: 2:2 팀전 가방 창과 같은 분위기.
##   화면 아래쪽 그라데이션 막 → 하단에 자간 넓은 제목 · 가로로 긴 대화창(가방 카드와 같은 바탕 · 놋쇠 두 겹 테 · 모서리 꺾쇠) 안에 가운데 정렬 설명.
##   아래에서 올라왔다가 사라짐. 마우스는 막지 않음.

const BOX_H := 156.0

var _shelf: Control
var _box: Control


## light: 화면 아래쪽만 살짝 어둡게 (칸 고르기처럼 보드를 봐야 할 때)
func setup(title: String, text: String, light := false) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dim := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.01, 0.03, 0.04, 0.0))
	g.set_color(1, Color(0.01, 0.03, 0.04, 0.88 if light else 0.92))
	if light:
		g.add_point(0.62, Color(0.01, 0.03, 0.04, 0.0))
	else:
		g.add_point(0.45, Color(0.01, 0.03, 0.04, 0.55))      # 가방 창과 같은 막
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
	fv.spacing_glyph = 4
	t.add_theme_font_override("font", fv)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.name = "Title"
	_shelf.add_child(t)
	_box = Control.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.draw.connect(_draw_box)
	_shelf.add_child(_box)
	var l := HudStyle.label(text, 22, Color(HudStyle.BONE_HI, 0.95), HudStyle.SERIF)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("line_spacing", -4)
	l.name = "Text"
	_box.add_child(l)


func _ready() -> void:
	_layout()
	resized.connect(_layout)
	_shelf.position.y += 100.0
	modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "modulate:a", 1.0, 0.16)
	tw.tween_property(_shelf, "position:y", _shelf.position.y - 100.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _layout() -> void:
	var vs := size
	var bw := minf(900.0, vs.x - 160.0)
	_shelf.size = Vector2(vs.x, 52 + BOX_H)
	_shelf.position = Vector2(0, vs.y - 52 - BOX_H - 70)
	var t: Label = _shelf.get_node("Title")
	t.size = Vector2(vs.x, 34)
	t.position = Vector2(0, 0)
	_box.size = Vector2(bw, BOX_H)
	_box.position = Vector2((vs.x - bw) * 0.5, 52)
	var l: Label = _box.get_node("Text")
	l.size = Vector2(bw - 80, BOX_H - 16)      # 줄바꿈은 글 안의 줄바꿈 기호로 (자동 줄바꿈은 높이 계산이 틀어짐)
	l.position = Vector2(40, 8)
	_box.queue_redraw()


func fade_out() -> void:
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.25)
	await tw.finished
	queue_free()


func _draw_box() -> void:
	paint(_box)


## 가방 카드와 같은 그림을 가로로 길게: 바다빛 → 먹색 바탕 · 은은한 빛 · 두 겹 놋쇠 테 · 모서리 꺾쇠
##   (선택 창 RuleDialog 도 같은 그림)
static func paint(c: Control) -> void:
	var r := Rect2(Vector2.ZERO, c.size)
	for i in 5:
		c.draw_rect(r.grow(3.0 + i * 4.0), Color(HudStyle.BRASS, 0.05), true)
	var top := Color(0.06, 0.16, 0.18, 0.96)
	var bot := Color(0.02, 0.055, 0.065, 0.97)
	c.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, 0), r.end, Vector2(0, r.end.y)]), PackedColorArray([top, top, bot, bot]))
	c.draw_rect(r, HudStyle.BRASS_HI, false, 1.5)
	c.draw_rect(r.grow(-5.0), Color(HudStyle.BRASS_HI, 0.35), false, 1.0)
	for q in [[Vector2(-4, -4), 1.0, 1.0], [Vector2(c.size.x + 4, -4), -1.0, 1.0], [Vector2(-4, c.size.y + 4), 1.0, -1.0], [Vector2(c.size.x + 4, c.size.y + 4), -1.0, -1.0]]:
		var p: Vector2 = q[0]
		c.draw_line(p, p + Vector2(q[1] * 14.0, 0), HudStyle.BRASS_HI, 2.0)
		c.draw_line(p, p + Vector2(0, q[2] * 14.0), HudStyle.BRASS_HI, 2.0)
	# 위 테 가운데 작은 마름모
	var m := Vector2(c.size.x * 0.5, 0)
	c.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -4), m + Vector2(4, 0), m + Vector2(0, 4), m + Vector2(-4, 0)]), HudStyle.BRASS_HI)
