extends Control
## 미니게임 모음 (메인화면 MINIGAMES → 로비 → START → 여기)
##   1) 한 화면에 9개씩 3×3 카드 (게임 장면 + 이름). 9개가 넘으면 ◀ ▶ 로 넘김
##   2) 카드를 누르면 보드에서 걸렸을 때와 같은 소개 화면(설명 · 조작 · 준비) → 게임
##   3) 끝나면 순위 + [다시 하기] [미니게임 목록]
##   뒤로 / ESC → 같은 사람들이 그대로인 로비로

const Minigames := preload("res://scripts/minigames/registry.gd")
const MinigameIntro := preload("res://scripts/minigames/minigame_intro.gd")
const PauseMenu := preload("res://scripts/ui/pause_menu.gd")
const PirateFonts := preload("res://scripts/ui/pirate_fonts.gd")
const BackgroundScene := preload("res://scenes/underwater_background.tscn")
const MAIN_MENU := "res://scenes/main_menu.tscn"
const THUMB_DIR := "res://textures/ui/minigames/"

const PER_PAGE := 9
# 메인 메뉴 · 보드와 같은 먹색 · 놋쇠 · 뼈색
const PEARL := HudStyle.BONE_HI
const AQUA := HudStyle.BRASS_HI
const GOLD := HudStyle.BRASS_HI
const TEXT_DIM := Color(0.914, 0.875, 0.784, 0.8)
const DEEP := HudStyle.INK
const THUMB_SIZE := Vector2(360, 202)

var _ids: Array = []
var _page := 0
var _players: Array = []
var _rng := RandomNumberGenerator.new()

var _ui: Control                 ## 고르기 화면 (카드 · 제목 · 버튼)
var _grid: GridContainer
var _page_label: Label
var _prev_btn: Button
var _next_btn: Button
var _fade: ColorRect
var _layer: CanvasLayer          ## 소개 · 게임 · 결과가 올라가는 층
var _pause: Control
var _busy := false
var _playing_id := ""
var _run_token := 0              ## 게임 도중 나가면 늘려서, 끝난 뒤 처리 코드를 멈춤
var _current: Node               ## 지금 떠 있는 소개 화면이나 미니게임


## 온라인: "" 혼자 · "host" 방장(게임을 고르고 진행) · "client" 손님(방장을 따라감)
var _net := ""
var _wait_label: Label
var _seed := 0


func _ready() -> void:
	_rng.randomize()
	_ids = Minigames.ids()
	_net = "host" if Net.is_host() else ("client" if Net.is_guest() else "")
	_players = _make_players()
	if _net != "":
		Net.message.connect(_on_net)
		if _net == "host":      # 나간 친구의 말은 다음 판부터 컴퓨터가 대신
			Net.peer_left.connect(func(id: int) -> void:
				for p in _players:
					if int(GameState.players[int(p["slot"])].get("peer", -1)) == id:
						p["cpu"] = true)
		Net.room_closed.connect(_on_lost.bind("The host closed the room."))
		Net.disconnected.connect(_on_lost.bind("Lost connection to the server."))
	var th := Theme.new()
	PirateFonts.style_theme(th)
	th.default_font_size = 24
	th.set_color("font_color", "Label", PEARL)
	theme = th

	add_child(BackgroundScene.instantiate())
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.05, 0.06, 0.55)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_ui = Control.new()
	add_child(_ui)
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_picker()

	_layer = CanvasLayer.new()
	_layer.layer = 30
	add_child(_layer)

	var pl := CanvasLayer.new()
	pl.layer = 50
	pl.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(pl)
	_pause = PauseMenu.new()
	pl.add_child(_pause)
	_pause.set_leave_text("LEAVE ROOM" if _net == "client" else "ALL MINIGAMES")
	_pause.leave_requested.connect(_abort_game)

	var fl := CanvasLayer.new()
	fl.layer = 60
	add_child(fl)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 1)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fl.add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_show_page(0)
	await get_tree().process_frame
	Audio.play_music(0.0, "mg_hall")
	await _fade_to(0.0, 0.6)


## 로비 자리 → 미니게임에 넘길 참가자 목록 (보드와 같은 모양)
func _make_players() -> Array:
	var list := []
	var cpu_no := 0
	for slot in GameState.MAX_PLAYERS:
		var p: Dictionary = GameState.players[slot]
		if p.is_empty():
			continue
		var pname := "You"
		var cpu := false
		match p.get("kind", ""):
			"cpu":
				cpu_no += 1
				pname = tr("CPU %d") % cpu_no
				cpu = true
			"host":
				if slot != GameState.my_slot:
					pname = "Host"
			"friend":
				if slot != GameState.my_slot:
					pname = tr("Player %d") % (slot + 1)
		var custom := GameState.nick(slot) != ""      # CPU 도 방장이 이름을 붙였으면 그 이름
		if custom:
			pname = GameState.nick(slot)    # 꾸미기 화면에서 정한 이름
		list.append({"slot": slot, "name": pname, "cpu": cpu, "color": GameState.player_color(slot), "look": GameState.look(slot), "custom_name": custom})
	if list.is_empty():
		list.append({"slot": 0, "name": "You", "cpu": false, "color": GameState.PALETTE[0], "look": {}})
	return list


# ── 고르기 화면 ───────────────────────────────────────────────
func _build_picker() -> void:
	var margin := MarginContainer.new()
	_ui.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 110)
	margin.add_theme_constant_override("margin_top", 52)
	margin.add_theme_constant_override("margin_bottom", 48)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 26)
	margin.add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 18)
	col.add_child(head)
	var title := _outlined("MINIGAMES", 58)
	head.add_child(title)
	var sub := _outlined("Pick a minigame to play", 22, TEXT_DIM, 6)
	sub.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(sub)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	_prev_btn = _glass_button("◀", Vector2(64, 60), 26)
	_prev_btn.pressed.connect(func() -> void: _show_page(_page - 1))
	head.add_child(_prev_btn)
	_page_label = _outlined("1 / 1", 24, PEARL, 6)
	_page_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_page_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	head.add_child(_page_label)
	_next_btn = _glass_button("▶", Vector2(64, 60), 26)
	_next_btn.pressed.connect(func() -> void: _show_page(_page + 1))
	head.add_child(_next_btn)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(16, 0)
	head.add_child(gap)
	var back := _glass_button("BACK", Vector2(170, 60), 22)
	back.set_meta("sfx", "back")
	back.pressed.connect(_back_to_lobby)
	head.add_child(back)

	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(center)
	if _net == "client":
		sub.text = "The host picks the minigame"
		_wait_label = _outlined("Waiting for the host to pick a game…", 26, GOLD, 8)
		_wait_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(_wait_label)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 34)
	_grid.add_theme_constant_override("v_separation", 22)
	center.add_child(_grid)


func _show_page(p: int) -> void:
	var pages := maxi(1, ceili(float(_ids.size()) / PER_PAGE))
	_page = clampi(p, 0, pages - 1)
	for c in _grid.get_children():
		c.queue_free()
	for i in range(_page * PER_PAGE, mini(_ids.size(), (_page + 1) * PER_PAGE)):
		_grid.add_child(_card(String(_ids[i])))
	_page_label.text = "%d / %d" % [_page + 1, pages]
	var multi := pages > 1
	_prev_btn.visible = multi
	_next_btn.visible = multi
	_page_label.visible = multi
	_prev_btn.disabled = _page == 0
	_next_btn.disabled = _page >= pages - 1


## 카드 한 장: 게임 장면 + 이름
func _card(id: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = THUMB_SIZE + Vector2(20, 66)
	b.add_theme_stylebox_override("normal", _glass(Color(HudStyle.INK, 0.84), Color(HudStyle.BRASS, 0.38), 1, 3))
	b.add_theme_stylebox_override("hover", _glass(Color(0.14, 0.105, 0.045, 0.92), Color(HudStyle.BRASS_HI, 0.95), 2, 3))
	b.add_theme_stylebox_override("pressed", _glass(Color(0.2, 0.14, 0.05, 0.95), HudStyle.BRASS_HI, 2, 3))
	b.add_theme_stylebox_override("focus", _glass(Color(0, 0, 0, 0), Color(HudStyle.BRASS_HI, 0.9), 2, 3))
	b.set_meta("sfx", "click")
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 8)
	b.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 10
	v.offset_right = -10
	v.offset_top = 10
	v.offset_bottom = -8
	# 장면 (모서리 둥글게 잘라서)
	var clip := Panel.new()
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.custom_minimum_size = THUMB_SIZE
	clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color.WHITE
	cs.set_corner_radius_all(2)
	clip.add_theme_stylebox_override("panel", cs)
	v.add_child(clip)
	var tr_ := TextureRect.new()
	tr_.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var path := THUMB_DIR + id + ".png"
	if ResourceLoader.exists(path):
		tr_.texture = load(path)
	tr_.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr_.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	clip.add_child(tr_)
	tr_.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# 이름
	var name_l := _outlined(_title_of(id), 27, PEARL, 8)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	v.add_child(name_l)
	# 마우스를 올리면 살짝 커짐
	b.resized.connect(func() -> void: b.pivot_offset = b.size * 0.5)
	b.mouse_entered.connect(func() -> void:
		Audio.play("hover")
		create_tween().tween_property(b, "scale", Vector2.ONE * 1.035, 0.12).set_trans(Tween.TRANS_SINE))
	b.mouse_exited.connect(func() -> void: create_tween().tween_property(b, "scale", Vector2.ONE, 0.12))
	if _net == "client":
		b.disabled = true
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_theme_stylebox_override("disabled", _glass(Color(HudStyle.INK, 0.84), Color(HudStyle.BRASS, 0.38), 1, 3))
	else:
		b.pressed.connect(_play.bind(id))
	return b


var _titles := {}


## 미니게임 이름 (스크립트의 title, 언어에 맞게)
func _title_of(id: String) -> String:
	if not _titles.has(id):
		var mg: Control = Minigames.create(id, _rng)
		_titles[id] = String(mg.title)
		mg.free()
	return tr(_titles[id])


# ── 한 판: 소개 → 게임 → 결과 ────────────────────────────────
func _play(id: String, seed_: int = 0) -> void:
	if _busy:
		return
	_busy = true
	_playing_id = id
	_seed = seed_ if seed_ != 0 else randi() % 2000000000 + 1
	_seat_back()
	if _net == "host":
		Net.broadcast({"k": "hall_play", "id": id, "seed": _seed})
	_run_token += 1
	var token := _run_token
	Audio.stop_music(0.4)
	await _fade_to(1.0, 0.4)
	_ui.visible = false
	# 소개 화면 (설명 · 조작 · 준비 버튼)
	var intro := MinigameIntro.new()
	intro.reward_text = ""      # 여기선 동전을 주지 않음
	intro.setup(id, _players, GameState.debug_auto_minigames, Callable())
	intro.net_setup(_net, GameState.my_slot)
	_layer.add_child(intro)
	_current = intro
	Audio.play_music(0.0, "mg_intro")
	await _fade_to(0.0, 0.4)
	await intro.run()
	if token != _run_token:
		return
	if _net != "":
		Net.hold = true       # 게임 화면을 만드는 동안 온 신호는 모아 뒀다가 만들어지면 전해 줌
	Audio.stop_music(0.4)
	await _fade_to(1.0, 0.4)
	intro.queue_free()
	await _run_game(id, token)


func _run_game(id: String, token: int) -> void:
	var mg: Control = Minigames.create(id, _rng)
	mg.setup(_players, GameState.debug_auto_minigames, Callable())
	mg.net_seed = _seed
	mg.net_setup(_net, GameState.my_slot)
	_layer.add_child(mg)
	_current = mg
	if _net != "":
		Net.hold = false
	Audio.play_music(0.0, id)
	await _fade_to(0.0, 0.4)
	var order: Array = await mg.run()
	_ranks = mg.final_ranks.duplicate() if is_instance_valid(mg) else {}
	if token == _run_token and not _ranks.is_empty() and not GameState.debug_auto_minigames:
		Feats.once("mg_all", id)
		if int(_ranks.get(GameState.my_slot, 9)) == 0:
			Feats.add("mg_king")
	if token != _run_token:
		return
	Audio.stop_music(0.4)
	await _fade_to(1.0, 0.4)
	mg.queue_free()
	_current = null
	_show_results(order, token)
	Audio.play_music(0.0, "results")
	await _fade_to(0.0, 0.4)


var _ranks := {}   ## slot → 순위 (동시에 탈락 · 도착이면 공동 순위)


## 결과: 순위 + 다시 하기 / 미니게임 목록
func _show_results(order: Array, token: int) -> void:
	var rows := []
	for k in order.size():
		var q: Dictionary = order[k]
		rows.append({"rank": int(_ranks.get(int(q["slot"]), k)) + 1, "color": q.get("color", Color.WHITE), "look": q.get("look", {}), "name": tr(String(q.get("name", "?"))),
			"me": int(q["slot"]) == GameState.my_slot and not bool(q.get("cpu", false)), "cells": []})
	var root := ResultBoard.new()
	root.setup(tr(_title_of(_playing_id)), tr("RESULTS"), rows, 620.0)
	_layer.add_child(root)
	_current = root
	if _net == "client":
		root.add_note(tr("Waiting for the host…"))
		_busy = false
		return
	root.add_button("SPACE", tr("PLAY AGAIN"), true, func() -> void:
		if token == _run_token:
			_replay(root))
	var list := root.add_button("ESC", tr("ALL MINIGAMES"), false, func() -> void:
		if token == _run_token:
			_back_to_picker())
	list.set_meta("sfx", "back")
	_busy = false


func _replay(results: Control, seed_: int = 0) -> void:
	if _busy:
		return
	_busy = true
	_seed = seed_ if seed_ != 0 else randi() % 2000000000 + 1
	_seat_back()
	if _net == "host":
		Net.broadcast({"k": "hall_again", "seed": _seed, "id": _playing_id})
	_run_token += 1
	var token := _run_token
	Audio.stop_music(0.4)
	await _fade_to(1.0, 0.4)
	_ui.visible = false
	if results:
		results.queue_free()
	await _run_game(_playing_id, token)


func _back_to_picker() -> void:
	if _net == "host":
		Net.broadcast({"k": "hall_list"})
	_run_token += 1
	Audio.stop_music(0.3)
	await _fade_to(1.0, 0.35)
	for c in _layer.get_children():
		c.queue_free()
	_current = null
	_ui.visible = true
	_busy = false
	Audio.play_music(0.0, "mg_hall")
	await _fade_to(0.0, 0.4)


## 게임 도중 ESC → [미니게임 목록] (손님은 방에서 나감)
func _abort_game() -> void:
	if _net == "client":
		Net.leave()
		_leave_to_menu("")
		return
	_back_to_picker()


func _back_to_lobby(forced: bool = false) -> void:
	if _busy and not forced:
		return
	if _net == "host":
		Net.broadcast({"k": "hall_lobby"})
	elif _net == "client" and not forced:
		# 손님이 뒤로 → 방에서 나감
		Net.leave()
		_leave_to_menu("")
		return
	_busy = true
	Audio.stop_music(0.5)
	await _fade_to(1.0, 0.4)
	GameState.return_to = "mg_lobby"
	GameState.goto_scene(MAIN_MENU)


## 온라인: 방장이 보낸 진행 신호 (손님 PC)
func _on_net(from: int, d: Dictionary) -> void:
	if _net == "host" and String(d.get("k", "")) == "hello":
		_on_rejoin_hello(from, d)
		return
	if _net != "client" or not is_inside_tree():
		return
	match String(d.get("k", "")):
		"hall_play":
			if not _busy:
				_play(String(d.get("id", "")), int(d.get("seed", 1)))
		"hall_again":
			# (결과 화면을 ResultBoard 로 바꾼 뒤 여기서 못 찾아서, 방장만 다시 하고 친구는 결과 화면에 멈춰 있었음)
			var res := _layer.get_children().filter(func(n: Node) -> bool: return n is ResultBoard and not n.is_queued_for_deletion())
			_playing_id = String(d.get("id", _playing_id))
			_replay(res[0] if not res.is_empty() else null, int(d.get("seed", 1)))      # 막 돌아온 사람은 결과 화면이 없음
		"hall_list":
			_back_to_picker()
		"hall_lobby":
			_back_to_lobby(true)


## 방장: 끊겼던 친구가 돌아옴 → 자리를 찾아 주고 다음 판부터 자기 말을 움직이게
var _back := {}      ## slot → 새 연결 번호


func _on_rejoin_hello(from: int, d: Dictionary) -> void:
	if String(d.get("ver", "")) != Net.BUILD:
		Net.send_to(from, {"k": "old_ver", "ver": Net.BUILD})
		return
	var slot := GameState.slot_of_uid(String(d.get("uid", "")))
	if slot < 0:
		Net.send_to(from, {"k": "playing"})
		return
	for old in [int(GameState.players[slot].get("peer", -1)), int(_back.get(slot, -1))]:
		if old >= 0 and old != from and Net.peers.has(old):
			Net.kick(old)
	_back[slot] = from
	if not _busy or _current == null:
		_seat_back()
	Net.send_to(from, {"k": "re_hall", "slot": slot, "mode": GameState.selected_mode, "players": GameState.players})


func _seat_back() -> void:
	for slot in _back:
		if Net.peers.has(int(_back[slot])):
			GameState.players[int(slot)]["peer"] = int(_back[slot])
			for p in _players:
				if int(p["slot"]) == int(slot):
					p["cpu"] = false
	_back.clear()


func _on_lost(msg: String) -> void:
	if _net == "client" and msg != "The host closed the room.":      # 내 연결이 끊긴 것 → 알아서 다시 들어감
		GameState.rejoin.begin(Net.last_code)
		_leave_to_menu("")
		return
	if _net == "client":
		_leave_to_menu(msg)
	else:
		_net = ""


## 손님이 방을 떠나 메인화면으로 (내 원래 말로)
func _leave_to_menu(msg: String) -> void:
	_run_token += 1
	_busy = true
	var me := {"kind": "host", "color": 0}
	if not GameState.my_profile.is_empty():
		me.merge(GameState.my_profile, true)
		me["kind"] = "host"
	GameState.players = [me, {}, {}, {}]
	GameState.my_slot = 0
	GameState.return_to = "toast:" + msg if msg != "" else ""
	Audio.stop_music(0.4)
	await _fade_to(1.0, 0.4)
	GameState.goto_scene(MAIN_MENU)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or _pause.is_open():
		return
	get_viewport().set_input_as_handled()
	if _ui.visible and not _busy:
		Audio.play("back")
		_back_to_lobby()
	elif _current != null:
		_pause.open()


# ── 작은 도우미 ──────────────────────────────────────────────
func _fade_to(a: float, time: float) -> void:
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP if a > 0.5 else Control.MOUSE_FILTER_IGNORE
	var t := create_tween()
	t.tween_property(_fade, "color:a", a, time)
	await t.finished


func _outlined(text: String, size_: int, col: Color = PEARL, outline: int = 12) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size_)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", DEEP)
	l.add_theme_constant_override("outline_size", outline)
	return l


func _glass(bg: Color, border: Color, bw: int, radius: int = 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	s.shadow_color = Color(0, 0, 0, 0.25)
	s.shadow_size = 8
	return s


func _glass_button(text: String, min_size: Vector2, font_size: int, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", HudStyle.BRASS_HI if primary else PEARL)
	b.add_theme_color_override("font_hover_color", HudStyle.BRASS_HI if primary else PEARL)
	b.add_theme_color_override("font_focus_color", HudStyle.BRASS_HI if primary else PEARL)
	b.add_theme_color_override("font_pressed_color", HudStyle.BRASS_HI if primary else PEARL)
	b.add_theme_color_override("font_disabled_color", Color(PEARL, 0.3))
	var pairs := {"normal": 0.0, "hover": 1.0, "pressed": 1.0}
	for k: String in pairs:
		var hot: bool = pairs[k] > 0.5
		if primary:
			b.add_theme_stylebox_override(k, _glass(Color(0.3, 0.21, 0.08, 0.95) if hot else Color(0.2, 0.14, 0.05, 0.92), Color(HudStyle.BRASS_HI, 0.95 if hot else 0.75), 1))
		else:
			b.add_theme_stylebox_override(k, _glass(Color(0.14, 0.105, 0.045, 0.92) if hot else Color(HudStyle.INK, 0.84), Color(HudStyle.BRASS, 0.9 if hot else 0.42), 1))
	b.add_theme_stylebox_override("disabled", _glass(Color(HudStyle.INK, 0.45), Color(HudStyle.BRASS, 0.15), 1))
	b.add_theme_stylebox_override("focus", _glass(Color(0, 0, 0, 0), Color(HudStyle.BRASS_HI, 0.9), 1))
	return b
