extends Node
## 개발용: 미니게임 미리보기 영상 녹화.  (godot --write-movie out.avi --fixed-fps 30 -- --record-preview=<id>)
## 소개 화면은 이 영상을 틀기만 함 → 들어갈 때 3D 미니게임을 새로 만들지 않아 렉이 없고,
## 플레이어가 무슨 말을 골랐든 미리보기는 늘 기본 말(기본 색 · 꾸미기 없음).
const Minigames := preload("res://scripts/minigames/registry.gd")
const GS := preload("res://scripts/autoload/game_state.gd")


func _ready() -> void:
	var id := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--record-preview="):
			id = a.get_slice("=", 1)
	await get_tree().process_frame
	# 스플래시 등 지금 화면은 치움
	var cur := get_tree().current_scene
	if cur:
		cur.queue_free()
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().root.add_child.call_deferred(root)
	await get_tree().process_frame
	var players := []
	for s in 4:
		players.append({"slot": s, "name": "%dP" % (s + 1), "cpu": true,
			"color": GS.PALETTE[GS.DEFAULT_COLOR_ORDER[s]], "look": {}})
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var mg: Control = Minigames.create(id, rng)
	mg.setup(players, true)
	mg.demo = true
	root.add_child(mg)
	var done := [false]
	mg.demo_done.connect(func() -> void: done[0] = true)
	mg.run_demo()
	if OS.get_environment("PREVIEW_SECS") != "":   # 점검용: 미리보기 12초 제한 없이 끝까지
		mg.time_left = float(OS.get_environment("PREVIEW_SECS"))
	# 트레일러용: REC_FROM 초까지는 빨리 감고 REC_LEN 초만 제 속도로 · 점수판 · 시간 숨김 · 음악 끔 (효과음만)
	if OS.get_environment("REC_FROM") != "":
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), true)
		var from := float(OS.get_environment("REC_FROM"))
		var tt := 0.0
		Engine.time_scale = 8.0
		while tt < from and not done[0]:
			await get_tree().process_frame
			tt += get_process_delta_time()
			_hide_hud(mg)
		Engine.time_scale = 1.0
		print("MARK start %d" % Engine.get_frames_drawn())
		var tl := 0.0
		while tl < float(OS.get_environment("REC_LEN")) and not done[0]:
			_hide_hud(mg)
			await get_tree().process_frame
			tl += get_process_delta_time()
		print("MARK end %d" % Engine.get_frames_drawn())
		get_tree().quit(0)
		return
	# 미리보기는 길어도 12초 (라운드제 미니게임은 데모가 끝까지 가서 녹화가 너무 길어짐)
	var t := 0.0
	var lim := float(OS.get_environment("PREVIEW_SECS")) if OS.get_environment("PREVIEW_SECS") != "" else 12.0
	while t < lim:
		if OS.get_environment("REC_CLEAN") != "":      # 글씨 없는 영상 (어느 언어에서나 쓰게)
			_hide_hud(mg)
			if mg.get("vp") is SubViewport:      # 영상은 720p 로 줄여 저장하므로 3D 도 그만큼만 (녹화 시간 절반)
				(mg.get("vp") as SubViewport).scaling_3d_scale = 0.667
			for k in ["_overlay", "_chips"]:
				if mg.get(k) is CanvasItem:
					(mg.get(k) as CanvasItem).visible = false
		await get_tree().process_frame
		t += get_process_delta_time()
		if done[0]:
			break
	get_tree().quit(0)


func _hide_hud(mg: Node) -> void:
	for k in ["_hud", "_timer_label", "_spec_label"]:
		var c = mg.get(k)
		if c is CanvasItem:
			(c as CanvasItem).visible = false
			if k == "_timer_label" and (c as Node).get_parent() is CanvasItem and (c as Node).get_parent() != mg:
				((c as Node).get_parent() as CanvasItem).modulate.a = 0.0      # 시간 판째로 (visible 은 게임이 매 프레임 다시 켬)
	for l in mg.find_children("*", "Label", true, false) + mg.find_children("*", "Label3D", true, false):
		l.modulate.a = 0.0
