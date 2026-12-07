class_name BagDrawer
extends Control

const Rules := preload("res://scripts/board/rules.gd")
## 가방: 화면 아래에서 올라오는 서랍. 카드 3 장(그림 · 이름 · 설명 · 언제 쓰는지 · 숫자 키)
##   ← → / 1 2 3 고르기, SPACE 사용, G 팀원에게 주기, ESC 닫기. 마우스로도 똑같이.

signal use_item(k: int)
signal give_item(k: int)
signal closed

const CW := 196.0
const CH := 262.0

var items: Array = []
var usable: Array = []            ## 칸마다 지금 쓸 수 있는지
var can_give := false
var sel := 0
var item_tex: Dictionary
var _cards: Array[Control] = []
var _desc: Label
var _use_btn: Button
var _give_btn: Button
var _shelf: Control
var _closing := false


func setup(p_items: Array, p_usable: Array, p_can_give: bool, tex: Dictionary) -> void:
	items = p_items
	usable = p_usable
	can_give = p_can_give
	item_tex = tex
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	# 아래로 갈수록 어두워지는 막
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
	# 제목: ── 가 방 ── 2 / 3
	var title := HudStyle.label(tr("BAG"), 26, HudStyle.BONE_HI, HudStyle.SERIF)
	var fv := FontVariation.new()
	fv.base_font = HudStyle.SERIF
	fv.spacing_glyph = 10
	title.add_theme_font_override("font", fv)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.name = "Title"
	_shelf.add_child(title)
	var cnt := HudStyle.label("%d / %d" % [items.size(), Rules.BAG_SIZE], 15, Color(HudStyle.BRASS, 0.9), HudStyle.OLD)
	cnt.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	cnt.name = "Count"
	_shelf.add_child(cnt)
	for k in Rules.BAG_SIZE:
		var c := _make_card(k)
		_shelf.add_child(c)
		_cards.append(c)
	_desc = HudStyle.label("", 16, Color(HudStyle.BONE, 0.85), HudStyle.SERIF)
	_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_shelf.add_child(_desc)
	var bar := HBoxContainer.new()
	bar.name = "Keys"
	bar.add_theme_constant_override("separation", 26)
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_shelf.add_child(bar)
	_use_btn = HudStyle.key_button("SPACE", tr("USE"), true)
	_use_btn.pressed.connect(func() -> void: _use())
	bar.add_child(_use_btn)
	_give_btn = HudStyle.key_button("G", tr("GIVE TO TEAMMATE"), false)
	_give_btn.pressed.connect(func() -> void: _give())
	_give_btn.visible = can_give
	bar.add_child(_give_btn)
	bar.add_child(HudStyle.key_hint("← →", tr("CHOOSE")))
	var close := HudStyle.key_button("ESC", tr("CLOSE"), false)
	close.set_meta("sfx", "back")
	close.pressed.connect(func() -> void: _close())
	bar.add_child(close)
	sel = 0
	_select(0, false)


func _ready() -> void:
	_layout()
	resized.connect(_layout)
	# 아래에서 올라옴
	_shelf.position.y += 120.0
	modulate.a = 0.0
	var t := create_tween().set_parallel()
	t.tween_property(self, "modulate:a", 1.0, 0.16)
	t.tween_property(_shelf, "position:y", _shelf.position.y - 120.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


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
	var cnt: Label = _shelf.get_node("Count")
	cnt.size = Vector2(60, 20)
	cnt.position = Vector2(vs.x * 0.5 + total * 0.5 - 60, 8)
	for k in n:
		var c := _cards[k]
		c.position = Vector2((vs.x - total) * 0.5 + k * (CW + gap), 58 + (-16.0 if k == sel else 0.0))
	_desc.size = Vector2(minf(820.0, vs.x - 80.0), 48)
	_desc.position = Vector2((vs.x - _desc.size.x) * 0.5, 58 + CH + 12)
	var bar: Control = _shelf.get_node("Keys")
	bar.size = Vector2(vs.x, 40)
	bar.position = Vector2(0, 58 + CH + 66)
	_shelf.queue_redraw()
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
		if k < items.size() and sel != k:
			_select(k))
	c.pressed.connect(func() -> void:
		if k >= items.size():
			return
		if sel == k:
			_use()
		else:
			_select(k))
	if k >= items.size():
		c.disabled = true
		c.mouse_default_cursor_shape = Control.CURSOR_ARROW
		var e := HudStyle.label(tr("EMPTY"), 14, Color(HudStyle.BRASS, 0.4), HudStyle.SERIF)
		e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		e.size = Vector2(CW, 20)
		e.position = Vector2(0, CH * 0.5 + 18)
		c.add_child(e)
		return c
	var id := String(items[k])
	var info: Dictionary = Rules.ITEMS.get(id, {})
	var art := HudStyle.tex(item_tex.get(id), Vector2(108, 108))
	art.position = Vector2((CW - 108) * 0.5, 26)
	art.name = "Art"
	c.add_child(art)
	var nm := HudStyle.label(tr(String(info.get("title", id))), 17, HudStyle.BONE_HI, HudStyle.SERIF)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.size = Vector2(CW - 16, 24)
	nm.position = Vector2(8, 142)
	nm.clip_text = true
	c.add_child(nm)
	var sh := HudStyle.label(tr(String(info.get("short", ""))), 13, Color(HudStyle.BONE, 0.78), HudStyle.SERIF)
	sh.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sh.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sh.size = Vector2(CW - 24, 40)
	sh.position = Vector2(12, 172)
	c.add_child(sh)
	var passive := String(info.get("when", "")).begins_with("Automatic")
	var wh := HudStyle.label(tr("AUTOMATIC") if passive else tr(String(info.get("when", ""))), 12, Color(HudStyle.BRASS_HI, 0.85), HudStyle.SERIF)
	wh.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wh.size = Vector2(CW - 16, 18)
	wh.position = Vector2(8, CH - 30)
	c.add_child(wh)
	var key := HudStyle.label(str(k + 1), 13, HudStyle.BONE_HI, HudStyle.SERIF)
	key.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.size = Vector2(20, 20)
	key.position = Vector2(10, 9)
	c.add_child(key)
	if k < usable.size() and not bool(usable[k]):
		art.modulate = Color(0.7, 0.7, 0.7, 0.75)
	return c


func _draw_card(c: Button) -> void:
	var k: int = c.get_meta("slot")
	var r := Rect2(Vector2.ZERO, c.size)
	var full := k < items.size()
	var on := full and k == sel
	if on:
		for i in 5:
			c.draw_rect(r.grow(3.0 + i * 4.0), Color(HudStyle.BRASS, 0.05), true)
	# 바탕: 위는 바다빛, 아래는 먹색
	var top := Color(0.06, 0.16, 0.18, 0.96) if full else Color(0.03, 0.07, 0.08, 0.7)
	var bot := Color(0.02, 0.055, 0.065, 0.97) if full else Color(0.02, 0.05, 0.06, 0.7)
	c.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, 0), r.end, Vector2(0, r.end.y)]), PackedColorArray([top, top, bot, bot]))
	# 그림 뒤 둥근 빛
	if full:
		var ctr := Vector2(c.size.x * 0.5, 80)
		for i in 6:
			c.draw_circle(ctr, 64.0 - i * 9.0, Color(0.35, 0.6, 0.62, 0.035 + i * 0.012))
		c.draw_line(Vector2(24, 138), Vector2(c.size.x - 24, 138), Color(HudStyle.BRASS, 0.35), 1.0)
		var m := Vector2(c.size.x * 0.5, 138)
		c.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -3), m + Vector2(3, 0), m + Vector2(0, 3), m + Vector2(-3, 0)]), Color(HudStyle.BRASS, 0.8))
	else:
		var m := r.get_center() - Vector2(0, 8)
		c.draw_polyline(PackedVector2Array([m + Vector2(0, -9), m + Vector2(9, 0), m + Vector2(0, 9), m + Vector2(-9, 0), m + Vector2(0, -9)]), Color(HudStyle.BRASS, 0.3), 1.0)
	# 놋쇠 테 (두 겹)
	var line := HudStyle.BRASS_HI if on else Color(HudStyle.BRASS, 0.65 if full else 0.25)
	c.draw_rect(r, line, false, 1.5 if on else 1.0)
	c.draw_rect(r.grow(-5.0), Color(line, 0.35), false, 1.0)
	# 숫자 키 자리
	if full:
		var kr := Rect2(10, 9, 20, 20)
		c.draw_rect(kr, Color(0, 0, 0, 0.5), true)
		c.draw_rect(kr, Color(HudStyle.BRASS, 0.8), false, 1.0)
	# 모서리 꺾쇠
	if on:
		for q in [[Vector2(-4, -4), 1.0, 1.0], [Vector2(c.size.x + 4, -4), -1.0, 1.0], [Vector2(-4, c.size.y + 4), 1.0, -1.0], [Vector2(c.size.x + 4, c.size.y + 4), -1.0, -1.0]]:
			var p: Vector2 = q[0]
			c.draw_line(p, p + Vector2(q[1] * 14.0, 0), HudStyle.BRASS_HI, 2.0)
			c.draw_line(p, p + Vector2(0, q[2] * 14.0), HudStyle.BRASS_HI, 2.0)


func _select(k: int, sound := true) -> void:
	if items.is_empty():
		_desc.text = tr("Your bag is empty. Buy items at a shop.")
		_use_btn.disabled = true
		_give_btn.disabled = true
		return
	k = clampi(k, 0, items.size() - 1)
	if sound and k != sel:
		Audio.play("tick")
	sel = k
	var id := String(items[k])
	var info: Dictionary = Rules.ITEMS.get(id, {})
	var ok := k < usable.size() and bool(usable[k])
	var why := ""
	if not ok:
		why = "  —  " + (tr("Works automatically") if id == "oxygen" else tr("Can't use it now"))
	_desc.text = tr(String(info.get("text", ""))) + why
	_use_btn.disabled = not ok
	_give_btn.disabled = not can_give
	for i in _cards.size():
		var c := _cards[i]
		var y := 58.0 + (-16.0 if i == sel else 0.0)
		create_tween().tween_property(c, "position:y", y, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		c.queue_redraw()


func _use() -> void:
	if _closing or items.is_empty() or _use_btn.disabled:
		return
	_finish()
	use_item.emit(sel)


func _give() -> void:
	if _closing or items.is_empty() or not can_give:
		return
	_finish()
	give_item.emit(sel)


func _close() -> void:
	if _closing:
		return
	_finish()
	closed.emit()


func _finish() -> void:
	_closing = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := create_tween().set_parallel()
	t.tween_property(self, "modulate:a", 0.0, 0.16)
	t.tween_property(_shelf, "position:y", _shelf.position.y + 90.0, 0.18)
	t.chain().tween_callback(queue_free)


func _input(event: InputEvent) -> void:
	if _closing:
		return
	var ke := event as InputEventKey
	if ke == null or not ke.pressed or ke.echo:
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_close()
		return
	var handled := true
	match ke.keycode:
		KEY_ESCAPE:
			_close()
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
			_use()
		KEY_G:
			_give()
		KEY_LEFT, KEY_A:
			_select(sel - 1)
		KEY_RIGHT, KEY_D:
			_select(sel + 1)
		KEY_1, KEY_2, KEY_3:
			var k := int(ke.keycode - KEY_1)
			if k < items.size():
				if k == sel:
					_use()
				else:
					_select(k)
		_:
			handled = false
	if handled:
		get_viewport().set_input_as_handled()
