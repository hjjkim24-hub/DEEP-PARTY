extends Node
## 점검용: 손님이 키보드로 상대를 쫓아가 부딪힘 → 내 화면에서 닿은 순간부터 효과(깃발 뺏기 · 화약통 넘기기)까지 걸린 시간 / 놓친 횟수
var g: Node
var _down := {}
var _c0 := 0
var _holder0 := -9
var _got := []
var _miss := 0


func _process(_d: float) -> void:
	if not is_instance_valid(g) or not g.playing or not g.walkers.has(g.net_me):
		return
	g.auto_human = false
	var me: Dictionary = g.walkers[g.net_me]
	var holder := int(g._holder)
	var flag: bool = "_flag" in g
	var target := -1
	if flag:
		target = holder if holder != g.net_me else -1
	elif holder == g.net_me:
		var bd := 1e9
		for s in g.walkers:
			if int(s) != g.net_me and not g.walkers[s]["out"]:
				var dd: float = ((g.walkers[s]["node"] as Node3D).position - (me["node"] as Node3D).position).length()
				if dd < bd:
					bd = dd
					target = int(s)
	var to := Vector3.ZERO
	if target >= 0 and g.walkers.has(target):
		to = (g.walkers[target]["node"] as Node3D).position - (me["node"] as Node3D).position
	elif flag and holder < 0:
		to = g._flag.global_position - (me["node"] as Node3D).position
	to.y = 0.0
	_press(to)
	# 닿음 재기 (서로 유예 시간일 때는 빼고)
	var busy: bool = float(g.get("_grace") if flag else g.get("_no_pass")) > 0.0
	var now := Time.get_ticks_msec()
	if _c0 > 0 and holder != _holder0:
		_got.append(now - _c0)
		print("CONTACT %s ok %d ms" % [g.name, now - _c0])
		_c0 = 0
	elif _c0 > 0 and now - _c0 > 700:
		_miss += 1
		print("CONTACT %s 놓침 d=%.2f" % [g.name, to.length()])
		_c0 = 0
	if _c0 == 0 and target >= 0 and not busy and to.length() < float(g.touch_r):
		_c0 = now
		_holder0 = holder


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
