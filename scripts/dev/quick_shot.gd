extends Node
## 개발용: 보드 게임 화면 몇 장만 빨리 찍고 종료 (전체 투어는 30분, 이건 몇 분)
##   godot --path . -- --quick-shot=map,kraken --shots-dir=/절대/경로
## 찍을 수 있는 장면: map(맵 전체), kraken(크라켄 정면), eye(눈 클로즈업), tile(칸 가까이), village(마을), board(평소 게임 화면)

var _dir := "user://shots"
var _want: PackedStringArray = ["map"]


func _ready() -> void:
	Engine.physics_ticks_per_second = 20
	Engine.max_physics_steps_per_frame = 1000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots-dir="):
			_dir = a.substr("--shots-dir=".length())
		elif a.begins_with("--quick-shot="):
			_want = a.substr("--quick-shot=".length()).split(",", false)
		elif a.begins_with("--lang="):
			TranslationServer.set_locale(a.substr("--lang=".length()))
	DirAccess.make_dir_recursive_absolute(_dir)
	get_tree().create_timer(1500.0, true, false, true).timeout.connect(func() -> void:
		print("QUICK SHOT TIMEOUT")
		get_tree().quit(2))
	_run()


## 미니게임 무대 가운데(0,0,0)를 여러 방향에서 가까이 (모형 확인용)
func _mg_close(id: String) -> void:
	var Reg := load("res://scripts/minigames/registry.gd")
	var ps: Array = []
	for i in 4:
		ps.append({"slot": i, "name": "P%d" % i, "cpu": true, "color": Color.from_hsv(i * 0.25, 0.6, 0.9), "look": {}})
	var layer := CanvasLayer.new()
	get_tree().root.add_child(layer)
	var mg: Control = Reg.create(id, RandomNumberGenerator.new())
	mg.setup(ps, true, Callable())
	layer.add_child(mg)
	await get_tree().create_timer(1.5).timeout
	if OS.get_environment("AMB") != "":
		mg.env.ambient_light_energy = float(OS.get_environment("AMB"))
	if OS.get_environment("NOSUN") != "":
		mg.sun.visible = false
	if OS.get_environment("OPENALL") != "" and mg.has_method("_open_one"):
		for i in 9:
			mg._open_one(0.3)
		await get_tree().create_timer(0.5).timeout
	var views := [Vector3(-3.2, 2.4, 3.4), Vector3(3.4, 2.0, -2.8), Vector3(0.0, 4.6, 0.8), Vector3(3.8, 1.2, 1.0)]
	for k in views.size():
		mg.cam_base = Transform3D(Basis.looking_at(Vector3(0, 0.5, 0) - views[k], Vector3.UP), views[k])
		await get_tree().create_timer(0.8).timeout
		await _shot("mgc_%s_%d" % [id, k])


func _mg_shot(id: String, intro_only: bool) -> void:
	if OS.get_environment("GFX") != "":      # 화질 낮음 · 중간 · 높음 (0 · 1 · 2)
		Settings.gfx_quality = int(OS.get_environment("GFX"))
		Settings.apply_graphics()
	if OS.get_environment("QS_LANG") != "":
		Settings.language = OS.get_environment("QS_LANG")
		Settings.apply_language()
	var Reg := load("res://scripts/minigames/registry.gd")
	var cols := [Color("ff7a6b"), Color("6bd4ff"), Color("ffd36b"), Color("9dff6b")]
	var ps: Array = []
	for i in 4:
		ps.append({"slot": i, "name": (OS.get_environment("QS_NICK") if OS.get_environment("QS_NICK") != "" else "You") if i == 0 else "CPU %d" % i, "cpu": i != 0, "color": cols[i], "look": {}})
		GameState.players[i] = {"kind": "human" if i == 0 else "cpu", "level": 1, "color": i}
	var layer := CanvasLayer.new()
	get_tree().root.add_child(layer)
	var rr := RandomNumberGenerator.new()
	if intro_only:
		var Intro := load("res://scripts/minigames/minigame_intro.gd")
		var it: Control = Intro.new()
		it.setup(id, ps, OS.get_environment("JITTER") == "" and OS.get_environment("QS_HUMAN") == "", Callable())
		layer.add_child(it)
		if OS.get_environment("JITTER") != "":
			await get_tree().create_timer(2.0).timeout
			var seen := {}
			for f in 60:
				await get_tree().process_frame
				for sl in it._cards:
					var w: Control = it._cards[sl]["panel"]
					var key := "%d:%s:%s" % [sl, w.global_position.round(), w.size.round()]
					var card: Control = w.get_child(0)
					key += ":" + str(card.size.round())
					seen[key] = true
			print("JITTER keys=", seen.size(), " ", seen.keys())
			get_tree().quit(0)
			return
		await get_tree().create_timer(4.0).timeout
		await _shot("mgi_" + id + "_a")
		await get_tree().create_timer(4.0).timeout
		await _shot("mgi_" + id + "_b")
		return
	var mg: Control = Reg.create(id, rr)
	mg.setup(ps, true, Callable())
	# 느린 화면(소프트웨어 렌더)에서도 한 프레임에 지나는 게임 시간이 짧도록 (움직임이 실제 게임과 같게)
	if OS.get_environment("TIMESCALE") != "":
		Engine.time_scale = float(OS.get_environment("TIMESCALE"))
	layer.add_child(mg)
	var t0 := Time.get_ticks_msec()
	if OS.get_environment("RANKS") != "":
		var rr2: Array = await mg.run()
		print("RANKS order=", rr2.map(func(p: Dictionary) -> int: return int(p["slot"])), " ranks=", mg.final_ranks, " scores=", mg.scores, " t=", (Time.get_ticks_msec() - t0) / 1000.0)
		get_tree().quit(0)
		return
	mg.run()
	if OS.get_environment("BGTEST") != "":
		mg.env.background_color = Color(1, 0, 1)
	if OS.get_environment("BIGTRACE") != "":
		var t0b := Time.get_ticks_msec()
		var last := ""
		while Time.get_ticks_msec() - t0b < 6000:
			await get_tree().process_frame
			var now := []
			for l in mg._overlay.get_children():
				if l is Label and (l as Label).text != "":
					now.append((l as Label).text)
			var key := ",".join(now)
			if key != last:
				print("BIGTRACE %.2f [%s]" % [(Time.get_ticks_msec() - t0b) / 1000.0, key])
				last = key
		get_tree().quit(0)
		return
	if OS.get_environment("SHOTS") != "":
		await get_tree().create_timer(4.0).timeout
		await _shot("mg_%s_x" % id)
		get_tree().quit(0)
		return
	var k := 0
	var every := float(OS.get_environment("MGEVERY")) if OS.get_environment("MGEVERY") != "" else 3.2
	var limit := int(OS.get_environment("MGLIMIT")) if OS.get_environment("MGLIMIT") != "" else 60000
	if OS.get_environment("MGSTART") != "":
		await get_tree().create_timer(float(OS.get_environment("MGSTART"))).timeout
	while is_instance_valid(mg) and Time.get_ticks_msec() - t0 < limit:
		await get_tree().create_timer(every).timeout
		if OS.get_environment("NOHUD") != "":   # 썸네일용: 점수 · 시간 · 큰 글씨 숨김
			for c in mg.get_children():
				if c is CanvasItem and c != mg.vpc:
					(c as CanvasItem).visible = false
		await _shot("mg_%s_%02d" % [id, k])
		k += 1
		if not mg.playing and k > 3:
			break
		if OS.get_environment("MGCOUNT") != "" and k >= int(OS.get_environment("MGCOUNT")):
			break
	print("MG ranking: ", mg._ranking().map(func(p: Dictionary) -> String: return p["name"]))


## 게임이 shot_hint 를 차례로 내보낼 때마다 한 장씩
## 느린 화면(1초에 1장)에서 카메라를 옮긴 직후 찍으면 한 장 전 화면이 찍혀서, 몇 장 더 그린 뒤 찍음
func _settle() -> void:
	for k in 3:
		await get_tree().process_frame


func _catch(g: Node, hints: Array, prefix: String) -> void:
	var got := {}
	var t0 := Time.get_ticks_msec()
	while got.size() < hints.size() and Time.get_ticks_msec() - t0 < 90000:
		var h := String(g.shot_hint)
		if hints.has(h) and not got.has(h):
			got[h] = true
			await _shot(prefix + h)
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	if DisplayServer.get_name() == "headless":
		_digest(shot_name)
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _dir.path_join(shot_name + ".png")
	img.save_png(path)
	print("SHOT: ", path, " ", img.get_size(), " fps=", Engine.get_frames_per_second())
	if OS.get_environment("STATS") != "":
		var g := func(m: int) -> float: return Performance.get_monitor(m)
		print("STATS %s draws=%d objs=%d tris=%dk vram=%dMB tex=%dMB buf=%dMB nodes=%d" % [shot_name, g.call(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), g.call(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
			g.call(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0, g.call(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, g.call(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, g.call(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0, g.call(Performance.OBJECT_NODE_COUNT)])


## 화면 없이 돌릴 때: 장면 대신 지금 상태를 글로 (온라인 점검에서 방장 · 손님 비교용)
func _digest(tag: String) -> void:
	var sc := get_tree().current_scene
	var cur = sc.get("_current") if sc and "_current" in sc else null
	var mg: Node = cur if cur is Node else null
	var line := "DIGEST %s fps=%d" % [tag, Engine.get_frames_per_second()]
	if mg and "scores" in mg:
		line += " t=%.1f scores=%s" % [float(mg.time_left), str(mg.scores)]
		if "walkers" in mg:
			var ws := []
			for s in mg.walkers:
				var p: Vector3 = mg.walkers[s]["pos"]
				ws.append("%d:(%.1f,%.1f)%s" % [s, p.x, p.z, "X" if mg.walkers[s]["out"] else ""])
			line += " w=" + " ".join(ws)
	print(line)


## 메뉴 화면들 (메인 · 모드 · 로비 · 꾸미기 · 보드 선택 · 설정 · 튜토리얼 말풍선). lang = "en" / "ko"
func _menus(lang: String) -> void:
	Settings.language = lang
	Settings.apply_language()
	GameState.tutorial_active = false
	# 매번 메인화면을 새로 띄움 (앞 언어에서 열어 둔 튜토리얼이 남지 않게)
	var old := get_tree().current_scene
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	while get_tree().current_scene == null or get_tree().current_scene == old or get_tree().current_scene.name != "MainMenu":
		await get_tree().process_frame
	var m: Node = get_tree().current_scene
	await _wait_idle(m, "main", 7.0)
	await _shot("m_%s_01_main" % lang)
	m._show_page("mode")
	await _wait_idle(m, "mode")
	await _shot("m_%s_02_mode" % lang)
	m._open_lobby(0)
	await _wait_idle(m, "lobby")
	m._lobby_add_cpu(1)
	m._lobby_add_cpu(2)
	await get_tree().create_timer(1.0).timeout
	await _shot("m_%s_03_lobby" % lang)
	m._lobby_customize()
	await _wait_idle(m, "customize")
	m._cz_name.text = "해적선장" if lang == "ko" else "Captain"
	m._on_name_changed(m._cz_name.text)
	await get_tree().create_timer(0.3).timeout
	await _shot("m_%s_04_customize" % lang)
	m._go_back()
	await _wait_idle(m, "lobby")
	m._on_lobby_start()
	await _wait_idle(m, "board")
	await _shot("m_%s_05_board" % lang)
	m._go_back()
	await _wait_idle(m, "lobby")
	m._go_back()
	await _wait_idle(m, "mode")
	m._go_back()
	await _wait_idle(m, "main")
	m._show_page("settings")
	await _wait_idle(m, "settings")
	await _shot("m_%s_06_settings" % lang)
	m._go_back()
	await _wait_idle(m, "main")
	m._start_tutorial()
	await get_tree().create_timer(3.0).timeout
	await _shot("m_%s_07_tutorial" % lang)


var _netshot_t := 0
var _netshot_n := 0


func _wait_idle(m: Node, page: String, extra: float = 2.0) -> void:
	var waited := 0.0
	while (m._current != page or m._busy) and waited < 20.0:
		await get_tree().process_frame
		waited += get_process_delta_time()
	await get_tree().create_timer(extra).timeout


## 2026-12-31 새 것들: 메뉴 · 감정 표현 · 도전 과제 · 다시 하기 (GOTO=menu|board|result)
func _new235() -> void:
	Settings.language = OS.get_environment("LANG2") if OS.get_environment("LANG2") != "" else "ko"
	Settings.apply_language()
	for f in {"rocket": "lighthouse", "spin": "mg_king"}.values():
		Feats._n[f] = 99
	Feats._n["bridge"] = 2
	Feats._n["six"] = 7
	Feats._n["emotes"] = 11
	Feats._n["rich"] = 26
	Feats._n["tutorial"] = 1
	Feats._n["coin_win"] = 1
	var part := OS.get_environment("GOTO")
	if part == "menu":
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
		while get_tree().current_scene == null or get_tree().current_scene.name != "MainMenu":
			await get_tree().process_frame
		var m: Node = get_tree().current_scene
		await _wait_idle(m, "main", 6.0)
		await _shot("a1_main")
		m._show_page("mode")
		await _wait_idle(m, "mode")
		await _shot("a2_mode")
		m._go_back()
		await _wait_idle(m, "main")
		m._on_menu_pressed("feats", m._main_buttons[4])
		await _wait_idle(m, "feats")
		await _shot("a3_feats")
		m._go_back()
		await _wait_idle(m, "main")
		m._open_lobby(0)
		await _wait_idle(m, "lobby")
		m._lobby_customize()
		await _wait_idle(m, "customize")
		m._select_cz_tab(0)
		await get_tree().create_timer(0.4).timeout
		await _shot("a4_colors")
		m._select_cz_tab(5)
		await get_tree().create_timer(0.4).timeout
		await _shot("a5_emotes")
		m._cz_emotes._pick("kraken")
		await get_tree().create_timer(1.0).timeout
		await _shot("a6_locked")
		for id in GameState.EMOTES:
			m._cz_pawn.play_emote(id)
			m._cz_pawn.set_process(false)
			for k in 4:
				m._cz_pawn._emo_t = float(EmoteKit.DUR[id]) * [0.18, 0.38, 0.6, 0.8][k]
				m._cz_pawn.queue_redraw()
				await get_tree().process_frame
				await RenderingServer.frame_post_draw
				var im := get_viewport().get_texture().get_image()
				var r: Rect2 = m._cz_pawn.get_global_rect()
				var sc := float(im.get_width()) / get_viewport().get_visible_rect().size.x
				im.get_region(Rect2i(r.position * sc, r.size * sc)).save_png("%s/p_%s_%d.png" % [_dir, id, k])
		return
	GameState.players[0] = {"kind": "host", "color": 0, "hat": "crown"}
	for k in 3:
		GameState.players[k + 1] = {"kind": "cpu", "level": 1, "color": [5, 8, 3][k], "hat": ["beanie", "party_hat", "top_hat"][k]}
	GameState.set_mode(0)
	GameState.selected_board = "palm_shore"
	GameState.goto_scene("res://scenes/beach_race.tscn", "palm_shore")
	var g: Node = null
	while g == null or not ("_intro_done" in g) or not g._intro_done:
		await get_tree().process_frame
		g = get_tree().current_scene
		if part == "result" and g != null and "_game_over" in g:
			g._game_over = true
		if part == "intro" and g != null and "rig_minigame" in g:
			g.rig_minigame = OS.get_environment("MG_ID")
	if part == "intro":
		Pad.on = OS.get_environment("PADON") != ""
		while not get_tree().root.find_children("*", "Control", true, false).any(func(n: Node) -> bool: return n.get("_ready_state") != null):
			await get_tree().process_frame
		await get_tree().create_timer(4.0).timeout
		await _shot("d1_" + OS.get_environment("MG_ID"))
		return
	if part != "result":
		await get_tree().create_timer(2.0).timeout
	else:
		for q in g._pawns:
			q["coins"] = 20 + int(q["slot"]) * 7
		while g._again_note == null:
			await get_tree().process_frame
		await get_tree().create_timer(1.5).timeout
		g._want[2] = true
		g._again_show()
		await _shot("c1_result")
		g._emotes.show_emote(0, "cry")
		g._emotes.show_emote(3, "tease")
		g._emotes.set_process(false)
		for s in g._emotes._on:
			g._emotes._on[s]["t"] = 0.9
		g._emotes.queue_redraw()
		await get_tree().process_frame
		await _shot("c2_result_emote")
		return
	g._emotes.wheel.open(Settings.emotes, false)
	g._emotes.wheel.aim(Vector2(1, 0.4))
	await get_tree().create_timer(0.6).timeout
	await _shot("b1_wheel")
	g._emotes.wheel.close()
	get_tree().paused = true      # 다음 미니게임으로 넘어가지 않게
	var ids: Array = GameState.EMOTES
	for k in range(0, ids.size(), 4):
		for j in 4:
			if k + j < ids.size():
				g._emotes.show_emote(j, ids[k + j])
		g._emotes.set_process(false)
		for u in 3:
			for s in g._emotes._on:
				var e: Dictionary = g._emotes._on[s]
				e["t"] = float(EmoteKit.DUR[e["id"]]) * [0.22, 0.5, 0.74][u]
				EmoteKit.pose_3d(e["rig"], e["id"], e["t"])
			g._emotes.queue_redraw()
			await get_tree().process_frame
			g._emotes.queue_redraw()
			await _shot("b2_emotes_%d_%d" % [k / 4, u])
		for s in g._emotes._on.keys():
			g._emotes._stop(s)
	Feats._done(Feats.find("coin_win"))
	await get_tree().create_timer(1.2).timeout
	await _shot("b3_feat_toast")


func _run() -> void:
	if "padtest" in _want:
		var pt = load("res://scripts/dev/pad_test.gd").new()
		get_tree().root.add_child.call_deferred(pt)
		await get_tree().process_frame
		await get_tree().process_frame
		get_tree().quit(await pt.run())
		return
	if "new235" in _want:
		await _new235()
		get_tree().quit(0)
		return
	await get_tree().create_timer(1.0, true, false, true).timeout
	# netboardhost / netboardjoin: 온라인 보드 게임 (짧게 3라운드). 둘 다 자동 진행, 차례마다 상태 비교
	if "netboardhost" in _want or "netboardjoin" in _want:
		var host := "netboardhost" in _want
		var room_file := OS.get_environment("ROOMFILE") if OS.get_environment("ROOMFILE") != "" else "/tmp/dp_room_board.txt"
		var tag := "h" if host else ("c" + OS.get_environment("CNO"))
		var want_peers := maxi(1, int(OS.get_environment("PEERS")))
		if OS.get_environment("FPS_CAP") != "":
			Engine.max_fps = int(OS.get_environment("FPS_CAP"))
		Settings.language = "ko"
		Settings.apply_language()
		var monkey := OS.get_environment("MONKEY") != ""      # 자동 진행 대신 가짜 플레이어가 버튼을 직접 누름
		GameState.debug_autoplay = not monkey and OS.get_environment("IDLE_SEC") == ""      # IDLE_SEC: 아무도 안 누르는 판 (자리 비움 자동 진행 확인)
		GameState.debug_round_limit = int(OS.get_environment("ROUNDS")) if OS.get_environment("ROUNDS") != "" else 3
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
		while get_tree().current_scene == null or get_tree().current_scene.name != "MainMenu":
			await get_tree().process_frame
		var m: Node = get_tree().current_scene
		await _wait_idle(m, "main", 4.0)
		if host:
			if FileAccess.file_exists(room_file):
				DirAccess.remove_absolute(room_file)
			m._open_lobby(GameState.Mode.TEAM_2V2 if OS.get_environment("TEAM") != "" else GameState.Mode.FREE_FOR_ALL)
			await _wait_idle(m, "lobby")
			for ci in range(1 + want_peers, 4):
				m._lobby_add_cpu(ci)
			m._lobby_invite()
			while Net.code == "":
				await get_tree().process_frame
			var f := FileAccess.open(room_file, FileAccess.WRITE)
			f.store_string(Net.code)
			f.close()
			while Net.peers.size() < want_peers:
				await get_tree().process_frame
			await get_tree().create_timer(3.0).timeout
			print("LOBBY can_start=%s teams=%s" % [GameState.can_start(), range(4).map(func(q): return GameState.team_of(q))])
			m._on_lobby_start()
			await get_tree().create_timer(1.5).timeout
			m._select_board(int(OS.get_environment("BOARD_IDX")) - 1 if OS.get_environment("BOARD_IDX") != "" else 0)
			m._on_board_play()
		else:
			while not FileAccess.file_exists(room_file):
				await get_tree().create_timer(0.3).timeout
			await get_tree().create_timer(0.5).timeout
			if OS.get_environment("REJOIN") != "":      # 껐다 켠 뒤 메인화면의 [다시 들어가기]
				GameState.rejoin.begin(FileAccess.get_file_as_string(room_file).strip_edges())
			else:
				m._open_join_page()
				await _wait_idle(m, "join")
				m._join_edit.text = FileAccess.get_file_as_string(room_file).strip_edges()
				m._on_join_pressed()
		while get_tree().current_scene == null or not ("hold_loop" in get_tree().current_scene):
			await get_tree().process_frame
		var b: Node = get_tree().current_scene
		print("BOARD %s my_slot=%d seed=%d online=%s" % [tag, GameState.my_slot, GameState.board_seed, b._online])
		while b.get("world") == null or b.world.spaces.is_empty():
			await get_tree().process_frame
		var ks := {}
		for sp in b.world.spaces:
			ks[sp["kind"]] = int(ks.get(sp["kind"], 0)) + 1
		print("BOARD %s kinds %s hash %d" % [tag, ks, hash(b.world.spaces.map(func(sp): return [sp["kind"], sp["next"]]))])
		if OS.get_environment("CS_KRAKEN") != "" and "rig_kraken" in b:
			b.rig_kraken = OS.get_environment("CS_KRAKEN")
		if OS.get_environment("OVERLAP") != "":
			get_tree().root.add_child(load("res://scripts/dev/overlap_watch.gd").new())
		if OS.get_environment("JIT") != "":
			var jt: Node = load("res://scripts/dev/net_jitter.gd").new()
			jt.board = b
			get_tree().root.add_child(jt)
		if monkey:
			var mk = load("res://scripts/dev/net_monkey.gd").new()
			mk.tag = tag
			get_tree().root.add_child(mk)
		var t0 := Time.get_ticks_msec()
		var last_h := ""
		var rematch := 0
		while is_instance_valid(b) and b.is_inside_tree() and Time.get_ticks_msec() - t0 < 900000:
			await get_tree().process_frame
			if is_instance_valid(b) and String(b.shot_hint) != last_h:
				last_h = String(b.shot_hint)
				print("BOARD %s %.1fs hint=%s" % [tag, (Time.get_ticks_msec() - t0) / 1000.0, last_h])
			if OS.get_environment("ESCSHOT") != "" and not host and last_h == "39_round_1":      # 온라인 ESC 메뉴: 게임이 안 멈추는지 · 연결 상태 줄
				b._pause.open()
				await get_tree().create_timer(2.5).timeout
				await _shot("esc_" + tag)
				print("ESC paused=", get_tree().paused, " quality=", Net.quality())
				get_tree().quit(0)
				return
			if OS.get_environment("NETSHOTS") != "" and Time.get_ticks_msec() - _netshot_t > 12000:
				_netshot_t = Time.get_ticks_msec()
				_netshot_n += 1
				await _shot("nb_%s_%03d_%s" % [tag, _netshot_n, last_h])
			if not is_instance_valid(b) or not b.is_inside_tree():      # 끊겨서 다시 들어가는 중이면 새로 열린 보드를 이어서 봄
				while GameState.rejoin.busy and (get_tree().current_scene == null or not ("hold_loop" in get_tree().current_scene)):
					await get_tree().process_frame
				if get_tree().current_scene != null and "hold_loop" in get_tree().current_scene:
					b = get_tree().current_scene
					print("BOARD %s rejoined board" % tag)
					for j in get_tree().root.get_children():
						if "board" in j and "hug" in j:
							j.board = b
			# 다시 하기: 새로 열린 보드를 이어서 봄 (대기실에 먼저 나가 있던 사람도 불려 감)
			if get_tree().current_scene != null and "hold_loop" in get_tree().current_scene and get_tree().current_scene != b:
				b = null
			if (not is_instance_valid(b) or not b.is_inside_tree()) and rematch < int(OS.get_environment("REMATCH")):
				var w0 := Time.get_ticks_msec()
				while (get_tree().current_scene == null or not ("hold_loop" in get_tree().current_scene)) and Time.get_ticks_msec() - w0 < 90000:
					await get_tree().process_frame
				if get_tree().current_scene != null and "hold_loop" in get_tree().current_scene:
					rematch += 1
					b = get_tree().current_scene
					last_h = ""
					print("REMATCH %d %s my_slot=%d seed=%d players=%s" % [rematch, tag, GameState.my_slot, GameState.board_seed, GameState.players.map(func(q): return "%s:%s" % [q.get("kind", "-"), q.get("peer", "")])])
		print("BOARD %s back in %s, online=%s room=%s" % [tag, get_tree().current_scene.name if get_tree().current_scene else "?", Net.is_online(), Net.code])
		if OS.get_environment("AGAIN") != "" and Net.is_online():      # 같은 방에서 한 판 더
			await get_tree().create_timer(6.0).timeout
			var m2: Node = get_tree().current_scene
			if host:
				print("AGAIN players ", GameState.players.map(func(q): return "%s:%s" % [q.get("kind", "-"), q.get("peer", "")]), " peers ", Net.peers.keys())
				for ci in range(1, 4):
					if GameState.players[ci].is_empty():
						m2._lobby_add_cpu(ci)
				await get_tree().create_timer(1.0).timeout
				m2._on_lobby_start()
				await get_tree().create_timer(1.5).timeout
				m2._select_board(int(OS.get_environment("BOARD_IDX")) - 1 if OS.get_environment("BOARD_IDX") != "" else 0)
				m2._on_board_play()
			while get_tree().current_scene == null or not ("hold_loop" in get_tree().current_scene):
				await get_tree().process_frame
			b = get_tree().current_scene
			print("AGAIN board on ", tag)
			while is_instance_valid(b) and b.is_inside_tree():
				await get_tree().process_frame
				if is_instance_valid(b) and String(b.shot_hint) != last_h:
					last_h = String(b.shot_hint)
					print("BOARD %s %.1fs hint=%s" % [tag, (Time.get_ticks_msec() - t0) / 1000.0, last_h])
			print("SECOND home ", tag)
		await get_tree().create_timer(2.0).timeout
		get_tree().quit(0)
		return
	# nethallhost / nethalljoin: 온라인 미니게임 한 판 (MG_ID 환경변수). 둘 다 자동 진행, 장면마다 촬영
	if "nethallhost" in _want or "nethalljoin" in _want:
		var host := "nethallhost" in _want
		var gid := OS.get_environment("MG_ID")
		var room_file := OS.get_environment("ROOMFILE") if OS.get_environment("ROOMFILE") != "" else "/tmp/dp_room_%s.txt" % gid
		var tag := "h" if host else "c" + OS.get_environment("CNO")
		var friends := maxi(1, int(OS.get_environment("PEERS")))
		Settings.language = "ko"
		Settings.apply_language()
		GameState.debug_auto_minigames = true
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
		while get_tree().current_scene == null or get_tree().current_scene.name != "MainMenu":
			await get_tree().process_frame
		var m: Node = get_tree().current_scene
		await _wait_idle(m, "main", 4.0)
		if host:
			if FileAccess.file_exists(room_file):
				DirAccess.remove_absolute(room_file)
			m._on_menu_pressed("collection", m._main_buttons[2])
			await _wait_idle(m, "lobby")
			m._lobby_add_cpu(2 if friends < 2 else 3)
			m._lobby_invite()
			while Net.code == "":
				await get_tree().process_frame
			var f := FileAccess.open(room_file, FileAccess.WRITE)
			f.store_string(Net.code)
			f.close()
			while Net.peers.size() < friends:
				await get_tree().process_frame
			await get_tree().create_timer(3.0).timeout
			m._on_lobby_start()
		else:
			while not FileAccess.file_exists(room_file):
				await get_tree().create_timer(0.3).timeout
			await get_tree().create_timer(0.5).timeout
			m._open_join_page()
			await _wait_idle(m, "join")
			m._join_edit.text = FileAccess.get_file_as_string(room_file).strip_edges()
			m._on_join_pressed()
		if OS.get_environment("VERTEST") != "":
			await get_tree().create_timer(6.0).timeout
			print("VERTEST ", tag, " online=", Net.is_online(), " page=", m._current, " msg=", m._join_status.text, " players=", GameState.players.map(func(q): return q.get("kind", "-") + str(q.get("color", ""))))
			await _shot("ver_" + tag)
			get_tree().quit(0)
			return
		while get_tree().current_scene == null or get_tree().current_scene.name != "MinigameHall":
			await get_tree().process_frame
		var h: Node = get_tree().current_scene
		await get_tree().create_timer(2.5).timeout
		await _shot("nh_%s_%s_0grid" % [gid, tag])
		if host:
			h._play(gid)
		while h._current == null or not (h._current.get_script() as Script).resource_path.ends_with("minigame_intro.gd"):
			await get_tree().process_frame
		await get_tree().create_timer(2.0).timeout
		await _shot("nh_%s_%s_1intro" % [gid, tag])
		while h._current == null or h._current.get_script() == null or (h._current.get_script() as Script).resource_path.ends_with("minigame_intro.gd"):
			await get_tree().process_frame
		var k := 0
		var t0 := Time.get_ticks_msec()
		if OS.get_environment("CHASE") != "" and not host:
			Engine.max_fps = 60
			var ch: Node = load("res://scripts/dev/net_chase.gd").new()
			ch.g = h._current
			get_tree().root.add_child(ch)
		if OS.get_environment("NETMEASURE") != "":      # 남이 움직이는 말이 화면에서 얼마나 매끈한지 (프레임마다 자리 기록)
			Engine.max_fps = 60
			var jt: Node = load("res://scripts/dev/net_jitter.gd").new()
			jt.g = h._current
			get_tree().root.add_child(jt)
			while h._current != null and h._current.get_script() != null and Time.get_ticks_msec() - t0 < int(OS.get_environment("NETMEASURE")) * 1000:
				await get_tree().process_frame
			if OS.get_environment("MGFULL") == "":
				get_tree().quit(0)
				return
		while h._current != null and h._current.get_script() != null and Time.get_ticks_msec() - t0 < 240000:
			await get_tree().create_timer(5.0).timeout
			if h._current != null and h._current.get_script() != null:
				await _shot("nh_%s_%s_2game_%02d" % [gid, tag, k])
				k += 1
		await get_tree().create_timer(1.5).timeout
		await _shot("nh_%s_%s_3results" % [gid, tag])
		await get_tree().create_timer(3.0).timeout
		get_tree().quit(0)
		return
	if "rejoinui" in _want:      # 다시 들어가기 화면들
		Settings.language = "ko"
		Settings.apply_language()
		Settings.last_room = "ABCDE|%d" % int(Time.get_unix_time_from_system())
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
		while get_tree().current_scene == null or get_tree().current_scene.name != "MainMenu":
			await get_tree().process_frame
		await _wait_idle(get_tree().current_scene, "main", 4.0)
		await get_tree().create_timer(1.5).timeout
		await _shot("re_ask")
		GameState.rejoin.busy = true
		GameState.rejoin.follow(0.0, tr("Catching up with your friends…"))
		for i in 40:
			GameState.rejoin.follow(0.62, tr("Your friends are in a minigame. You'll join right after it."))
			await get_tree().process_frame
		await _shot("re_follow")
		get_tree().quit(0)
		return
	# nethallre: 미니게임 모음에서 끊겼다 돌아오기. 방장이 게임을 세 판 연달아 시작
	if "nethallrehost" in _want or "nethallrejoin" in _want:
		var host := "nethallrehost" in _want
		var rf := OS.get_environment("ROOMFILE")
		Settings.language = "ko"
		Settings.apply_language()
		GameState.debug_auto_minigames = true
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
		while get_tree().current_scene == null or get_tree().current_scene.name != "MainMenu":
			await get_tree().process_frame
		var m: Node = get_tree().current_scene
		await _wait_idle(m, "main", 4.0)
		if host:
			m._on_menu_pressed("collection", m._main_buttons[2])
			await _wait_idle(m, "lobby")
			m._lobby_add_cpu(2)
			m._lobby_invite()
			while Net.code == "":
				await get_tree().process_frame
			var f := FileAccess.open(rf, FileAccess.WRITE)
			f.store_string(Net.code)
			f.close()
			while Net.peers.is_empty():
				await get_tree().process_frame
			await get_tree().create_timer(3.0).timeout
			m._on_lobby_start()
		else:
			while not FileAccess.file_exists(rf):
				await get_tree().create_timer(0.3).timeout
			await get_tree().create_timer(0.5).timeout
			m._open_join_page()
			await _wait_idle(m, "join")
			m._join_edit.text = FileAccess.get_file_as_string(rf).strip_edges()
			m._on_join_pressed()
		var last = null
		var n := 0
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 260000:
			await get_tree().process_frame
			var h := get_tree().current_scene
			if h == null or h.name != "MinigameHall":
				continue
			if h._current != last:
				last = h._current
				if is_instance_valid(last):
					print("HALL %s %s cpu=%s" % ["h" if host else "c", last.get_script().resource_path.get_file(), h._players.map(func(q): return q["cpu"])])
			var idle: bool = h._current == null or (is_instance_valid(h._current) and h._current is ResultBoard)
			if host and not h._busy and idle and n < 3 and h.is_inside_tree():
				await get_tree().create_timer(6.0).timeout
				n += 1
				print("HALL h play ", n)
				if n == 1:
					h._play("clam_snatch")
				elif n == 2:
					for c in h._layer.get_children():
						if c is ResultBoard:
							h._replay(c)
							break
				else:
					h._back_to_picker()
					await get_tree().create_timer(3.0).timeout
					h._play("quick_draw")
				await get_tree().create_timer(1.0).timeout
		get_tree().quit(0)
		return
	# nethost / netjoin: 방 코드 온라인 점검 (로컬 중계 서버 + 창 두 개). 코드는 /tmp/dp_room.txt 로 넘김
	if "nethost" in _want or "netjoin" in _want:
		var host := "nethost" in _want
		Settings.language = "ko"
		Settings.apply_language()
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
		while get_tree().current_scene == null or get_tree().current_scene.name != "MainMenu":
			await get_tree().process_frame
		var m: Node = get_tree().current_scene
		await _wait_idle(m, "main", 5.0)
		if host:
			if FileAccess.file_exists("/tmp/dp_room.txt"):
				DirAccess.remove_absolute("/tmp/dp_room.txt")
			m._on_menu_pressed("collection", m._main_buttons[2])
			await _wait_idle(m, "lobby")
			m._lobby_add_cpu(3)
			m._lobby_invite()
			while Net.code == "":
				await get_tree().process_frame
			var f := FileAccess.open("/tmp/dp_room.txt", FileAccess.WRITE)
			f.store_string(Net.code)
			f.close()
			await get_tree().create_timer(1.0).timeout
			await _shot("net_host_01_room")
			while Net.peers.size() == 0:
				await get_tree().process_frame
			await get_tree().create_timer(4.0).timeout
			await _shot("net_host_02_friend")
			await get_tree().create_timer(6.0).timeout
			await _shot("net_host_03_friend_custom")
		else:
			while not FileAccess.file_exists("/tmp/dp_room.txt"):
				await get_tree().create_timer(0.3).timeout
			await get_tree().create_timer(0.5).timeout
			var code := FileAccess.get_file_as_string("/tmp/dp_room.txt").strip_edges()
			m._open_join_page()
			await _wait_idle(m, "join")
			m._join_edit.text = code
			await _shot("net_join_01_code")
			m._on_join_pressed()
			while m._current != "lobby":
				await get_tree().process_frame
			await get_tree().create_timer(2.0).timeout
			await _shot("net_join_02_lobby")
			m._lobby_customize()
			await _wait_idle(m, "customize")
			m._on_swatch_pressed(9)
			m._on_item_pressed("hat", "crown")
			await get_tree().create_timer(1.0).timeout
			m._go_back()
			await get_tree().create_timer(4.0).timeout
			await _shot("net_join_03_custom")
		get_tree().quit(0)
		return
	# mghall: 메인 MINIGAMES → 로비 → 미니게임 모음 (3×3) → 소개 → 게임 → 결과 → 로비로 돌아오기
	if "mghall" in _want:
		Settings.language = "ko"
		Settings.apply_language()
		GameState.debug_auto_minigames = true
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
		while get_tree().current_scene == null or get_tree().current_scene.name != "MainMenu":
			await get_tree().process_frame
		var m: Node = get_tree().current_scene
		await _wait_idle(m, "main", 5.0)
		m._on_menu_pressed("collection", m._main_buttons[2])
		await _wait_idle(m, "lobby")
		m._lobby_add_cpu(1)
		m._lobby_add_cpu(2)
		await get_tree().create_timer(1.0).timeout
		await _shot("hall_01_lobby")
		m._on_lobby_start()
		while get_tree().current_scene == null or get_tree().current_scene.name != "MinigameHall":
			await get_tree().process_frame
		var h: Node = get_tree().current_scene
		await get_tree().create_timer(2.0).timeout
		await _shot("hall_02_grid")
		if OS.get_environment("HALL_PAGE2") != "":
			h._show_page(1)
			await get_tree().create_timer(1.5).timeout
			await _shot("hall_02_grid_p2")
			get_tree().quit(0)
			return
		h._play("powder_keg")
		await get_tree().create_timer(3.5).timeout
		await _shot("hall_03_intro")
		while h._current == null or not (h._current.get_script() as Script).resource_path.ends_with("powder_keg.gd"):
			await get_tree().process_frame
		await get_tree().create_timer(6.0).timeout
		await _shot("hall_04_game")
		var t0 := Time.get_ticks_msec()
		while h._current == null or h._current.get_script() != null and Time.get_ticks_msec() - t0 < 200000:
			await get_tree().process_frame
		await get_tree().create_timer(1.5).timeout
		await _shot("hall_05_results")
		h._back_to_picker()
		await get_tree().create_timer(1.5).timeout
		h._back_to_lobby()
		while get_tree().current_scene == null or get_tree().current_scene.name != "MainMenu":
			await get_tree().process_frame
		await get_tree().create_timer(2.0).timeout
		await _shot("hall_06_back_lobby")
		get_tree().quit(0)
		return
	# video: 설정 > 비디오 탭 (그래픽 품질 줄 확인용, 한국어)
	if "video" in _want:
		Settings.language = "ko"
		Settings.apply_language()
		var oldv := get_tree().current_scene
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
		while get_tree().current_scene == null or get_tree().current_scene == oldv or get_tree().current_scene.name != "MainMenu":
			await get_tree().process_frame
		var mv: Node = get_tree().current_scene
		await _wait_idle(mv, "main", 5.0)
		mv._show_page("settings")
		await _wait_idle(mv, "settings")
		mv._select_settings_tab(1)
		await get_tree().create_timer(1.0).timeout
		await _shot("settings_video_ko")
		get_tree().quit(0)
		return
	if "credits" in _want:
		for lang in ["ko", "en"]:
			Settings.language = lang
			Settings.apply_language()
			var old := get_tree().current_scene
			get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
			while get_tree().current_scene == null or get_tree().current_scene == old or get_tree().current_scene.name != "MainMenu":
				await get_tree().process_frame
			var m: Node = get_tree().current_scene
			await _wait_idle(m, "main", 5.0)
			m._show_page("settings")
			await _wait_idle(m, "settings")
			m._select_settings_tab(3)
			await get_tree().create_timer(1.0).timeout
			await _shot("credits_%s_top" % lang)
			m._credits_text.scroll_to_line(m._credits_text.get_line_count() - 60)
			await get_tree().create_timer(0.5).timeout
			await _shot("credits_%s_end" % lang)
		get_tree().quit(0)
		return
	# krakenview: 판 위 크라켄을 깨워서 몸통 · 판을 쥔 촉수를 가까이서 여러 각도로
	if "krakenview" in _want:
		GameState.debug_autoplay = false
		GameState.selected_mode = GameState.Mode.FREE_FOR_ALL
		GameState.selected_board = "sunken_island"
		GameState.my_slot = 0
		GameState.players = [{"kind": "host", "color": 0}, {"kind": "cpu", "level": 1, "color": 2}, {}, {}]
		get_tree().change_scene_to_file("res://scenes/board.tscn")
		var gk: Node = null
		while gk == null or not ("hold_loop" in gk):
			await get_tree().process_frame
			gk = get_tree().current_scene
		gk.hold_loop = true
		while not gk._intro_done:
			await get_tree().process_frame
		var wk: Node = gk.world
		await wk.kraken_awaken()
		await get_tree().create_timer(2.0).timeout
		var ep: Vector3 = wk.kraken_eye_pos()
		gk._cinematic(ep + Vector3(0, 4.0, 26.0), ep + Vector3(0, -2.0, 0), 1.0, 0.01)
		await get_tree().create_timer(1.5).timeout
		await _shot("kv_face")
		gk._cinematic(ep + Vector3(14.0, 2.0, 14.0), ep + Vector3(0, -3.0, 0), 1.0, 0.01)
		await get_tree().create_timer(1.5).timeout
		await _shot("kv_side")
		for k in [0, 2, 5]:
			var c: Dictionary = wk.kraken_coils[k]
			var hp: Vector3 = c["hit"]
			var d: Vector3 = c["dir"]
			gk._cinematic(hp - d * 4.0 + Vector3(d.z, 0, -d.x) * 9.0 + Vector3(0, 5.0, 0), hp - d * 4.0 + Vector3(0, 2.0, 0), 1.0, 0.01)
			await get_tree().create_timer(1.5).timeout
			await _shot("kv_coil_%d" % k)
		get_tree().quit(0)
		return
	# boardsel: 보드 고르기 화면 한 장 (한국어)
	if "boardsel" in _want:
		Settings.language = "ko"
		Settings.apply_language()
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
		while get_tree().current_scene == null or get_tree().current_scene.name != "MainMenu":
			await get_tree().process_frame
		var m: Node = get_tree().current_scene
		await _wait_idle(m, "main", 7.0)
		GameState.players = [{"kind": "host", "color": 0}, {"kind": "cpu", "level": 1, "color": 2}, {}, {}]
		# 개인전 · 2:2 둘 다 (팜 쇼어는 개인전에서만 보여야 함)
		for md in [GameState.Mode.FREE_FOR_ALL, GameState.Mode.TEAM_2V2]:
			GameState.set_mode(md)
			m._open_board_select()
			await _wait_idle(m, "board")
			await get_tree().create_timer(1.5).timeout
			await _shot("boardsel_m%d" % md)
		m._show_page("mode")
		await _wait_idle(m, "mode")
		await get_tree().create_timer(1.0).timeout
		await _shot("boardsel_modes")
		get_tree().quit(0)
		return
	# cards: 찬스 카드 뽑기(도는 중 · 앞면) + 행운 칸 컷씬
	if "cards" in _want:
		GameState.debug_autoplay = false
		GameState.selected_mode = GameState.Mode.FREE_FOR_ALL
		GameState.selected_board = "sunken_island"
		GameState.my_slot = 0
		GameState.players = [{"kind": "host", "color": 0}, {"kind": "cpu", "level": 1, "color": 2}, {}, {}]
		Settings.language = "ko"
		Settings.apply_language()
		get_tree().change_scene_to_file("res://scenes/board.tscn")
		var gc: Node = null
		while gc == null or not ("hold_loop" in gc):
			await get_tree().process_frame
			gc = get_tree().current_scene
		gc.hold_loop = true
		while not gc._intro_done:
			await get_tree().process_frame
		await get_tree().create_timer(3.0).timeout
		var mc: Dictionary = gc._my_pawn()
		var cid := OS.get_environment("CARD") if OS.get_environment("CARD") != "" else "shield"
		gc._card_popup(load("res://scripts/board/rules.gd").card(cid))
		await get_tree().create_timer(1.6).timeout
		await _shot("cc_spin")
		await _catch(gc, ["42_card_" + cid], "cc_")
		await get_tree().create_timer(0.5).timeout
		await _shot("cc_front")
		await get_tree().create_timer(3.5).timeout
		var done := [false]
		(func() -> void:
			await gc._spawn_coin_spaces(mc, "coin_plus")
			done[0] = true).call()
		await _catch(gc, ["44_coin_plus"], "cc_")
		while not done[0]:
			await get_tree().process_frame
		await _shot("cc_coins_all")
		print("COINDBG mods=", gc._coin_mods.size(), " shops=", gc.world.spaces_of_kind("shop").size(), " tiles=", gc.world.spaces.size())
		get_tree().quit(0)
		return
	# mainshot: 메인화면 한 장 (한국어)
	if "mainshot" in _want:
		Settings.language = "ko"
		Settings.apply_language()
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
		while get_tree().current_scene == null or get_tree().current_scene.name != "MainMenu":
			await get_tree().process_frame
		await _wait_idle(get_tree().current_scene, "main", 7.0)
		await get_tree().create_timer(2.0).timeout
		await _shot("main_menu")
		get_tree().quit(0)
		return
	if "menus" in _want:
		await _menus("en")
		await _menus("ko")
		get_tree().quit(0)
		return
	# mg:<id> — 미니게임 하나만 바로 (모두 자동), 일정 간격으로 촬영. mgintro:<id> 는 소개 화면
	for wv in _want:
		if wv.begins_with("mgclose:"):
			await _mg_close(wv.split(":")[1])
			get_tree().quit(0)
			return
		if wv.begins_with("mg:") or wv.begins_with("mgintro:"):
			await _mg_shot(wv.split(":")[1], wv.begins_with("mgintro:"))
			get_tree().quit(0)
			return
	# audit: 미니게임마다 여는 시간 · 그리는 양 · 계산 시간 · 끝난 뒤 남는 노드 (AUDIT=id,id 로 일부만)
	if "audit" in _want:
		await _audit_mg()
		get_tree().quit(0)
		return
	# leave: 보드 ↔ 메인 메뉴를 여러 번 오가며 튕기거나 오류가 나는지 (나가는 시점을 바꿔 가며)
	if "leave" in _want:
		for bd in [["palm_shore", "res://scenes/beach_race.tscn", GameState.Mode.FREE_FOR_ALL], ["sunken_island", "res://scenes/board.tscn", GameState.Mode.TEAM_2V2]]:
			for wait_s in ([0.3, 9.0] if OS.get_environment("SHORT") != "" else [0.3, 3.0, 9.0, 25.0]):
				GameState.debug_autoplay = true
				GameState.selected_board = bd[0]
				GameState.selected_mode = bd[2]
				for i in 4:
					GameState.players[i] = {"kind": "cpu", "level": 1, "color": i, "team": "A" if i % 2 == 0 else "B"}
				var tg0 := Time.get_ticks_msec()
				await GameState.goto_scene(bd[1], bd[0])
				print("LEAVE open took %.1fs" % ((Time.get_ticks_msec() - tg0) / 1000.0))
				await get_tree().create_timer(wait_s).timeout
				print("LEAVE %s after %.1fs  tex=%.0f nodes=%d orph=%d" % [bd[0], wait_s, _tex_mb(), int(_mon(Performance.OBJECT_NODE_COUNT)), int(_mon(Performance.OBJECT_ORPHAN_NODE_COUNT))])
				await GameState.goto_scene("res://scenes/main_menu.tscn")
				await get_tree().create_timer(1.0).timeout
				print("LEAVE menu tex=%.0f nodes=%d orph=%d mem=%.0fMB" % [_tex_mb(), int(_mon(Performance.OBJECT_NODE_COUNT)), int(_mon(Performance.OBJECT_ORPHAN_NODE_COUNT)), _mon(Performance.MEMORY_STATIC) / 1048576.0])
		print("LEAVE DONE")
		get_tree().quit(0)
		return
	# primcheck: 합치기용으로 계산한 상자 · 공 · 원기둥이 엔진이 만든 것과 똑같은지
	if "primcheck" in _want:
		var Bat := load("res://scripts/world3d/static_batcher.gd")
		var rp := RandomNumberGenerator.new()
		rp.seed = 3
		var bad := 0
		var cch := {}
		for k in 300:
			var m: Mesh
			if k % 3 == 0:
				var b := BoxMesh.new()
				b.size = Vector3(rp.randf_range(0.1, 5), rp.randf_range(0.1, 5), rp.randf_range(0.1, 5))
				b.subdivide_width = rp.randi_range(0, 2)
				m = b
			elif k % 3 == 1:
				var b := SphereMesh.new()
				b.radius = rp.randf_range(0.1, 3)
				b.height = b.radius * rp.randf_range(0.5, 4)
				b.radial_segments = rp.randi_range(6, 20)
				b.rings = rp.randi_range(3, 9)
				m = b
			else:
				var b := CylinderMesh.new()
				b.top_radius = 0.0 if k % 5 == 0 else rp.randf_range(0.1, 3)
				b.bottom_radius = 0.0 if k % 7 == 0 and k % 5 != 0 else rp.randf_range(0.1, 3)
				b.height = rp.randf_range(0.1, 6)
				b.radial_segments = rp.randi_range(5, 20)
				b.rings = rp.randi_range(0, 4)
				b.cap_top = k % 2 == 0
				m = b
			var ref := m.surface_get_arrays(0)
			var got: Array = Bat._resize(Bat._arrays_of(m, 0, cch))
			for ch in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]:
				var r0 = ref[ch]
				var g0 = got[ch]
				if r0.size() != g0.size():
					bad += 1
					print("PRIM size differs ", m.get_class(), " ch=", ch, " ", r0.size(), " ", g0.size())
					continue
				var worst := 0.0
				for q in r0.size():
					var dd: float = (r0[q] - g0[q]).length() if (ch in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV]) else absf(r0[q] - g0[q])
					worst = maxf(worst, dd)
				if worst > 0.004:
					bad += 1
					if bad < 14:
						print("PRIM differs ", m.get_class(), " ch=", ch, " worst=", worst, " k=", k)
		print("PRIMCHECK bad=", bad, " unique reads=", cch.size())
		get_tree().quit(0)
		return
	# gpucost: 효과를 하나씩 끄면서 한 프레임 그리는 시간 비교 (AUDIT = palm_shore / sunken_island / 미니게임 id)
	if "gpucost" in _want:
		await _gpu_cost(OS.get_environment("AUDIT"))
		get_tree().quit(0)
		return
	# tour:<맵> — 게임 안 창들을 한 번에 하나씩 (3D 는 첫 장만 그리고 그 위에 창만 바꿔 가며 빠르게)
	for wv in _want:
		if wv.begins_with("tour:"):
			await _tour(wv.split(":")[1])
			get_tree().quit(0)
			return
	# crateart: 화물칸 나무상자 그림 (3D 로 만들어 투명 배경으로 찍음: 몸통 · 뚜껑) → textures/ui/crate_*.png
	if "crateart" in _want:
		await _crate_art()
		get_tree().quit(0)
		return
	# loadshot: 불러오는 화면 · 비디오/게임 설정 탭 · 미니게임 목록
	if "loadshot" in _want:
		Settings.language = "ko"
		Settings.apply_language()
		var cl := CanvasLayer.new()
		cl.layer = 100
		get_tree().root.add_child(cl)
		var ls: Control = load("res://scripts/ui/loading_screen.gd").new()
		cl.add_child(ls)
		ls.open(tr("PALM SHORE"))
		ls.progress = 0.62
		await get_tree().create_timer(2.0).timeout
		await _shot("loading")
		cl.queue_free()
		var old2 := get_tree().current_scene
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
		while get_tree().current_scene == null or get_tree().current_scene == old2 or get_tree().current_scene.name != "MainMenu":
			await get_tree().process_frame
		var mm: Node = get_tree().current_scene
		await _wait_idle(mm, "main", 5.0)
		mm._show_page("settings")
		await _wait_idle(mm, "settings")
		for t in [1, 2]:
			mm._select_settings_tab(t)
			await get_tree().create_timer(0.8).timeout
			await _shot("settings_tab%d" % t)
		GameState.players[0] = {"kind": "human", "color": 0}
		for i in range(1, 4):
			GameState.players[i] = {"kind": "cpu", "level": 1, "color": [0, 2, 5, 8][i]}
		get_tree().change_scene_to_file("res://scenes/minigame_hall.tscn")
		await get_tree().create_timer(3.0).timeout
		var hh: Node = get_tree().current_scene
		await _shot("hall_grid")
		hh._show_page(2)
		await get_tree().create_timer(0.6).timeout
		await _shot("hall_grid3")
		hh._ui.visible = false
		hh._playing_id = "row_race"
		hh._show_results([hh._players[1], hh._players[0], hh._players[3], hh._players[2]], hh._run_token)
		await get_tree().create_timer(1.5).timeout
		await _shot("hall_result")
		get_tree().quit(0)
		return
	# texcost: 보드가 쓰는 그림 메모리 순위 · 뷰포트 목록
	if "texcost" in _want:
		await _tex_cost()
		get_tree().quit(0)
		return
	# meshcost: 보드에서 삼각형을 많이 쓰는 모델 순위
	if "meshcost" in _want:
		await _mesh_cost()
		get_tree().quit(0)
		return
	if "auditboard" in _want:
		await _audit_board()
		get_tree().quit(0)
		return
	# diceicons: 해변 레이스 특수 주사위 아이콘 (배경 투명) → textures/ui/dice/<id>.png
	if "diceicons" in _want:
		var vp := SubViewport.new()
		vp.size = Vector2i(320, 320)
		vp.transparent_bg = true
		vp.own_world_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(vp)
		var envn := WorldEnvironment.new()
		var en := Environment.new()
		en.background_mode = Environment.BG_CLEAR_COLOR
		en.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		en.ambient_light_color = Color(0.75, 0.72, 0.68)
		en.ambient_light_energy = 0.6
		en.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		envn.environment = en
		vp.add_child(envn)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-50, -35, 0)
		sun.light_energy = 1.5
		vp.add_child(sun)
		var fill := DirectionalLight3D.new()
		fill.rotation_degrees = Vector3(-20, 140, 0)
		fill.light_energy = 0.4
		vp.add_child(fill)
		var camn := Camera3D.new()
		camn.fov = 30.0
		vp.add_child(camn)
		camn.look_at_from_position(Vector3(2.4, 2.2, 3.3), Vector3.ZERO, Vector3.UP)
		var die = load("res://scripts/world3d/dice3d.gd").new()
		vp.add_child(die)
		await get_tree().process_frame
		die.visible = true
		die.spinning = false
		die.set_process(false)
		var body: MeshInstance3D = die.get_child(0)
		DirAccess.make_dir_recursive_absolute("res://textures/ui/dice")
		for id in ["big", "gamble", "even", "odd", "small", "golden", "skull"]:
			die.set_skin("" if id == "normal" else id)
			die.scale = Vector3.ONE * (0.72 if id == "small" else 1.0)     # 작은 주사위는 작게
			# 칸 1 (위) · 2 · 3 이 보이게: 위 · 앞 · 오른쪽
			body.basis = Basis(Vector3.UP, 0.0)
			for f in 6:
				await RenderingServer.frame_post_draw
			var img := vp.get_texture().get_image()
			img.save_png(ProjectSettings.globalize_path("res://textures/ui/dice/%s.png" % id))
			print("DICEICON ", id)
		if OS.get_environment("DICEFACE") != "":      # 숫자 면이 똑바로 서서 멈추는지
			die.set_skin(OS.get_environment("DICEFACE"))
			die.scale = Vector3.ONE
			camn.look_at_from_position(Vector3(0, 3.0, 3.6), Vector3.ZERO, Vector3.UP)
			for f in range(1, 7):
				body.basis = die.landing(f)
				for z in 6:
					await RenderingServer.frame_post_draw
				vp.get_texture().get_image().save_png("/tmp/face_%d.png" % f)
		get_tree().quit(0)
		return
	# tutmap: 튜토리얼 보드 전체 모습 (안내창 · UI 없이 위에서 · 비스듬히)
	if "tutmap" in _want:
		GameState.tutorial_active = true
		GameState.players[0] = {"kind": "human", "color": 0}
		GameState.players[1] = {"kind": "cpu", "level": 1, "color": 2}
		get_tree().change_scene_to_file("res://scenes/tutorial_board.tscn")
		var tg: Node = null
		while tg == null or not ("_overlay" in tg) or tg._overlay == null:
			await get_tree().process_frame
			tg = get_tree().current_scene
		await get_tree().create_timer(1.0).timeout
		tg._ui.visible = false
		var tw = tg.world
		tg._cinematic(Vector3(0, 0.95 * tw.half_d + 40.0, tw.half_d + 52.0), Vector3(0, 2.0, -tw.half_d * 0.22), 1.0, 0.01)
		await get_tree().create_timer(2.0).timeout
		await _shot("tutmap_angle")
		tg._cinematic(Vector3(0, tw.half_d * 2.3, tw.half_d * 0.9), Vector3(0, 0, 0.5), 1.0, 0.01)
		await get_tree().create_timer(2.0).timeout
		await _shot("tutmap_top")
		get_tree().quit(0)
		return
	# tutboard: 튜토리얼 보드만 처음부터 끝까지 자동으로 (단계마다 한 장)
	if "tutboard" in _want:
		GameState.tutorial_active = true
		if OS.get_environment("QS_LANG") != "":
			Settings.language = OS.get_environment("QS_LANG")
			Settings.apply_language()
		GameState.players = [{"kind": "host", "color": 0}, {}, {}, {}]
		get_tree().change_scene_to_file("res://scenes/tutorial_board.tscn")
		var tb: Node = null
		while tb == null or not ("_overlay" in tb) or tb._overlay == null:
			await get_tree().process_frame
			tb = get_tree().current_scene
		var ov: Node = tb._overlay
		var last := -2
		var stuck := 0.0
		while is_instance_valid(ov) and ov.is_inside_tree():
			await get_tree().create_timer(0.8).timeout
			if not is_instance_valid(ov):
				break
			if is_instance_valid(tb._pages):
				await get_tree().create_timer(1.5).timeout
				await _shot("tut_win")
				tb._pages._close()
				continue
			var idx: int = ov.index
			if idx != last:
				last = idx
				stuck = 0.0
				await get_tree().create_timer(2.0).timeout
				await _shot("tut_%02d" % idx)
				if not is_instance_valid(ov):
					break
				if ov.is_waiting_for_action():
					var st: Dictionary = ov.current()
					if st.has("auto"):
						(st["auto"] as Callable).call()
				else:
					ov.next()
			else:
				stuck += 0.8
				if ov.has_method("is_idle") and ov.is_idle():
					stuck = 0.0
				if stuck > 40.0:
					print("TUT STUCK at ", idx)
					break
		await get_tree().create_timer(1.5).timeout
		await _shot("tut_end")
		print("TUT DONE")
		get_tree().quit(0)
		return
	# shopview: 상점 연 화면 한 장 (소라 포함 진열)
	if "shopview" in _want:
		if OS.get_environment("QS_LANG") != "":
			Settings.language = OS.get_environment("QS_LANG")
			Settings.apply_language()
		GameState.debug_autoplay = false
		GameState.selected_mode = GameState.Mode.FREE_FOR_ALL
		GameState.selected_board = "sunken_island"
		GameState.my_slot = 0
		GameState.players = [{"kind": "host", "color": 0}, {"kind": "cpu", "level": 1, "color": 2}, {}, {}]
		get_tree().change_scene_to_file("res://scenes/board.tscn")
		var gs: Node = null
		while gs == null or not ("hold_loop" in gs):
			await get_tree().process_frame
			gs = get_tree().current_scene
		gs.hold_loop = true
		while not gs._intro_done:
			await get_tree().process_frame
		await get_tree().create_timer(3.0).timeout
		var ms: Dictionary = gs._my_pawn()
		ms["cpu"] = false
		ms["coins"] = 18
		ms["items"] = ["potion"]
		gs._refresh_chip(ms)
		gs.force_shop_stock = ["shield", "conch", "oxygen", "net"]
		gs._open_shop(ms)
		await get_tree().create_timer(3.5).timeout
		# 소라 설명이 계산대에 뜬 상태로
		for bb in gs._shop_buys:
			if bb[1] == "conch":
				(bb[0] as Button).mouse_entered.emit()
		await get_tree().create_timer(0.5).timeout
		await _shot("shop_view")
		get_tree().quit(0)
		return
	# items: 상점 · 가방 · 그물 · 추가 주사위 · 산소통
	if "items" in _want:
		GameState.debug_autoplay = false
		GameState.selected_mode = GameState.Mode.FREE_FOR_ALL
		GameState.selected_board = "sunken_island"
		GameState.my_slot = 0
		GameState.players = [{"kind": "host", "color": 0}, {"kind": "cpu", "level": 1, "color": 2}, {}, {}]
		get_tree().change_scene_to_file("res://scenes/board.tscn")
		var gi: Node = null
		while gi == null or not ("hold_loop" in gi):
			await get_tree().process_frame
			gi = get_tree().current_scene
		gi.hold_loop = true
		while not gi._intro_done:
			await get_tree().process_frame
		await get_tree().create_timer(3.0).timeout
		var mi: Dictionary = gi._my_pawn()
		GameState.debug_autoplay = false
		mi["cpu"] = false
		print("SHOPDBG me cpu? slot=", mi["slot"], " pawns=", gi._pawns.size())
		mi["coins"] = 60
		gi._refresh_chip(mi)
		gi._open_shop(mi)
		await get_tree().create_timer(3.0).timeout
		await _shot("it_shop")
		for bb in gi._shop_buys:
			if bb[1] in ["net", "dice", "oxygen", "potion", "shield", "conch", "scroll"] and (mi["items"] as Array).size() < 2:
				(bb[0] as Button).pressed.emit()
		await get_tree().create_timer(0.8).timeout
		print("SHOPDBG buys=", gi._shop_buys.map(func(b): return [b[1], b[2], (b[0] as Button).disabled]), " items=", mi["items"], " coins=", mi["coins"], " open=", gi._shop_open, " panel=", gi._shop_panel)
		await _shot("it_shop_full")
		gi._close_shop()
		mi["items"] = ["net", "oxygen", "dice"]
		await get_tree().create_timer(1.0).timeout
		gi._turn_pawn = mi
		gi._open_bag(mi)
		await get_tree().create_timer(1.0).timeout
		await _shot("it_bag")
		# 그물 던지기 (CPU 를 두 칸 앞에) → 산소통 버티기
		get_tree().call_group("x", "x")
		for c in gi._popup_root.get_children():
			c.queue_free()
		gi._bag_open = false
		if gi._pawns.size() > 1:
			var cp: Dictionary = gi._pawns[1]
			var tt: int = int(mi["tile"])
			for k in 3:
				tt = int(gi.world.spaces[tt]["next"][0])
			cp["tile"] = tt
			(cp["node"] as Node3D).position = gi._spot_on(tt, cp)
			GameState.debug_autoplay = true
			gi._use_item(mi, (mi["items"] as Array).find("net"))
			await _catch(gi, ["68_net"], "it_")
			await get_tree().create_timer(1.2).timeout
			await _shot("it_net_on")
			await get_tree().create_timer(2.0).timeout
		mi["hearts"] = 1
		gi._damage(mi, 1)
		await get_tree().create_timer(1.6).timeout
		await _shot("it_oxygen")
		await get_tree().create_timer(2.0).timeout
		print("ITEMDBG hearts=", mi["hearts"], " items=", mi["items"], " netted=", gi._pawns[-1].get("netted"))
		get_tree().quit(0)
		return
	# attacks: 돌판 칸 모습 + 전기뱀장어 칸 · 곰덫 · 흡혈 해파리
	if "attacks" in _want:
		GameState.debug_autoplay = true
		GameState.selected_mode = GameState.Mode.FREE_FOR_ALL
		GameState.selected_board = "sunken_island"
		GameState.players[1] = {"kind": "cpu", "level": 1, "color": 2}
		GameState.players[2] = {"kind": "cpu", "level": 1, "color": 5}
		get_tree().change_scene_to_file("res://scenes/board.tscn")
		var ga: Node = null
		while ga == null or not ("hold_loop" in ga):
			await get_tree().process_frame
			ga = get_tree().current_scene
		ga.hold_loop = true
		while not ga._intro_done:
			await get_tree().process_frame
		await get_tree().create_timer(3.0).timeout
		var wa: Node = ga.world
		var mea: Dictionary = ga._my_pawn()
		var c1: Dictionary = ga._pawns[1]
		var c2: Dictionary = ga._pawns[mini(2, ga._pawns.size() - 1)]
		# 1) 돌판 칸 가까이
		var st: Vector3 = wa.spaces[wa.start_index]["pos"]
		ga._cinematic(st + Vector3(4.0, 3.2, 9.0), st + Vector3(0.0, 0.0, 4.5), 1.0, 0.01)
		await get_tree().create_timer(1.5).timeout
		await _shot("at_tiles_close")
		var ch: int = wa.spaces_of_kind("chance")[3]
		var chp: Vector3 = wa.spaces[ch]["pos"]
		ga._cinematic(chp + Vector3(1.6, 2.2, 2.4), chp, 1.0, 0.01)
		await get_tree().create_timer(1.5).timeout
		await _shot("at_tile_macro")
		if OS.get_environment("TILESONLY") != "":
			ga._cinematic(Vector3.ZERO, Vector3.ZERO, 0.0, 0.01)
			ga._move_camera(wa.overview, wa.overview_zoom * 0.55, 0.01)
			await get_tree().create_timer(1.5).timeout
			await _shot("at_tiles_mid")
			get_tree().quit(0)
			return
		# 2) 전기뱀장어: 내 말은 뱀장어 칸, CPU 1 은 2 칸 앞
		var et: int = wa.spaces_of_kind("eel")[0]
		mea["tile"] = et
		(mea["node"] as Node3D).position = ga._spot_on(et, mea)
		var nt: int = et
		for k in 2:
			nt = int(wa.spaces[nt]["links"][0]) if k == 0 else int(wa.spaces[nt]["links"][-1])
		c1["tile"] = nt
		(c1["node"] as Node3D).position = ga._spot_on(nt, c1)
		var dp: Vector3 = (wa.eel_dens[et]["root"] as Node3D).global_position
		var etp: Vector3 = wa.spaces[et]["pos"]
		ga._cinematic(dp + (dp - etp).normalized() * 2.0 + Vector3((etp - dp).z, 0, -(etp - dp).x).normalized() * 3.0 + Vector3(0, 2.2, 0), (dp + etp) * 0.5 + Vector3(0, 0.5, 0), 1.0, 0.01)
		await get_tree().create_timer(1.5).timeout
		await _shot("at_eel_den")
		ga._cinematic(Vector3.ZERO, Vector3.ZERO, 0.0, 0.01)
		ga._eel(mea)
		await _catch(ga, ["66_eel_zap"], "at_")
		await get_tree().create_timer(5.0).timeout
		# 3) 곰덫: CPU 2 가 덫 칸에 멈춤
		var tt: int = wa.spaces_of_kind("minigame")[5]
		c2["tile"] = tt
		(c2["node"] as Node3D).position = ga._spot_on(tt, c2)
		ga._traps[tt] = 0
		ga._spring_trap(c2, tt)
		await _catch(ga, ["65_trap"], "at_")
		await get_tree().create_timer(0.4).timeout
		await _shot("at_trap_shut")
		await get_tree().create_timer(3.0).timeout
		# 4) 흡혈 해파리
		mea["hearts"] = 3
		ga.shot_hint = ""
		ga._vampire(mea)
		await _catch(ga, ["67_vampire"], "at_")
		await get_tree().create_timer(5.0).timeout
		get_tree().quit(0)
		return
	# chatshots: 로비 · 미니게임 소개 · 게임 중 채팅 자리
	if "chatshots" in _want:
		Settings.language = "ko"
		Settings.apply_language()
		GameState.debug_auto_minigames = true
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
		while get_tree().current_scene == null or get_tree().current_scene.name != "MainMenu":
			await get_tree().process_frame
		var mm: Node = get_tree().current_scene
		await _wait_idle(mm, "main", 2.0)
		mm._on_menu_pressed("collection", mm._main_buttons[2])
		await _wait_idle(mm, "lobby")
		for ci in [1, 2, 3]:
			mm._lobby_add_cpu(ci)
		Chat.force_on = true
		var talk := func() -> void:
			Chat._add(1, "안녕! 준비됐어?")
			Chat._add(0, "ㄱㄱ")
			Chat._add(2, "이번 판은 내가 이긴다 진짜로 이번에는 봐주는 거 없다")
		talk.call()
		await get_tree().create_timer(1.0).timeout
		await _shot("ct_1_lobby")
		mm._on_lobby_start()
		while get_tree().current_scene == null or get_tree().current_scene.name != "MinigameHall":
			await get_tree().process_frame
		var hh: Node = get_tree().current_scene
		await get_tree().create_timer(2.0).timeout
		talk.call()
		await get_tree().create_timer(0.5).timeout
		await _shot("ct_2_hall")
		hh._play("flag_grab")
		while hh._current == null or not (hh._current.get_script() as Script).resource_path.ends_with("minigame_intro.gd"):
			await get_tree().process_frame
		await get_tree().create_timer(0.6).timeout
		talk.call()
		await get_tree().create_timer(0.5).timeout
		await _shot("ct_3_intro")
		while hh._current == null or hh._current.get_script() == null or (hh._current.get_script() as Script).resource_path.ends_with("minigame_intro.gd"):
			await get_tree().process_frame
		await get_tree().create_timer(5.0).timeout
		talk.call()
		await get_tree().create_timer(0.5).timeout
		await _shot("ct_4_game")
		get_tree().quit(0)
		return
	# warptest: 순간이동 카드 뒤에 도착 칸 효과가 일어나는지 (화면 없이)
	if "warptest" in _want:
		GameState.debug_autoplay = true
		GameState.selected_mode = GameState.Mode.TEAM_2V2
		GameState.selected_board = "sunken_island"
		for k in 4:
			GameState.players[k] = {"kind": "cpu", "level": 1, "color": k * 2}
		get_tree().change_scene_to_file("res://scenes/board.tscn")
		var gw: Node = null
		while gw == null or not ("hold_loop" in gw):
			await get_tree().process_frame
			gw = get_tree().current_scene
		gw.hold_loop = true
		while not gw._intro_done:
			await get_tree().process_frame
		Engine.time_scale = 12.0
		var pw: Dictionary = gw._pawns[0]
		for k in 14:
			gw.shot_hint = ""
			gw.rig_ranking = gw._pawns.duplicate()
			gw._pearls_grow()
			var c0 := int(pw["coins"])
			await gw._apply_card(pw, "warp")
			print("WARP kind=%s hint=%s coins %d->%d mg남음=%d" % [gw.world.spaces[int(pw["tile"])]["kind"], gw.shot_hint, c0, int(pw["coins"]), gw.rig_ranking.size()])
		get_tree().quit(0)
		return
	# tricount: 판에서 삼각형을 많이 쓰는 것 순서대로 (BOARD=palm_shore)
	if "tricount" in _want:
		var palm := OS.get_environment("BOARD") == "palm_shore"
		GameState.debug_autoplay = true
		GameState.selected_mode = GameState.Mode.FREE_FOR_ALL if palm else GameState.Mode.TEAM_2V2
		GameState.selected_board = "palm_shore" if palm else "sunken_island"
		for k in 4:
			GameState.players[k] = {"kind": "cpu", "level": 1, "color": k * 2}
		get_tree().change_scene_to_file("res://scenes/beach_race.tscn" if palm else "res://scenes/board.tscn")
		var gt_: Node = null
		while gt_ == null or not ("hold_loop" in gt_):
			await get_tree().process_frame
			gt_ = get_tree().current_scene
		gt_.hold_loop = true
		while not gt_._intro_done:
			await get_tree().process_frame
		await get_tree().create_timer(1.0).timeout
		await _shot("tri")
		var rows := []
		var tot := [0, 0]
		for n in gt_.world.find_children("*", "GeometryInstance3D", true, false):
			var mesh: Mesh = null
			var cnt := 1
			if n is MeshInstance3D:
				mesh = n.mesh
			elif n is MultiMeshInstance3D and n.multimesh:
				mesh = n.multimesh.mesh
				cnt = n.multimesh.visible_instance_count if n.multimesh.visible_instance_count >= 0 else n.multimesh.instance_count
			if mesh == null or not n.is_visible_in_tree():
				continue
			var tri := 0
			for sf in mesh.get_surface_count():
				var ar := mesh.surface_get_arrays(sf)
				var ix = ar[Mesh.ARRAY_INDEX]
				tri += (ix.size() if ix != null and ix.size() > 0 else (ar[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
			var sh: bool = n.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tot[0] += tri * cnt
			tot[1] += tri * cnt if sh else 0
			rows.append([tri * cnt, tri, cnt, sh, String(n.name), n.get_class(), str(n.get_aabb().size.round()), n.visibility_range_end, mesh.get_surface_count(), str(n.global_position.round())])
		rows.sort_custom(func(a, b): return a[0] > b[0])
		print("TRI total=", tot[0], " shadow=", tot[1], " n=", rows.size())
		for k in mini(45, rows.size()):
			print("TRI ", rows[k])
		for li in gt_.world.find_children("*", "Light3D", true, false):
			if li.shadow_enabled:
				print("SHADOWLIGHT ", li.get_class(), " ", li.name, " ", li.global_position.round(), " ", li.get("directional_shadow_mode"), " max=", li.get("directional_shadow_max_distance"))
		get_tree().quit(0)
		return
	# fixcheck: 덫 표시 · 특별 상품 상점 · 기다리는 글 · 채팅 · 경매 (2026-12-27 수정 확인)
	if "fixcheck" in _want:
		Settings.language = "ko"
		Settings.apply_language()
		GameState.debug_autoplay = false
		GameState.selected_mode = GameState.Mode.TEAM_2V2
		GameState.selected_board = "sunken_island"
		GameState.players[0] = {"kind": "host", "color": 0, "hat": "top_hat", "nick": "해적선장"}
		GameState.players[1] = {"kind": "remote", "color": 2, "hat": "crown", "nick": "바다거북"}
		GameState.players[2] = {"kind": "cpu", "level": 1, "color": 5}
		GameState.players[3] = {"kind": "cpu", "level": 1, "color": 7}
		get_tree().change_scene_to_file("res://scenes/board.tscn")
		var gf: Node = null
		while gf == null or not ("hold_loop" in gf):
			await get_tree().process_frame
			gf = get_tree().current_scene
		gf.hold_loop = true
		while not gf._intro_done:
			await get_tree().process_frame
		await get_tree().create_timer(1.5).timeout
		await _shot("fx_00_board")
		var mf: Dictionary = gf._my_pawn()
		var wf: Node = gf.world
		for q in gf._pawns:
			q["coins"] = 40
			gf._refresh_chip(q)
		var tf_: int = wf.spaces_of_kind("chance")[3]
		mf["tile"] = tf_
		(mf["node"] as Node3D).position = gf._spot_on(tf_, mf)
		var nx1 := int(wf.spaces[tf_]["next"][0])
		var nx2 := int(wf.spaces[nx1]["next"][0])
		gf._trap_mark(nx1, Color(1.0, 0.3, 0.22))
		gf._trap_mark(nx2, Color(0.35, 0.8, 1.0))
		gf._move_camera(wf.spaces[nx1]["pos"], 1.0, 0.01)
		await get_tree().create_timer(1.6).timeout
		await _shot("fx_01_trap_near")
		gf._move_camera(wf.overview, wf.overview_zoom * 0.6, 0.01)
		await get_tree().create_timer(1.2).timeout
		await _shot("fx_02_trap_far")
		Chat.force_on = true
		Chat._add(1, "안녕! 빨리 굴려")
		Chat._add(0, "잠깐만 상점 좀 보고")
		Chat._add(2, "이번 판은 내가 이긴다 진짜로 이번에는 봐주는 거 없다 크라켄이 와도 안 져")
		gf._waiting_label(gf._pawns[1], true)
		await get_tree().create_timer(0.8).timeout
		await _shot("fx_03_wait_chat")
		gf._rule_card("크라켄의 저주", "다른 사람 차례 설명이 떠 있는 동안에는 기다리는 글이 숨습니다.", 3.0)
		await get_tree().create_timer(1.0).timeout
		await _shot("fx_04_wait_hidden")
		await get_tree().create_timer(3.0).timeout
		gf._waiting_label(gf._pawns[1], false)
		Chat._open()
		await get_tree().create_timer(0.3).timeout
		Chat._edit.text = "나도 간다"
		await get_tree().create_timer(0.5).timeout
		await _shot("fx_05_chat_typing")
		Chat._close()
		var shop_f := func() -> void: await gf._open_shop(mf)
		shop_f.call()
		await get_tree().create_timer(2.0).timeout
		await _shot("fx_06_shop")
		gf._close_shop()
		await get_tree().create_timer(1.0).timeout
		GameState.debug_autoplay = true
		gf.force_auction_item = "diving_bell"
		var auc := func() -> void: await gf._auction(mf)
		auc.call()
		while not String(gf.shot_hint).begins_with("72"):
			await get_tree().process_frame
		await get_tree().create_timer(0.8).timeout
		await _shot("fx_07_auction")
		get_tree().quit(0)
		return
	# auction: 경매 (내가 직접 걸기) → 진주 조개 → 경매 특수 아이템 5 가지 쓰기
	if "auction" in _want:
		if OS.get_environment("QS_LANG") != "":
			Settings.language = OS.get_environment("QS_LANG")
			Settings.apply_language()
		GameState.debug_autoplay = false
		GameState.selected_mode = GameState.Mode.FREE_FOR_ALL
		GameState.selected_board = "sunken_island"
		GameState.players[0] = {"kind": "human", "color": 0, "hat": "top_hat", "nick": "해적선장"}
		GameState.players[1] = {"kind": "cpu", "level": 1, "color": 2, "hat": "crown"}
		GameState.players[2] = {"kind": "cpu", "level": 1, "color": 5}
		GameState.players[3] = {"kind": "cpu", "level": 1, "color": 7}
		get_tree().change_scene_to_file("res://scenes/board.tscn")
		var ga2: Node = null
		while ga2 == null or not ("hold_loop" in ga2):
			await get_tree().process_frame
			ga2 = get_tree().current_scene
		ga2.hold_loop = true
		while not ga2._intro_done:
			await get_tree().process_frame
		await get_tree().create_timer(2.0).timeout
		var me2: Dictionary = ga2._my_pawn()
		me2["coins"] = 30
		for q in ga2._pawns:
			if q != me2:
				q["coins"] = 18 + 6 * int(q["slot"])
			ga2._refresh_chip(q)
		ga2.force_auction_item = "diving_bell"
		var done := [false]
		var run := func() -> void:
			await ga2._auction(me2)
			done[0] = true
		run.call()
		await get_tree().create_timer(3.6).timeout
		ga2._auc_amount = 14
		await get_tree().create_timer(0.2).timeout
		await _shot("au_01_bid")
		ga2._auc_bid = 14
		await get_tree().create_timer(0.9).timeout
		await _shot("au_02_sealed")
		await get_tree().create_timer(3.0).timeout
		await _shot("au_03_reveal")
		var t_end := Time.get_ticks_msec() + 150000
		while not String(ga2.shot_hint).begins_with("72") and Time.get_ticks_msec() < t_end:
			await get_tree().process_frame
		await get_tree().create_timer(1.2).timeout
		await _shot("au_04_sold")
		while not done[0]:
			await get_tree().process_frame
		# 진주 조개: 몇 라운드 자란 뒤 열기
		var w2: Node = ga2.world
		var pts: Array = w2.spaces_of_kind("pearl")
		for k in 5:
			ga2._pearls_grow()
		var pt := int(pts[0])
		ga2._move_camera((w2.spaces[pt]["pos"] as Vector3), 1.2, 0.01)
		await get_tree().create_timer(1.2).timeout
		await _shot("au_05_pearl_tile")
		me2["tile"] = pt
		(me2["node"] as Node3D).position = ga2._spot_on(pt, me2)
		var pr := func() -> void:
			await ga2._pearl(me2)
		pr.call()
		await get_tree().create_timer(1.4).timeout
		await _shot("au_06_pearl_open")
		await get_tree().create_timer(2.0).timeout
		# 특수 아이템 5 가지 (자동으로 고르게)
		GameState.debug_autoplay = true
		me2["hearts"] = 2
		for id in ["mermaid_tear", "diving_bell", "golden_dice", "kraken_horn", "pirate_hook"]:
			me2["items"] = [id]
			ga2._pawns[1]["items"] = ["potion", "net"]
			ga2._refresh_chip(me2)
			print("USE ", id)
			await ga2._use_item(me2, 0)
			await _shot("au_use_" + id)
			await get_tree().create_timer(0.5).timeout
		print("AUCTION TEST DONE hearts=%d fixed=%s bell=%s items=%s" % [me2["hearts"], str(me2.get("fixed_roll")), str(me2.has("bell")), str(me2["items"])])
		get_tree().quit(0)
		return
	# harpoon: 섬의 작살 칸 (작살포) + 작살 카드(직접 던지기)
	if "harpoon" in _want:
		GameState.debug_autoplay = true
		GameState.selected_mode = GameState.Mode.FREE_FOR_ALL
		GameState.selected_board = "sunken_island"
		GameState.players[1] = {"kind": "cpu", "level": 1, "color": 2}
		GameState.players[2] = {"kind": "cpu", "level": 1, "color": 5}
		get_tree().change_scene_to_file("res://scenes/board.tscn")
		var gh: Node = null
		while gh == null or not ("hold_loop" in gh):
			await get_tree().process_frame
			gh = get_tree().current_scene
		gh.hold_loop = true
		while not gh._intro_done:
			await get_tree().process_frame
		await get_tree().create_timer(3.0).timeout
		var wh: Node = gh.world
		var meh: Dictionary = gh._my_pawn()
		if OS.get_environment("TILEONLY") != "":
			var hts: Array = wh.spaces_of_kind("harpoon")
			for hi in hts.size():
				var g3: Vector3 = (wh.harpoon_guns[hts[hi]]["root"] as Node3D).global_position
				var t3: Vector3 = wh.spaces[hts[hi]]["pos"]
				var sd := Vector3((t3 - g3).z, 0, -(t3 - g3).x).normalized()
				gh._cinematic(g3 + (g3 - t3).normalized() * 4.0 + sd * 3.0 + Vector3(0, 3.5, 0), (g3 + t3) * 0.5 + Vector3(0, 0.6, 0), 1.0, 0.01)
				await get_tree().create_timer(1.2).timeout
				await _shot("hpt_%d" % hi)
			get_tree().quit(0)
			return
		var ht: int = wh.spaces_of_kind("harpoon")[int(OS.get_environment("HT")) if OS.get_environment("HT") != "" else 2]
		meh["tile"] = ht
		(meh["node"] as Node3D).position = gh._spot_on(ht, meh)
		# 상대 하나를 가까이 (8칸쯤 떨어진 곳)
		var other: Dictionary = gh._pawns[1]
		var ot: int = ht
		for k in 6:
			ot = int(wh.spaces[ot]["next"][0]) if not (wh.spaces[ot]["next"] as Array).is_empty() else ot
		other["tile"] = ot
		(other["node"] as Node3D).position = gh._spot_on(ot, other)
		var hp3: Vector3 = (wh.harpoon_guns[ht]["root"] as Node3D).global_position
		var tp3: Vector3 = wh.spaces[ht]["pos"]
		gh._cinematic(hp3 + (hp3 - tp3).normalized() * 3.5 + Vector3(0, 3.0, 0) + Vector3((tp3 - hp3).z, 0, -(tp3 - hp3).x).normalized() * 2.0, (hp3 + tp3) * 0.5 + Vector3(0, 0.8, 0), 1.0, 0.01)
		await get_tree().create_timer(1.5).timeout
		await _shot("hp_tile")
		gh._cinematic(Vector3.ZERO, Vector3.ZERO, 0.0, 0.01)
		gh._harpoon(meh)
		await _catch(gh, ["64a_harpoon_aim", "64b_harpoon_hit"], "hp_")
		await get_tree().create_timer(6.0).timeout
		gh.shot_hint = ""
		gh._harpoon(meh, true)
		await _catch(gh, ["64a_harpoon_aim", "64b_harpoon_hit"], "hpc_")
		await get_tree().create_timer(4.0).timeout
		get_tree().quit(0)
		return
	# fxcuts: 보드 효과 컷씬들 (갈고리 · 뿔피리 · 동전 · 회복 · 방패 · 동전 칸)
	if "fxcuts" in _want:
		GameState.debug_autoplay = true
		GameState.selected_mode = GameState.Mode.FREE_FOR_ALL
		GameState.selected_board = "sunken_island"
		GameState.players[1] = {"kind": "cpu", "level": 1, "color": 2}
		GameState.players[2] = {"kind": "cpu", "level": 1, "color": 5}
		get_tree().change_scene_to_file("res://scenes/board.tscn")
		var gf: Node = null
		while gf == null or not ("hold_loop" in gf):
			await get_tree().process_frame
			gf = get_tree().current_scene
		gf.hold_loop = true
		while not gf._intro_done:
			await get_tree().process_frame
		await get_tree().create_timer(1.5).timeout
		var mf: Dictionary = gf._my_pawn()
		var of: Dictionary = gf._others(mf)[0]
		mf["items"] = ["pirate_hook"]
		of["items"] = ["potion"]
		mf["hearts"] = 1
		var steps := OS.get_environment("FX").split(",", false) if OS.get_environment("FX") != "" else PackedStringArray(["hook", "horn", "coins", "heal", "shield"])
		if OS.get_environment("FX_SLOW") != "":
			Engine.time_scale = float(OS.get_environment("FX_SLOW"))
		for st in steps:
			print("FX ", st)
			match st:
				"static":
					var hz := ItemModels.make("kraken_horn")
					gf.add_child(hz)
					hz.position = (mf["node"] as Node3D).position + Vector3(0, 1.6, 0)
					var pz := ItemModels.make("potion")
					gf.add_child(pz)
					pz.position = (mf["node"] as Node3D).position + Vector3(0.8, 1.6, 0)
					gf._closeup(mf, 0.3)
					await get_tree().create_timer(3.0).timeout
					await _shot("fx_static")
				"hook":
					gf._pirate_hook(mf)
					await _catch(gf, ["69_hook"], "fx_")
				"horn":
					gf._kraken_horn(mf)
					await _catch(gf, ["70_horn"], "fx_")
				"coins":
					gf._apply_card(mf, "coins10")
					await get_tree().create_timer(1.6).timeout
					await _shot("fx_coins")
				"heal":
					gf._apply_card(mf, "heal")
					await get_tree().create_timer(1.2).timeout
					await _shot("fx_heal")
				"shield":
					gf._apply_card(mf, "shield")
					await get_tree().create_timer(1.0).timeout
					await _shot("fx_shield")
			await get_tree().create_timer(6.0).timeout
		print("FX done")
		get_tree().quit(0)
		return
	# teambag: 2:2 팀전에서 아이템 가방 창을 연 화면 (한국어)
	if "teambag" in _want:
		TranslationServer.set_locale("ko")
		GameState.debug_autoplay = true
		GameState.selected_mode = GameState.Mode.TEAM_2V2
		GameState.selected_board = "sunken_island"
		GameState.players[0]["team"] = "A"
		GameState.players[1] = {"kind": "cpu", "level": 1, "color": 2, "team": "B"}
		GameState.players[2] = {"kind": "cpu", "level": 1, "color": 5, "team": "A"}
		GameState.players[3] = {"kind": "cpu", "level": 1, "color": 8, "team": "B"}
		get_tree().change_scene_to_file("res://scenes/board.tscn")
		var gb: Node = null
		while gb == null or not ("hold_loop" in gb):
			await get_tree().process_frame
			gb = get_tree().current_scene
		gb.hold_loop = true
		while not gb._intro_done:
			await get_tree().process_frame
		var meb: Dictionary = gb._my_pawn()
		meb["items"] = ["dice", "net", "golden_dice"]
		gb._refresh_chip(meb)
		await get_tree().create_timer(1.0).timeout
		gb._open_bag(meb)
		for f in 4:
			await get_tree().process_frame
		await get_tree().create_timer(1.5).timeout
		await _settle()
		await _shot("team_bag")
		get_tree().quit(0)
		return
	# teamhelp: 2:2 팀원 돕기 · 아군 덫
	# tilecount: 보드마다 칸 종류 개수 출력
	if "tilecount" in _want:
		for bd in [["sunken_island", "res://scenes/board.tscn", GameState.Mode.TEAM_2V2], ["palm_shore", OS.get_environment("PALM_SCENE"), GameState.Mode.FREE_FOR_ALL]]:
			GameState.selected_board = bd[0]
			GameState.selected_mode = bd[2]
			get_tree().change_scene_to_file(bd[1])
			var gt: Node = null
			while gt == null or not ("world" in gt) or gt.world == null or gt.world.spaces.is_empty():
				await get_tree().process_frame
				gt = get_tree().current_scene
			await get_tree().create_timer(2.0).timeout
			var cnt := {}
			for sp in gt.world.spaces:
				var k := ("SHIP:" if bool(sp.get("ship", false)) else "") + String(sp["kind"])
				cnt[k] = int(cnt.get(k, 0)) + 1
			print("TILES ", bd[0], " total=", gt.world.spaces.size(), " ", cnt)
			if bd[0] == "palm_shore":
				for i in gt.world.spaces.size():
					var sp: Dictionary = gt.world.spaces[i]
					var pp: Vector3 = sp["pos"]
					print("PT %d %s (%.2f, %.2f) y%.0f next=%s togo=%d" % [i, sp["kind"], pp.x, pp.z, pp.y, str(sp["next"]), int(gt._dist.get(i, -1))])
			if "ship_world" in gt and gt.ship_world:
				var c2 := {}
				for sp in gt.ship_world.spaces:
					c2[String(sp["kind"])] = int(c2.get(String(sp["kind"]), 0)) + 1
				print("TILES ship ", c2)
		get_tree().quit(0)
		return
	# dlgshot: 고르는 창 · 묻는 창 · 설명창 (하단 설명창 모양) 한 장씩
	if "dlgshot" in _want:
		Settings.language = "ko"
		Settings.apply_language()
		GameState.debug_autoplay = false
		GameState.selected_mode = GameState.Mode.TEAM_2V2
		GameState.selected_board = "sunken_island"
		GameState.players[0]["team"] = "A"
		GameState.players[1] = {"kind": "cpu", "level": 1, "color": 2, "team": "B"}
		GameState.players[2] = {"kind": "cpu", "level": 1, "color": 5, "team": "A"}
		GameState.players[3] = {"kind": "cpu", "level": 1, "color": 8, "team": "B"}
		get_tree().change_scene_to_file("res://scenes/board.tscn")
		var gt: Node = null
		while gt == null or not ("hold_loop" in gt):
			await get_tree().process_frame
			gt = get_tree().current_scene
		gt.hold_loop = true
		while not gt._intro_done:
			await get_tree().process_frame
		await get_tree().create_timer(1.0).timeout
		var me: Dictionary = gt._my_pawn()
		me["coins"] = 20
		me["items"] = ["potion", "net"]
		var w := func(t: float) -> void:
			await get_tree().create_timer(t).timeout
		gt._rule_card(tr("POWDER KEG!"), tr("Your cannon and harpoon hit twice as hard — but you take double damage too."), 2.0)
		await w.call(1.0)
		await _shot("d0_rule_first")
		await w.call(1.5)
		gt._ask(gt._others(me)[0], tr("ROLL OR SHOP"), "test", [tr("ROLL"), tr("SHOP")], 0)
		await w.call(1.0)
		await _shot("d0b_cpu_first")
		await w.call(1.0)
		gt._ask(me, tr("ROLL OR SHOP"), tr("Roll the dice and move, or spend this turn at the shop.\nIf you shop, you don't move this turn."), [tr("ROLL"), tr("SHOP")], 0)
		await w.call(1.0)
		await _shot("d1_ask")
		gt._press_dialog(0)
		await w.call(0.5)
		gt._pick_player(me, gt._others(me), tr("Pick a player to harpoon!"), "hearts")
		await w.call(1.0)
		await _shot("d2_pick_player")
		gt._press_dialog(1)
		await w.call(0.5)
		gt._pick_number(me, tr("Pick your roll!"))
		await w.call(1.0)
		await _shot("d3_pick_number")
		gt._dialog_choice = 4
		await w.call(0.5)
		gt._ask_bet(me, 20)
		await w.call(1.0)
		await _shot("d4_bet")
		for d in gt._popup_root.get_children():
			if d is RuleDialog:
				(d.buttons[0] as Button).pressed.emit()
		await w.call(0.5)
		var cpu: Dictionary = gt._others(me)[0]
		gt._ask(cpu, tr("ROLL OR SHOP"), tr("Roll the dice and move, or spend this turn at the shop.\nIf you shop, you don't move this turn."), [tr("ROLL"), tr("SHOP")], 0)
		await w.call(1.0)
		await _shot("d6_ask_other")
		await w.call(1.5)
		gt._cargo(me)
		await w.call(1.0)
		await _shot("d5_cargo")
		gt._dialog_choice = 2
		await w.call(5.0)
		await _shot("d5b_cargo_open")
		await w.call(3.0)
		await w.call(6.0)
		gt._open_help(me)
		await w.call(1.0)
		await _shot("d7_help")
		for d in gt._popup_root.get_children():
			if d is RuleDialog:
				d.close()
		gt._bag_open = false
		await w.call(0.5)
		gt._pick_tile(me, tr("Pick a space to teleport to!"))
		await w.call(2.0)
		await _shot("d8_pick_tile")
		gt._rule_card(tr("POWDER KEG!"), tr("Your cannon and harpoon hit twice as hard — but you take double damage too."), 3.0)
		await w.call(1.0)
		await _shot("d9_rule")
		get_tree().quit(0)
		return
	if "teamhelp" in _want:
		GameState.debug_autoplay = true
		GameState.selected_mode = GameState.Mode.TEAM_2V2
		GameState.selected_board = "sunken_island"
		GameState.players[0]["team"] = "A"
		GameState.players[1] = {"kind": "cpu", "level": 1, "color": 2, "team": "B"}
		GameState.players[2] = {"kind": "cpu", "level": 1, "color": 5, "team": "A"}
		GameState.players[3] = {"kind": "cpu", "level": 1, "color": 8, "team": "B"}
		get_tree().change_scene_to_file("res://scenes/board.tscn")
		var gt: Node = null
		while gt == null or not ("hold_loop" in gt):
			await get_tree().process_frame
			gt = get_tree().current_scene
		gt.hold_loop = true
		while not gt._intro_done:
			await get_tree().process_frame
		var me: Dictionary = gt._my_pawn()
		var mate: Dictionary = gt._mate(me)
		print("TEAM me=%s mate slot=%s team=%s others=%s" % [me["team"], mate.get("slot"), mate.get("team"), gt._others(me).map(func(q: Dictionary) -> int: return int(q["slot"]))])
		me["hearts"] = 3
		mate["hearts"] = 1
		me["items"] = ["potion"]
		print("TEAM can_help=", gt._can_help(me), " cpu_help=", gt._cpu_help(me))
		await gt._do_help(me, "heart")
		print("TEAM after heart me=%d mate=%d helped=%s can=%s" % [me["hearts"], mate["hearts"], me.has("helped"), gt._can_help(me)])
		me.erase("helped")
		await gt._do_help(me, "item:0")
		print("TEAM after item me=%s mate=%s" % [me["items"], mate["items"]])
		gt._traps[5] = int(mate["slot"])
		print("TEAM mate trap hits me=", gt._trap_hits(5, me), " enemy hits=", gt._trap_hits(5, gt._others(me)[0]))
		get_tree().quit(0)
		return
	# mgdeck: 미니게임 카드 더미 (겹침 없이 도는지)
	if "mgdeck" in _want:
		GameState.selected_mode = GameState.Mode.FREE_FOR_ALL
		GameState.selected_board = "sunken_island"
		get_tree().change_scene_to_file("res://scenes/board.tscn")
		var gd: Node = null
		while gd == null or not ("hold_loop" in gd):
			await get_tree().process_frame
			gd = get_tree().current_scene
		gd.hold_loop = true
		var seq := []
		for i in 30:
			seq.append(gd._next_from_deck())
		print("DECK ", seq)
		get_tree().quit(0)
		return
	# quitcheck: ESC → 게임 나가기 → 메인 → 종료 가 멈추지 않는지
	if "quitcheck" in _want:
		GameState.debug_autoplay = true
		GameState.selected_mode = GameState.Mode.FREE_FOR_ALL
		GameState.selected_board = "sunken_island"
		GameState.players[1] = {"kind": "cpu", "level": 1, "color": 2}
		get_tree().change_scene_to_file("res://scenes/board.tscn")
		var gq: Node = null
		while gq == null or not ("_intro_done" in gq):
			await get_tree().process_frame
			gq = get_tree().current_scene
		while not gq._intro_done:
			await get_tree().process_frame
		if OS.get_environment("QC_AWAIT") != "":
			gq.hold_loop = true
			GameState.debug_autoplay = true
			GameState.debug_auto_minigames = true
			var t00 := Time.get_ticks_msec()
			var res := [null]
			var runner := func() -> void: res[0] = await gq._play_minigame(OS.get_environment("QC_GAME"))
			runner.call()
			var lh := ""
			while res[0] == null and Time.get_ticks_msec() - t00 < 100000:
				await get_tree().process_frame
				if String(gq.shot_hint) != lh:
					lh = String(gq.shot_hint)
					print("QC hint ", lh, " t=", (Time.get_ticks_msec() - t00) / 1000.0)
			if res[0] == null:
				print("QC HANG")
				get_tree().quit(1)
				return
			var ord: Array = res[0]
			print("QC done order=", ord.map(func(p: Dictionary) -> int: return int(p["slot"])), " ranks=", gq._mg_ranks, " t=", (Time.get_ticks_msec() - t00) / 1000.0)
			get_tree().quit(0)
			return
		if OS.get_environment("QC_MG") != "":
			gq.hold_loop = true
			GameState.debug_autoplay = OS.get_environment("QC_MG") == "auto"
			gq._play_minigame(OS.get_environment("QC_GAME") if OS.get_environment("QC_GAME") != "" else "cannon_volley")
			await get_tree().create_timer(float(OS.get_environment("QC_WAIT")) if OS.get_environment("QC_WAIT") != "" else 4.0).timeout
			print("QC in minigame hint=", gq.get("shot_hint"))
		await get_tree().create_timer(3.0).timeout
		var ev := InputEventAction.new()
		ev.action = "ui_cancel"
		ev.pressed = true
		Input.parse_input_event(ev)
		await get_tree().create_timer(1.0).timeout
		print("QC paused=", get_tree().paused)
		var lb: Button = get_tree().root.find_child("Leave", true, false)
		print("QC leave btn=", lb, " vis=", lb.is_visible_in_tree() if lb else false)
		lb.pressed.emit()
		var t0 := Time.get_ticks_msec()
		while (get_tree().current_scene == null or get_tree().current_scene.name != "MainMenu") and Time.get_ticks_msec() - t0 < 30000:
			await get_tree().process_frame
		print("QC scene=", get_tree().current_scene.name if get_tree().current_scene else "null", " after ", Time.get_ticks_msec() - t0)
		await get_tree().create_timer(3.0).timeout
		var mm: Node = get_tree().current_scene
		print("QC calling quit")
		mm._quit()
		await get_tree().create_timer(15.0).timeout
		print("QC QUIT HUNG")
		return
	# shipnew: 크라켄의 배 화물칸(H1) · 조타륜(P2)
	if "shipnew" in _want:
		GameState.debug_autoplay = true
		GameState.selected_mode = GameState.Mode.FREE_FOR_ALL
		GameState.selected_board = "sunken_island"
		GameState.players[1] = {"kind": "cpu", "level": 1, "color": 2}
		GameState.players[2] = {"kind": "cpu", "level": 1, "color": 5}
		get_tree().change_scene_to_file("res://scenes/board.tscn")
		var gz: Node = null
		while gz == null or not ("hold_loop" in gz):
			await get_tree().process_frame
			gz = get_tree().current_scene
		gz.hold_loop = true
		while not gz._intro_done:
			await get_tree().process_frame
		await get_tree().create_timer(2.0).timeout
		await gz._kraken_ship(1)
		var wz: Node = gz.world
		var mz: Dictionary = gz._my_pawn()
		for nm in ["H1", "P2"]:
			var tz: int = wz.ship.ids[nm]
			mz["tile"] = tz
			(mz["node"] as Node3D).position = gz._spot_on(tz, mz)
			var pz: Vector3 = wz.spaces[tz]["pos"]
			gz._cinematic(pz + Vector3(-6.5, 5.5, 5.0), pz + Vector3(1.0, 0.8, -0.5), 1.0, 0.01)
			await get_tree().create_timer(4.0).timeout
			await _shot("sn_tile_" + nm)
		gz._cinematic(Vector3.ZERO, Vector3.ZERO, 0.0, 0.01)
		var hz: int = wz.ship.ids["H1"]
		mz["tile"] = hz
		(mz["node"] as Node3D).position = gz._spot_on(hz, mz)
		gz._cargo(mz)
		await _catch(gz, ["65a_cargo_pick", "65b_cargo_open", "65c_cargo_all"], "sn_")
		await get_tree().create_timer(6.0).timeout
		var pz2: int = wz.ship.ids["P2"]
		mz["tile"] = pz2
		(mz["node"] as Node3D).position = gz._spot_on(pz2, mz)
		Engine.time_scale = 0.3
		gz._helm(mz)
		await _catch(gz, ["66a_helm_spin", "66_helm_course"], "sn_")
		await get_tree().create_timer(0.3).timeout
		await _shot("sn_helm_late")
		Engine.time_scale = 1.0
		await get_tree().create_timer(4.0).timeout
		get_tree().quit(0)
		return
	# shipharpoon: 크라켄의 배 작살 칸
	if "shipharpoon" in _want:
		GameState.debug_autoplay = true
		GameState.selected_mode = GameState.Mode.FREE_FOR_ALL
		GameState.selected_board = "sunken_island"
		GameState.players[1] = {"kind": "cpu", "level": 1, "color": 2}
		GameState.players[2] = {"kind": "cpu", "level": 1, "color": 5}
		get_tree().change_scene_to_file("res://scenes/board.tscn")
		var gx: Node = null
		while gx == null or not ("hold_loop" in gx):
			await get_tree().process_frame
			gx = get_tree().current_scene
		gx.hold_loop = true
		while not gx._intro_done:
			await get_tree().process_frame
		await get_tree().create_timer(2.0).timeout
		await gx._kraken_ship(1)
		var wx: Node = gx.world
		var mx: Dictionary = gx._my_pawn()
		for nm in ["S2", "M7"]:
			var ht: int = wx.ship.ids[nm]
			mx["tile"] = ht
			(mx["node"] as Node3D).position = gx._spot_on(ht, mx)
			var hp_: Vector3 = wx.spaces[ht]["pos"]
			var sgn := signf(hp_.z - wx.ship.AT.z)
			gx._cinematic(hp_ + Vector3(-5.5, 4.5, -4.0 * sgn), hp_ + Vector3(0.0, 0.9, 2.2 * sgn), 1.0, 0.01)
			await get_tree().create_timer(4.0).timeout
			await _shot("sh_tile_" + nm)
		gx._cinematic(Vector3.ZERO, Vector3.ZERO, 0.0, 0.01)
		gx._harpoon(mx)
		await _catch(gx, ["46_pick_player", "64a_harpoon_aim", "64b_harpoon_hit"], "sh_")
		await get_tree().create_timer(4.0).timeout
		get_tree().quit(0)
		return
	# cannon: 크라켄의 배 대포 칸
	# racesim: 해변 레이스 한 판을 CPU 넷이 빠르게 끝까지 (규칙 · 균형 확인용, 라운드마다 남은 칸 · 동전 출력)
	# raceview: 해변 레이스 판 전체 · 출발 · 도착점 · 갈림길 사진
	if "racesim" in _want or "raceview" in _want or "whirltest" in _want or "bridgebanner" in _want or "racemap" in _want or "tilepos" in _want or "statuetest" in _want or "racecards" in _want or "racecardpop" in _want or "stairstest" in _want or "cputest" in _want or "finishshot" in _want or "shoptest" in _want or "drafttest" in _want or "introshots" in _want or "chasecam" in _want or "pauseshot" in _want or "newtiles" in _want or "banabluff" in _want or "secrettiles" in _want:
		var sim := "racesim" in _want
		GameState.debug_autoplay = true
		GameState.debug_auto_minigames = true
		GameState.selected_mode = GameState.Mode.FREE_FOR_ALL
		GameState.selected_board = "palm_shore"
		GameState.players[0] = {"kind": "cpu", "level": 1, "color": 0}
		GameState.players[1] = {"kind": "cpu", "level": 1, "color": 2}
		GameState.players[2] = {"kind": "cpu", "level": 1, "color": 5}
		GameState.players[3] = {"kind": "cpu", "level": 1, "color": 3}
		get_tree().change_scene_to_file("res://scenes/beach_race.tscn")
		var gr: Node = null
		while gr == null or not ("hold_loop" in gr):
			await get_tree().process_frame
			gr = get_tree().current_scene
		if not sim:
			gr.hold_loop = true
		var live := 0
		while not bool(gr.get("_intro_done")):
			if OS.get_environment("INTROLIVE") != "":      # 실제 컷씬을 그대로 2초마다
				await get_tree().create_timer(2.0).timeout
				await _shot("live_%02d" % live)
				live += 1
			await get_tree().process_frame
		await get_tree().create_timer(1.5).timeout
		if live > 0:
			await _shot("live_end")
			get_tree().quit(0)
			return
		var wr: Node = gr.world
		var kinds := {}
		for sp in wr.spaces:
			kinds[sp["kind"]] = int(kinds.get(sp["kind"], 0)) + 1
		print("RACE tiles=", wr.spaces.size(), " kinds=", kinds, " start_dist=", gr._start_dist, " goal=", gr._goal)
		if sim:
			Engine.time_scale = float(OS.get_environment("SIM_SPEED")) if OS.get_environment("SIM_SPEED") != "" else 8.0
			var last_r := -1
			while not bool(gr.get("_ended")) and not bool(gr._game_over):
				if OS.get_environment("NO_MG") != "":      # 미니게임은 건너뛰고 무작위 등수로 (보드 규칙만 빠르게)
					Engine.time_scale = float(OS.get_environment("SIM_SPEED"))
					if gr.rig_ranking.is_empty():
						gr.rig_ranking = gr._pawns.duplicate()
						gr.rig_ranking.shuffle()
				if int(gr._round) != last_r:
					last_r = int(gr._round)
					var st := []
					for q in gr._pawns:
						st.append("%s:%d칸/%d동전" % [q["name"], gr.to_goal(q), int(q["coins"])])
					print("RACE round ", last_r, " ", st)
				await get_tree().process_frame
			var w: Dictionary = gr._winner
			print("RACE END round=", gr._round, " winner=", w.get("name", "?"), " finished=", w.get("finished", false), " coin_win=", w.get("coin_win", false))
			for q in gr._pawns:
				print("RACE final ", q["name"], " to_goal=", gr.to_goal(q), " coins=", q["coins"])
			get_tree().quit(0)
			return
		if "racecardpop" in _want:
			# 레이스 찬스 카드 그림 확인 (앞면이 보일 때 찍기)
			var R = load("res://scripts/board/rules.gd")
			for id in ["snare", "coins10"]:
				gr._card_popup(R.card(id))
				for k in 6:
					await get_tree().create_timer(0.6, false).timeout
					await _shot("cardpop_%s_%d" % [id, k])
				await get_tree().create_timer(2.0, false).timeout
			get_tree().quit(0)
			return
		if "racecards" in _want:
			# 레이스 찬스 카드 하나씩 써 보기 (1번 말을 10 칸쯤 앞에 두고)
			var p: Dictionary = gr._pawns[0]
			for k in 10:
				var nx: Array = wr.spaces[int(p["tile"])].get("next", [])
				p["trail"].append(int(nx[0]))
				p["tile"] = int(nx[0])
			(p["node"] as Node3D).position = gr._spot_on(int(p["tile"]), p)
			for id in (load("res://scripts/board/rules.gd") as GDScript).get("RACE_DECK").keys():
				var before := [int(p["tile"]), int(p["coins"])]
				await gr._apply_card(p, String(id))
				var nets := []
				for q2 in gr._pawns:
					nets.append(bool(q2.get("netted", false)))
				print("CARD ", id, " tile ", before[0], "->", p["tile"], " coins ", before[1], "->", p["coins"], " netted ", nets)
			get_tree().quit(0)
			return
		if "drafttest" in _want:
			# 주사위 고르기: 미니게임 순서대로 4명이 고름
			TranslationServer.set_locale("ko")
			var order: Array = gr._pawns.duplicate()
			gr._mg_ranks = {}
			if "drafthuman" in _want:
				# 사람(나)이 2등: 키보드로 → 한 번, 스페이스로 가져가기
				GameState.debug_autoplay = false
				order[1]["cpu"] = false
				gr._dice_draft(order)
				await get_tree().create_timer(3.5, false).timeout
				for code in [KEY_RIGHT, KEY_SPACE]:
					var ev := InputEventKey.new()
					ev.keycode = code
					ev.physical_keycode = code
					ev.pressed = true
					Input.parse_input_event(ev)
					await get_tree().create_timer(0.3, false).timeout
				await get_tree().create_timer(6.0, false).timeout
			elif "draftshot" in _want:
				gr._dice_draft(order)
				for k in 3:
					await get_tree().create_timer(1.4 if k == 0 else 2.1, false).timeout
					await _shot("dice_draft_%d" % k)
				await get_tree().create_timer(2.3, false).timeout
				await _shot("dice_draft_sum")
				await get_tree().create_timer(2.5, false).timeout
				# 도박 주사위로 10
				var p0: Dictionary = gr._pawns[0]
				p0["rdie"] = "skull"
				gr.rig_bonus_face = 0
				var nd: Node3D = p0["node"]
				gr._follow = null
				gr._move_camera(nd.position + Vector3(0, 1.3, 0), 1.0, 0.3)
				await get_tree().create_timer(0.5, false).timeout
				gr._turn_dice(p0)
				gr._dice.show_at(nd.position + Vector3(0, gr.DICE_H, 0))
				await get_tree().create_timer(0.6, false).timeout
				await gr._roll_show(p0, 4)
				gr._bonus_sum(p0, 4)
				await get_tree().create_timer(0.2, false).timeout
				await _shot("dice_gamble_10")
			elif not "turnshot" in _want:
				await gr._dice_draft(order)
			var got := []
			for q in order:
				got.append(String(q.get("rdie", "?")))
			print("DRAFT ", got)
			var hist := {}
			var dup := 0
			for k in 5000:
				var off: Array = gr._draw_dice(4)
				for id in off:
					hist[id] = int(hist.get(id, 0)) + 1
				if off.any(func(x: String) -> bool: return off.count(x) > 1):
					dup += 1
			for id in hist:
				print("DRAFT 확률 ", id, " %.1f%%" % (hist[id] / 200.0))
			print("DRAFT 같은 게 섞인 비율 %.0f%%" % (dup / 50.0))
			# 특수 주사위 실제 차례: 해골 -3 (합 -2) · 황금 (합만큼 동전)
			for tc in [["skull", 1, 1], ["skull", 3, 1], ["skull", 5, 4], ["golden", 4, 2], ["gamble", 3, 0]]:
				var tp: Dictionary = gr._pawns[1]
				var tk: int = wr.start_index
				var trl := [tk]
				for z in 14:
					tk = int(wr.spaces[tk]["next"][0])
					trl.append(tk)
				tp["tile"] = tk
				tp["trail"] = trl
				tp["rdie"] = tc[0]
				tp["coins"] = 10
				(tp["node"] as Node3D).position = gr._spot_on(tk, tp)
				gr._update_togo(tp)
				var before: int = gr.to_goal(tp)
				gr.rig_bonus_face = tc[2]
				if "turnshot" in _want:      # 실제 차례에서 두 주사위가 도는 모습 · 합 · 동전 · 뒤로
					if tc[0] == "gamble" or tc[1] in [1, 3]:
						continue
					gr._play_turn(tp, tc[1])
					for z in 9:
						await get_tree().create_timer(0.55, false).timeout
						await _shot("turn_%s%d_%d" % [tc[0], tc[1], z])
					await get_tree().create_timer(5.0, false).timeout
					continue
				await gr._play_turn(tp, tc[1])
				print("DICETEST %s 기본 %d 면 %d -> 이동 %d 동전 %+d fail=%s" % [tc[0], tc[1], tc[2], before - gr.to_goal(tp), int(tp["coins"]) - 10, tp.get("gate_fail", false)])
				tp.erase("gate_fail")
			get_tree().quit(0)
			return
		if "shoptest" in _want:
			# 차례 시작 주사위 / 상점: CPU (어려움) 결승 앞 · 동전 넉넉 → 상점에서 황금 주사위
			var p: Dictionary = gr._pawns[1]
			GameState.players[int(p["slot"])]["level"] = 2
			var t := -1
			for i in wr.spaces.size():
				if int(gr._dist.get(i, 9999)) == 6:
					t = i
			p["tile"] = t
			(p["node"] as Node3D).position = gr._spot_on(t, p)
			p["coins"] = 25
			p["items"] = []
			var r: bool = await gr._pre_turn(p)
			print("SHOP cpu near goal -> shopped=", r, " items=", p["items"], " coins=", p["coins"])
			p["tile"] = 0
			p["coins"] = 5
			var r2: bool = await gr._pre_turn(p)
			print("SHOP cpu poor -> shopped=", r2)
			if "shopshot" in _want:
				TranslationServer.set_locale("ko")
				# 등대 계단 돌기둥: 마지막 칸들 가운데를 등대 반대쪽 위에서 내려다봄
				var cen := Vector3.ZERO
				var cnt := 0
				for i in wr.spaces.size():
					if int(gr._dist.get(i, 9999)) <= 7:
						cen += wr.spaces[i]["pos"]
						cnt += 1
				cen /= float(cnt)
				var lh: Vector3 = wr.lh_top
				var away := cen - lh
				away.y = 0
				away = away.normalized()
				gr._follow = null
				for v in [[9.0, 8.0, "stairs_markers"], [5.5, 3.2, "stairs_markers_low"]]:
					gr._cinematic(cen + away * float(v[0]) + Vector3(0, float(v[1]), 0), cen, 1.0, 0.01)
					for f in 6:
						await get_tree().process_frame
					await _settle()
					await _shot(String(v[2]))
				var me: Dictionary = gr._pawns[0]
				gr._end_cine(0.01)
				gr._ask(me, tr("ROLL OR SHOP"), tr("Roll the dice and move, or spend this turn at the shop.\nIf you shop, you don't move this turn."), [tr("ROLL THE DICE"), tr("SHOP")], 0, null)
				await get_tree().create_timer(0.8, false).timeout
				for f in 3:
					await get_tree().process_frame
				await _shot("roll_or_shop")
			get_tree().quit(0)
			return
		if "chasecam" in _want:
			# 길 따라 말 뒤로 도는 카메라: 길을 따라 몇 군데에 말을 두고 찍어 봄
			var q: Dictionary = gr._pawns[0]
			var t: int = wr.start_index
			var k := 0
			while true:
				var nx: Array = wr.spaces[t]["next"]
				if nx.is_empty():
					break
				t = int(nx[nx.size() - 1])
				k += 1
				if k % 9 != 0:
					continue
				q["tile"] = t
				(q["node"] as Node3D).position = wr.spaces[t]["pos"]
				gr._follow = q["node"]
				gr._zoom = 1.0
				gr._yaw_key = ""
				await get_tree().create_timer(4.0).timeout
				await _shot("chase_%02d" % k)
				if k == 18:      # 오른쪽 버튼으로 돌려 보기 · 휠로 멀리 보기
					var me2 := InputEventMouseMotion.new()
					me2.button_mask = MOUSE_BUTTON_MASK_RIGHT
					me2.relative = Vector2(220, 60)
					gr._unhandled_input(me2)
					await get_tree().create_timer(0.5).timeout
					await _shot("orbit")
					print("CAM user yaw %.2f pitch %.2f" % [gr._yaw_user, gr._pitch_user])
					var y0: float = gr._view_yaw()
					for z in 9:
						var wh := InputEventMouseButton.new()
						wh.button_index = MOUSE_BUTTON_WHEEL_DOWN
						wh.pressed = true
						gr._unhandled_input(wh)
					await get_tree().create_timer(3.0).timeout
					await _shot("wheel_far")
					print("CAM zoom %.2f yaw change %.3f free=%s" % [gr._zoom, angle_difference(y0, gr._view_yaw()), gr._free_view])
					gr._focus_my_pawn()
					await get_tree().create_timer(3.0).timeout
					print("CAM after TAB user %.3f zoom %.2f" % [gr._yaw_user, gr._zoom])
			get_tree().quit(0)
			return
		if "pauseshot" in _want:
			# 게임 중 ESC 메뉴 · 설정 (한국어)
			Settings.language = "ko"
			Settings.apply_language()
			var ev := InputEventAction.new()
			ev.action = "ui_cancel"
			ev.pressed = true
			Input.parse_input_event(ev)
			await get_tree().create_timer(1.0).timeout
			await _shot("pause_main")
			gr._pause._show_settings()
			await get_tree().create_timer(1.0).timeout
			await _shot("pause_settings")
			get_tree().quit(0)
			return
		if "secrettiles" in _want:
			# 몰래 고르는 칸 셋: 고르는 화면 · 공개 · 결과 (ST_ONLY=pact 처럼 하나만)
			Settings.language = "ko"
			Settings.apply_language()
			GameState.debug_autoplay = false
			var m0: Dictionary = gr._pawns[0]
			m0["cpu"] = false
			for spec in [["pact", 28, 1], ["rps", 16, 0], ["bluff", 30, 3], ["pact", 61, 0], ["rps", 46, 1]]:
				if OS.get_environment("ST_ONLY") != "" and not ("%s%d" % [spec[0], spec[1]]) in OS.get_environment("ST_ONLY").split("+"):
					continue
				for k in 4:
					var q: Dictionary = gr._pawns[k]
					var t: int = int(spec[1]) - k * 2
					q["tile"] = t
					q["trail"] = range(0, t + 1)
					q["prev"] = -1
					(q["node"] as Node3D).position = gr._spot_on(t, q)
					gr._update_togo(q)
				gr._cine = 0.0
				gr._follow = m0["node"]
				gr._yaw_key = ""
				await get_tree().create_timer(1.5).timeout
				var nm := "st_%s%d" % [spec[0], spec[1]]
				var before: Array = gr._pawns.map(func(q): return q["tile"])
				gr._secret_pick = -1
				var fin := [false]
				var run := func() -> void:
					await gr._tile_effect(m0)
					fin[0] = true
				run.call()
				while gr._idle_t0 == 0 and get_tree().root.find_children("*", "SecretChoice", true, false).is_empty():
					await get_tree().process_frame
				await get_tree().create_timer(0.6).timeout
				var ch: Array = get_tree().root.find_children("*", "SecretChoice", true, false)
				ch[int(spec[2])]._lift(1.0)
				await get_tree().create_timer(0.4).timeout
				await _shot(nm + "_1pick")
				gr._secret_pick = int(spec[2])
				await get_tree().create_timer(0.5).timeout
				await _shot(nm + "_2seal")
				var c := 0
				while gr._dialog_open:
					await get_tree().create_timer(0.7).timeout
					await _shot(nm + "_3rev%d" % c)
					c += 1
				await get_tree().create_timer(0.8).timeout
				await _shot(nm + "_4after")
				while not fin[0]:
					await get_tree().process_frame
				print("ST ", nm, " ", before, " -> ", gr._pawns.map(func(q): return q["tile"]))
			get_tree().quit(0)
			return
		if "banabluff" in _want:
			# 바나나 껍질 · 눈치 게임 (내가 직접 고르는 화면까지)
			Settings.language = "ko"
			Settings.apply_language()
			GameState.debug_autoplay = false
			var me_: Dictionary = gr._pawns[0]
			me_["cpu"] = false
			var put := func(q: Dictionary, t: int) -> void:
				q["tile"] = t
				q["trail"] = range(0, t + 1)
				(q["node"] as Node3D).position = gr._spot_on(t, q)
				gr._update_togo(q)
			put.call(gr._pawns[1], 16)
			put.call(gr._pawns[2], 18)
			put.call(gr._pawns[3], 24)
			put.call(me_, 20)
			gr._follow = me_["node"]
			gr._yaw_key = ""
			await get_tree().create_timer(2.0).timeout
			await _shot("bb_00_tiles")
			gr._tile_effect(me_)
			await get_tree().create_timer(1.8).timeout
			await _shot("bb_01_card")
			while not gr._picking_tile:
				await get_tree().process_frame
			await get_tree().create_timer(0.6).timeout
			await _shot("bb_02_pick")
			gr._picked_tile = 19
			await get_tree().create_timer(2.6).timeout
			await _shot("bb_03_mark")
			var vic: Dictionary = gr._pawns[2]
			gr._follow = vic["node"]
			await gr._hop(vic, 19)
			print("BB stop=", gr._stop_here(vic, 19), " slip=", vic.get("slip"))
			gr._move_camera((vic["node"] as Node3D).position, gr._turn_zoom(1.6), 0.1)
			await get_tree().create_timer(0.8).timeout
			gr._follow = vic["node"]
			Engine.time_scale = 0.15      # 느린 화면 그리기에서도 미끄러지는 동작이 보이게
			gr._tile_effect(vic)
			for k in 14:
				await get_tree().create_timer(0.24).timeout
				await _shot("bb_04_slip_%02d" % k)
			Engine.time_scale = 1.0
			await get_tree().create_timer(1.5).timeout
			print("BB after slip tile=", vic["tile"], " bananas=", gr._bananas, " rot=", (vic["node"] as Node3D).rotation, " scale=", (vic["node"] as Node3D).scale)
			put.call(me_, 30)
			gr._follow = me_["node"]
			await get_tree().create_timer(1.5).timeout
			gr._tile_effect(me_)
			await get_tree().create_timer(1.4).timeout
			await _shot("bb_05_bluff")
			gr._secret_pick = 3
			await get_tree().create_timer(0.7).timeout
			await _shot("bb_06_sealed")
			while gr._dialog_open:
				await get_tree().create_timer(0.8).timeout
				await _shot("bb_07_reveal_%d" % Time.get_ticks_msec())
			print("BB tiles before ", gr._pawns.map(func(q): return q["tile"]))
			await get_tree().create_timer(1.6).timeout
			await _shot("bb_08_move")
			await get_tree().create_timer(16.0).timeout
			print("BB tiles after ", gr._pawns.map(func(q): return q["tile"]))
			get_tree().quit(0)
			return
		if "newtiles" in _want:
			# 새 칸 3종: 말을 그 칸에 두고 효과를 돌리며 몇 장씩 찍음
			Settings.language = "ko"
			Settings.apply_language()
			var q: Dictionary = gr._pawns[0]
			for k in [1, 2, 3]:
				gr._pawns[k]["coins"] = 12
			q["coins"] = 10
			for kind in (["gull_thief"] if OS.get_environment("GULLONLY") != "" else ["coconut", "tailwind", "gull_thief"]):
				var t := -1
				for i in wr.spaces.size():
					if String(wr.spaces[i]["kind"]) == kind:
						t = i
						break
				q["tile"] = t
				(q["node"] as Node3D).position = wr.spaces[t]["pos"]
				gr._follow = q["node"]
				gr._yaw_key = ""
				await get_tree().create_timer(2.0).timeout
				gr._tile_effect(q)
				var gap := 0.3 if OS.get_environment("GULLONLY") != "" else 1.1
				if gap < 1.0:
					await get_tree().create_timer(3.6).timeout
				for n in (14 if gap < 1.0 else 6):
					await get_tree().create_timer(gap).timeout
					await _shot("nt_%s_%02d" % [kind, n])
				await get_tree().create_timer(4.0).timeout
				print("NT ", kind, " coins=", q["coins"], " tile=", q["tile"], " others=", [gr._pawns[1]["coins"], gr._pawns[2]["coins"], gr._pawns[3]["coins"]])
			get_tree().quit(0)
			return
		if "introshots" in _want:
			# 시작 컷씬 장면들: 장면마다 처음 · 끝 (검은 띠 없이 카메라 자리만 확인)
			gr._fade.color.a = 0.0
			gr._cine = 1.0
			var shots: Array = gr.INTRO_SHOTS
			for k in shots.size():
				if OS.get_environment("SHOTS") != "" and not (str(k) in OS.get_environment("SHOTS")):
					continue
				var sh: Array = shots[k]
				for f in [0.0, 1.0]:
					gr._set_cine((sh[0] as Vector3).lerp(sh[1], f), (sh[2] as Vector3).lerp(sh[3], f))
					await get_tree().create_timer(0.3).timeout
					await _shot("intro_%d_%d" % [k, int(f)])
			gr._cine = 0.0
			await get_tree().create_timer(0.5).timeout
			await _shot("intro_start")
			get_tree().quit(0)
			return
		if "finishshot" in _want:
			# 결승 도착 연출
			TranslationServer.set_locale("ko")
			var p: Dictionary = gr._pawns[0]
			p["tile"] = gr._goal
			p["finished"] = true
			(p["node"] as Node3D).position = gr._spot_on(gr._goal, p)
			gr._game_over = true
			gr._winner = p
			await get_tree().create_timer(0.5).timeout
			gr._victory_moment()
			for k in 18:
				await get_tree().create_timer(0.5, false).timeout
				await _shot("finish_%02d" % k)
			get_tree().quit(0)
			return
		if "cputest" in _want:
			# CPU 난이도별 대상 고르기 · 갈림길 고르기
			var me: Dictionary = gr._pawns[0]
			var far: Dictionary = gr._pawns[2]
			for k in 30:
				var nx: Array = wr.spaces[int(far["tile"])].get("next", [])
				far["tile"] = int(nx[0])
			for lv in 3:
				GameState.players[int(me["slot"])]["level"] = lv
				var hits := 0
				for k in 200:
					var cands: Array = gr._rivals(me)
					if cands[gr._cpu_target(me, cands, "progress")] == far:
						hits += 1
				print("CPU lv", lv, " targets leader ", hits, "/200")
			var fork := -1
			for i in wr.spaces.size():
				if (wr.spaces[i].get("next", []) as Array).size() > 1 and gr._path_has_bridge(int(wr.spaces[i]["next"][0])) != gr._path_has_bridge(int(wr.spaces[i]["next"][1])):
					fork = i
			var opts: Array = wr.spaces[fork]["next"]
			for lv in 3:
				GameState.players[int(me["slot"])]["level"] = lv
				var br := 0
				for k in 200:
					if gr._path_has_bridge(gr._cpu_pick_path(me, opts)):
						br += 1
				print("CPU lv", lv, " bridge path ", br, "/200  (dists ", gr._dist[int(opts[0])], ",", gr._dist[int(opts[1])], ")")
			get_tree().quit(0)
			return
		if "stairstest" in _want:
			# 등대 계단: 결승 3칸 앞에서 5 → 0칸, 3 → 3칸
			var p: Dictionary = gr._pawns[0]
			var t := -1
			for i in wr.spaces.size():
				if int(gr._dist.get(i, 9999)) == 3:
					t = i
			p["tile"] = t
			(p["node"] as Node3D).position = gr._spot_on(t, p)
			gr._cinematic((p["node"] as Node3D).position + Vector3(6, 5, 6), (p["node"] as Node3D).position, 0.2, 0.2)
			if "stairsshot" in _want:
				TranslationServer.set_locale("ko")
				var nd: Node3D = p["node"]
				var cdir: Vector3 = gr._closeup_dir(p)
				gr._follow = null
				gr._cinematic(nd.position + cdir * 6.2 + Vector3(0, 3.0, 0), nd.position + Vector3(0, 1.9, 0), 1.0, 0.01)
				for f in 6:
					await get_tree().process_frame
				await get_tree().create_timer(1.0).timeout
				gr._rule_card(tr("LIGHTHOUSE STAIRS"), tr("Your total, or either die on its own, must match the tiles left.\nRoll too high and you stay where you are this turn."), 60.0)
				for f in 4:
					await get_tree().process_frame
				await _settle()
				await _shot("stairs_card")
				get_tree().quit(0)
				return
			var r1: int = await gr._after_roll(p, 5)
			var r2: int = await gr._after_roll(p, 3)
			print("STAIRS tile ", t, " dist 3: roll5->", r1, " roll3->", r2)
			await _shot("stairs_after")
			get_tree().quit(0)
			return
		if "statuetest" in _want:
			await _statue_test(gr, wr)
			get_tree().quit(0)
			return
		if "tilepos" in _want:
			var cur := int(wr.start_index)
			for k in 16:
				print("TILE ", k, " idx=", cur, " pos=", wr.spaces[cur]["base"], " kind=", wr.spaces[cur]["kind"])
				var nx: Array = wr.spaces[cur].get("next", [])
				if nx.is_empty():
					break
				cur = int(nx[0])
			get_tree().quit(0)
			return
		if "racemap" in _want:
			await _race_map_shots(gr)
			get_tree().quit(0)
			return
		if "bridgebanner" in _want:
			await _bridge_banner_shot(gr, wr)
			get_tree().quit(0)
			return
		if "whirltest" in _want:
			await _whirltest(gr, wr)
			get_tree().quit(0)
			return
		gr._cinematic(Vector3.ZERO, Vector3.ZERO, 0.0, 0.01)
		gr._move_camera(wr.overview, wr.overview_zoom, 0.01)
		await get_tree().create_timer(1.5).timeout
		await _settle()
		await _shot("race_overview")
		var gp: Vector3 = wr.spaces[gr._goal]["pos"]
		gr._cinematic(gp + Vector3(-9.0, 6.0, 10.0), gp + Vector3(1.0, 2.5, -1.0), 1.0, 0.01)
		await get_tree().create_timer(1.5).timeout
		await _settle()
		await _shot("race_goal")
		var sp0: Vector3 = wr.spaces[wr.start_index]["pos"]
		gr._cinematic(Vector3.ZERO, Vector3.ZERO, 0.0, 0.01)
		gr._move_camera(sp0, 1.6, 0.01)
		await get_tree().create_timer(1.5).timeout
		await _settle()
		await _shot("race_start")
		# 산을 감아 오르는 모습: 남동쪽 낮은 비스듬한 시점 · 흔들다리 · 꼭대기
		for cam in [["race_side", Vector3(70, 34, 62), Vector3(8, 6, 0)], ["race_bridge", Vector3(-6, 22, 18), Vector3(10, 7, 7)], ["race_stairs", Vector3(60, 12, 14), Vector3(44, 2, 2)],
				["race_falls", Vector3(26, 14, -40), Vector3(14, 4, -18)], ["race_pier", Vector3(-4, 15, 46), Vector3(-6, 0, 23)],
				["race_mouth", Vector3(24, 9, -44), Vector3(12, 0, -29)], ["race_lowland", Vector3(-30, 16, 40), Vector3(-30, 0, 14)]]:
			gr._cinematic(cam[1], cam[2], 1.0, 0.01)
			await get_tree().create_timer(1.5).timeout
			await _settle()
			await _shot(String(cam[0]))
		get_tree().quit(0)
		return
	# shipview: 배 입장 첫 장면 · 기본 시점 · 뒤쪽 칸 말(돛 비침) · 옆구리 포문
	if "shipview" in _want:
		GameState.debug_autoplay = true
		GameState.selected_mode = GameState.Mode.FREE_FOR_ALL
		GameState.selected_board = "sunken_island"
		GameState.players[1] = {"kind": "cpu", "level": 1, "color": 2}
		GameState.players[2] = {"kind": "cpu", "level": 1, "color": 5}
		get_tree().change_scene_to_file("res://scenes/board.tscn")
		var gv: Node = null
		while gv == null or not ("hold_loop" in gv):
			await get_tree().process_frame
			gv = get_tree().current_scene
		gv.hold_loop = true
		while not bool(gv.get("_intro_done")):
			await get_tree().process_frame
		await get_tree().create_timer(2.0).timeout
		gv._kraken_ship(1)
		await _catch(gv, ["60c_ship_reveal"], "sv_")
		while String(gv.shot_hint) != "60_kraken_ship":
			await get_tree().process_frame
		await get_tree().create_timer(2.5).timeout
		var wv: Node = gv.world
		gv._cinematic(Vector3.ZERO, Vector3.ZERO, 0.0, 0.01)
		gv._move_camera(wv.overview, wv.overview_zoom, 0.01)
		await get_tree().create_timer(1.5).timeout
		await _settle()
		await _shot("sv_overview")
		var mv: Dictionary = gv._my_pawn()
		for nm in ["Q4", "P3"]:
			var tv: int = wv.ship.ids[nm]
			mv["tile"] = tv
			(mv["node"] as Node3D).position = gv._spot_on(tv, mv)
			gv._move_camera((mv["node"] as Node3D).position, 1.25, 0.01)
			await get_tree().create_timer(3.0).timeout
			await _settle()
			await _shot("sv_stern_" + nm)
		gv._follow = null
		var hp: Vector3 = wv.ship.AT + Vector3(4.0, -2.0, 0.0)
		gv._cinematic(hp + Vector3(-6.0, 4.0, 34.0), hp + Vector3(0, -1.0, 0), 1.0, 0.01)
		await get_tree().create_timer(1.5).timeout
		await _settle()
		await _shot("sv_hull")
		get_tree().quit(0)
		return
	# kegtest: 배에서 화약고 칸 → 화약통 → 대포 (상대도 화약통) — 피해 ×2 · ×2 확인
	if "kegtest" in _want:
		GameState.debug_autoplay = true
		GameState.selected_mode = GameState.Mode.FREE_FOR_ALL
		GameState.selected_board = "sunken_island"
		GameState.players[1] = {"kind": "cpu", "level": 1, "color": 2}
		GameState.players[2] = {"kind": "cpu", "level": 1, "color": 5}
		get_tree().change_scene_to_file("res://scenes/board.tscn")
		var gp: Node = null
		while gp == null or not ("hold_loop" in gp):
			await get_tree().process_frame
			gp = get_tree().current_scene
		gp.hold_loop = true
		# (크라켄은 3라운드에 깨어나서 hold_loop 로는 그 신호가 안 옴 → 첫 화면이 끝나면 바로 배로)
		while not bool(gp.get("_intro_done")):
			await get_tree().process_frame
		await get_tree().create_timer(2.0).timeout
		await gp._kraken_ship(1)
		var wp: Node = gp.world
		var mp: Dictionary = gp._my_pawn()
		var pt: int = wp.ship.ids["S4"]
		print("POWDER tile kind=", wp.spaces[pt]["kind"], " chance tiles=", [wp.spaces[wp.ship.ids["Q2"]]["kind"], wp.spaces[wp.ship.ids["S8"]]["kind"], wp.spaces[wp.ship.ids["M2"]]["kind"]])
		mp["tile"] = pt
		(mp["node"] as Node3D).position = gp._spot_on(pt, mp)
		var pp: Vector3 = wp.spaces[pt]["pos"]
		gp._cinematic(pp + Vector3(-4.0, 3.2, -4.5), pp + Vector3(0.0, 0.6, 0.0), 1.0, 0.01)
		await get_tree().create_timer(1.5).timeout
		await _shot("pw_tile")
		await gp._powder(mp)
		print("POWDER keg=", mp.get("keg", false), " node=", (mp["node"] as Node3D).get_node_or_null("Keg") != null)
		gp._cinematic(pp + Vector3(-1.8, 1.4, -2.0), (mp["node"] as Node3D).position + Vector3(0, 0.5, 0), 1.0, 0.01)
		await get_tree().create_timer(1.2).timeout
		await _shot("pw_keg")
		var qp: Vector3 = wp.spaces[wp.ship.ids["S8"]]["pos"]
		gp._cinematic(qp + Vector3(-3.5, 4.2, -5.5), qp + Vector3(0, 2.0, 0), 1.0, 0.01)
		await get_tree().create_timer(1.5).timeout
		await _shot("pw_ship_chance")
		if OS.get_environment("QS_KEG_SHOTS_ONLY") != "":
			get_tree().quit(0)
			return
		gp._cinematic(Vector3.ZERO, Vector3.ZERO, 0.0, 0.01)
		# 대포: 나도 상대도 화약통 → 5 × 2 × 2 = 20
		var others: Array = gp._others(mp)
		for q in others:
			gp._set_keg(q, true)
			q["coins"] = 40
		var ct2: int = wp.ship.ids["S5"]
		mp["tile"] = ct2
		(mp["node"] as Node3D).position = gp._spot_on(ct2, mp)
		await gp._cannon(mp)
		var after := []
		for q in others:
			after.append([q["coins"], q.get("keg", false)])
		print("POWDER after cannon me_keg=", mp.get("keg", false), " others=", after)
		# 받는 하트 피해 ×2
		var vq: Dictionary = others[0]
		gp._set_keg(vq, true)
		var hb := int(vq["hearts"])
		await gp._damage(vq, 1)
		print("POWDER damage hearts ", hb, " -> ", vq["hearts"], " keg=", vq.get("keg", false))
		# 선의실: 하트 +1, 가득이면 동전 +2
		var sg: int = wp.ship.ids["Q5"]
		mp["tile"] = sg
		(mp["node"] as Node3D).position = gp._spot_on(sg, mp)
		mp["hearts"] = 1
		await gp._surgeon(mp)
		var c0 := int(mp["coins"])
		mp["hearts"] = 3
		await gp._surgeon(mp)
		print("SURGEON kind=", wp.spaces[sg]["kind"], " ", wp.spaces[wp.ship.ids["F1"]]["kind"], " hearts->", mp["hearts"], " full coins +", int(mp["coins"]) - c0)
		get_tree().quit(0)
		return
	if "cannon" in _want:
		GameState.debug_autoplay = true
		GameState.selected_mode = GameState.Mode.FREE_FOR_ALL
		GameState.selected_board = "sunken_island"
		GameState.players[1] = {"kind": "cpu", "level": 1, "color": 2}
		GameState.players[2] = {"kind": "cpu", "level": 1, "color": 5}
		get_tree().change_scene_to_file("res://scenes/board.tscn")
		var gn: Node = null
		while gn == null or not ("hold_loop" in gn):
			await get_tree().process_frame
			gn = get_tree().current_scene
		gn.hold_loop = true
		while String(gn.shot_hint) != "34_kraken_awakens":
			await get_tree().process_frame
		await get_tree().create_timer(4.0).timeout
		await gn._kraken_ship(1)
		var wn: Node = gn.world
		var me: Dictionary = gn._my_pawn()
		var ct: int = wn.ship.ids["S5"]
		me["tile"] = ct
		(me["node"] as Node3D).position = gn._spot_on(ct, me)
		var tp: Vector3 = wn.spaces[ct]["pos"]
		gn._cinematic(tp + Vector3(-5.0, 5.0, -6.0), tp + Vector3(0.0, 0.5, 4.0), 1.0, 0.01)
		await get_tree().create_timer(1.5).timeout
		await _shot("cn_tile")
		gn._cinematic(Vector3.ZERO, Vector3.ZERO, 0.0, 0.01)
		gn._cannon(me)
		await _catch(gn, ["46_pick_player", "63a_cannon_aim", "63b_cannon_fire", "63c_cannon_hit"], "cn_")
		await get_tree().create_timer(2.0).timeout
		get_tree().quit(0)
		return
	GameState.debug_autoplay = true
	GameState.debug_auto_minigames = true
	GameState.selected_mode = GameState.Mode.FREE_FOR_ALL
	GameState.selected_board = "sunken_island"
	GameState.players[1] = {"kind": "cpu", "level": 1, "color": 2}
	GameState.players[2] = {"kind": "cpu", "level": 1, "color": 5}
	if OS.get_environment("QS_P4") != "":   # 4 명 + 꾸미기 (모서리 정보창 확인용)
		GameState.players[0] = {"kind": "human", "color": 0, "hat": "top_hat", "accessory": "sunglasses", "nick": "해적선장"}
		GameState.players[1] = {"kind": "cpu", "level": 1, "color": 2, "hat": "crown"}
		GameState.players[2] = {"kind": "cpu", "level": 1, "color": 5, "hat": "beanie", "accessory": "scarf"}
		GameState.players[3] = {"kind": "cpu", "level": 1, "color": 7, "hat": "party_hat", "accessory": "pearl_necklace"}
	get_tree().change_scene_to_file("res://scenes/board.tscn")
	# perf: 프레임마다 걸린 시간을 재서 튀는 프레임과 그때 무슨 일이 있었는지 출력
	if "perf" in _want:
		Engine.physics_ticks_per_second = 60
		Engine.max_physics_steps_per_frame = 8
		var gp: Node = null
		while gp == null or not ("world" in gp) or gp.world == null:
			await get_tree().process_frame
			gp = get_tree().current_scene
		var last := Time.get_ticks_usec()
		var t0 := last
		var dts: Array = []
		var spikes: Array = []
		var dc_sum := 0.0
		var obj_sum := 0.0
		var proc_sum := 0.0
		var proc_max := 0.0
		var n := 0
		while Time.get_ticks_usec() - t0 < 150 * 1000000:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			var dt := (now - last) / 1000.0
			last = now
			dts.append(dt)
			var dc := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			dc_sum += dc
			obj_sum += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
			proc_sum += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			proc_max = maxf(proc_max, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
			n += 1
			var dice_vis: bool = gp._dice.visible if "_dice" in gp and gp._dice else false
			spikes.append([dt, (now - t0) / 1000000.0, String(gp.shot_hint), dice_vis, dc, gp._awaiting_roll if "_awaiting_roll" in gp else false])
		var sorted := dts.duplicate()
		sorted.sort()
		var med: float = sorted[sorted.size() / 2]
		print("PERF frames=", n, " median_ms=", med, " p95=", sorted[int(sorted.size() * 0.95)], " max=", sorted[-1], " avg_drawcalls=", dc_sum / n, " avg_objects=", obj_sum / n, " process_ms avg=", proc_sum / n, " max=", proc_max)
		spikes.sort_custom(func(a1: Array, b1: Array) -> bool: return a1[0] > b1[0])
		for k in mini(40, spikes.size()):
			print("PERF spike ms=%.0f t=%.1f hint=%s dice=%s dc=%d" % [spikes[k][0], spikes[k][1], spikes[k][2], spikes[k][3], spikes[k][4]])
		get_tree().quit(0)
		return
	# wake: 크라켄이 깨어나는 장면을 일정 간격으로 촬영
	if "wake" in _want:
		var g0: Node = null
		while g0 == null or not ("world" in g0) or g0.world == null or g0.world.kraken_root == null:
			await get_tree().process_frame
			g0 = get_tree().current_scene
		while g0.world.kraken_root.position.y <= g0.world.KRAKEN_SLEEP_Y + 0.5:
			await get_tree().process_frame
		await get_tree().create_timer(0.6).timeout
		for k in 12:
			await _shot("w_%d" % k)
			await get_tree().create_timer(0.95).timeout
		get_tree().quit(0)
		return
	# storm: 촉수 폭풍을 바로 일으켜 표시 장면 · 내려치는 장면 촬영 (게임 흐름과 별개로)
	if "storm" in _want:
		var gs: Node = null
		while gs == null or not ("hold_loop" in gs):
			await get_tree().process_frame
			gs = get_tree().current_scene
		gs.hold_loop = true
		while String(gs.shot_hint) != "34_kraken_awakens":
			await get_tree().process_frame
		await get_tree().create_timer(5.0).timeout
		var t1 := Time.get_ticks_msec()
		gs._attacks = 1
		await gs._kraken_barrage(0)
		await get_tree().create_timer(1.0).timeout
		print("STORM marked=", gs.world.danger_tiles().size(), " t=", (Time.get_ticks_msec() - t1) / 1000.0)
		var ds: Array = gs.world.danger_tiles()
		var mins := []
		var adj := 0
		for a0 in ds:
			var pa: Vector3 = gs.world.spaces[a0]["pos"]
			var md := INF
			for b0 in ds:
				if a0 != b0:
					var pb: Vector3 = gs.world.spaces[b0]["pos"]
					md = minf(md, Vector2(pa.x - pb.x, pa.z - pb.z).length())
			mins.append(md)
			for l in gs.world.spaces[a0]["links"]:
				if ds.has(int(l)):
					adj += 1
		mins.sort()
		print("STORM spacing min=", mins[0], " median=", mins[mins.size() / 2], " adjacent_pairs=", adj / 2)
		for q in gs._alive_pawns():
			var near: Array = gs._reachable(int(q["tile"]), 1, 6)
			print("STORM pawn ", q["name"], " reach=", near.size(), " marked_in_reach=", near.filter(func(i: int) -> bool: return ds.has(i)).size())
		await _shot("s_marked")
		var tg: Array = gs.world.danger_tiles()
		if "close" in _want:
			# 한 칸만 가까이서: 솟구침 → 버팀 → 내려침 → 들어감을 여러 장
			var t0i: int = tg[0]
			var tp: Vector3 = gs.world.spaces[t0i]["pos"]
			gs._move_camera(tp, 1.6, 0.01)
			await get_tree().create_timer(0.5).timeout
			var dd: Dictionary = gs.world._dangers[t0i]
			var dv: Vector3 = dd["dir"]
			var sideways := Vector3(-dv.z, 0, dv.x)
			gs._cinematic(tp + sideways * 11.0 - dv * 1.0 + Vector3(0, 4.0, 0), tp - dv * 1.2 + Vector3(0, 1.6, 0), 1.0, 0.01)
			await get_tree().create_timer(0.5).timeout
			# 한 번 먼저 내려쳐서 셰이더를 준비 (첫 프레임이 느려 동작이 건너뛰지 않게)
			gs.world.tentacle_strike(int(tg[tg.size() - 1]))
			await get_tree().create_timer(4.0).timeout
			gs.world.strike_slow = 12.0
			gs.world.tentacle_strike(t0i)
			var t3 := Time.get_ticks_msec()
			for k in 12:
				if is_instance_valid(gs.world.last_strike):
					print("RISE k=", k, " real=", (Time.get_ticks_msec() - t3) / 1000.0, " y=", gs.world.last_strike.position.y, " fps=", Engine.get_frames_per_second())
				await _shot("c_%02d" % k)
				await get_tree().create_timer(1.5).timeout
			Engine.time_scale = 1.0
			get_tree().quit(0)
			return
		gs.call("_mass_strike", tg)
		while String(gs.shot_hint) != "49b_kraken_strike" and Time.get_ticks_msec() - t1 < 120000:
			await get_tree().process_frame
		await _shot("s_strike")
		print("STORM struck t=", (Time.get_ticks_msec() - t1) / 1000.0, " fps=", Engine.get_frames_per_second())
		get_tree().quit(0)
		return
	# ship: 크라켄의 배 (밤하늘) 여러 각도
	if "ship" in _want:
		var gp: Node = null
		while gp == null or not ("hold_loop" in gp):
			await get_tree().process_frame
			gp = get_tree().current_scene
		gp.hold_loop = true
		while String(gp.shot_hint) != "34_kraken_awakens":
			await get_tree().process_frame
		await get_tree().create_timer(3.0).timeout
		var ws: Node = gp.world
		ws.enter_ship()
		for q in gp._pawns:
			(q["node"] as Node3D).visible = false
		for cl in get_tree().root.find_children("*", "CanvasLayer", true, false):
			(cl as CanvasLayer).visible = false
		var at: Vector3 = ws.ship.AT
		gp._cinematic(Vector3.ZERO, Vector3.ZERO, 0.0, 0.01)
		gp._move_camera(ws.overview, ws.overview_zoom, 0.01)
		await get_tree().create_timer(2.0).timeout
		await _shot("ship_overview")
		var views := {"ship_side": [Vector3(9, 15, 165), Vector3(4, 15, 0)], "ship_bow": [Vector3(138, 39, 87), Vector3(6, 12, 0)],
			"ship_stern": [Vector3(-126, 36, 72), Vector3(-33, 12, 0)], "ship_top": [Vector3(-15, 51, 39), Vector3(-21, 23, 0)],
			"ship_deck": [Vector3(3, 18, 45), Vector3(6, 0, 3)], "ship_idol": [Vector3(-24, 11, 14), Vector3(-34, 5, 0)],
			"ship_arm": [Vector3(-2, 6, 40), Vector3(-12, -3, 12)], "ship_mast": [Vector3(38, 12, 22), Vector3(26, 8, 0)]}
		for k in views:
			gp._cinematic(at + views[k][0], at + views[k][1], 1.0, 0.01)
			await get_tree().create_timer(1.2).timeout
			await _shot(k)
		get_tree().quit(0)
		return
	# shipart: '크라켄의 배' 카드 일러스트 (달빛 아래 하늘을 나는 배 + 하늘에 열린 포탈에서 떨어지는 말)
	if "shipart" in _want:
		var gq: Node = null
		while gq == null or not ("hold_loop" in gq):
			await get_tree().process_frame
			gq = get_tree().current_scene
		gq.hold_loop = true
		while String(gq.shot_hint) != "34_kraken_awakens":
			await get_tree().process_frame
		await get_tree().create_timer(3.0).timeout
		var wq: Node = gq.world
		wq.enter_ship()
		for cl in get_tree().root.find_children("*", "CanvasLayer", true, false):
			(cl as CanvasLayer).visible = false
		get_viewport().msaa_3d = Viewport.MSAA_8X
		get_viewport().scaling_3d_scale = 2.0
		var atq: Vector3 = wq.ship.AT
		var tiles: Array = wq.ship.drop_tiles
		for k in gq._pawns.size():
			var pn: Node3D = gq._pawns[k]["node"]
			pn.visible = k < 2
			var tp: Vector3 = wq.spaces[tiles[k % tiles.size()]]["pos"]
			pn.position = tp + Vector3(0, 3.4 + k * 1.5, 0)
			pn.rotation = Vector3(0.3, 0.6 + k, 0.2)
			if k < 2:
				wq.drop_portal(tp + Vector3(0, 7.5 + k * 1.5, 0), true)
		gq._camera.fov = 44.0
		gq._cinematic(atq + Vector3(60.0, 24.0, 104.0), atq + Vector3(-3.0, 11.0, 0.0), 1.0, 0.01)
		await get_tree().create_timer(2.5).timeout
		await _shot("il_ship")
		gq._cinematic(atq + Vector3(24.0, 21.0, 177.0), atq + Vector3(-3.0, 28.0, 0.0), 1.0, 0.01)
		await get_tree().create_timer(1.5).timeout
		await _shot("il_ship_b")
		get_tree().quit(0)
		return
	# shipdrop: 실제 게임 흐름으로 '크라켄의 배' 카드 → 포탈 → 배 → 섬으로 귀환
	if "shipdrop" in _want:
		var gd: Node = null
		while gd == null or not ("hold_loop" in gd):
			await get_tree().process_frame
			gd = get_tree().current_scene
		gd.hold_loop = true
		while String(gd.shot_hint) != "34_kraken_awakens":
			await get_tree().process_frame
		await get_tree().create_timer(4.0).timeout
		gd._round = 1
		gd._update_round_label()
		gd.rig_kraken = "ship"
		gd._kraken_turn(1)
		await _catch(gd, ["60_kraken_card_ship", "60b_ship_portals", "60c_ship_reveal", "60d_ship_drop", "60_kraken_ship"], "sd_")
		await get_tree().create_timer(2.5).timeout
		gd._round = 2
		gd._update_round_label()
		gd.focus_on(gd._my_pawn())
		await get_tree().create_timer(1.5).timeout
		await _shot("sd_play")
		print("SHIP tiles=", gd.world.regular_tiles().size(), " my tile=", gd._my_pawn()["tile"], " opts=", gd._next_options(gd._my_pawn()))
		gd._round = 3
		gd._kraken_phase(3)
		await _catch(gd, ["60e_ship_leave"], "sd_")
		while gd.world.on_ship or gd._ship_until >= 0:
			await get_tree().process_frame
		await get_tree().create_timer(1.0).timeout
		await _shot("sd_back")
		get_tree().quit(0)
		return
	# chest: 크라켄의 배 뱃머리 '크라켄의 보물상자' 칸 · 상자 · 베팅 창 · 룰렛 · 결과
	if "chest" in _want or "chestlook" in _want:
		var gc: Node = null
		while gc == null or not ("hold_loop" in gc):
			await get_tree().process_frame
			gc = get_tree().current_scene
		gc.hold_loop = true
		while String(gc.shot_hint) != "34_kraken_awakens":
			await get_tree().process_frame
		await get_tree().create_timer(4.0).timeout
		await gc._kraken_ship(1)
		var wc: Node = gc.world
		var ct: int = wc.ship.ids["F3"]
		var me: Dictionary = gc._my_pawn()
		me["tile"] = ct
		(me["node"] as Node3D).position = gc._spot_on(ct, me)
		me["coins"] = 30
		gc._refresh_chip(me)
		var tp: Vector3 = wc.spaces[ct]["pos"]
		gc._cinematic(tp + Vector3(-7.0, 6.0, 6.0), tp + Vector3(3.0, 0.5, 0.0), 1.0, 0.01)
		await get_tree().create_timer(1.5).timeout
		await _shot("ch_tile")
		var cpos: Vector3 = wc.ship.global_transform.origin + wc.ship.CHEST_AT
		if "chestlook" in _want:
			# 상자를 여러 방향에서 (촉수가 감은 모양 확인용)
			(me["node"] as Node3D).visible = false
			var views := [Vector3(-6.0, 3.2, 3.4), Vector3(-5.0, 2.4, -4.5), Vector3(-1.5, 6.5, 0.5), Vector3(5.5, 2.6, 3.0)]
			for k in views.size():
				gc._cinematic(cpos + views[k], cpos + Vector3(0.0, 1.2, 0.0), 1.0, 0.01)
				await get_tree().create_timer(1.0).timeout
				await _shot("chl_%d" % k)
			get_tree().quit(0)
			return
		gc._cinematic(cpos + Vector3(-6.0, 3.2, 3.4), cpos + Vector3(0.0, 1.2, 0.0), 1.0, 0.01)
		await get_tree().create_timer(1.2).timeout
		await _shot("ch_close")
		wc.ship.chest_reveal(true)
		await get_tree().create_timer(0.5).timeout
		await _shot("ch_open")
		await get_tree().create_timer(2.5).timeout
		gc._cinematic(Vector3.ZERO, Vector3.ZERO, 0.0, 0.01)
		gc.rig_chest = 1
		gc._kraken_chest(me)
		await _catch(gc, ["62a_chest_bet", "62b_chest_spin", "62e_chest_wheel_stop", "62c_chest_win"], "ch_")

		await get_tree().create_timer(4.0).timeout
		gc.rig_chest = 0
		gc._kraken_chest(me)
		await _catch(gc, ["62d_chest_kraken"], "ch_")
		await get_tree().create_timer(1.0).timeout
		print("CHEST coins=", me["coins"], " hearts=", me["hearts"])
		get_tree().quit(0)
		return
	# backmap: 카드 뒷면용 SUNKEN ISLAND 판 전체 (글씨 · 말 없이, 거의 위에서)
	if "backmap" in _want:
		var gb: Node = null
		while gb == null or not ("hold_loop" in gb):
			await get_tree().process_frame
			gb = get_tree().current_scene
		gb.hold_loop = true
		while String(gb.shot_hint) != "34_kraken_awakens":
			await get_tree().process_frame
		await get_tree().create_timer(4.0).timeout
		for cl in get_tree().root.find_children("*", "CanvasLayer", true, false):
			(cl as CanvasLayer).visible = false
		var wb: Node = gb.world
		for q in gb._pawns:
			(q["node"] as Node3D).visible = false
		for mi0 in wb.find_children("*", "MeshInstance3D", true, false):
			var mo := (mi0 as MeshInstance3D).material_override
			if mo is ShaderMaterial and (mo as ShaderMaterial).shader == wb.RayShader:
				(mi0 as MeshInstance3D).visible = false
		get_viewport().msaa_3d = Viewport.MSAA_8X
		get_viewport().scaling_3d_scale = 2.0
		gb._camera.fov = 40.0
		# 세로 카드에 맞게: 판을 거의 위에서, 크라켄이 위쪽에 오도록
		gb._cinematic(Vector3(0, w_h(wb), wb.half_d * 0.95), Vector3(0, 0, -wb.half_d * 0.12), 1.0, 0.01)
		await get_tree().create_timer(1.5).timeout
		await _shot("back_map")
		get_tree().quit(0)
		return
	# illust: 크라켄 행동 카드 일러스트용 연출 장면 (게임 화면이 아닌, 실제 3D 모델로 꾸민 클로즈업)
	if "illust" in _want:
		await _illust()
		get_tree().quit(0)
		return
	# kcards: 크라켄 행동 카드 (뒷면 · 앞면 3 장)
	if "kcards" in _want:
		var gk: Node = null
		while gk == null or not ("hold_loop" in gk):
			await get_tree().process_frame
			gk = get_tree().current_scene
		gk.hold_loop = true
		while String(gk.shot_hint) != "34_kraken_awakens":
			await get_tree().process_frame
		await get_tree().create_timer(4.0).timeout
		for a in ["barrage", "spines", "surge", "ship"]:
			Engine.time_scale = 0.25
			gk._kraken_card(a)
			if a == "barrage":
				for q in 4:
					await get_tree().create_timer(0.35).timeout
					await _shot("kc_spin_%d" % q)
			while String(gk.shot_hint) != "60_kraken_card_" + a:
				await get_tree().process_frame
			await _shot("kc_" + a)
			Engine.time_scale = 1.0
			await get_tree().create_timer(3.0).timeout
		get_tree().quit(0)
		return
	# cardart: 크라켄 행동 카드에 넣을 그림을 게임 화면에서 찍음
	if "cardart" in _want:
		var ga: Node = null
		while ga == null or not ("hold_loop" in ga):
			await get_tree().process_frame
			ga = get_tree().current_scene
		ga.hold_loop = true
		while String(ga.shot_hint) != "34_kraken_awakens":
			await get_tree().process_frame
		await get_tree().create_timer(5.0).timeout
		var wa: Node = ga.world
		for q in ga._pawns:
			(q["node"] as Node3D).visible = false
		# 화면 글씨 · 버튼 숨기기 (그림만)
		for cl in get_tree().root.find_children("*", "CanvasLayer", true, false):
			(cl as CanvasLayer).visible = false
		# 구조물이 적은 탁 트인 칸 찾기 (주변 6 m 안에 장식이 적은 곳)
		var open_tiles := []
		for i in wa.spaces.size():
			var pp: Vector3 = wa.spaces[i]["pos"]
			if i != wa.start_index and String(wa.spaces[i]["kind"]) in ["plain", "minigame", "chance"] and absf(pp.y) < 0.6:
				open_tiles.append(i)
		# 1) 촉수 폭풍: 위에서 비스듬히 내려다본 길 위로 붉은 칸 4 개, 촉수가 차례로 내려침
		var anchor: int = open_tiles[open_tiles.size() / 3]
		var ap: Vector3 = wa.spaces[anchor]["pos"]
		var picks := []
		var near_sorted := open_tiles.duplicate()
		near_sorted.sort_custom(func(a: int, b: int) -> bool: return (wa.spaces[a]["pos"] as Vector3).distance_to(ap) < (wa.spaces[b]["pos"] as Vector3).distance_to(ap))
		for i in near_sorted:
			var ok := true
			for j in picks:
				if (wa.spaces[i]["pos"] as Vector3).distance_to(wa.spaces[j]["pos"]) < 4.5:
					ok = false
			if ok:
				picks.append(i)
			if picks.size() >= 4:
				break
		var c := Vector3.ZERO
		for i in picks:
			wa.mark_danger(i)
			c += wa.spaces[i]["pos"]
		c /= picks.size()
		var to_k := (Vector3(wa.kraken_root.position.x, 0, wa.kraken_root.position.z) - Vector3(c.x, 0, c.z)).normalized()
		var cam := c - to_k * 13.0 + Vector3(0, 12.0, 0)
		ga._cinematic(cam, c + to_k * 2.0, 1.0, 0.01)
		await get_tree().create_timer(2.0).timeout
		await _shot("art_marked")
		wa.strike_slow = 5.0
		for k in picks.size():
			wa.tentacle_strike(picks[k], k * 0.5)
		for k in 7:
			await get_tree().create_timer(1.0).timeout
			await _shot("art_storm_%d" % k)
		await get_tree().create_timer(9.0).timeout
		# 2) 독 가시: 보라색 가시 칸 가까이 (위에서 비스듬히)
		for i in picks:
			wa.set_tile_look(i, "urchin")
		await get_tree().create_timer(1.0).timeout
		var tp: Vector3 = wa.spaces[picks[0]]["pos"]
		ga._cinematic(tp - to_k * 3.2 + Vector3(0, 4.2, 0), tp + to_k * 0.3, 1.0, 0.01)
		await get_tree().create_timer(1.5).timeout
		await _shot("art_spines_0")
		ga._cinematic(c - to_k * 9.0 + Vector3(0, 8.0, 0), c, 1.0, 0.01)
		await get_tree().create_timer(1.5).timeout
		await _shot("art_spines_1")
		# 3) 상점 대혼란: 위에서 본 상점 칸 + 촉수가 상점을 내려침
		var shops: Array = wa.spaces_of_kind("shop")
		for st0 in shops:
			var st: int = int(st0)
			var spos: Vector3 = wa.spaces[st]["pos"]
			ga._cinematic(spos + Vector3(3.5, 7.0, 6.0), spos + Vector3(0, 0.8, 0), 1.0, 0.01)
			await get_tree().create_timer(1.2).timeout
			await _shot("art_shop%d_0" % st)
		var sb: int = 135 if shops.has(135) else int(shops[shops.size() - 1])
		var sbp: Vector3 = wa.spaces[sb]["pos"]
		ga._cinematic(sbp + Vector3(3.0, 8.0, 9.0), sbp + Vector3(0, 1.5, 0), 1.0, 0.01)
		await get_tree().create_timer(1.0).timeout
		wa.strike_slow = 5.0
		wa.tentacle_strike(sb)
		for k in 10:
			await get_tree().create_timer(0.6).timeout
			await _shot("art_shop_hit_%d" % k)
		# 4) 카드 뒷면용: 크라켄 눈
		var eye: Vector3 = wa.kraken_eye_pos() + Vector3(1.57 * wa.KRAKEN_SCALE, 0, 0)
		ga._cinematic(eye + Vector3(6.0, -1.0, 9.0), eye, 1.0, 0.01)
		await get_tree().create_timer(2.0).timeout
		await _shot("art_eye")
		get_tree().quit(0)
		return
	# count: 맵의 칸 수 (종류별)
	if "count" in _want:
		var gc: Node = null
		while gc == null or not ("world" in gc) or gc.world == null or gc.world.spaces.is_empty():
			await get_tree().process_frame
			gc = get_tree().current_scene
		var kinds := {}
		for sp in gc.world.spaces:
			kinds[String(sp["kind"])] = int(kinds.get(String(sp["kind"]), 0)) + 1
		print("SPACES total=", gc.world.spaces.size(), " ", kinds)
		await get_tree().create_timer(3.0).timeout
		# 그려지는 물체 세기: 부모 이름별 · 그림자 여부 · 보이는 것만
		var by := {}
		var tot := [0, 0, 0, 0]
		var stack: Array = [get_tree().current_scene]
		while not stack.is_empty():
			var nd: Node = stack.pop_back()
			for c in nd.get_children():
				stack.append(c)
			if nd is GeometryInstance3D and (nd as Node3D).is_visible_in_tree():
				var gi := nd as GeometryInstance3D
				var key := String(gi.get_parent().name) + "/" + gi.get_class()
				var inst := 1
				if gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh:
					inst = (gi as MultiMeshInstance3D).multimesh.instance_count
				var surf := 1
				if gi is MeshInstance3D and (gi as MeshInstance3D).mesh:
					surf = (gi as MeshInstance3D).mesh.get_surface_count()
				var e: Array = by.get(key, [0, 0, 0])
				e[0] += 1
				e[1] += surf
				e[2] += 1 if gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else 0
				by[key] = e
				tot[0] += 1
				tot[1] += surf
				tot[2] += e[2] - (e[2] - (1 if gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else 0))
				tot[3] += 1 if gi.visibility_range_end > 0.0 else 0
		print("GEOM nodes=", tot[0], " surfaces=", tot[1], " shadowcasters=", tot[2], " with_range=", tot[3])
		var keys := by.keys()
		keys.sort_custom(func(a1: String, b1: String) -> bool: return by[a1][1] > by[b1][1])
		for k in mini(45, keys.size()):
			print("GEOM ", keys[k], " n=", by[keys[k]][0], " surf=", by[keys[k]][1], " shadow=", by[keys[k]][2])
		var lights := 0
		var shl := 0
		stack = [get_tree().current_scene]
		while not stack.is_empty():
			var nd: Node = stack.pop_back()
			for c in nd.get_children():
				stack.append(c)
			if nd is Light3D and (nd as Node3D).is_visible_in_tree():
				lights += 1
				shl += 1 if (nd as Light3D).shadow_enabled else 0
		print("LIGHTS ", lights, " shadowed=", shl)
		get_tree().quit(0)
		return
	# intro: 보드 시작 연출(말 내려놓기)과 첫 화면 이름표를 촬영
	if "intro" in _want:
		var gi2: Node = null
		while gi2 == null or not ("_intro_done" in gi2):
			await get_tree().process_frame
			gi2 = get_tree().current_scene
		var k2 := 0
		while not bool(gi2._intro_done) and k2 < 40:
			await get_tree().create_timer(0.35).timeout
			await _shot("intro_%02d" % k2)
			k2 += 1
		await get_tree().create_timer(1.5).timeout
		await _shot("intro_hud")
		# 내 말이 맞는 장면 (체력바 번쩍 · 화면 붉게)
		var me: Dictionary = gi2._my_pawn()
		gi2._damage(me, 1)
		await get_tree().create_timer(0.25).timeout
		await _shot("intro_hit")
		get_tree().quit(0)
		return
	# quad: 깨어나기 전에 첫 행동을 촉수 폭풍으로 고정 → 깨어난 뒤 공격 칸 공개 컷씬을 차례로 촬영
	if "quad" in _want:
		var gq: Node = null
		while gq == null or not ("rig_kraken" in gq):
			await get_tree().process_frame
			gq = get_tree().current_scene
		gq.rig_kraken = "barrage"
		while int(gq._attacks) < 1:
			await get_tree().process_frame
		await get_tree().create_timer(3.0).timeout
		for k in 30:
			await _shot("quad_%02d" % k)
			await get_tree().create_timer(0.8).timeout
		get_tree().quit(0)
		return
	# 크라켄이 다 솟아오를 때까지
	var g: Node = null
	while true:
		await get_tree().process_frame
		g = get_tree().current_scene
		if g and "world" in g and g.world and g.world.kraken_root \
				and g.world.kraken_root.position.y >= g.world.kraken_awake_y - 0.3:
			break
	# 등장 연출이 끝나고 첫 라운드가 시작될 때까지
	while not String(g.shot_hint).begins_with("39_round"):
		await get_tree().process_frame
	await get_tree().create_timer(2.5).timeout
	var w: Node = g.world
	# quad: 공격 칸 공개 컷씬(네 구역)을 중간중간 촬영
	# turns: 자동 진행하며 크라켄 차례 행동을 하나씩 강제로 → 장면마다 촬영
	if "turns" in _want:
		var order := ["barrage", "spines", "surge"]
		var seen := {}
		var t0 := Time.get_ticks_msec()
		g.rig_kraken = order[0]
		Engine.time_scale = 4.0
		while Time.get_ticks_msec() - t0 < 900000 and seen.size() < 4:
			await get_tree().process_frame
			if not is_instance_valid(g):
				print("TURNS: game node gone at ", (Time.get_ticks_msec() - t0) / 1000.0)
				break
			if int(g._round) != int(seen.get("_r", -1)):
				seen["_r"] = int(g._round)
				print("TURNS: round ", g._round, " attacks=", g._attacks, " cd=", g._attack_cd, " t=", (Time.get_ticks_msec() - t0) / 1000.0, " hint=", g.shot_hint)
			var k: int = int(g._attacks)
			if k < order.size():
				g.rig_kraken = order[k]
			# 장면이 아니라 상태로 판단 (느린 화면에서는 잠깐 지나가는 장면을 놓침)
			var h := ""
			if w.danger_tiles().size() >= 5:
				h = "barrage"
			elif not g._spines.is_empty():
				h = "spines"
			elif int(g.shop_price_mult) > 1:
				h = "surge"
			var key := "%s_r%d" % [h, int(g._round)]
			if h != "" and not seen.has(h):
				seen[h] = true
				await get_tree().create_timer(1.0).timeout
				await _shot("t_" + key)
				print("TURN SHOT ", key, " label=", g._round_label.text.replace("\n", " | "), " mult=", g.shop_price_mult)
		print("TURNS: done t=", (Time.get_ticks_msec() - t0) / 1000.0)
		get_tree().quit(0)
		return
	var sc: float = w.KRAKEN_SCALE
	var eye: Vector3 = w.kraken_eye_pos()
	# all: 볼거리마다 한 장씩 + 다리 · 계단
	if "all" in _want:
		for lm in w.cfg.get("landmarks", []):
			var at: Vector2 = lm["at"]
			var gy: float = w.ground_height(at.x, at.y)
			var r: float = {"temple": 17.0, "shipwreck": 20.0, "whale": 15.0, "village": 15.0, "lighthouse": 15.0, "colossus": 11.0, "kraken_lair": 0.0}.get(String(lm["type"]), 9.0)
			if r <= 0.0:
				continue
			g._cinematic(Vector3(at.x + r * 0.55, gy + r * 0.5, at.y + r * 0.8), Vector3(at.x, gy + r * 0.16, at.y), 1.0, 0.01)
			await get_tree().create_timer(1.2).timeout
			await _shot("lm_%s_%d" % [String(lm["type"]), int(at.x)])
		var nb := 0
		var ns := 0
		for i in w.spaces.size():
			var sp: Dictionary = w.spaces[i]
			for j in sp["links"]:
				if j < i:
					continue
				var a: Vector3 = sp["pos"]
				var b2: Vector3 = w.spaces[j]["pos"]
				var is_bridge: bool = sp.get("bridge", false) and w.spaces[j].get("bridge", false)
				var is_stair: bool = absf(a.y - b2.y) > 1.2
				if (is_bridge and nb < 3) or (is_stair and not is_bridge and ns < 3):
					var mid := (a + b2) * 0.5
					var side := (b2 - a).cross(Vector3.UP).normalized()
					g._cinematic(mid + side * 5.5 + Vector3(0, 3.2, 0) + (b2 - a).normalized() * 2.5, mid, 1.0, 0.01)
					await get_tree().create_timer(1.2).timeout
					await _shot(("br_%d" % nb) if is_bridge else ("st_%d" % ns))
					if is_bridge:
						nb += 1
					else:
						ns += 1
		for kind in ["portal", "shop", "chance"]:
			var ks: Array = w.spaces_of_kind(kind)
			if ks.size() > 0:
				var tp2: Vector3 = w.spaces[int(ks[0])]["pos"]
				g._cinematic(tp2 + Vector3(3.0, 3.0, 5.5), tp2 + Vector3(0, 1.0, 0), 1.0, 0.01)
				await get_tree().create_timer(1.2).timeout
				await _shot("k_" + kind)
		get_tree().quit(0)
		return
	if w.on_ship and ("top" in _want or "game" in _want or "s_mid" in _want or "tilesheet" in _want or "tiles" in _want \
			or "kraken" in _want or "coil" in _want or "eye" in _want or "map" in _want):
		w.leave_ship()   # 섬을 찍을 때는 섬으로
	for s in _want:
		match s:
			"spire":   # 왼쪽 바깥 산호 첨탑 가까이
				g._cinematic(Vector3(-20.0, 9.0, 10.0), Vector3(-34.5, 4.0, -6.0), 1.0, 0.01)
			"tilesheet":   # 칸 종류마다 한 장 (동쪽 갈래 일반 칸을 바꿔 가며 바로 위에서)
				var ti := -1
				var bd := INF
				for i in w.spaces.size():
					var pp: Vector3 = w.spaces[i]["pos"]
					var dd := Vector2(pp.x - 11.25, pp.z).length()
					if dd < bd and not w.spaces[i].get("ship", false):
						bd = dd
						ti = i
				var tpos: Vector3 = w.spaces[ti]["pos"]
				for kind in ["plain", "junction", "minigame", "chance", "shop", "portal", "eel", "urchin", "coin_plus", "coin_minus", "cannon", "kraken_chest"]:
					w.set_tile_look(ti, kind)
					g._cinematic(tpos + Vector3(0, 6.2, 1.4), tpos, 1.0, 0.01)
					await get_tree().create_timer(1.3).timeout
					await _shot("tile_" + kind)
			"chancecard":   # 찬스 칸 위에 떠 도는 표지판 가까이 (돌고 있어서 세 번 찍음)
				var ci := -1
				var cb := INF
				for i in w.spaces.size():
					if String(w.spaces[i]["kind"]) != "chance" or w.spaces[i].get("ship", false):
						continue
					var pp: Vector3 = w.spaces[i]["pos"]
					var dd := Vector2(pp.x, pp.z).length()
					if dd < cb:
						cb = dd
						ci = i
				if ci >= 0:
					var cpos: Vector3 = w.spaces[ci]["pos"] + Vector3(0, 2.9, 0)
					g._cinematic(cpos + Vector3(0.0, 0.6, 3.2), cpos, 1.0, 0.01)
					for k in 3:
						await get_tree().create_timer(0.9).timeout
						await _shot("chancecard_%d" % k)
			"tiles":   # 칸 가까이 (칸 종류가 잘 읽히는지)
				g._cinematic(Vector3(2.0, 17.0, 22.0), Vector3(2.0, 0.0, 5.0), 1.0, 0.01)
			"outer":   # 판 바깥 볼거리까지 다 보이게 높이서
				g._cinematic(Vector3(0, 78.0, 48.0), Vector3(0, -2.0, -6.0), 1.0, 0.01)
			"map":
				g._cinematic(Vector3(0, 0.95 * w.half_d + 40.0, w.half_d + 52.0), Vector3(0, 2.0, -w.half_d * 0.22), 1.0, 0.01)
			"s_nw", "s_ne", "s_sw", "s_se", "s_start", "s_lair", "s_west", "s_east", "s_mid", "s_nwc", "s_nec":
				# 판 구석구석 점검용 근접 촬영 (게임 카메라와 비슷한 각도)
				w.clear_all_dangers()
				var tg: Vector3 = {"s_nw": Vector3(-10, 0, -7), "s_ne": Vector3(10, 0, -7), "s_sw": Vector3(-10, 0, 7),
					"s_se": Vector3(10, 0, 7), "s_start": Vector3(0, 0, 12), "s_lair": Vector3(0, 0, -17),
					"s_west": Vector3(-19, 0, 0), "s_east": Vector3(19, 0, 0), "s_mid": Vector3(0, 0, 0),
					"s_nwc": Vector3(-16, 0, -13), "s_nec": Vector3(16, 0, -13)}[s]
				g._cinematic(tg + Vector3(0, 9.0, 9.5), tg + Vector3(0, 0, -0.5), 1.0, 0.01)
			"top":
				w.clear_all_dangers()   # 판 자체 비교용: 독가시 경고 원 없이
				g._cinematic(Vector3(0, w.half_d * 2.3, w.half_d * 0.9), Vector3(0, 0, 0.5), 1.0, 0.01)
			"game":
				g._cinematic(Vector3.ZERO, Vector3.ZERO, 0.0, 0.01)
				g._move_camera(w.overview, w.overview_zoom, 0.01)
			"kraken":
				g._cinematic(Vector3(eye.x - 16.0, 20.0, -w.half_d + 46.0), eye + Vector3(0, 2.0, -6.0), 1.0, 0.01)
			"eye":
				var e2 := eye + Vector3(1.57 * sc, 0, 0)
				g._cinematic(e2 + Vector3(10.0, -4.0, 16.0), e2, 1.0, 0.01)
			"danger":
				var ts: Array = w.spaces_of_kind("minigame")
				for k in mini(8, ts.size()):
					w.mark_danger(int(ts[k]))
				g._cinematic(Vector3(0, 0.95 * w.half_d + 40.0, w.half_d + 52.0), Vector3(0, 2.0, -w.half_d * 0.22), 1.0, 0.01)
			"coil":
				var c3: Dictionary = w.kraken_coils[3]
				var hit: Vector3 = c3["hit"]
				var dd: Vector3 = c3["dir"]
				g._cinematic(hit + dd * 10.0 + Vector3(0, 9.0, 0) + Vector3(-dd.z, 0, dd.x) * 12.0, hit - dd * 6.0 + Vector3(0, 4.0, 0), 1.0, 0.01)
			"tile":
				var sp: Dictionary = w.spaces[int(w.spaces[w.start_index]["links"][0])]
				var tp: Vector3 = sp["pos"]
				g._cinematic(tp + Vector3(2.6, 2.4, 4.6), tp + Vector3(-0.6, 0.0, -0.8), 1.0, 0.01)
			"temple":
				g._cinematic(Vector3(13.0, 11.0, 15.0), Vector3(0.0, 2.5, -2.0), 1.0, 0.01)
			"wreck":
				g._cinematic(Vector3(-32.0, 11.0, 24.0), Vector3(-46.0, 2.0, 10.0), 1.0, 0.01)
			"light":
				g._cinematic(Vector3(24.0, 8.0, 14.0), Vector3(35.0, 5.0, 4.0), 1.0, 0.01)
			"village":
				g._cinematic(Vector3(-30.0, 9.0, 10.0), Vector3(-36.0, 0.5, -1.0), 1.0, 0.01)
			_:
				g._cinematic(Vector3.ZERO, Vector3.ZERO, 0.0, 0.01)
		await get_tree().create_timer(2.0).timeout
		await _shot("q_" + s)
	get_tree().quit(0)


func _neon_cone(parent: Node, pos: Vector3, basis_: Basis, r: float, h: float, mat: Material) -> void:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 10
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.material_override = mat
	parent.add_child(mi)
	mi.global_transform = Transform3D(basis_, pos) * Transform3D(Basis(), Vector3(0, h * 0.5, 0))


func _illust() -> void:
	var g: Node = null
	while g == null or not ("hold_loop" in g):
		await get_tree().process_frame
		g = get_tree().current_scene
	g.hold_loop = true
	while String(g.shot_hint) != "34_kraken_awakens":
		await get_tree().process_frame
	await get_tree().create_timer(4.0).timeout
	for cl in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(cl as CanvasLayer).visible = false
	var w: Node = g.world
	for q in g._pawns:
		(q["node"] as Node3D).visible = false
	var env: Environment = w.world_env
	# 영화 같은 심해 분위기: 어둡고 깊은 안개, 약한 해, 대상에만 강한 빛
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.12, 0.14)
	env.fog_enabled = true
	env.fog_density = 0.045
	env.fog_light_color = Color(0.01, 0.09, 0.1)
	env.fog_sky_affect = 1.0
	env.glow_enabled = true
	env.glow_intensity = 1.1
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.15
	env.ambient_light_energy = 0.32
	env.adjustment_contrast = 1.18
	env.adjustment_saturation = 1.05
	for dl in w.find_children("*", "DirectionalLight3D", true, false):
		(dl as DirectionalLight3D).light_energy *= 0.75
	# 화질: 2 배로 그려서 줄이기 + 계단 현상 없애기
	get_viewport().msaa_3d = Viewport.MSAA_8X
	get_viewport().scaling_3d_scale = 2.0
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	var cam: Camera3D = g._camera
	var kpos: Vector3 = w.kraken_root.position
	# 탁 트인 일반 칸들
	var open_tiles := []
	for i in w.spaces.size():
		var pp: Vector3 = w.spaces[i]["pos"]
		if i != w.start_index and String(w.spaces[i]["kind"]) in ["plain", "minigame", "chance"] and absf(pp.y) < 0.6 and pp.z > -w.half_d * 0.2:
			open_tiles.append(i)
	var anchor: int = open_tiles[open_tiles.size() / 2]
	var ap: Vector3 = w.spaces[anchor]["pos"]
	var near_sorted := open_tiles.duplicate()
	near_sorted.sort_custom(func(a: int, b: int) -> bool: return (w.spaces[a]["pos"] as Vector3).distance_to(ap) < (w.spaces[b]["pos"] as Vector3).distance_to(ap))
	var picks := []
	for i in near_sorted:
		var ok := true
		for j in picks:
			if (w.spaces[i]["pos"] as Vector3).distance_to(w.spaces[j]["pos"]) < 4.0:
				ok = false
		if ok:
			picks.append(i)
		if picks.size() >= 4:
			break
	var c := Vector3.ZERO
	for i in picks:
		c += w.spaces[i]["pos"]
	c /= picks.size()
	var to_k := (Vector3(kpos.x, 0, kpos.z) - Vector3(c.x, 0, c.z)).normalized()
	var side := Vector3(-to_k.z, 0, to_k.x)
	# 물속 빛기둥 판 · 떠 있는 찬스 카드 숨기기 (가까이서 보면 납작한 판으로 보임)
	for mi0 in w.find_children("*", "MeshInstance3D", true, false):
		var mo := (mi0 as MeshInstance3D).material_override
		if mo is ShaderMaterial and (mo as ShaderMaterial).shader == w.RayShader:
			(mi0 as MeshInstance3D).visible = false
	# ── 1) 촉수 폭풍: 바닥에서 올려다본 붉은 칸, 그 위로 막 내려꽂히는 촉수, 뒤로 몸을 젖힌 촉수들, 안개 속 크라켄 눈 ──
	var T: int = picks[0]
	var tp0: Vector3 = w.spaces[T]["pos"]
	for i in picks:
		w.mark_danger(i, true)
	await get_tree().create_timer(0.6).timeout
	for i in picks:
		var mk: MeshInstance3D = w._dangers[i]["mark"]
		(mk.material_override as ShaderMaterial).set_shader_parameter("strength", 0.55)
	var stage := []
	var mk_t := func(at: Vector3, dirv: Vector3, r0: float, ln: float, pz: Array, glow_v: float) -> void:
		var tn: Dictionary = w.make_tentacle(1, r0, ln, dirv)
		var m: ShaderMaterial = tn["mat"]
		m.set_shader_parameter("tip", 0.18)
		m.set_shader_parameter("hook_at", 0.2)
		m.set_shader_parameter("pitch", pz[0])
		m.set_shader_parameter("curl", pz[1])
		m.set_shader_parameter("hook", pz[2])
		m.set_shader_parameter("tipback", pz[3])
		m.set_shader_parameter("glow", glow_v)
		var root: Node3D = tn["root"]
		w.add_child(root)
		root.position = at
		stage.append(root)
		var rim := OmniLight3D.new()
		rim.light_color = Color(0.45, 1.0, 0.3)
		rim.light_energy = 3.0
		rim.omni_range = 7.0
		w.add_child(rim)
		rim.position = at + Vector3(0, ln * 0.45, 0) + to_k * 2.5
		stage.append(rim)
	# 앞: 붉은 칸을 향해 휘어 내려오는 촉수 (내려치기 직전)
	mk_t.call(tp0 + side * 3.2 + Vector3(0, -0.9, 0), -side, 1.15, 7.5, [0.15, 0.7, 0.75, 0.3], 0.5)
	# 뒤: 몸을 크게 젖힌 촉수 둘
	for k in range(1, mini(3, picks.size())):
		var tpk: Vector3 = w.spaces[picks[k]]["pos"]
		var dk := (tpk - tp0)
		dk.y = 0
		mk_t.call(tpk + dk.normalized() * 2.5 + to_k * 1.5 + Vector3(0, -1.0, 0), -dk.normalized(), 1.5, 11.0, [-0.55, 1.5, 0.0, -0.9], 0.35)
	# 안개 속 크라켄의 두 눈
	var eye_m := StandardMaterial3D.new()
	eye_m.albedo_color = Color(1.0, 0.85, 0.25)
	eye_m.emission_enabled = true
	eye_m.emission = Color(1.0, 0.8, 0.2)
	eye_m.emission_energy_multiplier = 6.0
	eye_m.disable_fog = true
	for sd: float in [-1.0, 1.0]:
		var es := SphereMesh.new()
		es.radius = 0.5
		es.height = 0.6
		var emi := MeshInstance3D.new()
		emi.mesh = es
		emi.material_override = eye_m
		w.add_child(emi)
		emi.position = tp0 + to_k * 26.0 + side * sd * 2.6 + Vector3(0, 9.0, 0)
		stage.append(emi)
	w.bubbles_at(tp0 + Vector3(0, 0.5, 0), 40, 1.2, true)
	cam.fov = 58.0
	g._cinematic(tp0 - to_k * 6.0 - side * 1.2 + Vector3(0, 0.75, 0), tp0 + to_k * 4.0 + Vector3(0, 3.4, 0), 1.0, 0.01)
	await get_tree().create_timer(1.0).timeout
	await _shot("il_storm_a")
	g._cinematic(tp0 - to_k * 7.5 + side * 2.5 + Vector3(0, 1.4, 0), tp0 + to_k * 3.0 + Vector3(0, 2.8, 0), 1.0, 0.01)
	await get_tree().create_timer(0.6).timeout
	await _shot("il_storm_b")
	for r in stage:
		(r as Node).queue_free()
	for i in picks:
		w._clear_danger(i)
	# ── 2) 독 가시: 칸이 보라색 독 가시 덩어리로 터져 오름 ──
	var st_i: int = picks[0]
	var sp: Vector3 = w.spaces[st_i]["pos"]
	w.set_tile_look(st_i, "urchin")
	var spm := StandardMaterial3D.new()
	spm.albedo_color = Color(0.32, 0.1, 0.45)
	spm.roughness = 0.22
	spm.metallic = 0.3
	spm.emission_enabled = true
	spm.emission = Color(0.55, 0.15, 0.8)
	spm.emission_energy_multiplier = 0.25
	spm.rim_enabled = true
	spm.rim = 0.6
	var spike_root := Node3D.new()
	w.add_child(spike_root)
	var rr := RandomNumberGenerator.new()
	rr.seed = 11
	# 칸 윗면에서 바로 돋아난 가시 (밑동은 칸 속에 박힘) — 짧고 굵은 가시가 밑을 빽빽이 채움
	for k in 140:
		var a := rr.randf() * TAU
		var d := sqrt(rr.randf()) * 1.15
		var short := k >= 70
		var base := sp + Vector3(cos(a) * d, 0.38, sin(a) * d)
		var outw := Vector3(cos(a), 0, sin(a)) * d * 0.8
		var up := (Vector3.UP * 1.0 + outw + Vector3(rr.randf_range(-0.2, 0.2), 0, rr.randf_range(-0.2, 0.2))).normalized()
		var x := up.cross(Vector3(0, 0, 1)).normalized()
		var bz := x.cross(up)
		var hh := rr.randf_range(0.25, 0.6) if short else rr.randf_range(0.7, 2.1) * (1.25 - d * 0.5)
		_neon_cone(spike_root, base, Basis(x, up, bz), rr.randf_range(0.07, 0.13) if short else rr.randf_range(0.06, 0.12), hh, spm)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.4, 1.0, 0.3)
	dm.emission_enabled = true
	dm.emission = Color(0.4, 1.0, 0.25)
	dm.emission_energy_multiplier = 0.8
	for k in 26:
		var s3 := SphereMesh.new()
		s3.radius = rr.randf_range(0.02, 0.05)
		s3.height = s3.radius * 2.6
		var mi := MeshInstance3D.new()
		mi.mesh = s3
		mi.material_override = dm
		spike_root.add_child(mi)
		mi.global_position = sp + Vector3(rr.randf_range(-1.4, 1.4), rr.randf_range(0.6, 2.6), rr.randf_range(-1.4, 1.4))
	var pl := OmniLight3D.new()
	pl.light_color = Color(0.7, 0.25, 1.0)
	pl.light_energy = 4.0
	pl.omni_range = 7.0
	spike_root.add_child(pl)
	pl.global_position = sp + Vector3(0, 1.2, 0)
	var gl := OmniLight3D.new()
	gl.light_color = Color(0.4, 1.0, 0.3)
	gl.light_energy = 1.5
	gl.omni_range = 5.0
	spike_root.add_child(gl)
	gl.global_position = sp + Vector3(0, 2.2, 0) - to_k * 1.0
	w._poison_mist(spike_root, sp + Vector3(0, 0.6, 0), 1.6, 30)
	cam.fov = 45.0
	g._cinematic(sp - to_k * 4.4 + Vector3(0, 2.3, 0) + side * 1.0, sp + Vector3(0, 0.9, 0), 1.0, 0.01)
	await get_tree().create_timer(1.6).timeout
	await _shot("il_spines_a")
	g._cinematic(sp - to_k * 4.0 + Vector3(0, 0.55, 0) - side * 1.8, sp + Vector3(0, 1.2, 0), 1.0, 0.01)
	await get_tree().create_timer(0.6).timeout
	await _shot("il_spines_b")
	spike_root.queue_free()
	# ── 3) 상점 대혼란: 촉수가 노점을 휘감고 동전이 쏟아짐 ──
	var shops: Array = w.spaces_of_kind("shop")
	var sb: int = 135 if shops.has(135) else int(shops[shops.size() - 1])
	var spos: Vector3 = w.spaces[sb]["pos"]
	var stall := spos
	var best_d := INF
	for n in w.get_children():
		if n is Node3D and (n as Node3D).global_position.distance_to(spos) < 6.0 and (n as Node3D).global_position.distance_to(spos) > 1.0:
			pass
	var tn2: Dictionary = w.make_tentacle(1, 1.25, 10.0, -to_k)
	var m2: ShaderMaterial = tn2["mat"]
	m2.set_shader_parameter("tip", 0.2)
	m2.set_shader_parameter("hook_at", 0.4)
	m2.set_shader_parameter("pitch", -0.15)
	m2.set_shader_parameter("curl", 0.5)
	m2.set_shader_parameter("hook", 1.5)
	m2.set_shader_parameter("tipback", -0.6)
	m2.set_shader_parameter("glow", 0.3)
	var r2: Node3D = tn2["root"]
	var coin_root_pre := Node3D.new()
	w.add_child(coin_root_pre)
	w.add_child(r2)
	r2.position = spos + to_k * 3.6 + side * 1.8 + Vector3(0, -0.9, 0)
	var rim2 := OmniLight3D.new()
	rim2.light_color = Color(0.45, 1.0, 0.3)
	rim2.light_energy = 3.0
	rim2.omni_range = 8.0
	coin_root_pre.add_child(rim2)
	rim2.global_position = spos + to_k * 5.0 + Vector3(0, 4.0, 0)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(1.0, 0.76, 0.25)
	gm.metallic = 0.4
	gm.roughness = 0.3
	gm.emission_enabled = true
	gm.emission = Color(0.9, 0.62, 0.15)
	gm.emission_energy_multiplier = 0.55
	var coin_root := Node3D.new()
	w.add_child(coin_root)
	for k in 30:
		var cy := CylinderMesh.new()
		cy.top_radius = 0.16
		cy.bottom_radius = 0.16
		cy.height = 0.04
		var mi2 := MeshInstance3D.new()
		mi2.mesh = cy
		mi2.material_override = gm
		coin_root.add_child(mi2)
		mi2.global_position = spos + Vector3(rr.randf_range(-2.4, 2.4), rr.randf_range(0.4, 3.2), rr.randf_range(-2.0, 2.0))
		mi2.rotation = Vector3(rr.randf() * TAU, rr.randf() * TAU, rr.randf() * TAU)
	var cl2 := OmniLight3D.new()
	cl2.light_color = Color(1.0, 0.85, 0.5)
	cl2.light_energy = 2.0
	cl2.omni_range = 6.0
	coin_root.add_child(cl2)
	cl2.global_position = spos + Vector3(0, 2.0, 0) - to_k * 2.0
	cam.fov = 48.0
	g._cinematic(spos - to_k * 6.5 + Vector3(0, 1.8, 0) - side * 1.0, spos + Vector3(0, 1.6, 0) + to_k * 0.8, 1.0, 0.01)
	await get_tree().create_timer(0.8).timeout
	await _shot("il_surge_a")
	g._cinematic(spos - to_k * 5.0 + Vector3(0, 2.8, 0) + side * 2.5, spos + Vector3(0, 1.4, 0), 1.0, 0.01)
	await get_tree().create_timer(0.6).timeout
	await _shot("il_surge_b")


func w_h(wb: Node) -> float:
	return float(wb.half_d) * 2.6 + 30.0


## 개발용 성능 기록 (PERFLOG=1): 1초마다 최대·평균 처리 시간, 실제 프레임 간격, 그리기 호출 수
var _pf := {"n": 0, "pmax": 0.0, "psum": 0.0, "fmax": 0.0, "fsum": 0.0, "dc": 0, "obj": 0, "t": 0.0, "last": 0}
func _process(_d: float) -> void:
	if OS.get_environment("PERFLOG") == "":
		return
	var now := Time.get_ticks_usec()
	var fr := (now - int(_pf["last"])) / 1000.0 if int(_pf["last"]) > 0 else 0.0
	_pf["last"] = now
	var pt := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	_pf["n"] = int(_pf["n"]) + 1
	_pf["pmax"] = maxf(float(_pf["pmax"]), pt)
	_pf["psum"] = float(_pf["psum"]) + pt
	_pf["fmax"] = maxf(float(_pf["fmax"]), fr)
	_pf["fsum"] = float(_pf["fsum"]) + fr
	_pf["dc"] = maxi(int(_pf["dc"]), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	_pf["obj"] = maxi(int(_pf["obj"]), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME))
	_pf["t"] = float(_pf["t"]) + fr / 1000.0
	if float(_pf["t"]) >= 1.0:
		var cx = null
		for n in get_tree().get_nodes_in_group("mg_perf"):
			cx = n.get("_cam_x")
		if cx == null:
			var mgs := get_tree().root.find_children("*", "Control", true, false)
			for m in mgs:
				if m.get("_cam_x") != null:
					cx = m.get("_cam_x")
					break
		var n := maxi(int(_pf["n"]), 1)
		print("PERF x=%s proc avg=%.2f max=%.2f | frame avg=%.1f max=%.1f | dc=%d obj=%d" % [str(snappedf(float(cx), 1.0)) if cx != null else "-", float(_pf["psum"]) / n, float(_pf["pmax"]), float(_pf["fsum"]) / n, float(_pf["fmax"]), int(_pf["dc"]), int(_pf["obj"])])
		_pf = {"n": 0, "pmax": 0.0, "psum": 0.0, "fmax": 0.0, "fsum": 0.0, "dc": 0, "obj": 0, "t": 0.0, "last": now}


## 흔들다리 실패 연출 점검: 1번 말을 관문(흔들다리 앞)에 세우고 소용돌이 장면을 천천히 돌려 여러 장 찍음
func _whirltest(gr: Node, wr: Node) -> void:
	var gate := -1
	for i in wr.spaces.size():
		if String(wr.spaces[i]["kind"]) == "gate_cliff":
			gate = i
	# 출발점에서 관문까지 가장 짧은 길 (지나온 길 기록용)
	var prev := {wr.start_index: -1}
	var queue := [wr.start_index]
	while not queue.is_empty():
		var c: int = queue.pop_front()
		for nx in wr.spaces[c].get("next", []):
			if not prev.has(int(nx)):
				prev[int(nx)] = c
				queue.append(int(nx))
	var path := []
	var c2 := gate
	while c2 != -1:
		path.push_front(c2)
		c2 = int(prev[c2])
	var p: Dictionary = gr._pawns[0]
	p["tile"] = gate
	p["trail"] = path
	p["at_gate"] = gate
	(p["node"] as Node3D).position = gr._spot_on(gate, p)
	print("WHIRL gate=", gate, " path_len=", path.size(), " fork=", path[path.size() - 3], " kind=", wr.spaces[int(path[path.size() - 3])]["kind"])
	await get_tree().create_timer(0.5).timeout
	await _settle()
	# 미리 한 번 같은 자리를 비춰 둠 (처음 보는 장면은 그리는 준비에 오래 걸려 앞부분이 건너뛰어짐)
	gr._closeup(p, 0.01, 1.9)
	for f in 8:
		await get_tree().process_frame
	var done := [false]
	Engine.time_scale = 0.05 if DisplayServer.get_name() != "headless" else 1.0
	p.erase("at_gate")
	gr.rig_bridge_roll = 2
	var nxt := int((wr.spaces[gate]["next"] as Array)[0])
	var run := func() -> void:
		var ok: bool = await gr._before_step(p, nxt)
		print("WHIRL check ok=", ok)
		done[0] = true
	run.call()
	var k := 0
	while not done[0] and k < 1500:
		for f in (1 if k < 30 else 3):
			await get_tree().process_frame
		await _shot("whirl_%02d" % k)
		k += 1
	Engine.time_scale = 1.0
	print("WHIRL end tile=", p["tile"], " trail_len=", (p["trail"] as Array).size(), " togo=", gr.to_goal(p))


## 흔들다리 판정 안내 문구 사진 (한국어): 관문 칸에 말을 세우고 판정 때와 같은 카메라 · 문구 · 주사위
func _bridge_banner_shot(gr: Node, wr: Node) -> void:
	TranslationServer.set_locale("ko")
	var gate := -1
	for i in wr.spaces.size():
		if String(wr.spaces[i]["kind"]) == "gate_cliff":
			gate = i
	var p: Dictionary = gr._pawns[0]
	var node: Node3D = p["node"]
	p["tile"] = gate
	node.position = gr._spot_on(gate, p)
	var cdir: Vector3 = gr._closeup_dir(p)
	var cside := Vector3(cdir.z, 0, -cdir.x)
	gr._follow = null
	gr._cinematic(node.position + cdir * 6.2 + cside * 2.0 + Vector3(0, 3.0, 0), node.position + Vector3(0, 1.9, 0), 1.0, 0.01)
	for f in 6:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	gr._rule_card(tr("HANGING BRIDGE"), tr("Roll the die once more: 5 or more to pass. No extra moves."), 60.0)
	for f in 4:
		await get_tree().process_frame
	await _settle()
	await _shot("bridge_card")



## 팜 쇼어 맵 전체: 화면 글씨를 끄고 위 · 남 · 북 · 동 · 서에서 (길이 모두 보이게)
func _race_map_shots(gr: Node) -> void:
	for cl in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(cl as CanvasLayer).visible = false
	for cam in [["map_top", Vector3(0, 96, 24), Vector3(0, 0, 3)],
			["map_top_west", Vector3(-26, 56, 18), Vector3(-24, 0, 4)],
			["map_top_east", Vector3(22, 62, 16), Vector3(22, 4, -2)],
			["map_south", Vector3(6, 52, 80), Vector3(4, 5, 0)],
			["map_north", Vector3(6, 52, -76), Vector3(6, 5, -2)],
			["map_east", Vector3(104, 54, 6), Vector3(8, 4, 2)],
			["map_west", Vector3(-104, 54, 10), Vector3(0, 4, 2)]]:
		gr._cinematic(cam[1], cam[2], 1.0, 0.01)
		for f in 4:
			await get_tree().process_frame
		await get_tree().create_timer(1.0).timeout
		await _settle()
		await _shot(String(cam[0]))



## 석상 연출 점검: 석상 두 개 가까이 사진 → 파란 석상 칸에 말을 세우고 연출을 천천히 돌려 여러 장
func _statue_test(gr: Node, wr: Node) -> void:
	TranslationServer.set_locale("ko")
	var tile := -1
	for i in wr.spaces.size():
		if String(wr.spaces[i]["kind"]) == ("statue_red" if "statuered" in _want else "statue_blue"):
			tile = i
	var sn: Node3D = wr.statues[tile]["node"]
	var p: Dictionary = gr._pawns[0]
	var node: Node3D = p["node"]
	# 지나온 길 (출발 → 칸)
	var path := []
	var cur := int(wr.start_index)
	while cur != tile:
		path.append(cur)
		cur = int((wr.spaces[cur]["next"] as Array)[0])
	path.append(tile)
	p["trail"] = path
	p["tile"] = tile
	node.position = gr._spot_on(tile, p)
	# 석상 가까이
	var sp := sn.position
	var fwd := Vector3(sin(sn.rotation.y), 0, cos(sn.rotation.y))
	gr._cinematic(sp + fwd * 6.0 + Vector3(1.6, 3.4, 0), sp + Vector3(0, 3.2, 0), 1.0, 0.01)
	for f in 6:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	await _settle()
	await _shot("statue_close")
	# 두 석상을 함께 (석상 사이 가운데를 앞에서)
	var other := -1
	for i in wr.statues.keys():
		if int(i) != tile:
			other = int(i)
	var sp2: Vector3 = (wr.statues[other]["node"] as Node3D).position
	var midp := (sp + sp2) * 0.5
	gr._cinematic(midp + fwd * 12.0 + Vector3(0, 4.0, 0), midp + Vector3(0, 2.4, 0), 1.0, 0.01)
	for f in 6:
		await get_tree().process_frame
	await _settle()
	await _shot("statue_pair")
	var fwd2 := Vector3(sin((wr.statues[other]["node"] as Node3D).rotation.y), 0, cos((wr.statues[other]["node"] as Node3D).rotation.y))
	gr._cinematic(sp2 + fwd2 * 6.0 + Vector3(-1.6, 3.4, 0), sp2 + Vector3(0, 3.2, 0), 1.0, 0.01)
	for f in 6:
		await get_tree().process_frame
	await _settle()
	await _shot("statue_close_other")
	if "statueonly" in _want:
		return
	var done := [false]
	Engine.time_scale = 0.05 if DisplayServer.get_name() != "headless" else 1.0
	var run := func() -> void:
		await gr._statue(p, -6 if "statuered" in _want else 6)
		done[0] = true
	run.call()
	var k := 0
	while not done[0] and k < 1500:
		for f in 3:
			await get_tree().process_frame
		await _shot("statue_%02d" % k)
		k += 1
	Engine.time_scale = 1.0
	print("STATUE end tile=", p["tile"], " trail=", (p["trail"] as Array).size())


func _mon(m: int) -> float:
	return Performance.get_monitor(m)


## sec 초 동안 매 프레임 재서 한 줄로
func _measure(sec: float) -> String:
	var t0 := Time.get_ticks_msec()
	var n := 0
	var ps := 0.0
	var pm := 0.0
	var dc := 0.0
	var pr := 0.0
	var ob := 0.0
	var fs := 0.0
	var last := Time.get_ticks_usec()
	while Time.get_ticks_msec() - t0 < int(sec * 1000.0):
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		fs += (now - last) / 1000.0
		last = now
		n += 1
		var p := _mon(Performance.TIME_PROCESS) * 1000.0
		ps += p
		pm = maxf(pm, p)
		dc = maxf(dc, _mon(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		pr = maxf(pr, _mon(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		ob = maxf(ob, _mon(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	n = maxi(n, 1)
	return "proc=%.2f/%.1fms frame=%.0fms dc=%d obj=%d prim=%dk vram=%dMB tex=%dMB nodes=%d orph=%d" % [ps / n, pm, fs / n, int(dc), int(ob), int(pr / 1000.0), int(_mon(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0), int(_mon(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0), int(_mon(Performance.OBJECT_NODE_COUNT)), int(_mon(Performance.OBJECT_ORPHAN_NODE_COUNT))]


func _audit_mg() -> void:
	var Reg := load("res://scripts/minigames/registry.gd")
	var cols := [Color("ff7a6b"), Color("6bd4ff"), Color("ffd36b"), Color("9dff6b")]
	var ids: Array = Reg.LIST.keys() if Reg.LIST is Dictionary else Reg.LIST
	if OS.get_environment("AUDIT") != "":
		ids = OS.get_environment("AUDIT").split(",")
	var sec := float(OS.get_environment("AUDITSEC")) if OS.get_environment("AUDITSEC") != "" else 6.0
	for id in ids:
		var ps: Array = []
		for i in 4:
			ps.append({"slot": i, "name": "CPU %d" % i, "cpu": true, "color": cols[i], "look": {}})
			GameState.players[i] = {"kind": "cpu", "level": 1, "color": i}
		var layer := CanvasLayer.new()
		get_tree().root.add_child(layer)
		await get_tree().process_frame
		var n0 := int(_mon(Performance.OBJECT_NODE_COUNT))
		var o0 := int(_mon(Performance.OBJECT_ORPHAN_NODE_COUNT))
		var m0 := _mon(Performance.MEMORY_STATIC)
		var rr := RandomNumberGenerator.new()
		var a := Time.get_ticks_msec()
		var mg: Control = Reg.create(String(id), rr)
		mg.setup(ps, true, Callable())
		layer.add_child(mg)
		var b := Time.get_ticks_msec()
		await get_tree().process_frame
		await get_tree().process_frame
		var c := Time.get_ticks_msec()
		mg.run()
		await get_tree().create_timer(5.0).timeout
		var line: String = await _measure(sec)
		print("AUDIT %-16s build=%d first=%d %s" % [id, b - a, c - b, line])
		mg.playing = false
		layer.queue_free()
		await get_tree().create_timer(0.6).timeout
		await get_tree().process_frame
		print("AUDIT %-16s left nodes=%+d orph=%+d mem=%+.1fMB" % [id, int(_mon(Performance.OBJECT_NODE_COUNT)) - n0, int(_mon(Performance.OBJECT_ORPHAN_NODE_COUNT)) - o0, (_mon(Performance.MEMORY_STATIC) - m0) / 1048576.0])


func _audit_board() -> void:
	for bd in [["palm_shore", "res://scenes/beach_race.tscn", GameState.Mode.FREE_FOR_ALL], ["sunken_island", "res://scenes/board.tscn", GameState.Mode.TEAM_2V2]]:
		if OS.get_environment("AUDIT") != "" and OS.get_environment("AUDIT") != bd[0]:
			continue
		GameState.debug_autoplay = true
		GameState.selected_board = bd[0]
		GameState.selected_mode = bd[2]
		for i in 4:
			GameState.players[i] = {"kind": "cpu", "level": 1, "color": i, "team": "A" if i % 2 == 0 else "B"}
		var a := Time.get_ticks_msec()
		get_tree().change_scene_to_file(bd[1])
		var g: Node = null
		while g == null or not ("hold_loop" in g):
			await get_tree().process_frame
			g = get_tree().current_scene
		g.hold_loop = true
		await get_tree().process_frame
		await get_tree().process_frame
		print("AUDIT %s load=%dms" % [bd[0], Time.get_ticks_msec() - a])
		while not bool(g.get("_intro_done")):
			await get_tree().process_frame
		await get_tree().create_timer(1.0).timeout
		print("AUDIT %s start  %s" % [bd[0], await _measure(4.0)])
		var ts: Array = range(g.world.spaces.size())
		var q: Dictionary = g._pawns[0]
		for t in ts:
			if int(t) % 11 != 5 or not g.world.in_play(int(t)):
				continue
			q["tile"] = int(t)
			(q["node"] as Node3D).position = g.world.spaces[int(t)]["pos"]
			g._follow = q["node"]
			g._focus = g.world.spaces[int(t)]["pos"]
			g._zoom = 1.0
			if "_yaw_key" in g:
				g._yaw_key = ""
			await get_tree().create_timer(1.2).timeout
			print("AUDIT %s tile%d %s" % [bd[0], int(t), await _measure(1.5)])


func _mesh_cost() -> void:
	for bd in [["palm_shore", "res://scenes/beach_race.tscn", GameState.Mode.FREE_FOR_ALL], ["sunken_island", "res://scenes/board.tscn", GameState.Mode.TEAM_2V2]]:
		GameState.debug_autoplay = true
		GameState.selected_board = bd[0]
		GameState.selected_mode = bd[2]
		for i in 4:
			GameState.players[i] = {"kind": "cpu", "level": 1, "color": i, "team": "A" if i % 2 == 0 else "B"}
		get_tree().change_scene_to_file(bd[1])
		var g: Node = null
		while g == null or not ("hold_loop" in g):
			await get_tree().process_frame
			g = get_tree().current_scene
		g.hold_loop = true
		for k in 5:
			await get_tree().process_frame
		var by := {}
		var total := 0
		for n in g.world.find_children("*", "GeometryInstance3D", true, false):
			var tris := 0
			var mesh: Mesh = null
			var cnt := 1
			if n is MeshInstance3D:
				mesh = (n as MeshInstance3D).mesh
			elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh:
				mesh = (n as MultiMeshInstance3D).multimesh.mesh
				cnt = (n as MultiMeshInstance3D).multimesh.instance_count
			if mesh == null:
				continue
			for s in mesh.get_surface_count():
				var arr := mesh.surface_get_arrays(s)
				var idx = arr[Mesh.ARRAY_INDEX]
				tris += (idx.size() if idx != null and idx.size() > 0 else arr[Mesh.ARRAY_VERTEX].size()) / 3
			tris *= cnt
			total += tris
			var path := String(g.world.get_path_to(n))
			var top := path.split("/")[0]
			var mat: Material = (n as GeometryInstance3D).material_override
			if mat == null and mesh.get_surface_count() > 0:
				mat = mesh.surface_get_material(0)
			var mn := ""
			if mat is ShaderMaterial and (mat as ShaderMaterial).shader:
				mn = (mat as ShaderMaterial).shader.resource_path.get_file()
			elif mat is StandardMaterial3D:
				mn = "std " + (mat as StandardMaterial3D).albedo_color.to_html(false)
			var ab := mesh.get_aabb().size
			var sh := (n as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var key := "%s|%s|%d tri|%s|%.1f,%.1f,%.1f" % [mesh.get_class(), mn, tris / cnt, "shadow" if sh else "-", ab.x, ab.y, ab.z]
			if not by.has(key):
				by[key] = [0, 0, top]
			by[key][0] += tris
			by[key][1] += 1
		var ks := by.keys()
		ks.sort_custom(func(x, y): return by[x][0] > by[y][0])
		print("MESHCOST ", bd[0], " total=", total, " kinds=", ks.size())
		for k in mini(38, ks.size()):
			print("MESHCOST %8d x%-4d %s  [%s]" % [by[ks[k]][0], by[ks[k]][1], ks[k], by[ks[k]][2]])


func _tex_mb() -> float:
	return _mon(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0


func _tex_cost() -> void:
	await get_tree().process_frame
	print("TEXCOST menu/dev start tex=%.0f vram=%.0f" % [_tex_mb(), _mon(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	for bd in [["palm_shore", "res://scenes/beach_race.tscn", GameState.Mode.FREE_FOR_ALL], ["sunken_island", "res://scenes/board.tscn", GameState.Mode.TEAM_2V2]]:
		GameState.debug_autoplay = true
		GameState.selected_board = bd[0]
		GameState.selected_mode = bd[2]
		for i in 4:
			GameState.players[i] = {"kind": "cpu", "level": 1, "color": i, "team": "A" if i % 2 == 0 else "B"}
		get_tree().change_scene_to_file(bd[1])
		var g: Node = null
		while g == null or not ("hold_loop" in g):
			await get_tree().process_frame
			g = get_tree().current_scene
		g.hold_loop = true
		for k in 4:
			await get_tree().process_frame
		print("TEXCOST ", bd[0], " tex=%.0f vram=%.0f" % [_tex_mb(), _mon(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
		var seen := {}
		var add := func(t: Variant, who: String) -> void:
			if t is ViewportTexture or not (t is Texture2D):
				return
			if not seen.has(t):
				seen[t] = who
		for n in get_tree().root.find_children("*", "", true, false):
			if n is SubViewport:
				var v := n as SubViewport
				print("TEXCOST viewport %s size=%s msaa=%d upd=%d shadow=%d own=%s  (%s)" % [v.name, v.size, v.msaa_3d, v.render_target_update_mode, v.positional_shadow_atlas_size, v.own_world_3d, String(v.get_path()).right(70)])
			if n is Light3D and (n as Light3D).shadow_enabled:
				print("TEXCOST shadowlight ", n.get_class(), " ", (n as Light3D).visible)
			var mats: Array = []
			if n is GeometryInstance3D:
				mats.append((n as GeometryInstance3D).material_override)
				mats.append((n as GeometryInstance3D).material_overlay)
			if n is MeshInstance3D and (n as MeshInstance3D).mesh:
				for s in (n as MeshInstance3D).mesh.get_surface_count():
					mats.append((n as MeshInstance3D).get_active_material(s))
			if n is CanvasItem:
				mats.append((n as CanvasItem).material)
			for m in mats:
				if m == null:
					continue
				for pr in m.get_property_list():
					if int(pr["type"]) == TYPE_OBJECT:
						add.call(m.get(pr["name"]), "mat")
			for pr in n.get_property_list():
				if int(pr["type"]) == TYPE_OBJECT and int(pr["usage"]) & (PROPERTY_USAGE_STORAGE | PROPERTY_USAGE_SCRIPT_VARIABLE):
					add.call(n.get(pr["name"]), n.get_class())
		var cached := []
		var csum := 0.0
		for f in _all_tex("res://textures"):
			if ResourceLoader.has_cached(f):
				var ct: Texture2D = load(f)
				var im := ct.get_image() if ct else null
				var mb0 := im.get_data_size() / 1048576.0 if im else 0.0
				csum += mb0
				cached.append([mb0, f + " fmt=%d used=%s" % [im.get_format() if im else -1, seen.has(ct)]])
		cached.sort_custom(func(x, y): return x[0] > y[0])
		print("TEXCOST cached files n=", cached.size(), " total=%.0fMB" % csum)
		for r in cached.slice(0, 60):
			print("TEXCOST cached %6.1fMB %s" % r)
		var rows := []
		var tot := 0.0
		for t: Texture2D in seen:
			var img: Image = t.get_image()
			var mb := 0.0
			var fm := -1
			if img:
				mb = img.get_data_size() / 1048576.0
				fm = img.get_format()
			tot += mb
			rows.append([mb, "%s %s fmt=%d %s" % [t.get_size(), t.resource_path if t.resource_path != "" else t.get_class(), fm, seen[t]]])
		rows.sort_custom(func(x, y): return x[0] > y[0])
		print("TEXCOST textures n=", rows.size(), " total=%.0fMB" % tot)
		for r in rows.slice(0, 30):
			print("TEXCOST %6.1fMB %s" % r)
		for c in g.get_children():
			if c is Node3D or c is CanvasLayer or c is Control:
				var before := _tex_mb()
				var nm := "%s %s" % [c.get_class(), c.name]
				c.queue_free()
				g.set_process(false)
				await get_tree().process_frame
				await get_tree().process_frame
				if before - _tex_mb() > 2.0:
					print("TEXCOST free ", nm, " -%.0fMB" % (before - _tex_mb()))
		print("TEXCOST left tex=%.0f" % _tex_mb())


func _all_tex(dir: String) -> Array:
	var out := []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".import"):
			out.append(dir + "/" + f.trim_suffix(".import"))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_all_tex(dir + "/" + d))
	return out


func _ft(n: int = 2) -> float:
	for k in 2:
		await get_tree().process_frame
	var t0 := Time.get_ticks_usec()
	for k in n:
		await get_tree().process_frame
	return (Time.get_ticks_usec() - t0) / 1000.0 / n


func _gpu_cost(id: String) -> void:
	var vp: Viewport = get_viewport()
	var env: Environment
	var root: Node
	if id == "palm_shore" or id == "sunken_island":
		GameState.debug_autoplay = true
		GameState.selected_board = id
		GameState.selected_mode = GameState.Mode.FREE_FOR_ALL if id == "palm_shore" else GameState.Mode.TEAM_2V2
		for i in 4:
			GameState.players[i] = {"kind": "cpu", "level": 1, "color": i, "team": "A" if i % 2 == 0 else "B"}
		get_tree().change_scene_to_file("res://scenes/beach_race.tscn" if id == "palm_shore" else "res://scenes/board.tscn")
		var g: Node = null
		while g == null or not ("hold_loop" in g):
			await get_tree().process_frame
			g = get_tree().current_scene
		g.hold_loop = true
		while not bool(g.get("_intro_done")):
			await get_tree().process_frame
		var t := 38
		var q: Dictionary = g._pawns[0]
		q["tile"] = t
		(q["node"] as Node3D).position = g.world.spaces[t]["pos"]
		g._follow = q["node"]
		g._focus = g.world.spaces[t]["pos"]
		g._zoom = 1.0
		await get_tree().create_timer(3.0).timeout
		root = g
	else:
		var Reg := load("res://scripts/minigames/registry.gd")
		var ps: Array = []
		for i in 4:
			ps.append({"slot": i, "name": "CPU %d" % i, "cpu": true, "color": Color.WHITE, "look": {}})
			GameState.players[i] = {"kind": "cpu", "level": 1, "color": i}
		var layer := CanvasLayer.new()
		get_tree().root.add_child(layer)
		var mg: Control = Reg.create(id, RandomNumberGenerator.new())
		mg.setup(ps, true, Callable())
		layer.add_child(mg)
		mg.run()
		await get_tree().create_timer(6.0).timeout
		vp = mg.world3.get_viewport()
		root = mg
	for w: Node in root.find_children("*", "WorldEnvironment", true, false):
		if w.get_viewport() == vp:
			env = (w as WorldEnvironment).environment
	vp.msaa_3d = Viewport.MSAA_DISABLED
	print("GPUCOST %s env ssao=%s ssil=%s ssr=%s vfog=%s glow=%s msaa=%d size=%s" % [id, env.ssao_enabled, env.ssil_enabled, env.ssr_enabled, env.volumetric_fog_enabled, env.glow_enabled, vp.msaa_3d, vp.get_visible_rect().size])
	Engine.time_scale = 0.02
	var base: float = await _ft(3)
	print("GPUCOST base %.0fms" % base)
	for f in ["ssao_enabled", "ssil_enabled", "ssr_enabled", "volumetric_fog_enabled", "glow_enabled"]:
		if bool(env.get(f)):
			env.set(f, false)
			print("GPUCOST -%s: %.0fms" % [f, await _ft()])
			env.set(f, true)
	var suns := []
	for l: Node in root.find_children("*", "Light3D", true, false):
		if (l as Light3D).shadow_enabled:
			(l as Light3D).shadow_enabled = false
			suns.append(l)
	print("GPUCOST -shadow: %.0fms" % (await _ft()))
	for l in suns:
		l.shadow_enabled = true
	var oms := []
	for l: Node in root.find_children("*", "OmniLight3D", true, false):
		if (l as OmniLight3D).visible:
			(l as OmniLight3D).visible = false
			oms.append(l)
	print("GPUCOST -omni(%d): %.0fms" % [oms.size(), await _ft()])
	for l in oms:
		l.visible = true
	# 셰이더별: 그 재질로 그리는 것만 숨겨 봄
	var by := {}
	for gi: Node in root.find_children("*", "GeometryInstance3D", true, false):
		var g2 := gi as GeometryInstance3D
		if not g2.is_visible_in_tree():
			continue
		var m: Material = g2.material_override
		if m == null and g2 is MeshInstance3D and (g2 as MeshInstance3D).mesh and (g2 as MeshInstance3D).mesh.get_surface_count() > 0:
			m = (g2 as MeshInstance3D).get_active_material(0)
		var k := "none"
		if m is ShaderMaterial and (m as ShaderMaterial).shader:
			k = (m as ShaderMaterial).shader.resource_path.get_file()
		elif m:
			k = "std" + ("-alpha" if (m as BaseMaterial3D).transparency != 0 else "")
		if not by.has(k):
			by[k] = []
		by[k].append(g2)
	for k in by:
		for x in by[k]:
			x.visible = false
		print("GPUCOST hide %s(%d): %.0fms" % [k, by[k].size(), await _ft()])
		for x in by[k]:
			x.visible = true
	print("GPUCOST base again %.0fms" % (await _ft(3)))


func _tour(bd: String) -> void:
	Settings.language = "ko"
	Settings.apply_language()
	GameState.debug_autoplay = false
	GameState.selected_board = bd
	GameState.selected_mode = GameState.Mode.FREE_FOR_ALL if bd == "palm_shore" else GameState.Mode.TEAM_2V2
	GameState.players[0] = {"kind": "human", "color": 0, "nick": "해적선장", "hat": "top_hat"}
	for i in range(1, 4):
		GameState.players[i] = {"kind": "cpu", "level": 1, "color": [0, 2, 5, 8][i], "hat": ["", "crown", "beanie", "party_hat"][i]}
	if bd != "palm_shore":
		for i in 4:
			GameState.players[i]["team"] = "A" if i % 2 == 0 else "B"
	get_tree().change_scene_to_file("res://scenes/beach_race.tscn" if bd == "palm_shore" else "res://scenes/board.tscn")
	var g: Node = null
	while g == null or not ("hold_loop" in g):
		await get_tree().process_frame
		g = get_tree().current_scene
	g.hold_loop = true
	while not bool(g.get("_intro_done")):
		await get_tree().process_frame
	await get_tree().create_timer(0.8).timeout
	await _settle()
	await _shot("t00_board")
	# 지금 장면을 사진으로 깔고 3D 는 끔 → 창만 빠르게
	var still := TextureRect.new()
	still.texture = ImageTexture.create_from_image(get_viewport().get_texture().get_image())
	var bl := CanvasLayer.new()
	bl.layer = -10
	still.size = get_viewport().get_visible_rect().size
	still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bl.add_child(still)
	add_child(bl)
	get_viewport().disable_3d = true
	var me: Dictionary = g._my_pawn()
	me["coins"] = 23
	g._refresh_chip(me)
	var w := func(t: float) -> void:
		await get_tree().create_timer(t).timeout
	var clear := func() -> void:
		for c in g._popup_root.get_children():
			c.queue_free()
		await get_tree().create_timer(0.1).timeout
	var rows: Array = g._pawns.duplicate()
	# 묻는 창 · 고르는 창
	g._ask(me, tr("ROLL OR SHOP"), tr("Roll the dice and move, or spend this turn at the shop.\nIf you shop, you don't move this turn."), [tr("ROLL THE DICE"), tr("SHOP")], 0, null)
	await w.call(0.8)
	await _shot("t01_ask")
	await clear.call()
	g._pick_player(me, g._others(me) if bd != "palm_shore" else g._rivals(me), tr("Who do you challenge?") if bd == "palm_shore" else tr("Pick a player to harpoon!"), "progress" if bd == "palm_shore" else "hearts")
	await w.call(0.8)
	await _shot("t02_pick_player")
	await clear.call()
	g._pick_number(me, tr("Pick your roll!"))
	await w.call(0.8)
	await _shot("t03_pick_number")
	await clear.call()
	g._ask_bet(me, 23)
	await w.call(0.8)
	await _shot("t04_bet")
	await clear.call()
	g._rule_card(tr("MINIGAME TIME"), tr("Coins by rank.\n1st %d · 2nd %d · 3rd %d · 4th %d") % [10, 6, 3, 1], 9.0)
	await w.call(0.8)
	await _shot("t05_rule")
	await clear.call()
	if bd == "palm_shore":
		g._dice_draft([rows[1], rows[0], rows[2], rows[3]])
		await w.call(1.0)
		await _shot("t06_draft_cpu")
		await w.call(2.4)
		await _shot("t06_draft_me")
		await clear.call()
	g.force_shop_stock = ["net", "oxygen", "bear_trap", "kraken_horn"] if bd != "palm_shore" else []
	g._open_shop(me)
	await w.call(1.2)
	await _shot("t07_shop")
	g._close_shop()
	await w.call(0.4)
	await clear.call()
	me["items"] = (["net", "oxygen", "golden_dice"] if bd != "palm_shore" else ["net", "golden_dice"])
	g._refresh_chip(me)
	g._open_bag(me)
	await w.call(0.8)
	await _shot("t08_bag")
	await clear.call()
	if g.has_method("_open_help"):
		g._open_help(me)
		await w.call(0.8)
		await _shot("t09_help")
		await clear.call()
	if bd != "palm_shore":
		g._cargo(me)
		await w.call(1.2)
		await _shot("t10_cargo")
		await clear.call()
	var R = load("res://scripts/board/rules.gd")
	g._card_popup(R.card("coins10"))
	await w.call(3.6)
	await _shot("t11_card")
	await w.call(3.0)
	await clear.call()
	# 결과
	var rb := ResultBoard.new()
	var data := []
	for k in 4:
		data.append(g._result_data(k + 1, rows[[1, 0, 3, 2][k]], [[HudStyle.COIN, "+%d" % [10, 6, 3, 1][k]]]))
	rb.setup(tr("RESULTS"), "", data, 620.0)
	g._popup_root.add_child(rb)
	await w.call(1.4)
	await _shot("t12_mg_result")
	await clear.call()
	g._banner(tr("ROUND %d") % 3, "", 2.0)
	await w.call(0.8)
	await _shot("t13_banner")
	await clear.call()
	g._winner = me
	g._show_results()
	await w.call(5.2)
	await _shot("t14_final")
	await clear.call()
	g._ended = false
	g._pause.open() if g._pause.has_method("open") else g._open_pause()
	await get_tree().create_timer(0.7, true).timeout
	await _shot("t15_pause")
	g._pause._show_settings()
	await get_tree().create_timer(0.6, true).timeout
	await _shot("t16_settings")
	print("TOUR DONE")


func _crate_art() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(720, 720)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var we := WorldEnvironment.new()
	var en := Environment.new()
	en.background_mode = Environment.BG_COLOR
	en.background_color = Color(0, 0, 0, 0)
	en.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	en.ambient_light_color = Color(0.72, 0.8, 0.86)
	en.ambient_light_energy = 0.55
	en.tonemap_mode = Environment.TONE_MAPPER_ACES
	en.ssao_enabled = true
	en.ssao_radius = 0.25
	en.ssao_intensity = 2.5
	we.environment = en
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -32, 0)
	sun.light_color = Color(1.0, 0.92, 0.78)
	sun.light_energy = 2.1
	sun.shadow_enabled = true
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 20.0
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 2.7, 7.0), Vector3(0, 0.02, 0), Vector3.UP)
	var kit = load("res://scripts/world3d/board_world.gd").new()
	var body := Node3D.new()
	vp.add_child(body)
	var top := Node3D.new()
	vp.add_child(top)
	var rr := RandomNumberGenerator.new()
	rr.seed = 12
	# 나뭇결: 길게 늘인 잡음 (굵은 결 + 가는 결 + 옹이 비슷한 얼룩)
	var gi := Image.create(512, 512, true, Image.FORMAT_RGB8)
	var n1 := FastNoiseLite.new()
	n1.seed = 4
	n1.frequency = 0.02
	n1.fractal_octaves = 4
	for y in 512:
		for x in 512:
			var wob := n1.get_noise_2d(x * 0.25, y * 0.5) * 26.0
			var a1 := n1.get_noise_2d(x * 0.18 + 900.0, (y + wob) * 3.2)
			var a2 := n1.get_noise_2d(x * 0.7 + 300.0, (y + wob) * 11.0)
			var v := clampf(0.74 + a1 * 0.5 + a2 * 0.3, 0.25, 1.0)
			gi.set_pixel(x, y, Color(v, v * lerpf(0.94, 1.0, v), v * lerpf(0.86, 1.0, v)))
	gi.generate_mipmaps()
	var gt := ImageTexture.create_from_image(gi)
	var mk := func(c: Color, sc: Vector3, off: float) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.albedo_texture = gt
		m.roughness = 0.82
		m.metallic_specular = 0.3
		m.uv1_triplanar = true
		m.uv1_scale = sc
		m.uv1_offset = Vector3(off, off * 1.7, off * 2.3)
		return m
	var wx: Material = mk.call(Color(0.42, 0.265, 0.15), Vector3(0.55, 0.9, 0.9), 0.1)
	var wx2: Material = mk.call(Color(0.35, 0.215, 0.12), Vector3(0.55, 0.9, 0.9), 0.47)
	var wb: Material = mk.call(Color(0.52, 0.35, 0.2), Vector3(0.55, 1.1, 1.1), 0.31)
	# 세로 각목은 결이 위아래로: 옆으로 누인 그림을 돌려 씀
	var gr2 := gi.duplicate() as Image
	gr2.clear_mipmaps()
	gr2.rotate_90(CLOCKWISE)
	gr2.generate_mipmaps()
	var wy := (wb as StandardMaterial3D).duplicate() as StandardMaterial3D
	wy.albedo_texture = ImageTexture.create_from_image(gr2)
	wy.uv1_scale = Vector3(1.1, 0.55, 1.1)
	var iron: Material = kit._mat(Color(0.2, 0.2, 0.22), 0.45, 0.75)
	var dark: Material = kit._mat(Color(0.03, 0.02, 0.015), 1.0)
	const S := 1.0            # 반 너비
	const HH := 0.78          # 반 높이
	var add := func(par: Node3D, sz: Vector3, m: Material, at: Vector3, b: Basis = Basis(), r := 0.02) -> void:
		kit._mi(kit._rbox(sz, r), m, at, b, par)
	# 속 (어두움) + 앞 · 옆 · 뒤 널판
	add.call(body, Vector3(1.86, 0.08, 1.86), dark, Vector3(0, -HH + 0.1, 0))
	for sd: Array in [[Basis(), Vector3(0, 0, 0.94)], [Basis(Vector3.UP, PI), Vector3(0, 0, -0.94)], [Basis(Vector3.UP, PI * 0.5), Vector3(0.94, 0, 0)], [Basis(Vector3.UP, -PI * 0.5), Vector3(-0.94, 0, 0)]]:
		var b: Basis = sd[0]
		for k in 4:
			var y := lerpf(-HH + 0.2, HH - 0.2, k / 3.0)
			add.call(body, Vector3(1.88 + rr.randf_range(-0.02, 0.02), 0.365, 0.07), wx if k % 2 else wx2, (sd[1] as Vector3) + Vector3(0, y, 0), b * Basis(Vector3(0, 0, 1), rr.randf_range(-0.006, 0.006)))
	# 앞 테두리 각목 · 버팀목
	for sx: float in [-1.0, 1.0]:
		add.call(body, Vector3(0.24, HH * 2.0, 0.1), wy, Vector3(sx * 0.87, 0, 1.0), Basis(), 0.03)
		add.call(body, Vector3(0.1, HH * 2.0, 0.24), wy, Vector3(sx * 1.0, 0, 0.87), Basis(), 0.03)
		add.call(body, Vector3(0.24, HH * 2.0, 0.1), wy, Vector3(sx * 0.87, 0, -1.0), Basis(), 0.03)
	for sy: float in [-1.0, 1.0]:
		add.call(body, Vector3(1.5, 0.2, 0.1), wb, Vector3(0, sy * (HH - 0.1), 1.0), Basis(), 0.03)
	var ang := atan2(HH * 2.0 - 0.46, 1.44)
	add.call(body, Vector3(1.86, 0.2, 0.09), wb, Vector3(0, 0, 1.005), Basis(Vector3(0, 0, 1), ang), 0.03)
	# 쇠 모서리 + 대갈못
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var c := Vector3(sx * 0.9, sy * (HH - 0.11), 1.06)
			add.call(body, Vector3(0.24, 0.24, 0.035), iron, c, Basis(), 0.012)
			add.call(body, Vector3(0.36, 0.1, 0.035), iron, c + Vector3(-sx * 0.12, sy * 0.06, 0), Basis(), 0.012)
			add.call(body, Vector3(0.1, 0.36, 0.035), iron, c + Vector3(sx * 0.06, -sy * 0.12, 0), Basis(), 0.012)
			for q: Vector2 in [Vector2(0.05, 0.05), Vector2(-0.22, 0.06), Vector2(0.06, -0.22)]:
				var sp := SphereMesh.new()
				sp.radius = 0.028
				sp.height = 0.05
				kit._mi(sp, iron, c + Vector3(sx * q.x, sy * q.y, 0.02), Basis(), body)
	# 뚜껑: 널판 5 장 + 가로대 2 개
	for k in 5:
		add.call(top, Vector3(2.12, 0.09, 0.415), wx if k % 2 else wx2, Vector3(rr.randf_range(-0.015, 0.015), HH + 0.045, lerpf(-0.86, 0.86, k / 4.0)), Basis(Vector3.UP, rr.randf_range(-0.006, 0.006)))
	for sx: float in [-1.0, 1.0]:
		add.call(top, Vector3(0.22, 0.07, 2.12), wy, Vector3(sx * 0.72, HH + 0.12, 0), Basis(), 0.025)
	var imgs := []
	for st in [[true, false], [false, true]]:
		body.visible = st[0]
		top.visible = st[1]
		for f in 6:
			await RenderingServer.frame_post_draw
		imgs.append(vp.get_texture().get_image())
	var used: Rect2i = (imgs[0] as Image).get_used_rect().merge((imgs[1] as Image).get_used_rect())
	used = used.grow(4)
	for k in 2:
		var im: Image = (imgs[k] as Image).get_region(used)
		im.convert(Image.FORMAT_RGBA8)
		im.resize(420, int(420.0 * used.size.y / used.size.x), Image.INTERPOLATE_LANCZOS)
		im.save_png(ProjectSettings.globalize_path("res://textures/ui/crate_%s.png" % ["body", "lid"][k]))
		print("CRATE ", ["body", "lid"][k], " ", im.get_size())
	# 앞면 가운데가 그림에서 어디쯤인지 (번호 자리)
	var ct := cam.unproject_position(Vector3(0, 0, 1.05))
	var tl := cam.unproject_position(Vector3(-1, HH, 1.05))
	print("CRATE center ", (ct - Vector2(used.position)) / Vector2(used.size), " front top ", (tl - Vector2(used.position)) / Vector2(used.size))
	kit.free()
