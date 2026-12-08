extends Node
## 개발용: 트레일러 장면 녹화.  (godot --write-movie f.png --fixed-fps 30 -- --trailer=<scene>)
## 음악 버스는 끄고 효과음만 녹음 (음악은 편집에서 따로 깔기).
## 기다리는 구간은 Engine.time_scale 을 올려 빨리 넘기고, 쓸 구간 앞뒤로 MARK 를 찍어 둠 (프레임 번호).

var _g: Node


var _keep_hud := false


func _process(_d: float) -> void:
	if _keep_hud:
		return
	# 영상에는 상태창(구석 정보창 · 라운드 · 내 말 버튼)을 안 보임
	if _g and is_instance_valid(_g) and "_chips" in _g:
		for k in ["_chips", "_round_label", "_my_pawn_btn"]:
			var c = _g.get(k)
			if c is CanvasItem:
				(c as CanvasItem).visible = false


## 연출 카메라를 a → b 로 천천히 미끄러지듯 (돌리 · 팬)
func _dolly(fa: Vector3, la: Vector3, fb: Vector3, lb: Vector3, time: float) -> void:
	_g._cine = 1.0
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void:
		var f := fa.lerp(fb, v)
		var l := la.lerp(lb, v)
		_g._cine_xf = Transform3D(Basis.looking_at(l - f, Vector3.UP), f), 0.0, 1.0, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _mark(n: String) -> void:
	print("MARK %s %d" % [n, Engine.get_frames_drawn()])


func _wait(t: float) -> void:
	await get_tree().create_timer(t, false).timeout


func _ready() -> void:
	var sc := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--trailer="):
			sc = a.get_slice("=", 1)
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), true)
	# 소프트웨어 렌더링이 느려서: MSAA 대신 FXAA
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	if OS.get_environment("TR_LANG") != "":
		Settings.language = OS.get_environment("TR_LANG")
		Settings.apply_language()
	await get_tree().process_frame
	if sc == "menu":
		Engine.time_scale = 6.0
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
		await _wait(6.0)
		# 끝 화면: 메뉴 버튼 · 버전 글씨는 숨기고, 가운데에 큰 로고가 새로 나타남
		var m: Node = get_tree().current_scene
		(m._pages["main"] as Control).visible = false
		for l in m.find_children("*", "Label", true, false):
			if "Build" in (l as Label).text:
				(l as Label).visible = false
		var lg: Control = load("res://scripts/ui/title_logo.gd").new()
		lg.text = m.GAME_TITLE
		lg.align_left = false
		lg.font_size = 300
		lg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var vw: Vector2 = (m as Control).get_viewport_rect().size   # UI 기준 크기 (1920x1080)
		lg.size = Vector2(1400, 620)
		lg.position = Vector2((vw.x - 1400) * 0.5, vw.y * 0.07)
		(m._pages["main"] as Control).get_parent().add_child(lg)
		Engine.time_scale = 1.0
		lg.play_intro()
		_mark("start")
		await _wait(4.0)
		_mark("end")
		get_tree().quit(0)
		return
	GameState.debug_autoplay = sc != "hud"
	_keep_hud = sc == "hud"
	GameState.selected_mode = GameState.Mode.TEAM_2V2
	GameState.selected_board = "sunken_island"
	GameState.players[0] = {"kind": "human", "color": 0, "team": "A", "hat": "top_hat", "accessory": "sunglasses", "nick": "Captain"}
	GameState.players[1] = {"kind": "cpu", "level": 1, "color": 2, "team": "B", "hat": "crown"}
	GameState.players[2] = {"kind": "cpu", "level": 1, "color": 5, "team": "A", "hat": "beanie", "accessory": "scarf"}
	GameState.players[3] = {"kind": "cpu", "level": 1, "color": 7, "team": "B", "hat": "party_hat", "accessory": "pearl_necklace"}
	if sc == "loadtime":
		var t0 := Time.get_ticks_msec()
		GameState.goto_scene("res://scenes/board.tscn")
		while _g == null or not ("hold_loop" in _g):
			await get_tree().process_frame
			_g = get_tree().current_scene
		print("LOAD scene_ready %d ms" % (Time.get_ticks_msec() - t0))
		while not _g._intro_done:
			await get_tree().process_frame
		print("LOAD intro_done %d ms" % (Time.get_ticks_msec() - t0))
		get_tree().quit(0)
		return
	Engine.time_scale = 8.0
	get_tree().change_scene_to_file("res://scenes/board.tscn")
	while _g == null or not ("hold_loop" in _g):
		await get_tree().process_frame
		_g = get_tree().current_scene
	_g.hold_loop = true
	while not _g._intro_done:
		await get_tree().process_frame
	await _wait(1.0)
	var w: Node = _g.world
	match sc:
		"hud":
			# 점검용: 내 차례 (주사위 · 버튼 · 구석 정보창이 다 보이는 상태) 화면 저장
			Engine.time_scale = 1.0
			for k in ["_chips", "_round_label", "_my_pawn_btn"]:
				var c = _g.get(k)
				if c is CanvasItem:
					(c as CanvasItem).visible = true
			await _wait(7.0)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/tr/hud_board.png")
			# 시안용: 말 초상화 (구석 정보창 안의 작은 화면) 저장
			var k := 0
			for p in _g._pawns:
				var ch: Node = p.get("chip")
				if ch == null:
					continue
				for vp in ch.find_children("*", "SubViewport", true, false):
					(vp as SubViewport).get_texture().get_image().save_png("/tmp/mock/por_%d.png" % int(p["slot"]))
					k += 1
					break
			print("PORTRAITS ", k)
			print("HUDSHOT saved")
			# 차례 알림 · 가방 서랍도 한 장씩
			var me: Dictionary = _g._pawns[0]
			me["items"] = ["potion", "shield", "net"]
			me["coins"] = 24
			_g._refresh_chip(me)
			_g._turn_banner(_g._pawns[1])
			await _wait(0.35)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/tr/hud_banner.png")
			await _wait(1.6)
			_g._open_bag(me)
			await _wait(0.8)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/tr/hud_bag.png")
			for d in _g._popup_root.get_children():
				if d is BagDrawer:
					d.queue_free()
			_g._bag_open = false
			# 내 차례 · 주사위 전 상태를 잠깐 흉내 (명령줄 · 펼친 상태창 확인용)
			_g._turn_pawn = me
			_g._highlight_chip(me)
			_g._awaiting_roll = true
			await _wait(0.6)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/tr/hud_turn.png")
			get_tree().quit(0)
			return
		"wake":
			# 잔잔한 섬: 두 각도로 천천히 훑은 뒤 → 크라켄이 깨어남
			_g._move_camera(w.overview, w.overview_zoom * 0.8, 0.01)
			var c: Vector3 = w.spaces[w.start_index]["pos"]
			_dolly(c + Vector3(-26.0, 12.0, 26.0), c + Vector3(-4.0, 0, -6.0), c + Vector3(-26.0, 12.0, 26.0), c + Vector3(-4.0, 0, -6.0), 0.01)
			await _wait(1.0)
			Engine.time_scale = 1.0
			_mark("calm")
			_dolly(c + Vector3(-26.0, 12.0, 26.0), c + Vector3(-4.0, 0, -6.0), c + Vector3(-9.0, 7.0, 19.0), c + Vector3(4.0, 0, -9.0), 3.8)
			await _wait(3.7)
			# 두 번째 각도: 반대쪽에서 낮게, 말들 쪽으로 미끄러지듯
			_mark("calm2")
			_dolly(c + Vector3(15.0, 3.4, -7.0), c + Vector3(0, 0.6, 0), c + Vector3(6.5, 2.0, -1.5), c + Vector3(-1.5, 0.8, 1.0), 3.3)
			await _wait(3.2)
			# 앞부분(음악 끊기 · 카메라 이동)은 빨리, 솟아오르기 직전부터 제 속도
			Engine.time_scale = 8.0
			_g._kraken_wakes()
			await _wait(1.15)
			Engine.time_scale = 1.0
			_mark("wake")
			await _wait(4.2)
			_mark("end")
			get_tree().quit(0)
			return
		"slam":
			_g._kraken_awake = true
			w.kraken_awaken()
			_g._attacks = 1
			await _g._kraken_barrage(0)
			var tg: Array = w.danger_tiles()
			var t0: int = tg[0]
			var q: Dictionary = _g._pawns[1]
			q["tile"] = t0
			(q["node"] as Node3D).position = _g._spot_on(t0, q)
			var tp: Vector3 = w.spaces[t0]["pos"]
			var dv: Vector3 = w._dangers[t0]["dir"]
			var side := Vector3(-dv.z, 0, dv.x)
			_g._move_camera(tp, 1.6, 0.01)
			_g._cinematic(tp + side * 9.0 - dv * 2.0 + Vector3(0, 3.6, 0), tp - dv * 1.0 + Vector3(0, 1.2, 0), 1.0, 0.01)
			# 셰이더 준비: 한 번 미리 내려침
			w.tentacle_strike(int(tg[tg.size() - 1]))
			await _wait(3.0)
			Engine.time_scale = 1.0
			_mark("start")
			await _wait(0.4)
			w.tentacle_strike(t0)
			Audio.play("kraken_rise")
			await _wait(1.1)
			Audio.play("kraken_slam")
			_g._shake_camera(1.0, 0.9)
			await _wait(0.3)
			await _g._damage(q, 1)
			await _wait(1.0)
			_mark("end")
		"storm":
			# 촉수 폭풍: 판 전체에 촉수가 한꺼번에 내려침 (내 팀원 칸 하나 포함)
			_g._kraken_awake = true
			w.kraken_awaken()
			_g._attacks = 2
			await _g._kraken_barrage(0)
			var tg2: Array = w.danger_tiles()
			var q2: Dictionary = _g._pawns[1]
			q2["tile"] = int(tg2[0])
			(q2["node"] as Node3D).position = _g._spot_on(int(tg2[0]), q2)
			w.tentacle_strike(int(tg2[tg2.size() - 1]))
			await _wait(3.0)
			Engine.time_scale = 1.0
			_mark("start")
			await _g._mass_strike(tg2)
			await _wait(0.6)
			_mark("end")
		"kshot":
			# 점검용 사진: 깨어난 크라켄 (판 전체 · 눈 가까이 · 촉수 가까이)
			_g._kraken_awake = true
			w.kraken_awaken()
			await _wait(5.5)
			_g._follow = null
			_g._cinematic(Vector3(0, w.half_d * 1.3, w.half_d * 1.7), Vector3(0, 0, -w.half_d * 0.25), 1.0, 0.01)
			await _wait(0.6)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/tr/k_over.png")
			var ep: Vector3 = w.kraken_eye_pos()
			_g._cinematic(ep + Vector3(0, -6, 26), ep, 1.0, 0.01)
			await _wait(0.6)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/tr/k_face.png")
			var c0: Dictionary = w.kraken_coils[0]
			var hp: Vector3 = c0["hit"]
			_g._cinematic(hp + Vector3(9, 7, 12), hp + Vector3(-2, 2, -3), 1.0, 0.01)
			await _wait(0.6)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/tr/k_arm.png")
			await _wait(0.4)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/tr/k_arm2.png")
			get_tree().quit(0)
		"kcoil":
			# 점검용: 판 전체를 보며 촉수가 솟는 모습
			_g._follow = null
			_g._cinematic(Vector3(0, w.half_d * 1.5, w.half_d * 1.9), Vector3(0, 0, -w.half_d * 0.3), 1.0, 0.01)
			await _wait(0.5)
			Engine.time_scale = 1.0
			_mark("start")
			w.kraken_awaken()
			await _wait(3.2)
			_mark("end")
		"kstorm":
			# 크라켄이 행동 카드를 뽑음 → 칸 표시 → 말들이 여기저기 흩어져 있는 판에 촉수 폭풍 → 한 명이 맞음
			_g._kraken_awake = true
			w.kraken_awaken()
			var ids: Array = range(w.spaces.size())
			var rng := RandomNumberGenerator.new()
			rng.seed = 11
			for p in _g._pawns:
				var ti: int = int(ids[rng.randi() % ids.size()])
				p["tile"] = ti
				(p["node"] as Node3D).position = _g._spot_on(ti, p)
			await _wait(3.5)
			Engine.time_scale = 1.0
			_mark("start")
			_g.rig_kraken = "barrage"
			var kd := [false]
			var kt := func() -> void:
				await _g._kraken_turn(1)
				kd[0] = true
			kt.call()
			# 카드가 뒤집혀 '촉수 폭풍'이 보이고 조금 뒤까지만 제 속도, 칸 표시 연출은 빨리 감기
			while String(_g.shot_hint) != "60_kraken_card_barrage" and not kd[0]:
				await get_tree().process_frame
			await _wait(1.6)
			_mark("card_end")
			Engine.time_scale = 8.0
			while not kd[0]:
				await get_tree().process_frame
			_mark("marked")
			var tg3: Array = w.danger_tiles()
			var q3: Dictionary = _g._pawns[1]
			q3["tile"] = int(tg3[0])
			(q3["node"] as Node3D).position = _g._spot_on(int(tg3[0]), q3)
			Engine.time_scale = 8.0
			await _wait(1.0)
			Engine.time_scale = 1.0
			_mark("storm")
			await _g._mass_strike(tg3)
			await _wait(0.8)
			_mark("end")
		"eel":
			var me3: Dictionary = _g._my_pawn()
			var et: int = w.spaces_of_kind("eel")[0]
			me3["tile"] = et
			(me3["node"] as Node3D).position = _g._spot_on(et, me3)
			var nt: int = et
			for k in 2:
				nt = int(w.spaces[nt]["links"][0]) if k == 0 else int(w.spaces[nt]["links"][-1])
			var vic: Dictionary = _g._pawns[1]
			vic["tile"] = nt
			(vic["node"] as Node3D).position = _g._spot_on(nt, vic)
			_g._move_camera((w.spaces[et]["pos"] as Vector3), 1.7, 0.01)
			await _wait(1.0)
			Engine.time_scale = 1.0
			_mark("start")
			_g._eel(me3)
			while String(_g.shot_hint) != "66_eel_zap":
				await get_tree().process_frame
			await _wait(1.6)
			_mark("end")
			get_tree().quit(0)
			return
		"chance":
			var me4: Dictionary = _g._my_pawn()
			var ch: int = w.spaces_of_kind("chance")[2]
			me4["tile"] = ch
			(me4["node"] as Node3D).position = _g._spot_on(ch, me4)
			_g._move_camera((w.spaces[ch]["pos"] as Vector3), 2.0, 0.01)
			_g._move_camera((w.spaces[ch]["pos"] as Vector3), 1.3, 1.6)
			await _wait(1.0)
			Engine.time_scale = 1.0
			_mark("start")
			_g.rig_card = "harpoon"
			var cd := [false]
			var cf := func() -> void:
				await _g._draw_card(me4)
				cd[0] = true
			cf.call()
			while String(_g.shot_hint) != "64b_harpoon_hit" and not cd[0]:
				await get_tree().process_frame
			await _wait(1.3)
			_mark("end")
			get_tree().quit(0)
			return
		"auction":
			_g.force_auction_item = "diving_bell"
			for p in _g._pawns:
				p["coins"] = 14 + 5 * int(p["slot"])
				_g._refresh_chip(p)
			# 입찰 구간은 빨리 넘기고, 패를 뒤집는 순간부터 제 속도
			var done := [false]
			var run := func() -> void:
				await _g._auction(_g._my_pawn())
				done[0] = true
			run.call()
			while String(_g.shot_hint) != "71_auction_reveal" and not done[0]:
				await get_tree().process_frame
			await _wait(6.6)
			Engine.time_scale = 1.0
			_mark("start")
			while String(_g.shot_hint) != "72_auction_sold" and not done[0]:
				await get_tree().process_frame
			await _wait(1.4)
			_mark("end")
			get_tree().quit(0)
			return
		"cannon":
			await _g._kraken_ship(1)
			var me: Dictionary = _g._my_pawn()
			var ct: int = w.ship.ids["S5"]
			me["tile"] = ct
			(me["node"] as Node3D).position = _g._spot_on(ct, me)
			for p in _g._pawns:
				p["coins"] = 20
				_g._refresh_chip(p)
			await _wait(2.0)
			_g._cannon(me)
			while String(_g.shot_hint) != "63a_cannon_aim":
				await get_tree().process_frame
			Engine.time_scale = 1.0
			_mark("start")
			while String(_g.shot_hint) != "63c_cannon_hit":
				await get_tree().process_frame
			await _wait(1.6)
			_mark("end")
			get_tree().quit(0)
			return
		"helm":
			await _g._kraken_ship(1)
			var me2: Dictionary = _g._my_pawn()
			var hz: int = w.ship.ids["P2"]
			me2["tile"] = hz
			(me2["node"] as Node3D).position = _g._spot_on(hz, me2)
			await _wait(2.0)
			Engine.time_scale = 1.0
			_mark("start")
			_g._helm(me2)
			await _wait(4.9)
			_mark("end")
			get_tree().quit(0)
			return
	await _wait(0.5)
	get_tree().quit(0)
