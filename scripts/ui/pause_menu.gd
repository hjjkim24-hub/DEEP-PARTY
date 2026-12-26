extends Control
## 게임 중 ESC → 일시정지 메뉴.
##   게임으로 돌아가기 / 설정 (볼륨 · 화면 · 그래픽 · 언어 · 카메라) / 게임 나가기
## 혼자 할 때는 열려 있는 동안 게임이 멈춤. 온라인에서는 멈추지 않음 (한 사람이 멈추면 모두가 같이 멈춰 버려서).
## 모양은 게임 안 설명창과 같음: 먹색 판 · 가는 놋쇠 테 · 모서리 꺾쇠 · 명조 글씨 (2026-12-16)

signal leave_requested

const PirateFonts := preload("res://scripts/ui/pirate_fonts.gd")

var leave_text := "LEAVE GAME"
var _main: PanelContainer
var _settings: PanelContainer
var _vol_labels := {}
var _link_row: Control        ## 온라인: 연결 상태 (직접 연결인지 · 왕복 시간)
var _link_lbl: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var th := Theme.new()
	PirateFonts.style_theme(th)
	th.default_font_size = 22
	th.set_color("font_color", "Label", HudStyle.BONE_HI)
	theme = th
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.03, 0.04, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_main = _build_main()
	add_child(_main)
	_settings = _build_settings()
	add_child(_settings)
	_settings.visible = false
	visible = false


func _exit_tree() -> void:
	Net.menu_open = false


func open() -> void:
	if visible:
		return
	visible = true
	_main.visible = true
	_settings.visible = false
	get_tree().paused = not Net.is_online()
	Net.menu_open = true
	_link_row.visible = Net.is_online()
	Audio.play("tab")
	_center(_main)


## ESC 로 열자마자 설정 화면
func open_settings() -> void:
	open()
	_show_settings()


func close() -> void:
	if not visible:
		return
	visible = false
	Net.menu_open = false
	get_tree().paused = false
	Audio.play("back")


func is_open() -> bool:
	return visible


func _process(_delta: float) -> void:
	if not visible or not _main.visible or not Net.is_online():
		return
	var q := Net.quality()
	if int(q["ms"]) < 0:
		_link_lbl.text = tr("Checking…")
	else:
		_link_lbl.text = (tr("Direct  ·  %d ms") if q["direct"] else tr("Through server  ·  %d ms")) % int(q["ms"])


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _settings.visible:
			_show_main()
		else:
			close()
	elif event is InputEventKey and Net.is_online():      # 메뉴 뒤에서 게임이 계속 움직이므로 키가 새어 나가지 않게
		get_viewport().set_input_as_handled()


func _center(p: Control) -> void:
	p.modulate.a = 0.0      # 자리를 잡기 전 한순간 왼쪽 위 구석에 번쩍 보이던 것 막기
	await get_tree().process_frame
	p.reset_size()
	p.position = (get_viewport().get_visible_rect().size - p.size) * 0.5
	p.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(p, "modulate:a", 1.0, 0.16)


## 설명창과 같은 판 (그림은 RuleCard.paint)
func _panel(w: float) -> PanelContainer:
	var p := PanelContainer.new()
	var st := StyleBoxEmpty.new()
	st.content_margin_left = 48
	st.content_margin_right = 48
	st.content_margin_top = 34
	st.content_margin_bottom = 34
	p.add_theme_stylebox_override("panel", st)
	p.custom_minimum_size = Vector2(w, 0)
	p.draw.connect(func() -> void: RuleCard.paint(p))
	p.resized.connect(p.queue_redraw)
	return p


func _button(text: String, primary: bool = false) -> Button:
	var b := RuleDialog.plate_button(text, Vector2(420, 62), 22, primary)
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_INHERIT   # 언어를 바꾸면 바로 바뀜
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return b


## 자간 넓은 제목 (설명창 제목과 같은 글씨)
func _title(text: String) -> Label:
	var l := HudStyle.label(text, 34, HudStyle.BONE_HI, HudStyle.SERIF)
	var fv := FontVariation.new()
	fv.base_font = HudStyle.SERIF
	fv.spacing_glyph = 6
	l.add_theme_font_override("font", fv)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## 가는 놋쇠 구분선
func _rule() -> Control:
	var r := ColorRect.new()
	r.color = Color(HudStyle.BRASS, 0.35)
	r.custom_minimum_size = Vector2(0, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _row_label(text: String) -> Label:
	var l := HudStyle.label(text, 19, Color(HudStyle.BONE, 0.9), HudStyle.SERIF)
	l.custom_minimum_size = Vector2(250, 0)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


func _build_main() -> PanelContainer:
	var p := _panel(540)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(v)
	v.add_child(_title("PAUSED"))
	v.add_child(_rule())
	var resume := _button("RESUME", true)
	resume.pressed.connect(close)
	v.add_child(resume)
	var settings := _button("SETTINGS")
	settings.pressed.connect(_show_settings)
	v.add_child(settings)
	var leave := _button(leave_text)
	leave.name = "Leave"
	leave.set_meta("sfx", "back")
	leave.pressed.connect(func() -> void:
		get_tree().paused = false
		Net.menu_open = false
		visible = false
		leave_requested.emit())
	v.add_child(leave)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	row.add_child(HudStyle.label("CONNECTION", 17, Color(HudStyle.BONE, 0.6), HudStyle.SERIF))
	_link_lbl = HudStyle.label("", 17, Color(HudStyle.BONE, 0.9), HudStyle.SERIF)
	_link_lbl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	row.add_child(_link_lbl)
	_link_row = row
	v.add_child(row)
	return p


func set_leave_text(t: String) -> void:
	leave_text = t
	if _main:
		(_main.find_child("Leave", true, false) as Button).text = t


func _show_settings() -> void:
	_main.visible = false
	_settings.visible = true
	_refresh_settings()
	_center(_settings)


func _show_main() -> void:
	_settings.visible = false
	_main.visible = true
	_center(_main)


func _toggle_row(v: VBoxContainer, label: String, names: Array, prefix: String, on_pick: Callable, translate := true) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(_row_label(label))
	for i in names.size():
		var b := _small_toggle(String(names[i]))
		if translate:
			b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_INHERIT
		b.name = "%s_%d" % [prefix, i]
		var idx := i
		b.pressed.connect(func() -> void:
			on_pick.call(idx)
			Settings.save_settings()
			_refresh_settings())
		row.add_child(b)
	v.add_child(row)


func _build_settings() -> PanelContainer:
	var p := _panel(760)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	v.add_child(_title("SETTINGS"))
	v.add_child(_rule())
	for key in ["master", "music", "sfx"]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		row.add_child(_row_label({"master": "MASTER VOLUME", "music": "MUSIC", "sfx": "SOUND EFFECTS"}[key]))
		var s := HSlider.new()
		s.name = "Slider_" + key
		s.min_value = 0
		s.max_value = 100
		s.step = 1
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s.custom_minimum_size = Vector2(260, 30)
		s.focus_mode = Control.FOCUS_NONE
		_style_slider(s)
		s.value_changed.connect(_on_volume.bind(key))
		row.add_child(s)
		var val := HudStyle.label("", 19, HudStyle.GOLD_NUM, HudStyle.SERIF)
		val.custom_minimum_size = Vector2(70, 0)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		row.add_child(val)
		_vol_labels[key] = val
		v.add_child(row)
	v.add_child(_rule())
	_toggle_row(v, "WINDOW MODE", Settings.WINDOW_MODES, "Win", func(i: int) -> void:
		Settings.window_mode = i
		Settings.apply_video())
	_toggle_row(v, "GRAPHICS QUALITY", Settings.GFX_QUALITIES, "Gfx", func(i: int) -> void:
		Settings.gfx_quality = i
		Settings.apply_graphics())
	_toggle_row(v, "AUTO RESOLUTION WHEN SLOW", ["ON", "OFF"], "Smooth", func(i: int) -> void:
		Settings.auto_smooth = i == 0)
	var lang_names := []
	for lang in Settings.LANGUAGES:
		lang_names.append(lang[1])
	_toggle_row(v, "LANGUAGE", lang_names, "Lang", func(i: int) -> void:
		Settings.language = String(Settings.LANGUAGES[i][0])
		Settings.apply_language(), false)
	v.add_child(_rule())
	# 다른 사람 차례에 카메라가 그 말을 따라갈지 (기본 켬)
	_toggle_row(v, "FOLLOW OTHER PLAYERS' TURNS", ["ON", "OFF"], "Follow", func(i: int) -> void:
		Settings.auto_follow = i == 0)
	var back := _button("BACK")
	back.set_meta("sfx", "back")
	back.pressed.connect(_show_main)
	v.add_child(back)
	return p


func _style_slider(s: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(HudStyle.INK, 0.9)
	track.border_color = Color(HudStyle.BRASS, 0.35)
	track.set_border_width_all(1)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(HudStyle.BRASS, 0.75)
	fill.content_margin_top = 3
	fill.content_margin_bottom = 3
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)


func _small_toggle(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 44)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", HudStyle.SERIF)
	b.add_theme_font_size_override("font_size", 17)
	b.set_meta("sfx", "tick")
	b.set_meta("pirate_done", true)
	var n := StyleBoxFlat.new()
	n.content_margin_left = 14
	n.content_margin_right = 14
	n.bg_color = Color(HudStyle.INK, 0.8)
	n.border_color = Color(HudStyle.BRASS, 0.3)
	n.set_border_width_all(1)
	var on := n.duplicate() as StyleBoxFlat
	on.bg_color = Color(0.22, 0.16, 0.06, 0.95)
	on.border_color = Color(HudStyle.BRASS_HI, 0.9)
	var hv := n.duplicate() as StyleBoxFlat
	hv.border_color = Color(HudStyle.BRASS, 0.75)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", on)
	b.add_theme_stylebox_override("hover_pressed", on)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color(HudStyle.BONE, 0.75))
	b.add_theme_color_override("font_hover_color", HudStyle.BONE_HI)
	b.add_theme_color_override("font_pressed_color", HudStyle.BRASS_HI)
	b.add_theme_color_override("font_hover_pressed_color", HudStyle.BRASS_HI)
	return b


func _set_group(prefix: String, count: int, on_idx: int) -> void:
	for i in count:
		var b := _settings.find_child("%s_%d" % [prefix, i], true, false) as Button
		if b:
			b.set_pressed_no_signal(i == on_idx)


func _refresh_settings() -> void:
	var vals := {"master": Settings.master_volume, "music": Settings.music_volume, "sfx": Settings.sfx_volume}
	for key in vals:
		var s := _settings.find_child("Slider_" + key, true, false) as HSlider
		s.set_value_no_signal(roundf(float(vals[key]) * 100.0))
		(_vol_labels[key] as Label).text = "%d%%" % int(roundf(float(vals[key]) * 100.0))
	_set_group("Win", Settings.WINDOW_MODES.size(), Settings.window_mode)
	_set_group("Gfx", Settings.GFX_QUALITIES.size(), Settings.gfx_quality)
	var li := 0
	for i in Settings.LANGUAGES.size():
		if Settings.LANGUAGES[i][0] == Settings.language:
			li = i
	_set_group("Lang", Settings.LANGUAGES.size(), li)
	_set_group("Smooth", 2, 0 if Settings.auto_smooth else 1)
	_set_group("Follow", 2, 0 if Settings.auto_follow else 1)


func _on_volume(value: float, key: String) -> void:
	match key:
		"master":
			Settings.master_volume = value / 100.0
		"music":
			Settings.music_volume = value / 100.0
		"sfx":
			Settings.sfx_volume = value / 100.0
	Settings.apply_audio()
	Settings.save_settings()
	(_vol_labels[key] as Label).text = "%d%%" % int(value)
