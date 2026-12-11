class_name DiceDrawer
extends Control
## 해변 레이스 주사위 고르기: 가방(BagDrawer)과 똑같이 화면 아래에서 올라오는 서랍.
##   카드 4 장(주사위 그림 · 이름 · 나오는 숫자 · 짧은 설명 · 숫자 키). 가져간 카드는 그 사람 색 테두리 + 이름.
##   내 차례: ← → / 1~4 고르기, SPACE 확정. 마우스로도 똑같이. 다른 사람 차례엔 보기만 (CPU 가 고르는 카드가 올라옴)

signal picked(k: int)

const CW := 196.0
const CH := 262.0

var ids: Array = []
var names: Array = []
var vals: Array = []
var shorts: Array = []
var longs: Array = []
var texs: Array = []
var sel := 0
var mine := false                 ## 지금 내가 고르는 차례인지
var taken := {}                   ## 칸 → [이름, 색]
var _cards: Array[Control] = []
var _desc: Label
var _turn: Label
var _pick_btn: Button
var _shelf: Control
var _closing := false


func setup(p_ids: Array, p_names: Array, p_vals: Array, p_shorts: Array, p_longs: Array, p_texs: Array) -> void:
	ids = p_ids
	names = p_names
	vals = p_vals
	shorts = p_shorts
	longs = p_longs
	texs = p_texs
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	# 아래로 갈수록 어두워지는 막 (가방과 같음)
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
	var title := HudStyle.label(tr("PICK YOUR DIE"), 26, HudStyle.BONE_HI, HudStyle.SERIF)
	var fv := FontVariation.new()
	fv.base_font = HudStyle.SERIF
	fv.spacing_glyph = 10
	title.add_theme_font_override("font", fv)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.name = "Title"
	_shelf.add_child(title)
	for k in ids.size():
		var c := _make_card(k)
		_shelf.add_child(c)
		_cards.append(c)
	_desc = HudStyle.label("", 16, Color(HudStyle.BONE, 0.85), HudStyle.SERIF)
	_desc.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_shelf.add_child(_desc)
	var bar := HBoxContainer.new()
	bar.name = "Keys"
	bar.add_theme_constant_override("separation", 26)
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_shelf.add_child(bar)
	_turn = HudStyle.label("", 18, HudStyle.BRASS_HI, HudStyle.SERIF)
	_turn.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_turn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(_turn)
	_pick_btn = HudStyle.key_button("SPACE", tr("PICK"), true)
	_pick_btn.pressed.connect(func() -> void: _pick())
	bar.add_child(_pick_btn)
	bar.add_child(HudStyle.key_hint("← →", tr("CHOOSE")))
	sel = 0
	_select(0, false)
	set_turn("", false)


func _ready() -> void:
	_layout()
	resized.connect(_layout)
	_shelf.position.y += 120.0
	modulate.a = 0.0
	var t := create_tween().set_parallel()
	t.tween_property(self, "modulate:a", 1.0, 0.16)
	t.tween_property(_shelf, "position:y", _shelf.position.y - 120.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	Audio.play("toast")


func _layout() -> void:
	var vs := size
	var n := _cards.size()
	var gap := 26.0
	var total := n * CW + (n - 1) * gap
	_shelf.size = Vector2(vs.x, 430)
	_shelf.position = Vector2(0, vs.y - 474)
	var title: Label = _shelf.get_node("Title")
	title.size = Vector2(vs.x, 34)
	title.position = Vector2(0, 0)
	for k in n:
		var c := _cards[k]
		c.position = Vector2((vs.x - total) * 0.5 + k * (CW + gap), 58 + (-16.0 if k == sel else 0.0))
	_desc.size = Vector2(minf(820.0, vs.x - 80.0), 48)
	_desc.position = Vector2((vs.x - _desc.size.x) * 0.5, 58 + CH + 12)
	var bar: Control = _shelf.get_node("Keys")
	bar.size = Vector2(vs.x, 40)
	bar.position = Vector2(0, 58 + CH + 66)
	for c in _cards:
		c.queue_redraw()


func _make_card(k: int) -> Control:
	var c := Button.new()
	c.focus_mode = Control.FOCUS_NONE
	c.size = Vector2(CW, CH)
	c.custom_minimum_size = c.size
	c.pivot_offset = c.size * 0.5
	for s in ["normal", "hover", "pressed", "focus", "disabled"]:
		c.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	c.set_meta("slot", k)
	c.draw.connect(_draw_card.bind(c))
	c.mouse_entered.connect(func() -> void:
		if mine and not taken.has(k) and sel != k:
			_select(k))
	c.pressed.connect(func() -> void:
		if not mine or taken.has(k):
			return
		if sel == k:
			_pick()
		else:
			_select(k))
	var art := HudStyle.tex(texs[k], Vector2(118, 118))
	art.position = Vector2((CW - 118) * 0.5, 20)
	art.name = "Art"
	c.add_child(art)
	var nm := HudStyle.label(String(names[k]), 17, HudStyle.BONE_HI, HudStyle.SERIF)
	nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.size = Vector2(CW - 16, 24)
	nm.position = Vector2(8, 142)
	c.add_child(nm)
	var vl := HudStyle.label(String(vals[k]), 22, HudStyle.GOLD_NUM, HudStyle.OLD)
	vl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vl.size = Vector2(CW - 16, 30)
	vl.position = Vector2(8, 168)
	c.add_child(vl)
	var sh := HudStyle.label(String(shorts[k]), 13, Color(HudStyle.BONE, 0.78), HudStyle.SERIF)
	sh.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	sh.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sh.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sh.size = Vector2(CW - 24, 34)
	sh.position = Vector2(12, 200)
	sh.name = "Short"
	c.add_child(sh)
	var own := HudStyle.label("", 15, HudStyle.BONE_HI, HudStyle.SERIF)
	own.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	own.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	own.size = Vector2(CW - 16, 20)
	own.position = Vector2(8, CH - 30)
	own.name = "Owner"
	c.add_child(own)
	var key := HudStyle.label(str(k + 1), 13, HudStyle.BONE_HI, HudStyle.SERIF)
	key.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.size = Vector2(20, 20)
	key.position = Vector2(10, 9)
	c.add_child(key)
	return c


func _draw_card(c: Button) -> void:
	var k: int = c.get_meta("slot")
	var r := Rect2(Vector2.ZERO, c.size)
	var gone := taken.has(k)
	var on := k == sel and not gone
	if on:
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
	# 테: 가져간 카드는 그 사람 색, 고른 카드는 밝은 놋쇠
	var line := HudStyle.BRASS_HI if on else Color(HudStyle.BRASS, 0.65)
	if gone:
		line = taken[k][1]
	c.draw_rect(r, line, false, 2.0 if (on or gone) else 1.0)
	c.draw_rect(r.grow(-5.0), Color(line, 0.35), false, 1.0)
	var kr := Rect2(10, 9, 20, 20)
	c.draw_rect(kr, Color(0, 0, 0, 0.5), true)
	c.draw_rect(kr, Color(HudStyle.BRASS, 0.8), false, 1.0)
	if on:
		for q in [[Vector2(-4, -4), 1.0, 1.0], [Vector2(c.size.x + 4, -4), -1.0, 1.0], [Vector2(-4, c.size.y + 4), 1.0, -1.0], [Vector2(c.size.x + 4, c.size.y + 4), -1.0, -1.0]]:
			var p: Vector2 = q[0]
			c.draw_line(p, p + Vector2(q[1] * 14.0, 0), HudStyle.BRASS_HI, 2.0)
			c.draw_line(p, p + Vector2(0, q[2] * 14.0), HudStyle.BRASS_HI, 2.0)


## 아래 줄: "○○ 님이 고르는 중 (2등)" + 내 차례면 고르기 버튼이 켜짐
func set_turn(text: String, p_mine: bool) -> void:
	mine = p_mine
	_turn.text = text
	_pick_btn.visible = mine
	_shelf.get_node("Keys").get_child(2).visible = mine
	if mine and taken.has(sel):
		for k in ids.size():
			if not taken.has(k):
				_select(k, false)
				break
	for c in _cards:
		c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if mine else Control.CURSOR_ARROW


func show_pick(k: int) -> void:
	_select(k)


func mark_taken(k: int, who: String, col: Color) -> void:
	taken[k] = [who, col]
	var c := _cards[k]
	var own: Label = c.get_node("Owner")
	own.text = who
	own.add_theme_color_override("font_color", col.lightened(0.25))
	var art: Control = c.get_node("Art")
	art.pivot_offset = art.size * 0.5
	var t := create_tween()
	t.tween_property(art, "scale", Vector2.ONE * 1.15, 0.08)
	t.tween_property(art, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK)
	(c.get_node("Short") as Control).modulate.a = 0.45
	Audio.play("equip")
	_select(sel, false)


func _select(k: int, sound := true) -> void:
	k = clampi(k, 0, ids.size() - 1)
	if sound and k != sel:
		Audio.play("tick")
	sel = k
	_desc.text = String(longs[k])
	for i in _cards.size():
		var c := _cards[i]
		var y := 58.0 + (-16.0 if i == sel and not taken.has(i) else 0.0)
		create_tween().tween_property(c, "position:y", y, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		c.queue_redraw()


func _step(d: int) -> void:
	var k := sel
	for i in ids.size():
		k = posmod(k + d, ids.size())
		if not taken.has(k):
			_select(k)
			return


func _pick() -> void:
	if _closing or not mine or taken.has(sel):
		return
	mine = false
	picked.emit(sel)


func close() -> void:
	if _closing:
		return
	_closing = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := create_tween().set_parallel()
	t.tween_property(self, "modulate:a", 0.0, 0.16)
	t.tween_property(_shelf, "position:y", _shelf.position.y + 90.0, 0.18)
	t.chain().tween_callback(queue_free)


func _input(event: InputEvent) -> void:
	if _closing or not mine:
		return
	var ke := event as InputEventKey
	if ke == null or not ke.pressed or ke.echo:
		return
	var handled := true
	match ke.keycode:
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
			_pick()
		KEY_LEFT, KEY_A:
			_step(-1)
		KEY_RIGHT, KEY_D:
			_step(1)
		KEY_1, KEY_2, KEY_3, KEY_4:
			var k := int(ke.keycode - KEY_1)
			if k < ids.size() and not taken.has(k):
				if k == sel:
					_pick()
				else:
					_select(k)
		_:
			handled = false
	if handled:
		get_viewport().set_input_as_handled()
