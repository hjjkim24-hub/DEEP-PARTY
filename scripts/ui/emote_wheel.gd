class_name EmoteWheel
extends Control
## 감정 표현 고르는 동그란 창 (배그처럼): T 를 누르고 있는 동안 떠 있고, 마우스를 그쪽으로 옮긴 뒤 떼면 그 표현을 함.
## 톡 누르면 떠 있는 채로 → 눌러서 고르기 / 숫자 1~6. 게임패드는 왼쪽 스틱.

signal picked(id: String)

const R_OUT := 236.0
const R_IN := 82.0
const HOLD_MS := 260

var slots: Array = []          ## 감정 표현 id 여섯 개 ("" = 빈칸)
var hot := -1
var _born := 0
var _a := 0.0
var _by_hold := true           ## 키를 떼면 고르는 중 (톡 눌러서 열었으면 false)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	set_process(false)


func open(list: Array, hold := true) -> void:
	slots = list.duplicate()
	hot = -1
	_by_hold = hold
	_born = Time.get_ticks_msec()
	visible = true
	_a = 0.0
	set_process(true)
	Audio.play("tab")


func close() -> void:
	visible = false
	set_process(false)


## 열었던 키를 뗌
func released() -> void:
	if not visible or not _by_hold:
		return
	if hot >= 0:
		choose(hot)
	elif Time.get_ticks_msec() - _born > HOLD_MS:
		close()
	else:
		_by_hold = false      # 톡 누른 것 → 떠 있는 채로 눌러서 고르기


func choose(i: int) -> void:
	if i < 0 or i >= slots.size() or String(slots[i]) == "":
		Audio.play("back")
		return
	var id := String(slots[i])
	close()
	picked.emit(id)


func _center() -> Vector2:
	return size * 0.5 + Vector2(0, -30)


## 패드 스틱 · 마우스 방향 → 칸 (0 = 위, 시계 방향)
func aim(v: Vector2) -> void:
	var h := -1
	if v.length() > 0.01:
		h = int(fposmod(v.angle() + PI * 0.5 + PI / slots.size(), TAU) / (TAU / slots.size())) % slots.size()
	if h != hot:
		hot = h
		if h >= 0:
			Audio.play("hover")
		queue_redraw()


func _process(delta: float) -> void:
	_a = minf(1.0, _a + delta * 9.0)
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var v := (e as InputEventMouseMotion).position - _center()
		aim(v if v.length() > R_IN * 0.6 else Vector2.ZERO)
	elif e is InputEventMouseButton and e.pressed:
		accept_event()
		if e.button_index == MOUSE_BUTTON_LEFT and hot >= 0:
			choose(hot)
		else:
			Audio.play("back")
			close()


func _input(e: InputEvent) -> void:
	if not visible:
		return
	var ke := e as InputEventKey
	if ke == null or not ke.pressed:
		return
	if ke.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		Audio.play("back")
		close()
	elif ke.keycode >= KEY_1 and ke.keycode < KEY_1 + slots.size():
		get_viewport().set_input_as_handled()
		choose(ke.keycode - KEY_1)


func _draw() -> void:
	paint(self, _center(), 0.85 + 0.15 * _a, slots, hot, _a, true)


## 바퀴 그리기 (꾸미기 화면도 같은 그림). picked_ = 밝힌 칸
static func paint(ci: CanvasItem, c: Vector2, k: float, list: Array, picked_: int, alpha := 1.0, dim := false) -> void:
	if dim:
		ci.draw_rect(Rect2(Vector2.ZERO, (ci as Control).size), Color(0.01, 0.03, 0.04, 0.42 * alpha))
	var ro := R_OUT * k
	var ri := R_IN * k
	var n := list.size()
	for g in 6:
		ci.draw_circle(c, ro + 6.0 + g * 4.0, Color(0, 0, 0, 0.05 * alpha))
	for i in n:
		var a0 := -PI * 0.5 + (i - 0.5) * TAU / n
		var a1 := a0 + TAU / n
		var on := i == picked_
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var c_in := Color(0.30, 0.21, 0.08, 0.95 * alpha) if on else Color(HudStyle.INK, 0.84 * alpha)
		var c_out := Color(0.52, 0.38, 0.15, 0.95 * alpha) if on else Color(0.035, 0.09, 0.105, 0.9 * alpha)
		for j in 13:
			var a := lerpf(a0, a1, j / 12.0)
			pts.append(c + Vector2(cos(a), sin(a)) * ro)
			cols.append(c_out)
		for j in 13:
			var a := lerpf(a1, a0, j / 12.0)
			pts.append(c + Vector2(cos(a), sin(a)) * ri)
			cols.append(c_in)
		ci.draw_polygon(pts, cols)
	for i in n:
		var a0 := -PI * 0.5 + (i - 0.5) * TAU / n
		var v := Vector2(cos(a0), sin(a0))
		ci.draw_line(c + v * ri, c + v * ro, Color(HudStyle.BRASS, 0.45 * alpha), 1.0, true)
	ci.draw_arc(c, ro, 0, TAU, 96, Color(HudStyle.BRASS_HI, 0.85 * alpha), 2.0, true)
	ci.draw_arc(c, ro + 6.0, 0, TAU, 96, Color(HudStyle.BRASS, 0.4 * alpha), 1.0, true)
	ci.draw_circle(c, ri, Color(HudStyle.INK, 0.94 * alpha))
	ci.draw_arc(c, ri, 0, TAU, 64, Color(HudStyle.BRASS_HI, 0.7 * alpha), 1.5, true)
	for i in n:
		var am := -PI * 0.5 + i * TAU / n
		var at := c + Vector2(cos(am), sin(am)) * (ro + ri) * 0.5
		var on := i == picked_
		var id := String(list[i])
		if id == "":
			ci.draw_arc(at, 34.0 * k, 0, TAU, 40, Color(HudStyle.BRASS, 0.35 * alpha), 1.5, true)
			ci.draw_line(at + Vector2(-9, 0) * k, at + Vector2(9, 0) * k, Color(HudStyle.BRASS, 0.5 * alpha), 2.0, true)
			ci.draw_line(at + Vector2(0, -9) * k, at + Vector2(0, 9) * k, Color(HudStyle.BRASS, 0.5 * alpha), 2.0, true)
			continue
		var s := (106.0 if on else 88.0) * k
		ci.draw_texture_rect(EmoteKit.TEX[id], Rect2(at - Vector2(s, s) * 0.5, Vector2(s, s)), false, Color(1, 1, 1, alpha))
	var mid := TranslationServer.translate(GameState.EMOTE_NAMES[String(list[picked_])]) if picked_ >= 0 and String(list[picked_]) != "" else TranslationServer.translate("EMOTES")
	var fs := int(20 * k)
	ci.draw_string(HudStyle.SERIF, c + Vector2(-ri, fs * 0.36), mid, HORIZONTAL_ALIGNMENT_CENTER, ri * 2.0, fs, Color(HudStyle.BONE_HI, alpha))
