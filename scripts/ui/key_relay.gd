extends Control
## 열린 창이 키보드를 받을 때: 누른 키를 신호로 넘기고 먹어 버림 (뒤의 보드가 SPACE 등을 안 받게)

signal key_pressed(code: int)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if ke and ke.pressed and not ke.echo and is_visible_in_tree():
		key_pressed.emit(int(ke.keycode))
		if ke.keycode == KEY_ESCAPE or (ke.keycode >= KEY_1 and ke.keycode <= KEY_4):
			get_viewport().set_input_as_handled()
