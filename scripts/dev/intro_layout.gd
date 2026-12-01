extends Node
## 개발용: 미니게임 소개 화면마다 오른쪽 설명 묶음의 높이를 재서 아래 준비 카드(y 892)와 겹치는지 출력
const Minigames := preload("res://scripts/minigames/registry.gd")
const Intro := preload("res://scripts/minigames/minigame_intro.gd")
const GS := preload("res://scripts/autoload/game_state.gd")


func _ready() -> void:
	await get_tree().process_frame
	var cur := get_tree().current_scene
	if cur:
		cur.queue_free()
	var players := []
	for s in 4:
		players.append({"slot": s, "name": "CPU %d" % (s + 1), "cpu": true, "color": GS.PALETTE[s], "look": {}})
	if "--intro-shot" in OS.get_cmdline_user_args():
		TranslationServer.set_locale("ko")
		var it0: Control = Intro.new()
		it0.setup("water_cannon", players, true)
		get_tree().root.add_child(it0)
		var worst := 0.0
		var last := Time.get_ticks_usec()
		for k in 90:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			worst = maxf(worst, (now - last) / 1000.0)
			last = now
		print("INTRO worst frame ms: ", worst)
		get_viewport().get_texture().get_image().save_png("/tmp/intro_shot.png")
		get_tree().quit(0)
		return
	for lang in ["ko", "en"]:
		TranslationServer.set_locale(lang)
		for id in Minigames.ids():
			var it: Control = Intro.new()
			it.setup(id, players, true)
			get_tree().root.add_child(it)
			for k in 8:
				await get_tree().process_frame
			var side: Control = null
			for c in it._arena.get_children():
				if c is VBoxContainer and c.position.x > 1100:
					side = c
			var h := side.size.y * side.scale.y if side else -1.0
			var parts := []
			for c in side.get_children():
				parts.append("%s:%d" % [c.get_class().left(5), int((c as Control).size.y)])
			var desc_fs := -1
			var st := [side]
			while not st.is_empty():
				var n: Node = st.pop_back()
				st.append_array(n.get_children())
				if n is Label and (n as Label).autowrap_mode != TextServer.AUTOWRAP_OFF and (n as Label).text.length() > 60:
					desc_fs = (n as Label).get_theme_font_size("font_size")
			print("LAYOUT %s %-15s side_h=%4d bottom=%4d fs=%d %s %s" % [lang, id, h, 278 + h, desc_fs, parts, "OVERLAP" if 278 + h > 880 else "ok"])
			it.queue_free()
			await get_tree().process_frame
	get_tree().quit(0)
