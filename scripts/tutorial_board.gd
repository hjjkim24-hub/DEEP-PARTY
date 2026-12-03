extends "res://scripts/board/board_session.gd"
## 튜토리얼 보드. 보드 고르기에서 튜토리얼 상자를 열면 여기로 와요. (보드 진행 공통 부분은 board_session.gd)
## 핵심만: 생존 규칙 → 주사위 → 크라켄의 붉은 칸 (실제로 내려침) → 끝. 나머지(칸 종류 · 화면 조작 · 갈림길)는 하면서 알게 됨


## 튜토리얼도 크라켄 생존전 규칙 (하트)
func survival() -> bool:
	return true


func _after_intro() -> void:
	_run_tutorial()


## 내 차례 한 번: 주사위만 안내 (갈림길은 알아서 정해진 길로 · 칸 효과는 그대로)
func _guided_turn(target: int, roll_text: String, shot: String) -> void:
	var me := _my_pawn()
	var plan := _plan(me, target)
	_play_turn(me, int(plan["rig"]), plan["forced"])
	await _wait_for(func() -> bool: return _awaiting_roll)
	await _say({"text": roll_text, "target": func() -> Control: return _dice_btn, "pad": 6.0,
		"until": func() -> bool: return _dice_hit, "auto": _hit_dice, "shot": shot})
	while not _landed:
		if _choosing:
			_pick_forced()
		await get_tree().process_frame
	await _tile_effect(me)


func _run_tutorial() -> void:
	_overlay = TutorialOverlay.new()
	_overlay.name = "Tutorial"
	_ui.add_child(_overlay)
	_overlay.finished.connect(_on_tutorial_finished)
	_overlay.skipped.connect(_exit_to_menu)
	# 네 모서리는 플레이어 정보 → 건너뛰기 버튼은 가운데 위로
	_overlay._skip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 22)
	_overlay._skip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var me := _my_pawn()

	await _say({"text": "Survive the kraken! Everyone has 3 hearts - lose them all and you're out. The last one standing wins!",
		"target": func() -> Control: return _pawns[0]["chip"], "pad": 10.0, "shot": "17b_hud"})

	# 1) 주사위
	await _guided_turn(_tile_near(11.2, 0.0), "It's your turn! Click the dice above your pawn to roll it.", "22_dice")

	# 2) 크라켄: 바로 앞 칸을 붉게 표시하고 실제로 내려침
	var ahead := -1
	for l in world.spaces[int(me["tile"])]["links"]:
		if int(l) != int(me["prev"]) and int(l) != world.start_index:
			ahead = int(l)
			break
	if ahead < 0:
		ahead = int(world.spaces[int(me["tile"])]["links"][0])
	_follow = null
	_move_camera(world.spaces[ahead]["pos"], 1.6, 0.8)
	await get_tree().create_timer(0.8, false).timeout
	world.mark_danger(ahead)
	Audio.play("tick")
	await _say({"text": "Every 3 rounds the kraken marks red spaces and smashes them at the end of the next round. Get caught and you lose a heart - don't stop on red!",
		"dim": false, "shot": "25_kraken_red"})
	Audio.play("kraken_rise")
	world.tentacle_strike(ahead)
	await world.tentacle_slammed
	Audio.play("kraken_slam")
	_shake_camera(0.55, 0.4)
	await get_tree().create_timer(1.2, false).timeout

	# 3) 끝
	_highlight_chip({})
	await _say({"text": "That's it! You'll pick up the rest as you play. Good luck!", "shot": "26_kraken_strike"})
	_overlay.finish()


func _on_tutorial_finished() -> void:
	GameState.tutorial_active = false
	var banner := Label.new()
	banner.text = "TUTORIAL COMPLETE!"
	banner.add_theme_font_size_override("font_size", 72)
	banner.add_theme_color_override("font_outline_color", DEEP)
	banner.add_theme_constant_override("outline_size", 18)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	banner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	banner.modulate.a = 0.0
	_fade.get_parent().add_child(banner)
	Audio.play("start")
	var t := create_tween()
	t.tween_property(banner, "modulate:a", 1.0, 0.3)
	t.tween_interval(1.6)
	await t.finished
	_exit_to_menu()
