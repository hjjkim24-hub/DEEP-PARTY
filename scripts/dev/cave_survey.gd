extends Node
## 개발용: 동굴 탈출 코스를 구간별로 촬영 (--cave-survey)
const GS := preload("res://scripts/autoload/game_state.gd")


func _ready() -> void:
	await get_tree().process_frame
	var cur := get_tree().current_scene
	if cur:
		cur.queue_free()
	var layer := CanvasLayer.new()
	get_tree().root.add_child.call_deferred(layer)
	await get_tree().process_frame
	var ps := []
	for s in 4:
		ps.append({"slot": s, "name": "CPU %d" % (s + 1), "cpu": true, "color": GS.PALETTE[GS.DEFAULT_COLOR_ORDER[s]], "look": {}})
	var mg: Control = load("res://scripts/minigames/cave_run.gd").new()
	mg.setup(ps, true, Callable())
	layer.add_child(mg)
	mg.run()
	while not mg.playing:
		await get_tree().process_frame
	var xs := [140.0, 152.0]
	for x in xs:
		mg.set_meta("survey_x", x)
		await get_tree().create_timer(1.4).timeout
		get_viewport().get_texture().get_image().save_png("/tmp/cave/x%03d.png" % int(x))
	get_tree().quit(0)
