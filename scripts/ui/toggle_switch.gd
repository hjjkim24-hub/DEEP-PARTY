extends Button
## 클릭하면 켜지고 꺼지는 스위치 (손잡이가 부드럽게 미끄러져요).

const ON_COLOR := Color(0.784, 0.639, 0.353)       ## 놋쇠 (HudStyle.BRASS)
const OFF_COLOR := Color(0.02, 0.063, 0.078, 0.85)
const KNOB := Color(0.957, 0.925, 0.855)

var _k := 0.0


## 만들자마자 켜고 끌 수 있는 단추로. (화면에 붙은 뒤에 하면, 그 전에 넣은 "켜짐" 값이 무시돼서 늘 꺼짐으로 보였음)
func _init() -> void:
	toggle_mode = true


func _ready() -> void:
	flat = true
	text = ""
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(84, 44)
	_k = 1.0 if button_pressed else 0.0


func _process(delta: float) -> void:
	var target := 1.0 if button_pressed else 0.0
	if absf(_k - target) > 0.001:
		_k = move_toward(_k, target, delta * 7.0)
		queue_redraw()


func _draw() -> void:
	var w := 80.0
	var h := 40.0
	var rect := Rect2(Vector2(size.x - w, (size.y - h) * 0.5), Vector2(w, h))
	var sb := StyleBoxFlat.new()
	sb.bg_color = OFF_COLOR.lerp(ON_COLOR, _k)
	sb.set_corner_radius_all(int(h * 0.5))
	sb.anti_aliasing = true
	sb.border_color = Color(0.965, 0.863, 0.604, 0.95 if is_hovered() else 0.5)
	sb.set_border_width_all(2 if is_hovered() else 1)
	draw_style_box(sb, rect)
	var kx := lerpf(rect.position.x + h * 0.5, rect.end.x - h * 0.5, _k)
	draw_circle(Vector2(kx, rect.get_center().y + 1.5), h * 0.36, Color(0, 0, 0, 0.18))
	draw_circle(Vector2(kx, rect.get_center().y), h * 0.36, KNOB)
