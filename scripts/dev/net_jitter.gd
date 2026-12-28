extends Node
## 점검용: 온라인 미니게임에서 화면에 보이는 말이 얼마나 매끈하게 움직이는지 프레임마다 자리를 적음 (/tmp/jit.py 로 셈)
##   HUG=1 이면 키보드로 달리면서 가까운 말에 몸을 비빔 (서로 밀 때 떨리는지)
var g: Node
var board: Node        # 보드에서 쓸 때: 지금 열린 미니게임을 알아서 찾음
var _look := 0.0
var hug := false
var _down := {}
var _t := 0.0
var _mode := 0
var _dir := Vector3.ZERO


func _ready() -> void:
	process_priority = 1000      # 게임이 말을 다 옮긴 뒤에
	hug = OS.get_environment("HUG") != ""


func _process(d: float) -> void:
	if board != null:
		_look -= d
		if _look <= 0.0 and is_instance_valid(board):
			_look = 0.5
			var was := g if is_instance_valid(g) else null
			g = null
			for n in board.find_children("*", "", true, false):
				if "walkers" in n and "playing" in n:
					g = n
					break
			if g != null and g != was:
				print("PUPGAME ", g.get_script().resource_path.get_file())
	if not is_instance_valid(g) or not g.playing or not "walkers" in g:
		return
	var us := Time.get_ticks_usec()
	for s in g.walkers:
		var w: Dictionary = g.walkers[s]
		if w["out"] or not is_instance_valid(w["node"]):
			continue
		var n: Node3D = w["node"]
		print("PUP %d %d %.4f %.4f %.4f %d %.3f" % [s, us, n.position.x, n.position.z, d, 0 if w.has("net_pos") else (1 if int(s) == int(g.net_me) else 2), n.rotation.x])
	if hug and g.walkers.has(g.net_me):
		g.auto_human = false
		_run(d)


func _run(d: float) -> void:
	_t -= d
	var me: Vector3 = (g.walkers[g.net_me]["node"] as Node3D).position
	if _t <= 0.0:
		_mode = 1 - _mode
		_t = 2.5 if _mode == 1 else 1.2
		_dir = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	var to := _dir
	if _mode == 1:
		var bd := INF
		for s in g.walkers:
			var w: Dictionary = g.walkers[s]
			if int(s) == int(g.net_me) or w["out"] or bool(w["p"]["cpu"]):
				continue
			var v: Vector3 = (w["node"] as Node3D).position - me
			v.y = 0.0
			if v.length() < bd:
				bd = v.length()
				to = v
	_press(to)


func _press(to: Vector3) -> void:
	var want := {}
	if to.length() > 0.05:
		var fwd: Vector3 = -g.cam_base.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		var right := fwd.cross(Vector3.UP).normalized()
		var a := to.normalized()
		if a.dot(fwd) > 0.35: want[KEY_W] = true
		if a.dot(fwd) < -0.35: want[KEY_S] = true
		if a.dot(right) > 0.35: want[KEY_D] = true
		if a.dot(right) < -0.35: want[KEY_A] = true
	for k in [KEY_W, KEY_A, KEY_S, KEY_D]:
		if bool(_down.get(k, false)) != want.has(k):
			_down[k] = want.has(k)
			var e := InputEventKey.new()
			e.keycode = k
			e.physical_keycode = k
			e.pressed = want.has(k)
			Input.parse_input_event(e)
