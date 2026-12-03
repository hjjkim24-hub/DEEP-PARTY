extends Node
## 개발용: CPU 4 명으로 보드를 N 라운드 자동 진행하며 코인 흐름 기록 (COIN_STATS=1 로 COINLOG 출력)

func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var rounds := int(OS.get_environment("CS_ROUNDS")) if OS.get_environment("CS_ROUNDS") != "" else 10
	Engine.time_scale = float(OS.get_environment("CS_SPEED")) if OS.get_environment("CS_SPEED") != "" else 3.0
	GameState.debug_autoplay = true
	GameState.debug_auto_minigames = true
	GameState.debug_round_limit = rounds
	GameState.selected_mode = GameState.Mode.FREE_FOR_ALL
	GameState.selected_board = "sunken_island"
	GameState.players[0] = {"kind": "host", "color": 0}
	for i in 3:
		GameState.players[i + 1] = {"kind": "cpu", "level": 1, "color": [2, 5, 8][i]}
	get_tree().change_scene_to_file("res://scenes/board.tscn")
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 3000000:
		await get_tree().create_timer(1.0).timeout
		var sc := get_tree().current_scene
		if sc and sc.name == "MainMenu" and Time.get_ticks_msec() - t0 > 20000:
			break
	print("COINSTATS DONE")
	get_tree().quit(0)
