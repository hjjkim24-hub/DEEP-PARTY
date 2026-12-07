extends Button
## 갈림길에서 고르는 화살표 버튼: 놋쇠 테를 두른 먹색 원판 위 나침반 바늘이 angle 방향을 가리킴.
## 화면 위치는 보드 스크립트가 매 프레임 3D 칸 위치에 맞춰 옮겨 줘요.
##   평소: 바늘 끝이 은은하게 숨 쉬듯 빛남 / 마우스를 올리면 놋쇠가 밝아지고 바깥 고리가 퍼짐 / 잠김: 녹슨 쇠빛

const INK := Color(0.02, 0.063, 0.078)
const BRASS := Color(0.784, 0.639, 0.353)
const BRASS_HI := Color(0.965, 0.863, 0.604)
const BRASS_DK := Color(0.36, 0.26, 0.1)
const R := 32.0

var angle := 0.0
var tile := -1
var locked := false
var _t := 0.0
var _hover := false
var _h := 0.0      ## 마우스 올림 정도 (0~1, 부드럽게)


func _ready() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(R * 3.0, R * 3.0)
	size = custom_minimum_size
	pivot_offset = size * 0.5
	for k in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(k, StyleBoxEmpty.new())
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func() -> void: _hover = true)
	mouse_exited.connect(func() -> void: _hover = false)
	set_meta("sfx", "tick")
	# 나타날 때: 작게 → 제 크기
	scale = Vector2.ONE * 0.4
	modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, 0.18)


func _process(delta: float) -> void:
	_t += delta
	disabled = locked
	mouse_default_cursor_shape = Control.CURSOR_ARROW if locked else Control.CURSOR_POINTING_HAND
	_h = move_toward(_h, 1.0 if _hover and not locked else 0.0, delta * 6.0)
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var a := 0.45 if locked else 1.0
	var breath := 0.5 + 0.5 * sin(_t * 3.2)
	var d := Vector2.from_angle(angle)
	var n := d.orthogonal()
	# 가리키는 쪽으로 퍼지는 바깥 빛 (마우스를 올리면 더 넓게)
	if not locked:
		for k in 5:
			var rr := R + 4.0 + k * 3.5 + _h * 6.0
			draw_arc(c, rr, angle - 0.7, angle + 0.7, 24, Color(BRASS_HI, (0.05 + 0.03 * breath + _h * 0.06) * (1.0 - k / 5.0)), 3.0, true)
	# 그림자
	draw_circle(c + Vector2(0, 5), R + 3, Color(0, 0, 0, 0.35 * a))
	# 놋쇠 테 (어두운 바탕 + 위쪽이 밝은 반사)
	var rim := BRASS_DK.lerp(BRASS, 0.4 + _h * 0.4) if not locked else Color(0.3, 0.28, 0.26)
	draw_circle(c, R + 3, Color(rim, a))
	draw_arc(c, R + 2, PI * 1.1, PI * 1.9, 24, Color(BRASS_HI if not locked else Color(0.55, 0.52, 0.5), (0.7 + _h * 0.3) * a), 1.5, true)
	# 먹색 원판 (가운데가 조금 밝은 바다빛)
	for k in 6:
		var f := k / 5.0
		draw_circle(c, R - k * 4.5, Color(INK.lerp(Color(0.07, 0.17, 0.19), f * 0.8), a))
	draw_arc(c, R - 3, 0, TAU, 48, Color(BRASS, 0.35 * a), 1.0, true)
	# 눈금 8 개 (가리키는 방향 눈금은 길게)
	for k in 8:
		var th := angle + TAU * k / 8.0
		var v := Vector2.from_angle(th)
		var l := 7.0 if k == 0 else 3.5
		draw_line(c + v * (R - 4.0), c + v * (R - 4.0 - l), Color(BRASS_HI if k == 0 else BRASS, (0.9 if k == 0 else 0.45) * a), 1.5 if k == 0 else 1.0, true)
	# 나침반 바늘: 앞쪽 반은 밝은 놋쇠, 뒤쪽 반은 어두운 놋쇠, 가운데 축 못
	var tip := c + d * (R * 0.78 + _h * 2.0)
	var tail := c - d * R * 0.5
	var w := R * 0.2
	var front := PackedVector2Array([tip, c + n * w, c - n * w])
	var back_ := PackedVector2Array([c + n * w, tail, c - n * w])
	var hi := BRASS_HI.lerp(Color(1, 0.95, 0.8), _h * 0.5 + breath * 0.15) if not locked else Color(0.6, 0.58, 0.55)
	draw_colored_polygon(back_, Color(BRASS_DK.lightened(0.1), a))
	draw_colored_polygon(front, Color(hi, a))
	# 바늘 가운데 능선 (입체감)
	draw_line(tip, c, Color(1, 1, 1, 0.35 * a), 1.0, true)
	draw_polyline(PackedVector2Array([tip, c + n * w, tail, c - n * w, tip]), Color(0.1, 0.06, 0.02, 0.6 * a), 1.0, true)
	draw_circle(c, 4.0, Color(BRASS_DK, a))
	draw_circle(c, 2.4, Color(hi, a))


func _has_point(point: Vector2) -> bool:
	return point.distance_to(size * 0.5) <= R + 8.0
