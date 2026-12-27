extends Node
## 개발용: CPU 4 명으로 보드를 N 라운드 자동 진행하며 코인 흐름 기록 (COIN_STATS=1 로 COINLOG 출력)

var _kr := []
var _ov := {}      # 두 말이 포개져 있던 시간 (칸 자리 점검)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var rounds := int(OS.get_environment("CS_ROUNDS")) if OS.get_environment("CS_ROUNDS") != "" else 10
	Engine.time_scale = float(OS.get_environment("CS_SPEED")) if OS.get_environment("CS_SPEED") != "" else 3.0
	GameState.debug_autoplay = true
	GameState.debug_auto_minigames = true
	GameState.debug_round_limit = rounds
	# 2:2 가라앉은 섬 (진짜 규칙 그대로) · CS_BOARD=palm_shore 면 해변 개인전 · CS_KRAKEN=ship 처럼 크라켄 행동 고정
	var board := OS.get_environment("CS_BOARD") if OS.get_environment("CS_BOARD") != "" else "sunken_island"
	GameState.selected_mode = GameState.Mode.FREE_FOR_ALL if board == "palm_shore" else GameState.Mode.TEAM_2V2
	GameState.selected_board = board
	GameState.players[0] = {"kind": "cpu", "level": 1, "color": 0}
	for i in 3:
		GameState.players[i + 1] = {"kind": "cpu", "level": 1, "color": [2, 5, 8][i]}
	get_tree().change_scene_to_file("res://scenes/beach_race.tscn" if board == "palm_shore" else "res://scenes/board.tscn")
	if OS.get_environment("HITCH") != "":
		get_tree().root.add_child(load("res://scripts/dev/hitch_watch.gd").new())
		Engine.max_fps = 60
	var real_mg := OS.get_environment("CS_MG") != ""      # 미니게임도 진짜로 (자동 진행)
	var t0 := Time.get_ticks_msec()
	var said := false
	while Time.get_ticks_msec() - t0 < 3000000:
		await get_tree().process_frame
		Engine.time_scale = float(OS.get_environment("CS_SPEED")) if OS.get_environment("CS_SPEED") != "" else 3.0   # 보드가 1 배로 되돌려도 계속 빠르게
		var sc := get_tree().current_scene
		if sc and "rig_ranking" in sc and (sc.get("_pawns") as Array).size() == 4:
			if not said and sc.get("world") != null and not (sc.world.spaces as Array).is_empty():
				said = true
				var k := {}
				for sp: Dictionary in sc.world.spaces:
					var kk := ("ship:" if bool(sp.get("ship", false)) else "") + String(sp["kind"])
					k[kk] = int(k.get(kk, 0)) + 1
				print("KINDS ", board, " ", k)
				if OS.get_environment("CS_TILES") != "" and "_dist" in sc:
					for i in sc.world.spaces.size():
						var bp: Vector3 = sc.world.spaces[i]["pos"]
						print("TILE %d %s left=%s next=%s (%.2f, %.2f, %.1f)" % [i, sc.world.spaces[i]["kind"], sc._dist.get(i), sc.world.spaces[i].get("next"), bp.x, bp.z, bp.y])
				if OS.get_environment("CS_KRAKEN") != "" and "rig_kraken" in sc:
					sc.rig_kraken = OS.get_environment("CS_KRAKEN")
			if not real_mg and (sc.rig_ranking as Array).is_empty():      # 미니게임은 건너뛰고 무작위 등수로
				sc.rig_ranking = (sc._pawns as Array).duplicate()
				sc.rig_ranking.shuffle()
			_overlap(sc)
			if "_attacks" in sc:
				var now := [sc._attacks, sc._rage, sc.world.on_ship]
				if now != _kr:
					_kr = now
					print("KR round=%d attacks=%d last=%s rage=%d ship=%s cd=%d until=%d" % [sc._round, sc._attacks, sc._last_act, sc._rage, sc.world.on_ship, sc._attack_cd, sc._ship_until])
			if bool(sc.get("_ended")) or bool(sc.get("_game_over")):
				print("OVER round=", sc.get("_round"))
				break
		if sc and sc.name == "MainMenu" and Time.get_ticks_msec() - t0 > 20000:
			break
	print("COINSTATS DONE")
	get_tree().quit(0)


## 같은 칸의 두 말이 똑같은 자리에 1.5초 넘게 겹쳐 있으면 적음
func _overlap(sc: Node) -> void:
	var ps: Array = sc._pawns
	for i in ps.size():
		for j in range(i + 1, ps.size()):
			var a: Dictionary = ps[i]
			var b: Dictionary = ps[j]
			var key := i * 10 + j
			var hit: bool = int(a["tile"]) == int(b["tile"]) and bool(a.get("alive", true)) and bool(b.get("alive", true)) \
				and (a["node"] as Node3D).visible and (b["node"] as Node3D).visible \
				and Vector2(a["node"].position.x - b["node"].position.x, a["node"].position.z - b["node"].position.z).length() < 0.15
			var t := float(_ov.get(key, 0.0))
			_ov[key] = t + get_process_delta_time() if hit else 0.0
			if hit and t < 1.5 and float(_ov[key]) >= 1.5:
				print("OVERLAP round=%s tile=%d pawns=%d,%d spots=%s,%s" % [sc.get("_round"), int(a["tile"]), i, j, a.get("spot_at"), b.get("spot_at")])
