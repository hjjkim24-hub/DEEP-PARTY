extends "res://scripts/board/board_session.gd"
## 해변 레이스 한 판 (팜 쇼어 · 개인전). 보드 고르기에서 PALM SHORE 상자를 열면 여기로 와요.
## 남서쪽 해변 START → 북동쪽 등대 아래 GOAL 까지 앞으로만 달림 (약 60칸, 갈래길 셋).
## 우승: ① 도착점에 먼저 닿기 (남은 칸이 있어도 거기서 끝) ② 동전 Rules.RACE_COIN_GOAL 개를 먼저 모으기
##       Rules.RACE_ROUND_LIMIT 라운드가 끝나면 도착점에 가장 가까운 사람 → 동전 순.
## 하트 · 크라켄 없음. 방해는 뒤로 밀기(큰 파도) · 묶기(밧줄). 앞으로 밀어 주는 해류.
## 미니게임은 지금처럼 등수대로 동전. 맵은 board_maps.gd 의 _palm_shore.

const BOARD_TITLES := {"palm_shore": "PALM SHORE"}

var hold_loop := false        ## 개발용: 들어가기 연출 뒤 진행하지 않음 (장면 촬영용)
var _goal := -1               ## 도착 칸
var _dist := {}               ## 칸 → 도착까지 남은 칸 수 (가장 짧은 길)
var _start_dist := 1
var _race_bar: RaceBar


func survival() -> bool:
	return false


func map_id() -> String:
	return "palm_shore"


func exit_label() -> String:
	return "LEAVE GAME"


func board_title() -> String:
	return BOARD_TITLES.get("palm_shore", "PALM SHORE")


func _round_limit() -> int:
	return GameState.debug_round_limit if GameState.debug_round_limit > 0 else Rules.RACE_ROUND_LIMIT


## 이름표 · 결과: 동전만 (하트 없음)
func _stat_keys() -> Array:
	return ["coins"]


func _item_pool() -> Array:
	return Rules.RACE_ITEMS


## 가운데 위 항해 일지에 보이는 줄 (voyage_log 가 부름)
func race_status() -> Array:
	return [tr("FINISH OR %d COINS") % Rules.RACE_COIN_GOAL, "", BoardWorld.ICONS["goal"]]


func _after_intro() -> void:
	_compute_dist()
	for p in _pawns:
		p["no_hearts"] = true
		p["trail"] = [int(p["tile"])]
		p["togo_tex"] = BoardWorld.ICONS["goal"]
		_update_togo(p)
	_round_label.visible = true
	_race_bar = RaceBar.new()
	_race_bar.s = self
	_popup_root.add_child(_race_bar)
	_popup_root.move_child(_race_bar, 0)
	_move_camera(world.overview, world.overview_zoom, 1.0)
	if hold_loop:
		return
	await get_tree().create_timer(1.0, false).timeout
	shot_hint = "70_race_rules"
	await _serious_banner(tr("RACE TO THE LIGHTHOUSE"), tr("PALM SHORE"),
		tr("Reach the finish or collect %d coins first!") % Rules.RACE_COIN_GOAL, HudStyle.BRASS, 1.8)
	await _game_loop()


## 도착점까지 남은 칸 수 (앞으로 가는 길 기준, 가장 짧은 길)
func _compute_dist() -> void:
	_dist.clear()
	for i in world.spaces.size():
		if String(world.spaces[i]["kind"]) == "goal":
			_goal = i
	for i in world.spaces.size():
		_dist[i] = 9999
	if _goal < 0:
		return
	_dist[_goal] = 0
	var changed := true
	while changed:
		changed = false
		for i in world.spaces.size():
			for n in world.spaces[i]["next"]:
				var d := int(_dist[int(n)]) + 1
				if d < int(_dist[i]):
					_dist[i] = d
					changed = true
	_start_dist = maxi(1, int(_dist.get(world.start_index, 1)))


## 이름표의 '남은 칸' 숫자 새로 고침
func _update_togo(p: Dictionary) -> void:
	p["togo"] = to_goal(p)
	_refresh_chip(p)


func to_goal(p: Dictionary) -> int:
	return int(_dist.get(int(p["tile"]), 0))


func progress(p: Dictionary) -> float:
	return clampf(1.0 - float(to_goal(p)) / float(_start_dist), 0.0, 1.0)


func _game_loop() -> void:
	var limit := _round_limit()
	for r in range(1, limit + 1):
		if _game_over:
			break
		_round = r
		_update_round_label()
		if r > 1:
			_pearls_grow()
		shot_hint = "39_round_%d" % r
		await _serious_banner(tr("VOYAGE"), tr("FINAL ROUND") if r == limit else tr("ROUND %d") % r, "", HudStyle.CRIMSON if r == limit else HudStyle.BRASS, 0.9)
		for p in _pawns:
			if _game_over:
				break
			if int(p.get("skip", 0)) > 0:
				await _skip_turn(p)
				await _net_sync()
				continue
			await _play_turn(p)
			if not _game_over:
				await _tile_effect(p)
			_check_coin_goal()
			await get_tree().create_timer(Rules.TURN_GAP, false).timeout
			await _net_sync()
	_highlight_chip({})
	await _victory_moment()
	await _show_results()


func _update_round_label() -> void:
	_round_label.text = tr("ROUND %d / %d") % [_round, _round_limit()]


func _over() -> bool:
	return _game_over


## 동전 목표: 누구든(미니게임 보상 등 남의 차례에 받은 것도) 넘으면 바로 우승 — 여럿이면 많은 쪽
func _check_coin_goal() -> void:
	if _game_over:
		return
	var best: Dictionary = {}
	for q in _pawns:
		if int(q["coins"]) >= Rules.RACE_COIN_GOAL and (best.is_empty() or int(q["coins"]) > int(best["coins"])):
			best = q
	if not best.is_empty():
		best["coin_win"] = true
		_game_over = true
		_winner = best


## 우승 순간 연출 (도착 / 동전)
func _victory_moment() -> void:
	if _winner.is_empty():
		return
	var w := _winner
	if bool(w.get("finished", false)):
		shot_hint = "71_race_finish"
		_follow = null
		var gp: Vector3 = world.spaces[_goal]["pos"]
		_move_camera(gp, 1.2, 0.8)
		await get_tree().create_timer(0.8, false).timeout
		Audio.play("trophy")
		world.bubbles_at(gp + Vector3(0, 1.5, 0), 30, 1.2, true)
		await _serious_banner(tr("FINISH LINE!"), tr("%s REACHED THE LIGHTHOUSE") % tr(String(w["name"])), "", HudStyle.BRASS, 1.6)
	elif bool(w.get("coin_win", false)):
		shot_hint = "72_race_coins"
		await _closeup(w, 0.6)
		Audio.play("coins")
		await _serious_banner(tr("TREASURE HAUL!"), tr("%s COLLECTED %d COINS") % [tr(String(w["name"])), Rules.RACE_COIN_GOAL], "", HudStyle.BRASS, 1.6)
		await _end_cine(0.4)


## 순위: 도착한 사람 → 동전 우승 → 도착점에 가까운 순 → 동전
func _ranking() -> Array:
	var order := _pawns.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var fa := bool(a.get("finished", false)) or bool(a.get("coin_win", false))
		var fb := bool(b.get("finished", false)) or bool(b.get("coin_win", false))
		if fa != fb:
			return fa
		if to_goal(a) != to_goal(b):
			return to_goal(a) < to_goal(b)
		return int(a["coins"]) > int(b["coins"]))
	return order


# ── 이동 ─────────────────────────────────────────────────────
## 앞으로만 (route 순서대로). 도착점에선 갈 곳이 없음 → 멈춤
func _next_options(p: Dictionary) -> Array:
	return (world.spaces[int(p["tile"])]["next"] as Array).duplicate()


func _stop_here(p: Dictionary, tile: int) -> bool:
	var tr_: Array = p.get("trail", [])
	if tr_.is_empty() or int(tr_.back()) != tile:
		tr_.append(tile)
		p["trail"] = tr_
	_update_togo(p)
	if tile == _goal and not _game_over:
		p["finished"] = true
		_game_over = true
		_winner = p
		return true
	return false


## CPU 갈림길: 대개 도착점에 가까운 쪽 (가끔은 동전 · 상점이 많은 쪽으로)
func _cpu_pick_path(p: Dictionary, opts: Array) -> int:
	var best: int = opts[0]
	var bd := 99999
	for o in opts:
		if int(_dist.get(int(o), 9999)) < bd:
			bd = int(_dist.get(int(o), 9999))
			best = int(o)
	if _rng.randf() < 0.7:
		return best
	return int(opts[_rng.randi() % opts.size()])


## 칸 효과 없이 앞으로 n 칸 (해류 · 순풍). 갈림길에선 평소처럼 고름
func _race_move(p: Dictionary, n: int) -> void:
	if _cam_follow_ok(p):
		_follow = p["node"]
	for k in n:
		if _game_over:
			break
		var opts := _next_options(p)
		if opts.is_empty():
			break
		var nxt: int = opts[0]
		if opts.size() > 1:
			if _is_remote(p):
				nxt = int(await _get_dec(p))
			elif _is_auto(p):
				await get_tree().create_timer(0.4, false).timeout
				var keep := _use_aux(p)
				nxt = _cpu_pick_path(p, opts)
				_rng = keep
				_put_dec(p, nxt)
			else:
				nxt = await _choose(p, opts, -1)
				_put_dec(p, nxt)
		await _hop(p, nxt)
		if _stop_here(p, nxt):
			break


## 뒤로 n 칸 (지나온 길을 되짚어)
func _push_back(q: Dictionary, n: int) -> int:
	var moved := 0
	if _cam_follow_ok(q):
		_follow = q["node"]
	for k in n:
		var tr_: Array = q.get("trail", [])
		if tr_.size() <= 1:
			break
		tr_.pop_back()
		await _hop(q, int(tr_.back()))
		moved += 1
		_update_togo(q)
	return moved


# ── 칸 효과 ──────────────────────────────────────────────────
func _tile_effect(p: Dictionary) -> void:
	match String(world.spaces[int(p["tile"])]["kind"]):
		"wave":
			await _wave(p)
		"rope":
			await _rope(p)
		"current":
			await _current(p)
		"goal":
			pass
		_:
			await super(p)


func _rivals(p: Dictionary) -> Array:
	var out := []
	for q in _others(p):
		if not bool(q.get("finished", false)):
			out.append(q)
	return out


## 큰 파도: 고른 상대가 뒤로 밀려남
func _wave(p: Dictionary, from_card: bool = false) -> void:
	var cands := _rivals(p)
	if cands.is_empty():
		await _banner(tr("BIG WAVE"), tr("Nobody to hit."), 0.9)
		return
	if not from_card:
		await _closeup(p, 0.4)
		await _banner(tr("BIG WAVE"), tr("Send a wave at a rival!"), 0.8)
	# CPU 는 대개 가장 앞선 상대를 노림
	var target: Dictionary = await _pick_player(p, cands, tr("Pick a player to hit with a big wave!"), "coins")
	var node: Node3D = target["node"]
	_follow = null
	_move_camera(node.position, 1.15, 0.5)
	await get_tree().create_timer(0.5, false).timeout
	shot_hint = "73_wave"
	Audio.play("splash")
	_shake_camera(0.4, 0.4)
	if world.has_method("_spray_at"):
		world._spray_at(node.position + Vector3(0, 0.3, 0), 30, 1.2, true)
	var n := await _push_back(target, Rules.RACE_WAVE_BACK)
	await _banner(tr("WASHED BACK!"), tr("%s goes back %d spaces") % [tr(String(target["name"])), n], 1.0)
	await _end_cine(0.4)


## 밧줄: 고른 상대가 다음 차례를 쉼 (말 발밑에 밧줄 고리)
func _rope(p: Dictionary, from_card: bool = false) -> void:
	var cands := _rivals(p)
	if cands.is_empty():
		await _banner(tr("ROPE SNARE"), tr("Nobody to tie up."), 0.9)
		return
	if not from_card:
		await _closeup(p, 0.4)
	var target: Dictionary = await _pick_player(p, cands, tr("Pick a player to tie up!"), "coins")
	var node: Node3D = target["node"]
	_follow = null
	_move_camera(node.position, 1.0, 0.5)
	await get_tree().create_timer(0.5, false).timeout
	shot_hint = "74_rope"
	var root := Node3D.new()
	root.position = node.position
	add_child(root)
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.78, 0.66, 0.45)
	rm.roughness = 0.95
	for k in 3:
		var tor := TorusMesh.new()
		tor.inner_radius = 0.42 - k * 0.04
		tor.outer_radius = 0.52 - k * 0.04
		tor.rings = 20
		tor.ring_segments = 8
		var mi := MeshInstance3D.new()
		mi.mesh = tor
		mi.material_override = rm
		mi.position = Vector3(0, 0.25 + k * 0.28, 0)
		mi.rotation = Vector3(0.12 * (k - 1), k * 0.7, 0.1)
		root.add_child(mi)
	root.scale = Vector3.ONE * 0.05
	var t := create_tween()
	t.tween_property(root, "scale", Vector3.ONE * 1.1, 0.25).set_trans(Tween.TRANS_BACK)
	await t.finished
	Audio.play("creak")
	_squash(node)
	target["skip"] = int(target.get("skip", 0)) + 1
	var old = target.get("trap_node")
	if old is Node3D and is_instance_valid(old):
		(old as Node3D).queue_free()
	target["trap_node"] = root      # 차례를 쉬고 나면 저절로 풀림 (_skip_turn)
	await _banner(tr("TIED UP!"), tr("%s misses the next turn") % tr(String(target["name"])), 1.0)
	await _end_cine(0.4)


## 해류: 앞으로 RACE_CURRENT 칸 (칸 효과는 없음)
func _current(p: Dictionary) -> void:
	await _closeup(p, 0.4)
	shot_hint = "75_current"
	Audio.play("whoosh")
	if world.has_method("_spray_at"):
		world._spray_at((p["node"] as Node3D).position, 16, 0.8, true)
	await _banner(tr("SEA CURRENT!"), tr("Ride the current %d spaces forward") % Rules.RACE_CURRENT, 0.8)
	await _end_cine(0.3)
	await _race_move(p, Rules.RACE_CURRENT)


# ── 찬스 카드 (레이스 덱) ────────────────────────────────────
func _draw_card(p: Dictionary) -> void:
	if rig_card == "" and OS.get_environment("BOARD_TEST_CARD") != "":
		rig_card = OS.get_environment("BOARD_TEST_CARD")
	var c: Dictionary = Rules.card(rig_card) if rig_card != "" else Rules.random_card(_rng, false, true)
	rig_card = ""
	await _card_popup(c)
	await _apply_card(p, String(c["id"]))


func _card_icon(id: String) -> Texture2D:
	match id:
		"big_wave":
			return BoardWorld.ICONS["wave"]
		"snare":
			return BoardWorld.ICONS["rope"]
		"tailwind":
			return BoardWorld.ICONS["current"]
		"swap":
			return BoardWorld.ICONS["portal"]
	return super(id)


func _apply_card(p: Dictionary, id: String) -> void:
	match id:
		"big_wave":
			await _wave(p, true)
		"snare":
			await _rope(p, true)
		"tailwind":
			Audio.play("whoosh")
			await _race_move(p, Rules.RACE_CURRENT)
		"swap":
			var cands := _rivals(p)
			if cands.is_empty():
				return
			var q: Dictionary = await _pick_player(p, cands, tr("Swap places with whom?"), "coins")
			var ta := int(p["tile"])
			var tb := int(q["tile"])
			var trail_a: Array = p.get("trail", [ta])
			var trail_b: Array = q.get("trail", [tb])
			await _warp_to(p, tb)
			await _warp_to(q, ta)
			p["trail"] = trail_b
			q["trail"] = trail_a
			p["prev"] = -1
			q["prev"] = -1
			_update_togo(p)
			_update_togo(q)
			await _end_cine(0.4)
		_:
			await super(p, id)
	_check_coin_goal()


# ── 위쪽 진행 막대: START ─── 말 위치 ─── GOAL ───────────────────
class RaceBar extends Control:
	var s: Node
	const W := 560.0
	const H := 46.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(W, H)

	func _process(_d: float) -> void:
		var vs := get_viewport().get_visible_rect().size
		position = Vector2((vs.x - W) * 0.5, 128.0)
		queue_redraw()

	func _draw() -> void:
		if s == null:
			return
		var y := H * 0.5
		var x0 := 34.0
		var x1 := W - 34.0
		draw_rect(Rect2(Vector2(0, 4), Vector2(W, H - 8)), Color(HudStyle.INK, 0.72))
		draw_rect(Rect2(Vector2(0, 4), Vector2(W, H - 8)), Color(HudStyle.BRASS, 0.5), false, 1.0)
		draw_line(Vector2(x0, y), Vector2(x1, y), Color(HudStyle.BRASS, 0.55), 2.0)
		for k in 11:
			var tx := lerpf(x0, x1, k / 10.0)
			draw_line(Vector2(tx, y - 4), Vector2(tx, y + 4), Color(HudStyle.BRASS, 0.4), 1.0)
		draw_circle(Vector2(x0, y), 5.0, Color(HudStyle.BONE, 0.9))
		var flag: Texture2D = BoardWorld.ICONS["goal"]
		draw_texture_rect(flag, Rect2(Vector2(x1 - 6, y - 18), Vector2(30, 30)), false, Color(HudStyle.BRASS_HI, 1.0))
		var pawns: Array = s.get("_pawns")
		var seen := {}
		for p in pawns:
			var f: float = s.progress(p)
			var px := lerpf(x0, x1, f)
			var key := int(round(px / 8.0))
			var off := float(seen.get(key, 0)) * 7.0
			seen[key] = int(seen.get(key, 0)) + 1
			var c: Color = p["color"]
			draw_circle(Vector2(px, y - off), 8.0, Color(0, 0, 0, 0.6))
			draw_circle(Vector2(px, y - off), 6.5, c)
