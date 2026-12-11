class_name RuleDialog
extends Control
## 고르는 창 · 묻는 창: 설명창(RuleCard)과 같은 모양.
##   화면 아래쪽 그라데이션 막 → 하단에 자간 넓은 제목 · 가로로 긴 대화창 안에 가운데 정렬 설명 + 고를 것들.
##   body 에 줄(add_row)을 붙여 버튼 · 상자 등을 넣음. 숫자 키 1~9 로 버튼을 누를 수 있음.

var body: VBoxContainer
var buttons: Array = []
var _shelf: VBoxContainer
var _box: PanelContainer
var _rise := 100.0
var _closing := false


func setup(title: String, text: String = "", icon: Texture2D = null) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP      # 뒤의 보드는 못 누름
	var dim := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.01, 0.03, 0.04, 0.0))
	g.set_color(1, Color(0.01, 0.03, 0.04, 0.94))
	g.add_point(0.4, Color(0.01, 0.03, 0.04, 0.5))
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

	_shelf = VBoxContainer.new()
	_shelf.add_theme_constant_override("separation", 18)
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

	_box = PanelContainer.new()
	var st := StyleBoxEmpty.new()
	st.content_margin_left = 44
	st.content_margin_right = 44
	st.content_margin_top = 24
	st.content_margin_bottom = 24
	_box.add_theme_stylebox_override("panel", st)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.draw.connect(func() -> void: RuleCard.paint(_box))
	_shelf.add_child(_box)
	body = VBoxContainer.new()
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_theme_constant_override("separation", 16)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(body)
	if icon:
		var ic := HudStyle.tex(icon, Vector2(64, 64))
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		body.add_child(ic)
	if text != "":
		body.add_child(text_label(text))
	_shelf.minimum_size_changed.connect(_layout)


## 대화창 안 글 (가운데 정렬 · 뼈색)
static func text_label(text: String, size := 22, col := Color(HudStyle.BONE_HI, 0.95)) -> Label:
	var l := HudStyle.label(text, size, col, HudStyle.SERIF)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("line_spacing", -2)
	return l


## 대화창 안에 가운데 정렬 가로 줄 하나 추가
func add_row(sep := 14) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", sep)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(row)
	return row


## [숫자키] 글 버튼 (먹색 · 놋쇠선). 숫자키는 붙인 순서대로 1, 2, 3…
func add_button(row: Container, text: String, main := false) -> Button:
	var b := HudStyle.key_button(str(buttons.size() + 1), text, main)
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	row.add_child(b)
	buttons.append(b)
	return b


## 키 표시 없는 판 버튼 (숫자 · +5 같은 것). key_button 과 같은 먹색 · 놋쇠선
static func plate_button(text: String, sz: Vector2, fs := 22, main := false) -> Button:
	var b := Button.new()
	b.text = text
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.custom_minimum_size = sz
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.set_meta("pirate_done", true)
	for s: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var st := StyleBoxFlat.new()
		var hot: bool = s == "hover" or s == "pressed"
		if main:
			st.bg_color = Color(0.2, 0.14, 0.05, 0.92) if not hot else Color(0.3, 0.21, 0.08, 0.95)
			st.border_color = Color(HudStyle.BRASS_HI, 0.95 if hot else 0.75)
		else:
			st.bg_color = Color(HudStyle.INK, 0.82 if not hot else 0.92)
			st.border_color = Color(HudStyle.BRASS, 0.8 if hot else 0.4)
		if s == "disabled":
			st.bg_color = Color(HudStyle.INK, 0.55)
			st.border_color = Color(HudStyle.BRASS, 0.18)
		if s == "focus":
			st.bg_color = Color(0, 0, 0, 0)
			st.border_color = Color(0, 0, 0, 0)
		st.set_border_width_all(1)
		st.content_margin_left = 10
		st.content_margin_right = 10
		b.add_theme_stylebox_override(s, st)
	b.add_theme_font_override("font", HudStyle.SERIF)
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_color_override("font_color", HudStyle.BONE_HI)
	b.add_theme_color_override("font_hover_color", HudStyle.BRASS_HI)
	b.add_theme_color_override("font_pressed_color", HudStyle.BRASS_HI)
	b.add_theme_color_override("font_disabled_color", Color(HudStyle.BONE, 0.3))
	return b


## 아무 버튼이나 숫자키에 묶기 (모양이 다른 버튼 · 상자 등)
func bind_key(b: BaseButton) -> void:
	buttons.append(b)


## 고르는 사람이 내가 아닐 때: 아래에 "○○ 고르는 중…"
func add_note(text: String) -> Label:
	var l := text_label(text, 18, Color(HudStyle.BRASS_HI, 0.9))
	body.add_child(l)
	return l


func _ready() -> void:
	_layout()
	resized.connect(_layout)
	modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "modulate:a", 1.0, 0.16)
	tw.tween_method(func(v: float) -> void:
		_rise = v
		_layout(), 100.0, 0.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _layout() -> void:
	if not is_instance_valid(_shelf):
		return
	var vs := size
	_box.custom_minimum_size.x = minf(900.0, vs.x - 160.0)
	var m := _shelf.get_combined_minimum_size()
	var w := minf(maxf(m.x, _box.custom_minimum_size.x), vs.x - 40.0)
	_shelf.size = Vector2(w, m.y)
	_shelf.position = Vector2((vs.x - w) * 0.5, vs.y - m.y - 60.0 + _rise)
	_box.queue_redraw()


func _input(event: InputEvent) -> void:
	if _closing or has_meta("blocked") or not is_visible_in_tree():
		return
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	var n := -1
	if k.keycode >= KEY_1 and k.keycode <= KEY_9:
		n = k.keycode - KEY_1
	elif k.keycode >= KEY_KP_1 and k.keycode <= KEY_KP_9:
		n = k.keycode - KEY_KP_1
	if n < 0 or n >= buttons.size():
		return
	var b := buttons[n] as BaseButton
	if b == null or b.disabled or not b.is_visible_in_tree():
		return
	get_viewport().set_input_as_handled()
	b.pressed.emit()


## 사라짐 (스스로 지워짐)
func close() -> void:
	if _closing:
		return
	_closing = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.18)
	tw.tween_callback(queue_free)
