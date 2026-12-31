class_name EmoteLayer
extends Control
## 보드에서 감정 표현 하기 · 보여 주기. board_session.gd 가 만들고, 이 노드가 온라인 소식("emo")까지 알아서 주고받음.
##   화면에만 보이는 것이라 게임 진행(난수 · 차례)에는 전혀 손대지 않음
##   컴퓨터(CPU)도 가끔 맞장구를 침 (방장이 정해서 모두에게 알림)

const GAP_MS := 900           ## 연달아 누르기 막기

var board: Node               ## board_session.gd
var wheel: EmoteWheel
var _on := {}                 ## 자리 → {id, t, rig}
var _last := 0
var _key := false


func setup(b: Node) -> void:
	board = b
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	wheel = EmoteWheel.new()
	add_child(wheel)
	wheel.picked.connect(_mine)
	Net.message.connect(_on_net)


## 지금 할 수 있는지 (미니게임 · 따라잡기 · 시작 장면에서는 안 됨)
func ready_now() -> bool:
	return bool(board._intro_done) and not bool(board._replay) and board.world.visible and not Net.typing and not Net.menu_open and not get_tree().paused


func _unhandled_key_input(e: InputEvent) -> void:
	var ke := e as InputEventKey
	if ke == null or ke.keycode != KEY_T or ke.echo:
		return
	if ke.pressed:
		if wheel.visible:
			wheel.close()
		elif ready_now():
			wheel.open(Settings.emotes)
			_key = true
		get_viewport().set_input_as_handled()
	elif _key:
		_key = false
		wheel.released()


func toggle() -> void:
	if wheel.visible:
		wheel.close()
	elif ready_now():
		wheel.open(Settings.emotes, false)


func _mine(id: String) -> void:
	var now := Time.get_ticks_msec()
	if now - _last < GAP_MS or not ready_now():
		return
	_last = now
	show_emote(GameState.my_slot, id)
	if Net.is_online():
		Net.broadcast({"k": "emo", "s": GameState.my_slot, "e": id})
	Feats.add("emotes")
	_cpu_answer(GameState.my_slot)


func _on_net(_from: int, d: Dictionary) -> void:
	if String(d.get("k", "")) != "emo" or bool(board._replay):
		return
	var s := int(d.get("s", -1))
	show_emote(s, String(d.get("e", "")))
	if not bool(d.get("cpu", false)):
		_cpu_answer(s)


## 사람이 표현을 하면 컴퓨터 한 명이 가끔 따라 함 (방장 · 혼자 하는 PC 만 정함)
func _cpu_answer(slot: int) -> void:
	if Net.is_guest() or randf() > 0.6:
		return
	var cpus: Array = board._pawns.filter(func(q: Dictionary) -> bool: return bool(q["cpu"]) and int(q["slot"]) != slot and not _on.has(int(q["slot"])))
	if cpus.is_empty():
		return
	var who := int(cpus[randi() % cpus.size()]["slot"])
	await get_tree().create_timer(randf_range(0.7, 1.6), false).timeout
	if is_inside_tree() and ready_now():
		cpu_emote(who, GameState.EMOTES[randi() % 8])


func cpu_emote(slot: int, id: String) -> void:
	if Net.is_guest() or not ready_now():
		return
	show_emote(slot, id)
	if Net.is_online():
		Net.broadcast({"k": "emo", "s": slot, "e": id, "cpu": true})


func show_emote(slot: int, id: String) -> void:
	if not EmoteKit.TEX.has(id) or not board.world.visible or not board._intro_done:
		return
	var p := _pawn(slot)
	if p.is_empty():
		return
	_stop(slot)
	_on[slot] = {"id": id, "t": 0.0, "rig": p["node"].rig()}
	Audio.play("emo_" + id)
	if OS.is_debug_build():
		print("EMOTE slot %d %s" % [slot, id])


func _pawn(slot: int) -> Dictionary:
	for q in board._pawns:
		if int(q["slot"]) == slot:
			return q
	return {}


func _stop(slot: int) -> void:
	if _on.has(slot):
		var r = _on[slot]["rig"]
		if is_instance_valid(r):
			(r as Node3D).transform = Transform3D.IDENTITY
		_on.erase(slot)


func _process(delta: float) -> void:
	if wheel.visible and not ready_now():
		wheel.close()
	if _on.is_empty():
		return
	for s in _on.keys():
		var e: Dictionary = _on[s]
		e["t"] = float(e["t"]) + delta / maxf(Engine.time_scale, 0.01)      # CPU 차례 빨리 감기 중에도 제 속도로
		if float(e["t"]) >= float(EmoteKit.DUR[e["id"]]) or not is_instance_valid(e["rig"]) or not board.world.visible:
			_stop(s)
			continue
		EmoteKit.pose_3d(e["rig"], String(e["id"]), float(e["t"]))
	queue_redraw()


func _draw() -> void:
	var cam: Camera3D = board._camera
	for s in _on:
		var e: Dictionary = _on[s]
		var id := String(e["id"])
		var t := float(e["t"])
		var p := _pawn(s)
		if p.is_empty():
			continue
		var spot: Vector2 = board.result_spot(s)      # 결과 창이 떠 있으면 그 줄의 말 위에
		if spot != Vector2.INF:
			EmoteKit.draw_badge(self, id, t, spot + Vector2(-86, 0), 74.0)
			continue
		var n: Node3D = p["node"]
		var lift := float(EmoteKit.pose(id, t)["y"])
		var tall := n.scale.y * 0.94
		var foot := n.global_position
		var head := foot + Vector3(0, tall, 0)
		var seen := n.visible and not cam.is_position_behind(head)
		if seen:
			var h2 := cam.unproject_position(head)
			var f2 := cam.unproject_position(foot)
			var k := maxf(40.0, f2.distance_to(h2))
			var box := Rect2(Vector2.ZERO, size).grow(-20.0)
			if box.has_point(h2):
				h2.y -= lift * k
				EmoteKit.draw_fx(self, id, t, h2 + Vector2(0, k * 0.12), k)
				var big := clampf(k * 0.8, 80.0, 144.0)
				var at := h2 + Vector2(0, -big * 0.66 - k * 0.24)
				at.y = maxf(at.y, big * 0.55 + 8.0)
				EmoteKit.draw_badge(self, id, t, at, big)
				continue
		# 말이 화면 밖: 그 사람 상태창 옆에
		if p.has("chip") and is_instance_valid(p["chip"]):
			var r := (p["chip"] as Control).get_global_rect()
			var left := r.get_center().x < size.x * 0.5
			EmoteKit.draw_badge(self, id, t, Vector2(r.end.x + 58.0 if left else r.position.x - 58.0, r.get_center().y), 84.0)
