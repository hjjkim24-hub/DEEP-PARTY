extends Control
## 조준경 마우스 커서 (대포 미니게임). 실제 마우스 화살표는 숨기고 이걸 그림.
## 촉수에 마우스가 닿으면 붉게 바뀌며 조여들고(lock), 쏘면 반동으로 살짝 커짐.

var lock := false          ## 촉수를 겨누는 중
var color := Color(1, 1, 1)
var _lk := 0.0             ## 0..1 lock 진행
var _kick := 0.0           ## 쏜 직후 반동
var _t := 0.0
var keep := 0.0            ## 게임이 매 프레임 채움. 0 이 되면 숨기고 마우스 화살표를 되돌림
var _hidden_mouse := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS   # 일시정지 메뉴에서도 마우스 화살표를 되돌릴 수 있게
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 50


func _exit_tree() -> void:
	if _hidden_mouse:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func fire() -> void:
	_kick = 1.0


func _process(delta: float) -> void:
	_t += delta
	keep = 0.0 if get_tree().paused or Net.menu_open else maxf(keep - delta, 0.0)
	visible = keep > 0.0
	if visible != _hidden_mouse:
		_hidden_mouse = visible
		Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN if visible else Input.MOUSE_MODE_VISIBLE)
	_lk = move_toward(_lk, 1.0 if lock else 0.0, delta * 7.0)
	_kick = move_toward(_kick, 0.0, delta * 4.0)
	queue_redraw()


func _draw() -> void:
	if not visible:
		return
	var c := get_local_mouse_position()
	var hot := Color(1.0, 0.25, 0.18)
	var col := color.lerp(hot, _lk)
	var shadow := Color(0, 0, 0, 0.55)
	var r := lerpf(46.0, 34.0, _lk) + _kick * 14.0
	# 바깥 고리 (어두운 테두리 + 색)
	draw_arc(c, r, 0, TAU, 64, shadow, 6.0, true)
	draw_arc(c, r, 0, TAU, 64, col, 3.0, true)
	# 안쪽 얇은 고리
	draw_arc(c, r * 0.55, 0, TAU, 48, Color(col, 0.45), 1.6, true)
	# 십자선 (가운데는 비움) + 바깥 눈금
	var gap := r * 0.28
	for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		var a: Vector2 = c + d * gap
		var b: Vector2 = c + d * (r + 14.0)
		draw_line(a, b, shadow, 5.0, true)
		draw_line(a, b, col, 2.2, true)
	# 잠금: 네 귀퉁이 꺾쇠가 돌며 조여듦
	if _lk > 0.01:
		var rr := r + 10.0 + (1.0 - _lk) * 22.0
		var spin := _t * 1.8
		for k in 4:
			var ang := spin + k * TAU / 4.0 + PI / 4.0
			draw_arc(c, rr, ang - 0.32, ang + 0.32, 12, Color(hot, _lk), 4.0, true)
	# 가운데 점
	draw_circle(c, 3.6, shadow)
	draw_circle(c, 2.4, col)
