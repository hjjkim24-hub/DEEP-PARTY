extends SceneTree
func _init():
	for id in ["palm_shore", "sunken_island"]:
		var w = load("res://scripts/world3d/board_world.gd").new()
		w.map_id = id
		root.add_child(w)
		await process_frame
		await process_frame
		var c := {}
		for s in w.spaces:
			c[s["kind"]] = c.get(s["kind"], 0) + 1
		print("BOARD ", id, " total=", w.spaces.size(), " ", c)
		w.queue_free()
		await process_frame
	quit()
