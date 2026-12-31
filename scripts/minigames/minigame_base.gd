extends Control
## 미니게임 공통 틀. 모든 미니게임이 이걸 상속해요.
##   소개 카드(설명·조작법) → READY → 3·2·1·GO → 플레이 → FINISH! → finished(순위) 신호
## 화면은 1920x1080 기준 'arena' 안에 그리고, 창 크기에 맞춰 늘려요.
## 사람은 이 컴퓨터의 플레이어 한 명(마우스/키보드), 나머지는 CPU 가 같이 플레이해요.
##
## 상속해서 채울 것:
##   _setup_game()       화면 만들기          _start_game()      GO! 순간
##   _tick(delta)        매 프레임 (플레이 중)  _is_done() -> bool  끝났는지 (기본: 시간 다 됨)
##   _ranking() -> Array 순위 (기본: 점수 높은 순)
##   _score_text(p)      이름표에 보일 점수 글씨

signal finished(ranking: Array)
signal demo_done

const PirateFonts := preload("res://scripts/ui/pirate_fonts.gd")
const BackgroundScene := preload("res://scenes/underwater_background.tscn")
const ARENA := Vector2(1920, 1080)
const PEARL := Color(0.957, 0.925, 0.855)     ## 뼈색 · 놋쇠 · 먹색 = 보드 화면(HudStyle)과 같은 색
const AQUA := Color(0.925, 0.79, 0.49)
const DEEP := Color(0.02, 0.063, 0.078)
const GOLD := Color(0.98, 0.83, 0.46)

var title := "MINIGAME"
var how_to := ""
var goal := "Highest score wins!"   ## 소개 화면에 보일 목표 한 줄
var controls := "MOUSE"          ## "MOUSE" 또는 "KEYBOARD" (· "ROWS" = 아래 control_rows 대로)
var control_rows: Array = []      ## controls == "ROWS": [[키 목록 또는 ["MOUSE"], 설명], ...]
var duration := 20.0
var show_timer := true           ## 시간 제한이 없는 게임은 false
var players: Array = []          ## 보드의 말 정보 (name, color, cpu, slot)
var auto_human := false          ## 자동 점검: 사람도 CPU처럼
var demo := false                ## 소개 화면의 미리보기 (모두 자동, 소리 없음)
var scores := {}                 ## slot → 점수
var heat := 0.25                 ## 기본 난이도를 살짝 높이는 값 (보드 진행과 상관없이 늘 같음)
var time_left := 0.0
var playing := false
var arena: Control
var rng := RandomNumberGenerator.new()

var _hint_cb: Callable
var _hud: HBoxContainer
var _chips := {}                 ## slot → Label
var _timer_label: Label
var _timer_plate: Control
var _overlay: Control


func setup(p_players: Array, auto: bool, hint: Callable = Callable()) -> void:
	players = p_players
	auto_human = auto
	_hint_cb = hint
	for p in players:
		scores[int(p["slot"])] = 0.0


## 사람이 하는 자리인지 (CPU 생각을 돌리지 않을 자리).
## 온라인 손님 PC 에서는 모두 true → 손님 PC 는 CPU 를 직접 움직이지 않고 방장이 보낸 대로 보여줌
func is_human(p: Dictionary) -> bool:
	if net == "client":
		return true
	return not bool(p["cpu"]) and not auto_human


## 이 PC 의 키보드 · 마우스로 조작하는 자리인지
func is_local(p: Dictionary) -> bool:
	if bool(p["cpu"]) or auto_human:
		return false
	return net == "" or int(p["slot"]) == net_me


## 이 PC 사람의 자리 (오프라인이면 첫 번째 사람)
func local_slot() -> int:
	if net != "":
		return net_me
	for p in players:
		if not bool(p["cpu"]):
			return int(p["slot"])
	return -1


# ── 온라인 (방장이 게임을 진행하고, 손님은 조작을 보내고 결과를 받아 보여줌) ─────────
## net: "" 오프라인 · "host" 방장 · "client" 손님
var net := ""
var net_me := 0
var net_seed := 0
var _net_acc := 0.0
var _net_done := false
var _net_rank: Array = []
var _net_ranks: Array = []      ## 방장이 보낸 공동 순위 (순서대로)
var final_ranks := {}           ## slot → 순위 (0 = 1등). 동시에 탈락 · 도착하면 같은 순위 → 같은 동전
const NET_DT := 1.0 / 30.0      ## 상태를 보내는 간격 (중계 서버로만 이어졌을 땐 Net 이 초당 15번쯤으로 줄임)
const NetSmooth := preload("res://scripts/minigames/net_smooth.gd")
var _st_ts := 0                 ## 지금 적용 중인 상태를 방장이 보낸 시각


## 손님: 방장이 보낸 시계(지난 시간)에 맞추기. 소식이 올 때마다 확 바꾸면 시계로 움직이는 것들(통 · 파도 …)이 덜덜 떨려서 천천히 맞춤
func net_clock(mine: float, got: float) -> float:
	return got if absf(got - mine) > 0.5 else lerpf(mine, got, 0.06)


func net_setup(mode: String, me: int) -> void:
	net = mode
	net_me = me
	if mode != "":
		Net.message.connect(_on_net_msg)


func is_client() -> bool:
	return net == "client"


## 방장(또는 혼자)만 정하고, 모두가 같은 걸 실행 (적 생성 · 맞음 · 점수 등)
func net_call(method: String, args: Array = []) -> void:
	if net == "client":
		return
	callv(method, args)
	if net == "host":
		Net.broadcast({"k": "mg_e", "m": method, "v": Marshalls.variant_to_base64(args)})


## 방장: 손님들에게만 알림 (방장 쪽은 직접 await 하며 실행할 때)
func net_tell(method: String, args: Array = []) -> void:
	if net == "host":
		Net.broadcast({"k": "mg_e", "m": method, "v": Marshalls.variant_to_base64(args)})


## 내 조작 → 방장 (혼자 · 방장이면 바로)
func net_input(action: String, args: Array = []) -> void:
	if net == "client":
		Net.to_host({"k": "mg_i", "a": action, "v": Marshalls.variant_to_base64(args)})
	else:
		_net_input(local_slot(), action, args)


## 자주 보내는 내 조작 (자리 · 겨누는 방향처럼 최신 것만 있으면 되는 것) → 방장. 방장 쪽 _net_input 에는 보낸 시각이 맨 뒤에 붙어 옴
func net_input_now(action: String, args: Array) -> void:
	if net == "client":
		Net.state_to_host({"k": "mg_n_" + action, "a": action, "n": args})
	else:
		_net_input(local_slot(), action, args + [Time.get_ticks_msec()])


## 방장: 손님이 "내 화면에선 이 사람과 닿았어" (minigame_3d.gd)
func _got_touch(_slot: int, _args: Array) -> void:
	pass


## 게임마다: 조작 처리 (방장 PC 에서 그 자리 사람의 조작으로)
func _net_input(_slot: int, _action: String, _args: Array) -> void:
	pass


## 게임마다: 방장이 손님에게 보낼 상태 / 손님이 받은 상태 적용
func _net_state() -> Dictionary:
	return {}


func _net_apply(_s: Dictionary) -> void:
	pass


## 3D 공통(걷는 말 등)이 덧붙이는 상태
func _net_state_common() -> Dictionary:
	return {}


func _net_apply_common(_s: Dictionary) -> void:
	pass


func _peer_slot(peer: int) -> int:
	for p in players:
		if int(GameState.players[int(p["slot"])].get("peer", -999)) == peer:
			return int(p["slot"])
	return -1


var _dbg_n := 0


func _on_net_msg(from: int, d: Dictionary) -> void:
	if OS.get_environment("NET_DEBUG") != "" and _dbg_n < 40:
		_dbg_n += 1
		print("NETDBG ", net, " got ", d.get("k"), " ", d.get("m", ""), " inside=", is_inside_tree())
	if not is_inside_tree():
		return
	if d.has("n") and String(d.get("k", "")).begins_with("mg_n_"):
		if net == "host" and _peer_slot(from) >= 0:
			_net_input(_peer_slot(from), String(d.get("a", "")), (d["n"] as Array) + [int(d.get("ts", Time.get_ticks_msec()))])
		return
	match String(d.get("k", "")):
		"mg_e":
			if net == "client":
				var m := String(d.get("m", ""))
				var args = Marshalls.base64_to_variant(String(d.get("v", "")))
				if has_method(m) and typeof(args) == TYPE_ARRAY:
					callv(m, args)
		"mg_s":
			if net == "client":
				var st = d["st"] if d.has("st") else Marshalls.base64_to_variant(String(d.get("v", "")))
				if typeof(st) == TYPE_DICTIONARY:
					_st_ts = int(d.get("ts", Time.get_ticks_msec()))
					time_left = net_clock(time_left, float(st.get("tl", time_left)))
					var sc: Dictionary = st.get("sc", {})
					for k in sc:
						scores[int(k)] = sc[k]
					_net_apply_common(st)
					_net_apply(st)
		"mg_rdy":
			if net == "host":
				_rdy[from] = true
				if _go:
					Net.send_to(from, {"k": "mg_go"})
		"mg_go":
			_go = true
		"mg_i":
			if net == "host":
				var slot := _peer_slot(from)
				var args = Marshalls.base64_to_variant(String(d.get("v", "")))
				if slot >= 0 and typeof(args) == TYPE_ARRAY:
					if String(d.get("a", "")) == "_touch":
						_got_touch(slot, args)
					else:
						_net_input(slot, String(d.get("a", "")), args)
		"mg_end":
			if net == "client":
				_net_rank = d.get("r", [])
				_net_ranks = d.get("rk", [])
				_net_done = true


func _net_send_state(sure: bool = false) -> void:
	var st := {"tl": time_left, "sc": scores}
	st.merge(_net_state_common(), true)
	st.merge(_net_state(), true)
	if sure:      # 마지막 점수처럼 꼭 도착해야 하는 것
		Net.broadcast({"k": "mg_s", "v": Marshalls.variant_to_base64(st)})
	else:
		Net.state_all({"k": "mg_s", "st": st})


func hint(name_: String) -> void:
	if not demo and _hint_cb.is_valid():
		_hint_cb.call(name_)


func _ready() -> void:
	rng.randomize()
	if net_seed != 0:
		rng.seed = net_seed   # 온라인: 모두 같은 무대 (조개 색 등)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var th := Theme.new()
	PirateFonts.style_theme(th)
	th.default_font_size = 24
	th.set_color("font_color", "Label", PEARL)
	theme = th
	_make_stage()
	arena = Control.new()
	arena.size = ARENA
	arena.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(arena)
	_fit_arena()
	get_viewport().size_changed.connect(_fit_arena)
	_setup_game()
	_build_hud()
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)


## 배경 (3D 미니게임은 덮어써서 3D 무대를 깔아요)
func _make_stage() -> void:
	var bg := BackgroundScene.instantiate()
	if "show_seabed" in bg:
		bg.show_seabed = false
	add_child(bg)


func _fit_arena() -> void:
	var v := get_viewport().get_visible_rect().size
	var s := minf(v.x / ARENA.x, v.y / ARENA.y)
	arena.scale = Vector2.ONE * s
	arena.position = (v - ARENA * s) * 0.5


## 효과음 (미리보기에선 조용히)
func sfx(name_: String, min_interval: float = 0.0) -> void:
	if not demo:
		Audio.play(name_, min_interval)


## 미리보기: 소개 없이 바로 플레이, 끝나면 demo_done
func run_demo() -> void:
	demo = true
	auto_human = true
	if duration < 100.0:
		duration = minf(duration, 12.0)
	time_left = duration
	playing = true
	_start_game()
	while not _is_done():
		await get_tree().process_frame
	playing = false
	await get_tree().create_timer(1.2, false).timeout
	demo_done.emit()


## 온라인: 느린 PC 가 늦게 들어와 손해 보지 않게, 모두 화면이 준비되면 같이 3 · 2 · 1 (방장은 최대 12초만 기다림)
var _rdy := {}             ## 방장: 준비된 손님 peer → true
var _go := false


func _wait_everyone() -> void:
	if net == "":
		return
	var t0 := Time.get_ticks_msec()
	var told := -1000
	while is_inside_tree() and not _go:
		var now := Time.get_ticks_msec()
		if net == "host":
			var all := true
			for peer in Net.peers:
				if _peer_slot(int(peer)) >= 0 and not _rdy.has(int(peer)):
					all = false
			if all or now - t0 > 12000:
				_go = true
				Net.broadcast({"k": "mg_go"})
				return
		else:
			if now - told > 400:      # 방장 화면이 아직 안 바뀌었으면 놓칠 수 있어서 답이 올 때까지 되풀이
				told = now
				Net.to_host({"k": "mg_rdy"})
			if now - t0 > 20000 or not Net.is_online():
				return
		await get_tree().process_frame


## 처음부터 끝까지 (await 하면 순위가 나옴). 소개는 미니게임 소개 화면이 따로 해요
func run() -> Array:
	await _wait_everyone()
	await _countdown()
	time_left = duration
	playing = true
	Pad.game = self
	_start_game()
	var r: Array
	if net == "client":
		while not _net_done:
			if not is_inside_tree():
				return []
			await get_tree().process_frame
		r = []
		for i in _net_rank.size():
			var p := player_by_slot(int(_net_rank[i]))
			if not p.is_empty():
				r.append(p)
				final_ranks[int(p["slot"])] = int(_net_ranks[i]) if i < _net_ranks.size() else r.size() - 1
	else:
		while not _is_done():
			if not is_inside_tree():
				return []
			await get_tree().process_frame
		r = _ranking()
		_make_ranks(r)
		if net == "host":
			_net_send_state(true)
			_make_ranks(r)
			Net.broadcast({"k": "mg_end", "r": r.map(func(p: Dictionary) -> int: return int(p["slot"])),
				"rk": r.map(func(p: Dictionary) -> int: return int(final_ranks[int(p["slot"])]))})
	if OS.is_debug_build() and OS.get_environment("NET_DROP") != "":      # 온라인 점검: 두 PC 의 결과가 같은지
		print("MGEND %s ranks %s scores %s" % [net, r.map(func(p: Dictionary) -> int: return int(p["slot"])), str(scores)])
	playing = false
	Audio.play("mg_end")
	await _big_text("FINISH!", 1.2)
	finished.emit(r)
	return r


func _process(delta: float) -> void:
	if playing:
		var before := time_left
		time_left = maxf(0.0, time_left - delta)
		# 막판 10 초: 음악이 빨라지고, 5 초부터 째깍째깍
		if show_timer and duration >= 15.0 and not demo:
			if time_left <= 10.0 and before > 10.0:
				Audio.hurry(true)
			if time_left <= 5.0 and time_left > 0.0 and ceili(time_left) != ceili(before):
				Audio.play("tick")
		_tick(delta)
		if net == "host":
			_net_acc += delta
			if _net_acc >= NET_DT:
				_net_acc = fmod(_net_acc, NET_DT)
				_net_send_state()
	_spec_step()
	if _timer_label:
		var tt := str(ceili(time_left)) if show_timer and (playing or time_left > 0.0) else ""
		if tt != _timer_label.text:
			_timer_label.text = tt
			_timer_plate.visible = tt != ""
			var hot := playing and time_left <= 5.0
			_timer_label.add_theme_color_override("font_color", Color(1.0, 0.5, 0.42) if hot else HudStyle.BONE_HI)
			_timer_plate.queue_redraw()
	for p in players:
		var l: Label = _chips.get(int(p["slot"]))
		if l:
			l.text = _score_text(p)


# ── 관전 ─────────────────────────────────────────────────────
## 화면이 내 말을 따라가는 게임(경주 등)에서 내가 먼저 끝나면(골인 · 탈락) 아직 하는 사람을 따라가며 구경.
## 마우스 클릭 · Tab · ← → 로 보는 사람을 바꿈. 게임은 _me_done() · _spec_cands() 를 채우고,
## 카메라를 정할 때 spec_slot() 을 씀 (-1 이면 관전 아님)
var _spec := -1
var _spec_label: Label
var _spec_prev := {}


## 이 PC 사람이 끝났는지 (게임마다 채움)
func _me_done() -> bool:
	return false


## 아직 하는 사람들 (앞선 사람부터) — 게임마다 채움
func _spec_cands() -> Array:
	return []


## 지금 관전 중인 사람 (-1: 관전 아님)
func spec_slot() -> int:
	return _spec


func _spec_pressed(key: String, down: bool) -> bool:
	var was := bool(_spec_prev.get(key, false))
	_spec_prev[key] = down
	return down and not was


func _spec_step() -> void:
	var on := playing and not demo and not auto_human and _me_done() and not Net.typing
	var cands: Array = _spec_cands() if on else []
	if cands.is_empty():
		_spec = -1
		if _spec_label:
			_spec_label.visible = false
		return
	var i := cands.find(_spec)
	if i < 0:
		_spec = int(cands[0])     # 처음엔 앞선 사람
		i = 0
	var step := 0
	if _spec_pressed("click", Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)) or _spec_pressed("tab", Input.is_physical_key_pressed(KEY_TAB)) \
			or _spec_pressed("right", Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D)):
		step = 1
	elif _spec_pressed("left", Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A)):
		step = -1
	if step != 0:
		_spec = int(cands[posmod(i + step, cands.size())])
		Audio.play("tab")
	if _spec_label == null:
		_spec_label = Label.new()
		_spec_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_spec_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_spec_label.add_theme_font_size_override("font_size", 26)
		_spec_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		_spec_label.add_theme_constant_override("outline_size", 8)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.015, 0.09, 0.1, 0.82)
		bg.set_corner_radius_all(14)
		bg.content_margin_left = 22
		bg.content_margin_right = 22
		bg.content_margin_top = 8
		bg.content_margin_bottom = 10
		_spec_label.add_theme_stylebox_override("normal", bg)
		_spec_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_spec_label)
		_spec_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	var who := player_by_slot(_spec)
	_spec_label.text = tr("WATCHING: %s") % String(who.get("name", "")) + "   ·   " + tr("Click / Tab to switch")
	_spec_label.add_theme_color_override("font_color", who.get("color", PEARL))
	_spec_label.visible = true
	_spec_label.reset_size()
	var v := get_viewport().get_visible_rect().size
	_spec_label.position = Vector2((v.x - _spec_label.size.x) * 0.5, v.y - _spec_label.size.y - 34.0)


# ── 상속해서 채울 것 ──────────────────────────────────────────
func _setup_game() -> void:
	pass


func _start_game() -> void:
	pass


func _tick(_delta: float) -> void:
	pass


func _is_done() -> bool:
	return time_left <= 0.0


func _ranking() -> Array:
	var order := players.duplicate()
	order.shuffle()   # 동점이면 무작위
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(scores[int(a["slot"])]) > float(scores[int(b["slot"])]))
	return order


func _score_text(p: Dictionary) -> String:
	return str(int(scores[int(p["slot"])]))


## 공동 순위 판정 값: 같은 값이면 공동 순위 (동시에 탈락 · 동시에 도착). NAN = 공동 순위 없음 (기본)
func _tie_key(p: Dictionary) -> float:
	# 기본: 점수가 같으면 공동 순위 (같은 보상). 탈락 · 도착 순서로 가리는 미니게임은 따로 정함
	if scores.has(int(p["slot"])):
		return float(scores[int(p["slot"])])
	return NAN


## 순서(r)대로 순위를 매김. 바로 앞 사람과 판정 값이 같으면 같은 순위
func _make_ranks(r: Array) -> void:
	final_ranks.clear()
	var prev := NAN
	var rank := 0
	for i in r.size():
		var k := _tie_key(r[i])
		if i == 0 or is_nan(k) or is_nan(prev) or absf(k - prev) > 0.0001:
			rank = i
		final_ranks[int(r[i]["slot"])] = rank
		prev = k


# ── 화면 공통 ────────────────────────────────────────────────
func _build_hud() -> void:
	_hud = HBoxContainer.new()
	_hud.add_theme_constant_override("separation", 12)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud)
	_hud.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_hud.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hud.position.y = 24
	for p in players:
		# 보드 상태창과 같은 판: 먹색 바탕 · 놋쇠 선 · 왼쪽 말 색 띠. 내 것은 밝은 테두리
		var chip := PanelContainer.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var st := StyleBoxEmpty.new()
		st.content_margin_left = 18
		st.content_margin_right = 16
		st.content_margin_top = 7
		st.content_margin_bottom = 7
		chip.add_theme_stylebox_override("panel", st)
		chip.custom_minimum_size = Vector2(180, 52)
		var pc: Color = p["color"]
		var mine := is_local(p)
		chip.draw.connect(func() -> void: HudStyle.draw_plate(chip, Rect2(Vector2.ZERO, chip.size), pc, false, mine))
		var h := HBoxContainer.new()
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_theme_constant_override("separation", 10)
		chip.add_child(h)
		h.add_child(dot(pc, 20))
		var n := HudStyle.label(String(p["name"]), 23, HudStyle.BONE_HI if mine else HudStyle.BONE)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(n)
		var s := HudStyle.label("", 26, HudStyle.GOLD_NUM)
		s.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		s.custom_minimum_size = Vector2(44, 0)
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(s)
		_chips[int(p["slot"])] = s
		_hud.add_child(chip)
	# 남은 시간: 오른쪽 위 판 (5 초부터 붉게)
	_timer_plate = Control.new()
	_timer_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer_plate.size = Vector2(108, 76)
	_timer_plate.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_timer_plate.position = Vector2(-140, 22)
	_timer_plate.draw.connect(func() -> void:
		HudStyle.draw_plate(_timer_plate, Rect2(Vector2.ZERO, _timer_plate.size), HudStyle.CRIMSON if playing and time_left <= 5.0 else HudStyle.BRASS, true, playing and time_left <= 5.0))
	_timer_plate.visible = false
	add_child(_timer_plate)
	_timer_label = HudStyle.label("", 48, HudStyle.BONE_HI, HudStyle.OLD)
	_timer_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_timer_plate.add_child(_timer_label)
	_timer_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _glass(bg: Color, border: Color, bw: int, radius: int = 16) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(12)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.anti_aliasing = true
	return s


func dot(c: Color, px: int) -> Panel:
	var d := Panel.new()
	d.custom_minimum_size = Vector2(px, px)
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = c
	st.set_corner_radius_all(px / 2)
	d.add_theme_stylebox_override("panel", st)
	return d


func outlined(text: String, size_: int) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size_)
	l.add_theme_color_override("font_outline_color", DEEP)
	l.add_theme_constant_override("outline_size", maxi(8, size_ / 4))
	return l


## 화면 가운데 큰 글씨
var _big_now: Label = null   ## 지금 화면 가운데 떠 있는 큰 글씨 (다음 글씨는 이게 사라진 뒤에 → 겹치지 않음)

func _big_text(text: String, hold: float, col: Color = PEARL) -> void:
	while is_instance_valid(_big_now) and not _big_now.is_queued_for_deletion():
		await get_tree().process_frame
	var l := outlined(text, 120)
	_big_now = l
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.text = tr(text)
	l.add_theme_color_override("font_color", col)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(l)
	l.pivot_offset = get_viewport().get_visible_rect().size * 0.5
	l.scale = Vector2.ONE * 0.4
	var t := create_tween()
	t.tween_property(l, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(hold)
	t.tween_property(l, "modulate:a", 0.0, 0.2)
	await t.finished
	l.queue_free()


func _countdown() -> void:
	for k in ["3", "2", "1"]:
		Audio.play("count")
		await _big_text(k, 0.45)
	Audio.play("mg_start")
	_big_text(tr("GAME START!"), 0.45, GOLD)
	hint("51_mg_%s_play" % name.to_snake_case())


## 점수 등이 떠오르는 글씨 (arena 좌표)
func float_text(at: Vector2, text: String, col: Color, size_: int = 40) -> void:
	var l := outlined(text, size_)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_color_override("font_color", col)
	l.size = Vector2(240, 60)
	l.position = at - l.size * 0.5
	arena.add_child(l)
	var t := create_tween()
	t.tween_property(l, "position:y", l.position.y - 70.0, 0.7).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(l, "modulate:a", 0.0, 0.4).set_delay(0.3)
	t.tween_callback(l.queue_free)


func player_by_slot(slot: int) -> Dictionary:
	for p in players:
		if int(p["slot"]) == slot:
			return p
	return {}


## 지금 난이도 (0 ~ 1): 판이 진행될수록 가파르게 올라 마지막엔 1 (진짜 어려움).
## 보드 후반(heat)이면 시작부터 조금 높음
func pressure() -> float:
	var f := clampf(1.0 - time_left / maxf(duration, 0.01), 0.0, 1.0)
	var base := heat * 0.3
	return clampf(base + (1.0 - base) * pow(f, 1.7), 0.0, 1.0)


## CPU 실력 (0 쉬움 ~ 2 어려움). 자동 점검 중인 사람은 보통
func skill(p: Dictionary) -> float:
	if not bool(p["cpu"]):
		return 1.0
	# 레벨 → 실력값 (게임들은 0~2 사이로 받아 씀). 보통은 쉬움 쪽에 가깝게 낮춤
	var lv := int(GameState.players[int(p["slot"])].get("level", 1))
	return [0.0, 0.45, 1.3][clampi(lv, 0, 2)]
