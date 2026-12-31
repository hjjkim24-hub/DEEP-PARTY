class_name EmotePicker
extends HBoxContainer
## 꾸미기 화면의 "감정 표현" 칸: 왼쪽 바퀴에서 자리를 누르고, 오른쪽에서 넣을 표현을 고름.
## 아직 못 얻은 표현은 어둡게 + 자물쇠 (누르면 어떤 도전 과제로 얻는지 알려 줌). 고르면 바로 저장됨

signal preview(id: String)
signal locked(feat: Dictionary)

const WHEEL := 424.0
const TILE := Vector2(116, 138)

var slot := 0
var _wheel: Control
var _tiles := {}
var _hot := -1


func _ready() -> void:
	add_theme_constant_override("separation", 26)
	_wheel = Control.new()
	_wheel.custom_minimum_size = Vector2(WHEEL, WHEEL)
	_wheel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_wheel.draw.connect(_draw_wheel)
	_wheel.gui_input.connect(_wheel_input)
	_wheel.mouse_exited.connect(func() -> void:
		_hot = -1
		_wheel.queue_redraw())
	add_child(_wheel)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(grid)
	for id: String in GameState.EMOTES:
		var b := Button.new()
		b.custom_minimum_size = TILE
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.set_meta("sfx", "")
		for s in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
		b.draw.connect(_draw_tile.bind(b, id))
		b.mouse_entered.connect(b.queue_redraw)
		b.mouse_exited.connect(b.queue_redraw)
		b.pressed.connect(_pick.bind(id))
		grid.add_child(b)
		_tiles[id] = b
	Feats.changed.connect(refresh)


func refresh() -> void:
	_wheel.queue_redraw()
	for id in _tiles:
		(_tiles[id] as Control).queue_redraw()


func _pick(id: String) -> void:
	preview.emit(id)      # 못 얻은 것도 어떤 건지 미리 볼 수 있음
	var f: Dictionary = Feats.gate("emote", id)
	if not f.is_empty() and not Feats.has(f["id"]):
		locked.emit(f)
		return
	var e: Array = Settings.emotes
	var old := e.find(id)
	if old == slot:
		return
	if old >= 0:      # 이미 다른 자리에 있으면 서로 바꿈
		e[old] = e[slot]
	e[slot] = id
	slot = (slot + 1) % e.size()
	Settings.save_settings()
	refresh()


func _wheel_input(ev: InputEvent) -> void:
	var at := _wheel.size * 0.5
	var k := WHEEL / (EmoteWheel.R_OUT * 2.0 + 28.0)
	if ev is InputEventMouse:
		var v: Vector2 = (ev as InputEventMouse).position - at
		var n := Settings.emotes.size()
		var h := -1
		if v.length() > EmoteWheel.R_IN * k and v.length() < (EmoteWheel.R_OUT + 8.0) * k:
			h = int(fposmod(v.angle() + PI * 0.5 + PI / n, TAU) / (TAU / n)) % n
		if h != _hot:
			_hot = h
			_wheel.queue_redraw()
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and h >= 0:
			slot = h
			Audio.play("tick")
			if String(Settings.emotes[h]) != "":
				preview.emit(String(Settings.emotes[h]))
			_wheel.queue_redraw()


func _draw_wheel() -> void:
	var k := WHEEL / (EmoteWheel.R_OUT * 2.0 + 28.0)
	EmoteWheel.paint(_wheel, _wheel.size * 0.5, k, Settings.emotes, slot)
	# 자리 번호 (게임에서 숫자 키로도 고를 수 있음)
	var n := Settings.emotes.size()
	for i in n:
		var a := -PI * 0.5 + i * TAU / n
		var p := _wheel.size * 0.5 + Vector2(cos(a), sin(a)) * (EmoteWheel.R_OUT - 20.0) * k
		_wheel.draw_circle(p, 12.0, Color(HudStyle.INK, 0.95))
		_wheel.draw_arc(p, 12.0, 0, TAU, 28, Color(HudStyle.BRASS_HI, 1.0 if i == slot or i == _hot else 0.6), 1.2, true)
		_wheel.draw_string(HudStyle.SERIF, p + Vector2(-12, 5.5), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 24, 15, HudStyle.BONE_HI)


func _draw_tile(b: Button, id: String) -> void:
	var r := Rect2(Vector2.ZERO, b.size)
	var ok: bool = Feats.unlocked("emote", id)
	var at := Settings.emotes.find(id)
	var hot := b.is_hovered()
	b.draw_rect(r, Color(0.17, 0.125, 0.05, 0.85) if at >= 0 else Color(HudStyle.INK, 0.8 if hot else 0.6))
	b.draw_rect(r, Color(HudStyle.BRASS_HI, 0.95 if hot else (0.7 if at >= 0 else 0.0)) if at >= 0 or hot else Color(HudStyle.BRASS, 0.28), false, 2.0 if hot else 1.0)
	var s := 90.0 if hot else 86.0
	b.draw_texture_rect(EmoteKit.TEX[id], Rect2(Vector2(r.size.x * 0.5 - s * 0.5, 54.0 - s * 0.5), Vector2(s, s)), false, Color.WHITE if ok else Color(0.34, 0.36, 0.37, 0.9))
	if not ok:
		lock(b, Vector2(r.size.x * 0.5, 54.0), 1.0)
	var nm := tr(GameState.EMOTE_NAMES[id])
	var fs := 17
	while fs > 11 and HudStyle.SERIF.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > r.size.x - 10:
		fs -= 1
	b.draw_string(HudStyle.SERIF, Vector2(5, r.size.y - 15), nm, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 10, fs, HudStyle.BONE_HI if ok else Color(HudStyle.BONE, 0.5))
	if at >= 0:
		b.draw_circle(Vector2(r.size.x - 15, 15), 11.0, Color(HudStyle.INK, 0.95))
		b.draw_arc(Vector2(r.size.x - 15, 15), 11.0, 0, TAU, 26, HudStyle.BRASS_HI, 1.2, true)
		b.draw_string(HudStyle.SERIF, Vector2(r.size.x - 27, 20), str(at + 1), HORIZONTAL_ALIGNMENT_CENTER, 24, 14, HudStyle.BONE_HI)


## 놋쇠 자물쇠 그림
static func lock(ci: CanvasItem, c: Vector2, k: float) -> void:
	ci.draw_arc(c + Vector2(0, -5) * k, 9.0 * k, PI, TAU, 20, Color(0.1, 0.07, 0.03, 0.9), 7.5 * k, true)
	ci.draw_arc(c + Vector2(0, -5) * k, 9.0 * k, PI, TAU, 20, HudStyle.BRASS_HI, 4.0 * k, true)
	for g in 2:
		var r := Rect2(c + Vector2(-14, -4) * k, Vector2(28, 21) * k).grow(1.8 * k if g == 0 else 0.0)
		ci.draw_rect(r, Color(0.1, 0.07, 0.03, 0.9) if g == 0 else HudStyle.BRASS)
	ci.draw_rect(Rect2(c + Vector2(-14, -4) * k, Vector2(28, 5) * k), Color(HudStyle.BRASS_HI, 0.8))
	ci.draw_circle(c + Vector2(0, 5) * k, 3.2 * k, Color(0.12, 0.08, 0.03))
	ci.draw_rect(Rect2(c + Vector2(-1.4, 5) * k, Vector2(2.8, 7) * k), Color(0.12, 0.08, 0.03))
