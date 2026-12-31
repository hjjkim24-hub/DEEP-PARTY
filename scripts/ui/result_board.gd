class_name ResultBoard
extends Control
## 결과 창 (미니게임 결과 · 최종 순위): 설명창(RuleCard)과 같은 바다빛 판 + 두 겹 놋쇠 테.
##   제목 → 순위마다 한 줄 (순위 숫자 · 말 · 이름 · 동전/하트 …) → 아래 버튼들.
##   1등 줄은 놋쇠빛으로 은은하게 빛나고, 줄이 하나씩 차례로 나타남.
##   rows: [{rank, color, look, name, me, cells: [[그림, 글], …]}]

const PieceDraw := preload("res://scripts/background/piece_draw.gd")
const ROW_H := 66.0

var rows: Array = []
var buttons: HBoxContainer
var _box: Control
var _title: Label
var _sub: Label
var _col: VBoxContainer


func setup(title: String, sub: String, list: Array, width := 760.0, dim_a := 0.62) -> void:
	rows = list
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	draw.connect(func() -> void: draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.03, 0.04, dim_a)))
	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_col = VBoxContainer.new()
	_col.alignment = BoxContainer.ALIGNMENT_CENTER
	_col.add_theme_constant_override("separation", 14)
	_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(_col)
	if sub != "":
		_sub = _label(sub, 19, Color(HudStyle.BRASS_HI, 0.9), 4)
		_col.add_child(_sub)
	_title = _label(title, 46, HudStyle.BONE_HI, 8)
	_title.add_theme_constant_override("shadow_outline_size", 10)
	_col.add_child(_title)
	# 제목 아래 가는 놋쇠 선 + 마름모
	var rule := Control.new()
	rule.custom_minimum_size = Vector2(width, 20)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule.draw.connect(func() -> void:
		var c := rule.size * Vector2(0.5, 0.35)
		for sg: float in [-1.0, 1.0]:
			rule.draw_polyline_colors(PackedVector2Array([c + Vector2(sg * 18, 0), c + Vector2(sg * width * 0.42, 0)]), PackedColorArray([Color(HudStyle.BRASS, 0.9), Color(HudStyle.BRASS, 0.0)]), 1.5)
		rule.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -5), c + Vector2(5, 0), c + Vector2(0, 5), c + Vector2(-5, 0)]), HudStyle.BRASS_HI))
	_col.add_child(rule)
	_box = Control.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.custom_minimum_size = Vector2(width, rows.size() * ROW_H + 28.0)
	_box.draw.connect(func() -> void: RuleCard.paint(_box))
	_col.add_child(_box)
	for i in rows.size():
		_box.add_child(_row(i, width))
	buttons = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buttons.custom_minimum_size = Vector2(0, 64)
	_col.add_child(buttons)


func _label(text: String, fs: int, col: Color, gap: int) -> Label:
	var l := HudStyle.label(text, fs, col, HudStyle.SERIF)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var fv := FontVariation.new()
	fv.base_font = HudStyle.SERIF
	fv.spacing_glyph = gap
	l.add_theme_font_override("font", fv)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_meta("pirate_done", true)
	return l


func _row(i: int, width: float) -> Control:
	var d: Dictionary = rows[i]
	var first := int(d["rank"]) == 1
	var c := Control.new()
	c.name = "Row%d" % i
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.position = Vector2(14, 14 + i * ROW_H)
	c.size = Vector2(width - 28, ROW_H)
	c.draw.connect(func() -> void:
		var w := c.size.x
		if first:
			c.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, ROW_H), Vector2(0, ROW_H)]),
				PackedColorArray([Color(HudStyle.BRASS, 0.26), Color(HudStyle.BRASS, 0.03), Color(HudStyle.BRASS, 0.03), Color(HudStyle.BRASS, 0.26)]))
		if i > 0:
			c.draw_line(Vector2(16, 0), Vector2(w - 16, 0), Color(HudStyle.BRASS, 0.18), 1.0)
		if bool(d.get("me", false)):      # 내 줄: 왼쪽에 놋쇠 띠
			c.draw_rect(Rect2(0, 8, 3, ROW_H - 16), HudStyle.BRASS_HI)
		HudStyle.glow(c, Vector2(104, ROW_H * 0.52), 34.0, Color(d["color"], 0.3))
		PieceDraw.draw_pawn_real(c, Vector2(104, ROW_H - 9.0), 46.0, d["color"], 1.0, d.get("look", {})))
	var rk := HudStyle.label(str(int(d["rank"])), 34 if first else 28, HudStyle.BRASS_HI if first else Color(HudStyle.BONE, 0.7), HudStyle.OLD)
	rk.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	rk.set_meta("pirate_done", true)
	rk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rk.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rk.position = Vector2(18, 0)
	rk.size = Vector2(46, ROW_H)
	c.add_child(rk)
	var nm := HudStyle.label(String(d["name"]), 25 if first else 23, HudStyle.BONE_HI if first else Color(HudStyle.BONE, 0.9), HudStyle.SERIF)
	nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	nm.set_meta("pirate_done", true)
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nm.clip_text = true
	nm.position = Vector2(150, 0)
	var cells: Array = d.get("cells", [])
	nm.size = Vector2(c.size.x - 160 - cells.size() * 116, ROW_H)
	c.add_child(nm)
	for k in cells.size():
		var x := c.size.x - 20.0 - (cells.size() - k) * 116.0
		var ic := HudStyle.tex(cells[k][0], Vector2(30, 30))
		ic.position = Vector2(x + 14, (ROW_H - 30) * 0.5)
		c.add_child(ic)
		var tx := HudStyle.label(String(cells[k][1]), 25, HudStyle.GOLD_NUM, HudStyle.OLD)
		tx.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		tx.set_meta("pirate_done", true)
		tx.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tx.position = Vector2(x + 54, 0)
		tx.size = Vector2(64, ROW_H)
		c.add_child(tx)
	return c


## 아래 버튼 (단추 키를 누르면 눌림)
func add_button(key: String, text: String, main: bool, cb: Callable) -> Button:
	var b := HudStyle.key_button(key, text, main)
	b.size_flags_vertical = Control.SIZE_SHRINK_END
	b.pressed.connect(cb)
	b.set_meta("code", {"SPACE": KEY_SPACE, "ESC": KEY_ESCAPE, "R": KEY_R, "L": KEY_L}.get(key, 0))
	buttons.add_child(b)
	return b


func add_note(text: String) -> void:
	buttons.add_child(_label(text, 20, Color(HudStyle.BRASS_HI, 0.9), 1))


## 그 자리(slot) 줄의 왼쪽 가운데 (감정 표현을 띄울 곳)
func spot(slot: int) -> Vector2:
	for i in rows.size():
		if int(rows[i].get("slot", -1)) == slot:
			return (_box.get_node("Row%d" % i) as Control).global_position + Vector2(0, ROW_H * 0.5)
	return Vector2.INF


## 버튼 아래 한 줄 (누가 한 판 더 하고 싶은지 등). 비어 있어도 자리를 차지해서 글이 떠도 창이 안 움직임
func add_line() -> Label:
	var l := _label("", 20, Color(HudStyle.BRASS_HI, 0.9), 1)
	l.custom_minimum_size = Vector2(0, 30)
	_col.add_child(l)
	return l


func _unhandled_key_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey) or not ev.pressed or ev.echo or Time.get_ticks_msec() - _born < 900:      # 막 뜬 순간엔 안 눌림 (주사위 굴리던 손가락에 바로 닫히지 않게)
		return
	for b in buttons.get_children():
		if b is Button and int(b.get_meta("code", 0)) == (ev as InputEventKey).keycode and not (b as Button).disabled:
			get_viewport().set_input_as_handled()
			(b as Button).pressed.emit()
			return


var _born := 0


func _ready() -> void:
	_born = Time.get_ticks_msec()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)
	for i in rows.size():
		var c: Control = _box.get_node("Row%d" % i)
		c.modulate.a = 0.0
		var x := c.position.x
		c.position.x = x - 26.0
		var tw := create_tween()
		tw.tween_interval(0.15 + i * 0.12)
		tw.tween_property(c, "modulate:a", 1.0, 0.2)
		tw.parallel().tween_property(c, "position:x", x, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
