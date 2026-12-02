extends Node
## 개발용: 관전 점검 (--spec-test=<id>) — 내 말을 먼저 끝나게 하고 화면 촬영
const GS := preload("res://scripts/autoload/game_state.gd")


func _ready() -> void:
	var id := "cave_run"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--spec-test="):
			id = a.get_slice("=", 1)
	await get_tree().process_frame
	var cur := get_tree().current_scene
	if cur:
		cur.queue_free()
	var layer := CanvasLayer.new()
	get_tree().root.add_child.call_deferred(layer)
	await get_tree().process_frame
	var ps := []
	for s in 4:
		ps.append({"slot": s, "name": "You" if s == 0 else "CPU %d" % s, "cpu": s != 0, "color": GS.PALETTE[GS.DEFAULT_COLOR_ORDER[s]], "look": {}})
	var mg: Control = load("res://scripts/minigames/%s.gd" % id).new()
	mg.setup(ps, false, Callable())
	layer.add_child(mg)
	mg.run()
	while not mg.playing:
		await get_tree().process_frame
	await get_tree().create_timer(3.0).timeout
	match id:
		"cave_run":
			mg._P[0]["x"] = mg.FINISH_X + 0.2
			mg._finish(0, 3.0)
		"slippery_deck":
			mg.walkers[0]["pos"].z = mg.FINISH_Z - 0.5
		"mast_climb":
			mg._lanes[0]["h"] = mg.TOP
			mg._finish(0, 3.0)
		"water_cannon":
			mg.walkers[0]["out"] = true
	await get_tree().create_timer(2.5).timeout
	get_viewport().get_texture().get_image().save_png("/tmp/spec_%s_a.png" % id)
	Input.parse_input_event(_key(KEY_TAB, true))
	await get_tree().create_timer(0.2).timeout
	Input.parse_input_event(_key(KEY_TAB, false))
	await get_tree().create_timer(1.5).timeout
	get_viewport().get_texture().get_image().save_png("/tmp/spec_%s_b.png" % id)
	print("SPEC ", id, " slot=", mg.spec_slot())
	get_tree().quit(0)


func _key(k: Key, down: bool) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = down
	return e
