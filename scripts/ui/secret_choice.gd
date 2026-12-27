class_name SecretChoice
extends Button
## 내가 고르는 양피지 카드. 마우스를 올리면 떠오르고 금빛으로 빛남. 아래에 숫자 키

var _face := {}
var _key := 0
var _up := 0.0


func setup(face: Dictionary, key: int, w: float) -> void:
	_face = face
	_key = key
	custom_minimum_size = Vector2(w, w * 1.45 + 26.0)
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	set_meta("pirate_done", true)
	set_meta("sfx", "snap")
	for s in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	mouse_entered.connect(_lift.bind(1.0))
	mouse_exited.connect(_lift.bind(0.0))


func _lift(to: float) -> void:
	if to > 0.5:
		Audio.play("hover")
	create_tween().tween_method(func(v: float) -> void:
		_up = v
		queue_redraw(), _up, to, 0.12)


func _draw() -> void:
	var w := custom_minimum_size.x
	var r := Rect2(0, 10.0 - _up * 10.0, w, w * 1.45)
	for k in 4:
		draw_rect(r.grow(2.0 + k * 3.0), Color(0, 0, 0, 0.1), true)
	if _up > 0.0:
		for k in 6:
			draw_rect(r.grow(2.0 + k * 2.5), Color(1.0, 0.82, 0.4, 0.12 * _up), true)
	SecretCard.face(self, r, _face, Color(0.88, 0.87, 0.85).lerp(Color.WHITE, _up))
	var kb := Rect2(w * 0.5 - 14, r.end.y - 13, 28, 26)
	draw_rect(kb, Color(HudStyle.INK, 0.96), true)
	draw_rect(kb, Color(HudStyle.BRASS_HI, 0.6 + 0.4 * _up), false, 1.0)
	draw_string(HudStyle.SERIF, kb.position + Vector2(0, 19), str(_key), HORIZONTAL_ALIGNMENT_CENTER, 28, 16, HudStyle.BONE_HI)
