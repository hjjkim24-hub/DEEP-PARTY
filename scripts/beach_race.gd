extends "res://scripts/board/board_session.gd"
## 해변 레이스 한 판 (팜 쇼어 · 개인전). 보드 고르기에서 PALM SHORE 상자를 열면 여기로 와요.
## 남서쪽 해변 START → 북동쪽 등대 아래 GOAL 까지 앞으로만 달림 (약 60칸, 갈래길 셋).
## 우승: ① 도착점에 먼저 닿기 (남은 칸이 있어도 거기서 끝) ② 동전 Rules.RACE_COIN_GOAL 개를 먼저 모으기
##       Rules.RACE_ROUND_LIMIT 라운드가 끝나면 도착점에 가장 가까운 사람 → 동전 순.
## 하트 · 크라켄 없음. 방해는 뒤로 밀기(큰 파도) · 묶기(밧줄). 앞으로 밀어 주는 해류.
## 2026-12-09 섬 파티 방식 (Wii 파티 보드게임 아일랜드를 해변식으로 새로 짠 것):
##   · 매 라운드 처음에 모두 미니게임 → 등수대로 탈것 = 보너스 주사위 (서핑보드 1~6 · 부기보드 1~3 · 튜브 1~2 · 맨발 없음),
##     차례도 등수 순
##   · 관문 셋: 지나가다 그 칸에서 멈춤 → 다음 차례에 조건을 맞춰야 건넘 (썰물 바위다리 4 이상 · 갈매기 절벽 짝수 · 등대 계단 6 이상)
##   · 모래성 대결(주사위 대결: 이기면 3칸 앞 · 지면 3칸 뒤) · 갈매기 택시(꼴찌가 밟으면 1등 바로 뒤로) · 태풍(모두 자리 섞기)
##     · 이안류(나 3칸 뒤로) · 조개 줍기(+5 동전) · 갈매기 도둑(-5 동전)
## 맵은 board_maps.gd 의 _palm_shore.

const BOARD_TITLES := {"palm_shore": "PALM SHORE"}
## 미니게임 등수 → 탈것 (이름 · 보너스 주사위 최대값)
## 미니게임 주사위: 등수대로 고르고, 차례마다 기본 주사위(1~6)와 같이 굴려 합침
##   id: [이름, 면에 적힌 숫자들, 설명, 짧은 설명]
const RACE_DICE := {
	"big": ["BIG DIE", [4, 5, 6], "Adds 4, 5 or 6. Great for covering ground.", "Goes far"],
	"gamble": ["GAMBLE DIE", [0, 10], "All or nothing: adds 10, or adds nothing.", "+10 or nothing"],
	"skull": ["SKULL DIE", [7, -3, 8, -3, 9, -3], "Half the time it adds 7, 8 or 9. The other half takes away 3. Go below zero and you move back.", "Huge, or a setback"],
	"golden": ["GOLDEN DIE", [1, 2, 3], "Adds 1, 2 or 3. You also gain coins equal to your dice total.", "Coins equal to your total"],
	"even": ["EVEN DIE", [2, 4, 6], "Adds 2, 4 or 6.", "Even numbers only"],
	"odd": ["ODD DIE", [1, 3, 5], "Adds 1, 3 or 5.", "Odd numbers only"],
	"small": ["SMALL DIE", [1, 2, 3], "Adds 1, 2 or 3. Handy for landing exactly on the lighthouse stairs.", "Good for exact landings"],
}
const DICE_ORDER := ["big", "gamble", "skull", "golden", "even", "odd", "small"]
## 깔릴 확률 (합 100). 센 주사위일수록 드물게. 같은 주사위가 여러 개 나올 수 있음 (한 번에 최대 DICE_SAME 개)
const DICE_WEIGHT := {"even": 20, "odd": 20, "small": 17, "big": 12, "golden": 12, "gamble": 10, "skull": 9}
const DICE_SAME := 2
## 관문: 이름 · 조건 설명 · 검사
const GATES := {
	"gate_tide": ["TIDE BRIDGE", "Roll 4 or more to cross"],
	"gate_cliff": ["HANGING BRIDGE", "Roll 5 or more to pass"],
	"gate_stairs": ["LIGHTHOUSE STEPS", "Roll 6 or more to climb"],
}

var hold_loop := false        ## 개발용: 들어가기 연출 뒤 진행하지 않음 (장면 촬영용)
var _goal := -1               ## 도착 칸
var _dist := {}               ## 칸 → 도착까지 남은 칸 수 (가장 짧은 길)
var _start_dist := 1
var _race_bar: RaceBar


func _init() -> void:
	board_music = "race_beach"     # 해변 음악 (tools/music/beach_race.py)
	board_ambience = "surf"        # 파도 소리
	board_ambience_db = -15.0


var _dice2: Node3D = null      ## 미니게임 주사위 (기본 주사위 옆에 나란히)
var _pair := false             ## 지금 두 개를 같이 띄우는 중인지


func _process(delta: float) -> void:
	super(delta)
	_pair_dice()
	# 두 주사위를 같이 굴린 뒤의 "4 + 3" · 합: 주사위에 가려지지 않게 그 위에
	if _pair and _dice.visible and _steps_label.visible:
		var r: Rect2 = _dice.screen_rect(_camera).merge(_dice2.screen_rect(_camera))
		_steps_label.position = Vector2(r.get_center().x, r.position.y - 34.0) - _steps_label.size * 0.5


func survival() -> bool:
	return false


func _count_win(me: Dictionary) -> void:
	Feats.add("lighthouse" if bool(me.get("finished", false)) else ("coin_win" if bool(me.get("coin_win", false)) else "first_win"))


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


## 길이 섬을 빙 돌아 올라가서, 카메라가 말 뒤로 돌아가며 따라감
func _cam_turns() -> bool:
	return true


## 시작 컷씬: 하늘에서 섬 전체 대신, 섬 곳곳을 가까이 훑는 장면들 (위아래 검은 띠 · 장면 사이 짧게 어두워짐)
##   [눈 시작, 눈 끝, 보는 곳 시작, 보는 곳 끝, 초]
const INTRO_SHOTS := [
	[Vector3(-63, 2.2, 15), Vector3(-57.5, 2.0, 12.6), Vector3(-49, 1.2, 9), Vector3(-48, 1.2, 8.6), 3.2],        # 출발 해변 · 야자수
	[Vector3(-23, 5.5, 31), Vector3(-5, 4.5, 33), Vector3(-18, 1, 18), Vector3(0, 1, 21), 3.0],             # 들판 길 · 석상 · 작은 만
	[Vector3(60, 4, 16), Vector3(57, 9, -2), Vector3(46, 1.5, 4), Vector3(39, 5.5, 1), 3.0],                # 동쪽 해변 · 큰 돌계단
	[Vector3(9, 7, -33), Vector3(21, 8, -31), Vector3(14, 5, -19), Vector3(18, 6, -16), 3.0],               # 북쪽 개울 · 폭포
	[Vector3(8, 5.5, 21), Vector3(15, 7, 20), Vector3(9, 10, 8), Vector3(12, 10, 8), 3.0],                 # 협곡 흔들다리
	[Vector3(36, 15, 13), Vector3(33, 20, 11), Vector3(20, 21, -2), Vector3(20.5, 26, -2.2), 3.6],            # 꼭대기 등대 (위로 쭉)
]


func _intro() -> void:
	var bars := _letterbox()
	_race_stats()
	for hud: Control in [_chips, _voyage, _my_pawn_btn]:      # 컷씬 동안 상태창은 숨김
		hud.modulate.a = 0.0
	_board_sound_on()
	var skip := {"on": OS.is_debug_build() and OS.get_environment("NOINTRO") != ""}      # 점검할 때 컷씬 건너뛰기
	var can_skip := not Net.is_online() and not hold_loop
	var lst := func(ev: InputEvent) -> void:
		if can_skip and ((ev is InputEventKey and ev.pressed and not ev.echo) or (ev is InputEventMouseButton and ev.pressed)):
			skip["on"] = true
	_skip_hook = lst
	_cine = 1.0
	for k in INTRO_SHOTS.size():
		if skip["on"]:
			break
		var sh: Array = INTRO_SHOTS[k]
		_set_cine(sh[0], sh[2])
		# 어두운 화면 → 밝게 (첫 장면은 천천히 + 보드 이름)
		var tin := create_tween()
		tin.tween_property(_fade, "color:a", 0.0, 0.7 if k == 0 else 0.25)
		if k == 0:
			tin.parallel().tween_property(_title, "modulate:a", 1.0, 0.8)
		var dur: float = sh[4]
		var tw := create_tween()
		tw.tween_method(func(f: float) -> void:
			_set_cine((sh[0] as Vector3).lerp(sh[1], f), (sh[2] as Vector3).lerp(sh[3], f)), 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		if k == 0:
			get_tree().create_timer(2.2, false).timeout.connect(func() -> void:
				create_tween().tween_property(_title, "modulate:a", 0.0, 0.6))
		# 실제 시계가 아니라 게임 시간으로 셈: 처음에 화면이 버벅이면 밝아지기도 전에 다음 장면으로 넘어가 까맣게 지나가던 문제
		var el := 0.0
		while el < dur - 0.3 and not skip["on"]:
			await get_tree().process_frame
			if not is_inside_tree():
				return       # 컷씬 도중 나감
			el += minf(get_process_delta_time(), 0.4)
		var tout := create_tween()
		tout.tween_property(_fade, "color:a", 1.0, 0.3)
		await tout.finished
		tw.kill()
	_skip_hook = Callable()
	_title.modulate.a = 0.0
	# 출발 해변으로: 말 뒤에서 길 쪽을 보게
	var f := _path_heading(world.start_index)
	if f.length() > 0.5:
		_yaw = atan2(-f.x, -f.z)
		_yaw_goal = _yaw
	_focus = world.spaces[world.start_index]["pos"]
	_zoom = 1.35
	_cine = 0.0
	_apply_camera()
	_hide_letterbox(bars)
	for hud: Control in [_chips, _voyage, _my_pawn_btn]:
		create_tween().tween_property(hud, "modulate:a", 1.0, 0.7).set_delay(0.5)
	var tb := create_tween()
	tb.tween_property(_fade, "color:a", 0.0, 0.5)
	await get_tree().create_timer(0.45, false).timeout
	for i in _pawns.size():
		_drop_pawn(_pawns[i])
		await get_tree().create_timer(0.2, false).timeout
	await get_tree().create_timer(0.5, false).timeout
	_intro_done = true
	_my_pawn_btn.visible = true
	_after_intro()


var _skip_hook := Callable()


func _input(event: InputEvent) -> void:
	if _skip_hook.is_valid():
		_skip_hook.call(event)


func _set_cine(eye: Vector3, look: Vector3) -> void:
	var lk := look - eye
	_cine_xf = Transform3D(Basis.looking_at(lk, Vector3.UP if absf(lk.normalized().y) < 0.98 else Vector3.FORWARD), eye)


## 영화처럼 위아래 검은 띠
func _letterbox() -> Array:
	var out := []
	for top in [true, false]:
		var r := ColorRect.new()
		r.color = Color.BLACK
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.anchor_left = 0.0
		r.anchor_right = 1.0
		r.anchor_top = 0.0 if top else 1.0
		r.anchor_bottom = 0.0 if top else 1.0
		r.offset_top = 0.0 if top else -BAR_H
		r.offset_bottom = BAR_H if top else 0.0
		_root.add_child(r)
		_root.move_child(r, _fade.get_index())     # 검은 화면(_fade) 아래
		out.append(r)
	return out


const BAR_H := 120.0


func _hide_letterbox(bars: Array) -> void:
	for k in bars.size():
		var r: ColorRect = bars[k]
		var t := create_tween()
		t.tween_property(r, "offset_bottom" if k == 0 else "offset_top", 0.0, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		t.tween_callback(r.queue_free)


## 상태창을 레이스용으로 (하트 대신 도착까지 남은 칸)
func _race_stats() -> void:
	_compute_dist()
	for p in _pawns:
		p["no_hearts"] = true
		p["trail"] = [int(p["tile"])]
		p["togo_tex"] = BoardWorld.ICONS["goal"]
		_update_togo(p)


func _after_intro() -> void:
	_race_stats()
	world.final_markers(_dist, 6)     # 등대 계단: 남은 칸 수를 새긴 돌기둥
	_round_label.visible = true
	_race_bar = RaceBar.new()
	_race_bar.s = self
	_race_bar.set_meta("hud", true)
	_popup_root.add_child(_race_bar)
	_popup_root.move_child(_race_bar, 0)
	if hold_loop:
		return
	await get_tree().create_timer(1.0, false).timeout
	shot_hint = "70_race_rules"
	await _serious_banner(tr("RACE TO THE LIGHTHOUSE"), tr("PALM SHORE"),
		tr("Reach the finish or collect %d coins first!") % Rules.RACE_COIN_GOAL, HudStyle.BRASS, 1.8)
	await _rule_card(tr("WIN THE MINIGAME, PICK YOUR DICE FIRST!"), tr("Each round, players pick a special die in minigame order"), 2.5)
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
		# 라운드 처음: 모두 미니게임 → 등수대로 탈것 · 차례
		var order := await _round_minigame()
		_check_coin_goal()
		for p in order:
			if _game_over:
				break
			if int(p.get("skip", 0)) > 0:
				await _skip_turn(p)
				await _net_sync()
				continue
			await _play_turn(p)
			if bool(p.get("shopped", false)):
				p.erase("shopped")        # 상점을 고른 차례: 이동 · 칸 효과 없음
			elif bool(p.get("gate_fail", false)):
				p.erase("gate_fail")      # 관문에서 막힘: 칸 효과 없음
			elif not _game_over:
				await _land(p)
			_check_coin_goal()
			await get_tree().create_timer(Rules.TURN_GAP, false).timeout
			await _net_sync()
		if not _game_over:      # 타일 변환 카드로 바뀐 칸은 3라운드 뒤 원래대로 (전에는 이 맵에서만 영영 안 돌아왔음)
			await _expire_coin_mods(r)
	_highlight_chip({})
	await _victory_moment()
	await _show_results()


## 라운드 미니게임: 등수대로 탈것(보너스 주사위)을 나눠 주고, 그 순서로 차례
func _round_minigame() -> Array:
	Engine.time_scale = 1.0
	Audio.play("start")
	shot_hint = "76_round_minigame"
	await _rule_card(tr("MINIGAME TIME"), tr("The higher you finish, the sooner you pick this round's special die."), 2.2)
	var order: Array
	if rig_ranking.size() == _pawns.size():
		order = rig_ranking.duplicate()
		_mg_ranks = {}
	else:
		_mg_reward_text = tr("The higher you finish, the sooner you pick this round's special die.")
		order = await _play_minigame(rig_minigame)
		_mg_reward_text = "auto"
	rig_ranking = []
	rig_minigame = ""
	await _dice_draft(order)
	return order


## 두 번째 주사위는 첫 번째 옆에 붙어서 같이 나타나고 · 튀고 · 사라짐
func _pair_dice() -> void:
	if _dice2 == null:
		return
	if not _pair or not _dice.visible:
		_dice2.visible = false
		_dice.side = Vector3.ZERO
		return
	var rt := _camera.global_basis.x
	rt.y = 0.0
	rt = rt.normalized() * 0.95
	_dice.side = -rt
	_dice2.side = rt
	_dice2.view_yaw = _dice.view_yaw
	_dice2._anchor = _dice._anchor
	_dice2._bob = _dice._bob
	_dice2.scale = _dice.scale
	_dice2.visible = true


func _turn_dice(p: Dictionary) -> void:
	_dice.set_skin("")
	var id := String(p.get("rdie", ""))
	_pair = RACE_DICE.has(id)
	if not _pair:
		return
	if _dice2 == null:
		_dice2 = Dice3D.new()
		add_child(_dice2)
		_dice.visibility_changed.connect(func() -> void:
			if not _dice.visible:
				_dice2.visible = false)
	_dice2.set_skin(id)
	_dice2.spinning = true
	_dice2._spin_speed = 4.0


## 확률대로 4개 뽑기 (같은 주사위가 또 나올 수 있음)
func _draw_dice(cnt: int) -> Array:
	var out: Array = []
	while out.size() < cnt:
		var pool: Array = DICE_ORDER.filter(func(id: String) -> bool: return out.count(id) < DICE_SAME)
		var sum := 0
		for id: String in pool:
			sum += int(DICE_WEIGHT[id])
		var x := _rng.randi() % sum
		for id: String in pool:
			x -= int(DICE_WEIGHT[id])
			if x < 0:
				out.append(id)
				break
	out.sort_custom(func(a: String, b: String) -> bool: return DICE_ORDER.find(a) < DICE_ORDER.find(b))
	return out


## 주사위 고르기: 확률대로 4개가 깔리고, 미니게임 1등부터 하나씩 고름 (꼴찌는 남은 것)
##   가방처럼 화면 아래에서 올라오는 서랍(DiceDrawer)을 열어 두고 차례대로 고름. 가져간 카드에는 가져간 사람 이름
func _dice_draft(order: Array) -> void:
	var offer := _draw_dice(4)
	var nms := []
	var vls := []
	var shs := []
	var lgs := []
	var txs := []
	for id: String in offer:
		nms.append(tr(String(RACE_DICE[id][0])))
		vls.append(_die_label(id).split("  ")[-1])
		shs.append(tr(String(RACE_DICE[id][3])))
		lgs.append(tr(String(RACE_DICE[id][2])))
		txs.append(_die_icon(id))
	var dr := DiceDrawer.new()
	dr.setup(offer, nms, vls, shs, lgs, txs)
	_popup_root.add_child(dr)
	await get_tree().create_timer(0.35, false).timeout
	var taken := {}
	shot_hint = "77_dice_draft"
	for k in order.size():
		var q: Dictionary = order[k]
		var left: Array = range(offer.size()).filter(func(i: int) -> bool: return not taken.has(i))
		var who := String(q["name"]) if bool(q.get("custom_name", false)) else tr(String(q["name"]))
		var mine := _ctl(q) == "me" and not _is_auto(q) and left.size() > 1
		dr.set_turn(tr("%s is picking (%d)") % [who, _rank_at(order, k) + 1], mine)
		var pick: int = left[0]
		if left.size() > 1:
			var keep := _use_aux(q)
			var want_id := _cpu_pick_die(q, left.map(func(i: int) -> String: return offer[i]))
			_rng = keep
			var want: int = left[0]
			for i: int in left:
				if offer[i] == want_id:
					want = i
					break
			var c := -1
			if _is_remote(q):
				c = int(await _get_dec(q, want, false))
			elif _is_auto(q):
				await get_tree().create_timer(0.9, false).timeout
				dr.show_pick(want)
				await get_tree().create_timer(0.6, false).timeout
				c = want
			else:
				_idle_begin()
				if _online:
					_draft_idle(dr, want)
				c = int(await dr.picked)
				_idle_end()
			if c < 0 or c >= offer.size() or taken.has(c):
				c = left[0]
			if not _is_remote(q):
				_put_dec(q, c)
			pick = c
		else:
			dr.show_pick(pick)
			await get_tree().create_timer(0.6, false).timeout
		taken[pick] = q
		q["rdie"] = offer[pick]
		dr.mark_taken(pick, who, _pawn_col(q))
		await get_tree().create_timer(0.45, false).timeout
	dr.set_turn(tr("Everyone has a die - roll on!"), false)
	shot_hint = "77_dice_this_round"
	await get_tree().create_timer(1.4, false).timeout
	dr.close()
	await get_tree().create_timer(0.25, false).timeout


## 온라인: 고를 시간이 지나면 대신 골라 줌
func _draft_idle(dr: Node, want: int) -> void:
	while is_inside_tree() and is_instance_valid(dr) and _idle_t0 > 0:
		if _idle_up():
			dr.picked.emit(want)
			return
		await get_tree().process_frame


func _die_icon(id: String) -> Texture2D:
	var path := "res://textures/ui/dice/%s.png" % id
	return load(path) if ResourceLoader.exists(path) else ITEM_TEX["dice"]


## 버튼 글: "큰 주사위 4~6", "도박 주사위 0 / 10", "짝수 주사위 2·4·6"
func _die_label(id: String) -> String:
	var vals: Array = RACE_DICE[id][1]
	var txt := ""
	if id == "skull":
		txt = "7·8·9 / -3"
	elif id in ["big", "small", "golden"]:
		txt = "%d~%d" % [vals[0], vals[-1]]
	elif id == "gamble":
		txt = "0 / 10"
	else:
		txt = "·".join(vals.map(func(x: int) -> String: return str(x)))
	return "%s  %s" % [tr(String(RACE_DICE[id][0])), txt]


## CPU: 결승이 가까우면 딱 맞출 수 있는 주사위, 아니면 많이 가는 주사위 (난이도별)
func _cpu_pick_die(p: Dictionary, left_ids: Array) -> String:
	var lv := _cpu_level(p)
	if lv == 0 and _rng.randf() < 0.6:
		return left_ids[_rng.randi() % left_ids.size()]
	var togo := int(_dist.get(int(p["tile"]), 99))
	var lead := true
	for q in _rivals(p):
		if int(_dist.get(int(q["tile"]), 99)) < togo:
			lead = false
	var best: String = left_ids[0]
	var bs := -INF
	for id: String in left_ids:
		var vals: Array = RACE_DICE[id][1]
		var sc := 0.0
		# 기본 주사위 1~6 과 합친 값으로 따짐
		for v: int in vals:
			for b in range(1, 7):
				var t := v + b
				if togo > 12:
					sc += t
				elif t == togo or b == togo or v == togo:
					sc += togo + 8.0
				elif t < togo:
					sc += t
				if id == "golden":
					sc += 0.45 * t      # 동전도 받음
		sc /= float(vals.size() * 6)
		# 어려움: 앞서면 고르게 나오는 쪽, 뒤처지면 도박 · 해골도 좋아함
		if lv == 2 and id in ["gamble", "skull"]:
			sc += -1.0 if lead else 1.5
		if lv == 1:
			sc += _rng.randf_range(-0.8, 0.8)
		if sc > bs:
			bs = sc
			best = id
	return best


## 기본 주사위와 미니게임 주사위를 같이 굴림 (면 k 에 숫자 vals[(k-1) % 개수] · tools/make_race_dice.py)
##   그물 · 황금 주사위 아이템은 기본 주사위에만 걸림
func _roll_show(p: Dictionary, n: int) -> void:
	p.erase("bonus")
	p.erase("pair_roll")
	if not _pair:
		await _dice.roll_to(clampi(n, 1, 6))
		return
	var vals: Array = RACE_DICE[String(p["rdie"])][1]
	var k := _rng.randi() % vals.size()
	if rig_bonus_face >= 0:
		k = rig_bonus_face % vals.size()
	p["bonus"] = int(vals[k])
	_dice2.roll_to(k + 1)
	await _dice.roll_to(clampi(n, 1, 6))


var rig_bonus_face := -1      ## 점검용: 0 이상이면 미니게임 주사위가 이 면으로


## 두 주사위 합치기: "4 + 9" 를 잠깐 보여 준 뒤 합
func _bonus_sum(p: Dictionary, n: int) -> int:
	if not p.has("bonus"):
		return n
	var b := int(p["bonus"])
	p.erase("bonus")
	p["pair_roll"] = [n, b]
	_steps_label.text = "%d %s %d" % [n, "-" if b < 0 else "+", absi(b)]
	_steps_label.visible = true
	_pop(_steps_label)
	shot_hint = "78_two_dice"
	await get_tree().create_timer(0.8, false).timeout
	return n + b


## 주사위 뒤: 관문 검사 (못 건너면 0칸) · 등대 계단
func _after_roll(p: Dictionary, n: int) -> int:
	# 황금 주사위: 주사위 합만큼 동전
	if String(p.get("rdie", "")) == "golden" and n > 0:
		_steps_label.text = str(n)
		await _coin_fx(p, n)
		_add_coins(p, n)
	# 등대 앞: 합이 안 맞아도 주사위 하나가 남은 칸과 딱 맞으면 그걸로 들어감 (합은 최소 2 라 1칸 앞에서 갇히지 않게)
	var pr: Array = p.get("pair_roll", [])
	p.erase("pair_roll")
	if n != int(_dist.get(int(p["tile"]), 9999)) and int(_dist.get(int(p["tile"]), 9999)) in pr:
		n = int(_dist[int(p["tile"])])
	if n == 0:
		p["gate_fail"] = true      # 합이 0: 제자리 (칸 효과도 없음)
		return 0
	if n < 0:      # 해골 주사위: 합이 마이너스면 그만큼 뒤로
		_steps_label.text = str(n)
		_steps_label.visible = true
		_pop(_steps_label)
		Audio.play("remove")
		await get_tree().create_timer(0.6, false).timeout
		_dice.hide_dice()
		_steps_label.visible = false
		p["moved_back"] = true
		if await _push_back(p, -n) == 0:
			p["gate_fail"] = true      # 출발 칸이라 더 못 물러남
		return 0
	if p.has("at_gate"):
		var g := int(p["at_gate"])
		var kind := String(world.spaces[g]["kind"])
		var ok := _gate_ok(kind, n)
		_steps_label.text = str(n)
		_steps_label.visible = true
		if ok:
			p.erase("at_gate")
			p["gate_ok"] = g
			Audio.play("add")
			shot_hint = "78_gate_pass"
			await get_tree().create_timer(0.45, false).timeout      # (상황 알림 문구는 뺌)
		else:
			p["gate_fail"] = true
			shot_hint = "79_gate_fail"
			Audio.play("remove")
			await get_tree().create_timer(0.45, false).timeout      # (상황 알림 문구는 뺌)
			return 0
	# 등대 계단: 결승까지 남은 칸보다 크게 나오면 이번 차례는 못 감
	var left := int(_dist.get(int(p["tile"]), 9999))
	if rig_exact_goal > 0:
		n = rig_exact_goal
	if left < 9999 and n > left:
		_steps_label.text = str(n)
		_steps_label.visible = true
		shot_hint = "82_lighthouse_stairs"
		Audio.play("remove")
		await _rule_card(tr("LIGHTHOUSE STAIRS"), tr("Your total, or either die on its own, must match the tiles left.\nRoll too high and you stay where you are this turn."), 2.6)
		p["gate_fail"] = true      # 제자리: 서 있던 칸 효과가 또 나지 않게
		return 0
	return n


## 흔들다리 앞에서 다리로 나서기 직전: 판정 주사위 (이동과 상관없음). 5 이상이면 통과, 아니면 떨어짐
var rig_exact_goal := 0      ## 점검용: 0 이 아니면 주사위 합을 이 값으로 (등대 계단)
var rig_bridge_roll := 0      ## 점검용: 0 이 아니면 판정 주사위를 이 값으로


func _before_step(p: Dictionary, nxt: int) -> bool:
	var here := int(p["tile"])
	if String(world.spaces[here]["kind"]) != "gate_cliff" or nxt == here:
		return true
	if not (world.spaces[here].get("next", []) as Array).has(nxt):
		return true      # 뒤로 가는 길이면 판정 없음
	var node: Node3D = p["node"]
	# 말과 그 위 주사위가 함께 보이게: 조금 멀리서, 말 머리 위쪽을 봄
	var cdir := _closeup_dir(p)
	var cside := Vector3(cdir.z, 0, -cdir.x)
	_follow = null
	_cinematic(node.position + cdir * 6.2 + cside * 2.0 + Vector3(0, 3.0, 0), node.position + Vector3(0, 1.9, 0), 1.0, 0.45)
	await get_tree().create_timer(0.45, false).timeout
	shot_hint = "81_bridge_check"
	await _rule_card(tr("HANGING BRIDGE"), tr("Roll the die once more: 5 or more to pass. No extra moves."), 2.8)      # 굴리기 전에 규칙 안내 (아이템 카드 모양)
	_pair = false
	_dice.set_skin("")
	_dice.show_at(node.position + Vector3(0, DICE_H, 0))
	await get_tree().create_timer(0.35, false).timeout
	var m := _rng.randi_range(1, 6)
	if rig_bridge_roll > 0:
		m = rig_bridge_roll
	Audio.play("dice_shake")
	await _dice.roll_to(m)
	Audio.play("dice_land")
	await get_tree().create_timer(0.5, false).timeout
	_dice.hide_dice()
	if _counts(p):
		Feats.add("bridge" if m >= 5 else "fall")
	if m >= 5:
		Audio.play("add")
		shot_hint = "78_gate_pass"
		await _end_cine(0.3)
		if _cam_follow_ok(p):
			_follow = node
		return true
	p["gate_fail"] = true
	shot_hint = "79_gate_fail"
	await _bridge_whirlpool(p, here)
	return false


## 흔들다리 실패: 다리 한가운데까지 걸어감 → 다리가 점점 크게 흔들림 → 말이 균형을 잃고 협곡 물로 떨어짐
## → 갈림길 칸에서 물 소용돌이로 솟아오름
func _bridge_whirlpool(p: Dictionary, gate: int) -> void:
	var node: Node3D = p["node"]
	var start: Vector3 = node.position
	var gp: Vector3 = world.spaces[gate]["base"]
	var br: Dictionary = {}
	var best := 4.0
	for b2 in world.bridges:
		var da: Vector3 = b2["a"]
		var db: Vector3 = b2["b"]
		var d := minf(Vector2(da.x - gp.x, da.z - gp.z).length(), Vector2(db.x - gp.x, db.z - gp.z).length())
		if d < best:
			best = d
			br = b2
	var sway: Node3D = br.get("sway", null)
	var mid := start
	var axis := Vector3(0, 0, 1)
	var side := Vector3(1, 0, 0)
	if sway:
		var a0: Vector3 = br["a"]
		var b0: Vector3 = br["b"]
		var near_a := Vector2(a0.x - gp.x, a0.z - gp.z).length() < Vector2(b0.x - gp.x, b0.z - gp.z).length()
		var far: Vector3 = b0 if near_a else a0
		mid = start.lerp(Vector3(far.x, start.y, far.z), 0.45)
		axis = (Vector3(far.x, 0, far.z) - Vector3(start.x, 0, start.z)).normalized()
		side = Vector3(axis.z, 0, -axis.x)
		# 카메라 놓을 옆: 땅이 낮은 쪽 (높은 단 절벽 속에 카메라가 박히지 않게)
		var c1 := mid + side * 6.0
		var c2 := mid - side * 6.0
		if world.ground_height(c2.x, c2.z) < world.ground_height(c1.x, c1.z):
			side = -side
		node.look_at(Vector3(far.x, node.position.y, far.z), Vector3.UP)
	# 1. 다리 옆 카메라 · 다리 한가운데까지 걸어감 (삐걱)
	_follow = null
	var cam_pos := mid + side * 6.0 - axis * 1.5 + Vector3(0, 2.6, 0)
	_cinematic(cam_pos, mid + Vector3(0, -0.6, 0), 1.0, 0.6)
	await get_tree().create_timer(0.6, false).timeout
	Audio.play("creak")
	var tw := create_tween()
	tw.tween_property(node, "position", mid, 1.1).set_trans(Tween.TRANS_SINE)
	await tw.finished
	# 2. 다리가 점점 크게 흔들림 (말도 다리와 함께 기울어짐)
	var piv: Vector3 = br.get("pivot", mid + Vector3(0, 0.75, 0))
	var off := mid - piv
	var tilt := [0.0]
	# 마지막에 카메라 반대쪽(협곡 쪽)으로 기울어 떨어지게: 그쪽으로 기우는 각도 부호
	var lean := 1.0 if (Basis(axis, 0.4) * Vector3.DOWN).dot(-side) > 0.0 else -1.0
	var sway_fn := func(t: float) -> void:
		var amp := lerpf(0.1, 0.32, t)
		var ang := sin(t * TAU * 3.0) * amp
		if t > 0.83:
			ang = lerpf(sin(0.83 * TAU * 3.0) * lerpf(0.1, 0.32, 0.83), 0.45 * lean, (t - 0.83) / 0.17)      # 마지막엔 크게 한쪽으로
		tilt[0] = ang
		var bs := Basis(axis, ang)
		if sway:
			sway.basis = bs
		node.position = piv + bs * off
		node.rotation.z = 0.0
		node.basis = Basis(axis, ang) * Basis(Vector3.UP, atan2(axis.x, axis.z) + PI) * Basis.from_scale(Vector3.ONE * PAWN_SCALE)
	Audio.play("creak")
	var ts := create_tween()
	ts.tween_method(sway_fn, 0.0, 1.0, 2.2).set_trans(Tween.TRANS_LINEAR)
	get_tree().create_timer(0.9, false).timeout.connect(func() -> void: Audio.play("creak"))
	await ts.finished
	# 3. 균형을 잃고 기운 쪽으로 미끄러져 협곡 물로 떨어짐
	var from := node.position
	var land := from - side * 1.4
	land.y = maxf(world.ground_height(land.x, land.z), world.WATER_Y)
	Audio.play("whoosh")
	# 카메라는 그 자리에서 고개만 숙여 떨어지는 말과 협곡 물을 따라봄
	_cinematic(cam_pos, Vector3(land.x, lerpf(land.y, from.y, 0.35), land.z), 1.0, 0.7)
	var tf := create_tween().set_parallel(true)
	tf.tween_method(func(t: float) -> void:
		var q := from.lerp(land, t)
		q.y = lerpf(from.y, land.y, t * t) + sin(t * PI) * 0.6
		node.position = q, 0.0, 1.0, 0.85)
	tf.tween_property(node, "rotation:x", node.rotation.x + TAU * 1.25, 0.85)
	# 다리는 천천히 제자리로
	if sway:
		tf.tween_property(sway, "basis", Basis(), 1.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.85, false).timeout
	world.water_splash(Vector3(land.x, land.y, land.z))
	Audio.play("splash")
	node.visible = false
	await get_tree().create_timer(0.7, false).timeout
	node.basis = Basis.from_scale(Vector3.ONE * PAWN_SCALE * 0.3)
	# 3. 갈림길로 (지나온 길에서 가장 가까운 갈림길)
	var tr_l: Array = p.get("trail", [int(p["tile"])])
	var k := tr_l.size() - 1
	while k > 0 and String(world.spaces[int(tr_l[k])]["kind"]) != "junction":
		k -= 1
	var dest := int(tr_l[k])
	_follow = null
	# 카메라가 다리에서 갈림길 칸으로 미끄러지듯 옮겨감 (섬 전체로 멀어지지 않게)
	var dp: Vector3 = world.spaces[dest]["pos"]
	var cam_off := (start - dp)
	cam_off.y = 0.0
	cam_off = cam_off.normalized() if cam_off.length() > 0.1 else Vector3(0, 0, 1)
	_cinematic(dp + cam_off * 4.6 + Vector3(0, 3.4, 0), dp + Vector3(0, 0.6, 0), 1.0, 1.0)
	await _banner(tr("MOVING BACK TO THE FORK"), "", 0.7)
	p["tile"] = dest
	p["prev"] = -1
	p["trail"] = tr_l.slice(0, k + 1)
	p.erase("at_gate")
	p.erase("gate_ok")
	_update_togo(p)
	var spot := _spot_on(dest, p)
	var wp2 := world.open_whirlpool(spot, 1.5)
	Audio.play("bubbles")
	await get_tree().create_timer(0.4, false).timeout
	Audio.play("splash")
	node.position = spot + Vector3(0, -1.4, 0)
	node.rotation.y = 0.0
	node.visible = true
	var t2 := create_tween().set_parallel(true)
	t2.tween_property(node, "position", spot + Vector3(0, 0.6, 0), 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t2.tween_property(node, "scale", Vector3.ONE * PAWN_SCALE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t2.tween_property(node, "rotation:y", TAU * 2.0, 0.5)
	await t2.finished
	world.close_whirlpool(wp2)
	var t3 := create_tween()
	t3.tween_property(node, "position", spot, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	await t3.finished
	node.rotation.y = 0.0
	Audio.play("dice_land")
	shot_hint = "79_gate_whirl"
	await get_tree().create_timer(0.4, false).timeout
	if _cam_follow_ok(p):
		_follow = node


func _gate_ok(kind: String, n: int) -> bool:
	match kind:
		"gate_tide":
			return n >= 4
		"gate_stairs":
			return n >= 6
	return true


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
	# 축하 장면 동안 상태창 · 경주 막대는 치워 둠
	for hud: Control in [_chips, _voyage, _race_bar, _my_pawn_btn, _emo_btn]:
		if is_instance_valid(hud):
			create_tween().tween_property(hud, "modulate:a", 0.0, 0.35)
	if bool(w.get("finished", false)):
		shot_hint = "71_race_finish"
		await _finish_ceremony(w)
		await _serious_banner(tr("FINISH LINE!"), tr("%s REACHED THE LIGHTHOUSE") % tr(String(w["name"])), "", HudStyle.BRASS, 1.6)
		# 연출이 끝나도 우승한 말을 계속 보게 (안 그러면 마지막에 보던 곳으로 화면이 휙 튐)
		_focus = (w["node"] as Node3D).position
		_zoom = 1.6
		await _end_cine(0.6)
	elif bool(w.get("coin_win", false)):
		shot_hint = "72_race_coins"
		await _closeup(w, 0.6)
		Audio.play("coins")
		await _serious_banner(tr("TREASURE HAUL!"), tr("%s COLLECTED %d COINS") % [tr(String(w["name"])), Rules.RACE_COIN_GOAL], "", HudStyle.BRASS, 1.6)
		await _end_cine(0.4)


## 결승 도착 연출: 카메라가 말 둘레를 돌고, 말은 콩콩 뛰며 환호, 등대 불이 켜지고 꽃종이가 터짐
var _orbit_c := Vector3.ZERO
var _orbit_r := 5.6
var _orbit_h := 1.6


func _finish_ceremony(w: Dictionary) -> void:
	var node: Node3D = w["node"]
	Engine.time_scale = 1.0      # CPU 가 빨리 감기 중이어도 우승 장면은 제 속도로
	_follow = null
	var c := node.position + Vector3(0, 1.1, 0)
	_orbit_c = c
	# 등대가 말 뒤로 보이는 쪽에서 시작
	var lh: Vector3 = world.lh_top if world.lh_top.x != INF else c + Vector3(0, 6, -4)
	var away := c - lh
	away.y = 0.0
	if away.length() < 0.1:
		away = Vector3(0, 0, 1)
	var a0 := atan2(away.z, away.x)
	_orbit_r = 6.4
	_orbit_h = 1.2
	_orbit_set(a0 + 0.55)
	_cinematic(_cine_xf.origin, c, 1.0, 0.9)
	await get_tree().create_timer(0.7, false).timeout
	# 말이 등대 쪽 반대 (카메라 쪽) 를 봄
	var look := Vector3(cos(a0), 0, sin(a0))
	node.rotation.y = atan2(look.x, look.z)
	Audio.stop_music(0.5)
	Audio.play("race_victory")
	Audio.play("popper")
	world.lighthouse_celebrate(1.4)
	# 카메라: 천천히 돌면서 살짝 올라감
	var orbit := create_tween().set_parallel(true)
	orbit.tween_method(_orbit_set, a0 + 0.55, a0 - 0.6, 4.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	orbit.tween_property(self, "_orbit_h", 3.0, 4.6).set_trans(Tween.TRANS_SINE)
	# 꽃종이
	_confetti(node.position + Vector3(0, 1.4, 0), _pawn_col(w))
	# 콩콩 뛰기 (두 번째 · 네 번째는 한 바퀴 돌며)
	var y0 := node.position.y
	for k in 5:
		var up := 1.15 if k % 2 == 1 else 0.85
		var t := create_tween()
		t.tween_property(node, "scale", Vector3(0.9, 1.12, 0.9) * PAWN_SCALE, 0.06)
		t.tween_property(node, "position:y", y0 + up, 0.24).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		t.parallel().tween_property(node, "scale", Vector3.ONE * PAWN_SCALE, 0.18)
		if k % 2 == 1:
			t.parallel().tween_property(node, "rotation:y", node.rotation.y + TAU, 0.44).set_trans(Tween.TRANS_CUBIC)
		t.tween_property(node, "position:y", y0, 0.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		t.tween_property(node, "scale", Vector3(1.18, 0.8, 1.18) * PAWN_SCALE, 0.06)
		t.tween_property(node, "scale", Vector3.ONE * PAWN_SCALE, 0.14).set_trans(Tween.TRANS_BACK)
		await t.finished
		if k == 2:
			Audio.play("popper")
			_confetti(node.position + Vector3(0, 1.4, 0), _pawn_col(w))
	await orbit.finished
	# 마지막: 뒤로 물러나며 등대 꼭대기까지 보이게
	var back := Vector3(cos(a0), 0, sin(a0))
	var side := Vector3(-back.z, 0, back.x)
	var end_from := c + back * 12.0 + side * 4.0 + Vector3(0, 8.0, 0)
	var end_at := c.lerp(lh, 0.4) if world.lh_top.x != INF else c
	var t2 := create_tween()
	var xf0 := _cine_xf
	t2.tween_method(func(v: float) -> void:
		var o := xf0.origin.lerp(end_from, v)
		var tgt := c.lerp(end_at, v)
		_cine_xf = Transform3D(Basis.looking_at(tgt - o, Vector3.UP), o), 0.0, 1.0, 2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await t2.finished


func _orbit_set(a: float) -> void:
	var o := _orbit_c + Vector3(cos(a) * _orbit_r, _orbit_h, sin(a) * _orbit_r)
	_cine_xf = Transform3D(Basis.looking_at(_orbit_c - o, Vector3.UP), o)


func _pawn_col(p: Dictionary) -> Color:
	var c = p.get("color", Color.WHITE)
	if c is Color:
		return c
	return GameState.PALETTE[int(c) % GameState.PALETTE.size()]


## 꽃종이: 말 색 · 금색 · 흰색 종잇조각이 위로 터졌다가 팔랑이며 떨어짐
func _confetti(at: Vector3, col: Color) -> void:
	for cc: Color in [col, Color(0.95, 0.78, 0.35), Color(0.96, 0.95, 0.9)]:
		var pt := CPUParticles3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.09, 0.14)
		var m := StandardMaterial3D.new()
		m.albedo_color = cc
		m.roughness = 0.6
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		q.material = m
		pt.mesh = q
		pt.amount = 70
		pt.one_shot = true
		pt.explosiveness = 0.92
		pt.lifetime = 3.2
		pt.direction = Vector3.UP
		pt.spread = 38.0
		pt.initial_velocity_min = 6.0
		pt.initial_velocity_max = 10.0
		pt.gravity = Vector3(0, -5.5, 0)
		pt.damping_min = 2.2
		pt.damping_max = 3.4
		pt.angular_velocity_min = -540.0
		pt.angular_velocity_max = 540.0
		pt.particle_flag_rotate_y = true
		pt.angle_min = 0.0
		pt.angle_max = 360.0
		pt.position = at
		add_child(pt)
		pt.emitting = true
		get_tree().create_timer(4.0, false).timeout.connect(pt.queue_free)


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
	if _bananas.has(tile) and int(_bananas[tile]) != int(p["slot"]):
		_bananas.erase(tile)
		p["slip"] = tile
		return true
	# 관문: 처음 닿으면 여기서 멈춤 (다음 차례에 조건을 맞춰야 건넘)
	var gk := String(world.spaces[tile]["kind"])
	if GATES.has(gk) and gk != "gate_cliff" and int(p.get("gate_ok", -1)) != tile:      # 흔들다리는 멈추지 않고 건너기 직전 판정
		p["at_gate"] = tile
		return true
	if tile == _goal and not _game_over:
		p["finished"] = true
		_game_over = true
		_winner = p
		return true
	return false


## CPU 갈림길: 대개 도착점에 가까운 쪽 (가끔은 동전 · 상점이 많은 쪽으로)
## 차례 시작: 주사위를 굴릴지, 이번 차례를 상점에 쓸지 고름 (상점을 고르면 이동 없음)
func _pre_turn(p: Dictionary) -> bool:
	if not _can_shop(p):
		return false      # 살 수 있는 게 없으면 묻지 않고 바로 주사위
	var keep := _use_aux(p)
	var cpu_shop := _cpu_wants_shop(p)
	_rng = keep
	if _is_auto(p) and not cpu_shop:
		_put_dec(p, 0)
		return false      # CPU 가 주사위를 고르면 창 없이 바로
	shot_hint = "83_roll_or_shop"
	var c := await _ask(p, tr("ROLL OR SHOP"), tr("Roll the dice and move, or spend this turn at the shop.\nIf you shop, you don't move this turn."),
		[tr("ROLL THE DICE"), tr("SHOP")], 1 if cpu_shop else 0, null)
	if c != 1:
		return false
	p["shopped"] = true
	await _open_shop(p)
	await get_tree().create_timer(0.3, false).timeout
	return true


func _cheapest_price() -> int:
	var lo := 9999
	for id in _item_pool():
		lo = mini(lo, int(Rules.ITEMS[id]["price"]) * maxi(shop_price_mult, 1))
	return lo


func _can_shop(p: Dictionary) -> bool:
	return (p.get("items", []) as Array).size() < Rules.BAG_SIZE and int(p["coins"]) >= _cheapest_price()


## CPU: 상점에 갈지 (난이도별)
func _cpu_wants_shop(p: Dictionary) -> bool:
	if OS.is_debug_build() and OS.get_environment("FORCE_SHOP") != "":
		return true     # 점검용
	var lv := _cpu_level(p)
	var coins := int(p["coins"])
	var items: Array = p.get("items", [])
	var left := int(_dist.get(int(p["tile"]), 99))
	var gold := int(Rules.ITEMS["golden_dice"]["price"]) * maxi(shop_price_mult, 1)
	match lv:
		0:
			return _rng.randf() < 0.15
		1:
			if left <= 8 and coins >= gold and not "golden_dice" in items:
				return _rng.randf() < 0.5
			return items.is_empty() and coins >= 18 and _rng.randf() < 0.25
		_:
			# 어려움: 동전 우승이 가까우면 아낌. 결승 앞에서는 황금 주사위 (딱 맞는 숫자)
			if coins >= Rules.RACE_COIN_GOAL - 12:
				return false
			if left <= 8 and left > 1 and coins >= gold and not "golden_dice" in items:
				return true
			return items.is_empty() and coins >= 20 and left > 14


## CPU 가 상점에서 사고 싶은 것 (해변 레이스)
func _cpu_shop_wants(p: Dictionary) -> Array:
	var out := []
	var items: Array = p.get("items", [])
	var left := int(_dist.get(int(p["tile"]), 99))
	if left <= 8 and not "golden_dice" in items:
		out.append("golden_dice")
	var ahead := false
	for q in _rivals(p):
		if int(_dist.get(int(q["tile"]), 99)) < left:
			ahead = true
	if ahead and not "net" in items:
		out.append("net")
	if not "dice" in items:
		out.append("dice")
	for q in _rivals(p):
		if not (q.get("items", []) as Array).is_empty() and not "pirate_hook" in items:
			out.append("pirate_hook")
			break
	return out


## CPU 갈림길: 쉬움은 아무 데나, 보통은 대개 짧은 길, 어려움은 흔들다리 위험까지 따져 고름
func _cpu_pick_path(p: Dictionary, opts: Array) -> int:
	var lv := _cpu_level(p)
	if lv == 0 and _rng.randf() < 0.7:
		return int(opts[_rng.randi() % opts.size()])
	var best: int = opts[0]
	var bd := 99999.0
	for o in opts:
		var d := float(_dist.get(int(o), 9999))
		if lv == 2 and _path_has_bridge(int(o)):
			d += 7.0      # 흔들다리는 5 이상 (1/3) 이어야 통과, 떨어지면 갈림길로 되돌아옴
		if d < bd:
			bd = d
			best = int(o)
	if lv == 1 and _rng.randf() < 0.3:
		return int(opts[_rng.randi() % opts.size()])
	return best


## 이 칸에서 다음 갈림길까지 가는 길에 흔들다리가 있나
func _path_has_bridge(start: int) -> bool:
	var t := start
	for k in 24:
		if String(world.spaces[t]["kind"]) == "gate_cliff":
			return true
		var nx: Array = world.spaces[t].get("next", [])
		if nx.size() != 1:
			return false
		t = int(nx[0])
	return false


## CPU 가 상대를 고를 때 (난이도별). progress: 결승에 가까운 사람, coins: 동전 많은 사람
func _cpu_target(p: Dictionary, cands: Array, by: String) -> int:
	var lv := _cpu_level(p)
	if lv == 0 and _rng.randf() < 0.75:
		return _rng.randi() % cands.size()      # 쉬움: 대개 아무나
	if lv == 1 and _rng.randf() < 0.35:
		return _rng.randi() % cands.size()      # 보통: 가끔 아무나
	var best := 0
	for k in cands.size():
		if by == "progress":
			# 결승까지 남은 칸이 적은 사람 (같으면 동전 많은 사람)
			var a := int(_dist.get(int(cands[k]["tile"]), 9999))
			var b := int(_dist.get(int(cands[best]["tile"]), 9999))
			if a < b or (a == b and int(cands[k]["coins"]) > int(cands[best]["coins"])):
				best = k
		else:
			if int(cands[k].get(by, 0)) > int(cands[best].get(by, 0)):
				best = k
	return best


## 모래성 대결: 원하는 상대와 주사위 대결 → 이기면 3칸 앞, 진 쪽은 3칸 뒤 (같으면 무승부)
func _duel(p: Dictionary) -> void:
	var cands := _rivals(p)
	if cands.is_empty():
		return
	await _closeup(p, 0.4)
	await _rule_card(tr("SANDCASTLE DUEL"), tr("Challenge a rival to a dice duel!"), 1.5)
	var q: Dictionary = await _pick_player(p, cands, tr("Who do you challenge?"), "progress")
	shot_hint = "82_duel"
	var rolls := []
	for who in [p, q]:
		var node: Node3D = who["node"]
		_follow = null
		_move_camera(node.position + Vector3(0, 1.0, 0), 1.2, 0.5)
		await get_tree().create_timer(0.5, false).timeout
		_pair = false
		_dice.set_skin("")
		_dice.show_at(node.position + Vector3(0, DICE_H, 0))
		await get_tree().create_timer(0.3, false).timeout
		var v := _rng.randi_range(1, 6)
		Audio.play("dice_shake")
		await _dice.roll_to(v)
		Audio.play("dice_land")
		_float_text(who, str(v), GOLD, ITEM_TEX["dice"])
		rolls.append(v)
		await get_tree().create_timer(0.5, false).timeout
		_dice.hide_dice()
	if int(rolls[0]) == int(rolls[1]):
		await get_tree().create_timer(0.45, false).timeout      # (상황 알림 문구는 뺌)
		await _end_cine(0.3)
		return
	var win: Dictionary = p if int(rolls[0]) > int(rolls[1]) else q
	var lose: Dictionary = q if win == p else p
	await get_tree().create_timer(0.45, false).timeout      # (상황 알림 문구는 뺌)
	await _push_back(lose, Rules.RACE_WAVE_BACK)
	await _race_move(win, Rules.RACE_CURRENT)
	await _end_cine(0.3)


## 갈매기 택시: 꼴찌가 밟으면 1등 바로 뒤 칸으로 날아감. 꼴찌가 아니면 갈매기가 조개를 물어다 줌 (+3 동전)
func _gull(p: Dictionary) -> void:
	await _closeup(p, 0.4)
	shot_hint = "83_gull"
	var racers := []
	for q in _pawns:
		if not bool(q.get("finished", false)):
			racers.append(q)
	var last := true
	var leader: Dictionary = p
	for q in racers:
		if to_goal(q) > to_goal(p):
			last = false
		if to_goal(q) < to_goal(leader):
			leader = q
	if not last or leader == p:
		Audio.play("add")
		await get_tree().create_timer(0.45, false).timeout      # (상황 알림 문구는 뺌)
		_add_coins(p, 3)
		await _end_cine(0.3)
		return
	var tr_l: Array = leader.get("trail", [int(leader["tile"])])
	var dest := int(tr_l[tr_l.size() - 2]) if tr_l.size() >= 2 else int(leader["tile"])
	await get_tree().create_timer(0.45, false).timeout      # (상황 알림 문구는 뺌)
	Audio.play("whoosh")
	await _warp_to(p, dest)
	p["trail"] = tr_l.slice(0, maxi(tr_l.size() - 1, 1))
	p.erase("at_gate")
	p.erase("gate_ok")
	p["prev"] = -1
	_update_togo(p)
	await _end_cine(0.3)


## 코코넛 나무: 주사위를 한 번 굴려 나온 수만큼 동전 (코코넛이 떨어지며 동전이 쏟아짐)
func _coconut(p: Dictionary) -> void:
	var node: Node3D = p["node"]
	var cdir := _closeup_dir(p)
	var cside := Vector3(cdir.z, 0, -cdir.x)
	_follow = null
	_cinematic(node.position + cdir * 6.2 + cside * 2.0 + Vector3(0, 3.0, 0), node.position + Vector3(0, 1.9, 0), 1.0, 0.45)
	await get_tree().create_timer(0.45, false).timeout
	shot_hint = "86_coconut"
	await _rule_card(tr("COCONUT TREE"), tr("Roll the die once more and get that many coins."), 2.4)
	_pair = false
	_dice.set_skin("")
	_dice.show_at(node.position + Vector3(0, DICE_H, 0))
	await get_tree().create_timer(0.35, false).timeout
	var n := _rng.randi_range(1, 6)
	Audio.play("dice_shake")
	await _dice.roll_to(n)
	Audio.play("dice_land")
	await get_tree().create_timer(0.45, false).timeout
	_dice.hide_dice()
	_drop_coconut(node.position)
	await get_tree().create_timer(0.5, false).timeout
	_coin_fx(p, n)
	_add_coins(p, n)
	await get_tree().create_timer(0.9, false).timeout
	await _end_cine(0.3)
	if _cam_follow_ok(p):
		_follow = node


## 위에서 코코넛 하나가 떨어져 통통 튀고 굴러감 (보이는 것만)
func _drop_coconut(at: Vector3) -> void:
	var c := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.2
	sm.height = 0.36
	c.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.36, 0.22, 0.1)
	mat.roughness = 0.9
	c.material_override = mat
	add_child(c)
	var side := Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6))
	c.position = at + side + Vector3(0, 6.0, 0)
	var ground := at.y + 0.18
	var t := create_tween()
	t.tween_property(c, "position:y", ground, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void: Audio.play("place"))
	t.tween_property(c, "position:y", ground + 0.5, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(c, "position:y", ground, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(c, "position:x", c.position.x + side.x * 1.2, 0.36)
	t.parallel().tween_property(c, "position:z", c.position.z + side.z * 1.2, 0.36)
	t.tween_interval(1.4)
	t.tween_property(c, "scale", Vector3.ONE * 0.01, 0.3)
	t.tween_callback(c.queue_free)


## 순풍 깃발: 바람이 등을 떠밀어 바로 3칸 앞으로
func _tailwind(p: Dictionary) -> void:
	await _closeup(p, 0.4)
	shot_hint = "87_tailwind"
	await _rule_card(tr("TAILWIND FLAG"), tr("A strong tailwind pushes you %d spaces forward.") % Rules.RACE_CURRENT, 2.2)
	Audio.play("whoosh")
	if world.has_method("_spray_at"):
		world._spray_at((p["node"] as Node3D).position, 10, 0.6, true)
	await _end_cine(0.3)
	await _race_move(p, Rules.RACE_CURRENT)


# ── 바나나 껍질 ──────────────────────────────────────────────
## 밟으면 앞뒤 BANANA_REACH 칸 안의 한 칸에 껍질을 숨김 (숨긴 사람 화면에만 보임).
## 다른 사람이 그 칸을 밟으면 (지나가는 길이어도) 그 자리에서 BANANA_SLIDE 칸 뒤로 미끄러지고 차례가 끝남
const BananaPeel := preload("res://scripts/world3d/banana_peel.gd")
const BANANA_REACH := 6
const BANANA_SLIDE := 4
var _bananas := {}            ## 칸 → 숨긴 사람 slot
var _banana_marks := {}       ## 칸 → 표시 (숨긴 사람 화면에만)


func _banana(p: Dictionary) -> void:
	await _closeup(p, 0.4)
	shot_hint = "89_banana"
	await _rule_card(tr("BANANA PEEL"), tr("Hide a banana peel on a space within %d spaces.\nThe first rival to step on it slides %d spaces back.") % [BANANA_REACH, BANANA_SLIDE], 3.0)
	await _end_cine(0.3)
	var spots := _banana_spots(p)
	if spots.is_empty():
		return
	var best := _banana_best(p, spots)
	if bool(p["cpu"]) and _cpu_level(p) == 0:
		best = int(spots[_rng.randi() % spots.size()])
	# 고를 수 있는 칸들이 한눈에 들어오게 물러섬
	var mine := _ctl(p) == "me"
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for t in spots:
		lo = lo.min(world.spaces[t]["pos"])
		hi = hi.max(world.spaces[t]["pos"])
	_follow = null
	if _cam_follow_ok(p):
		var z := clampf(Vector2(hi.x - lo.x, hi.z - lo.z).length() / 9.0, 2.6, 6.0)
		# 아래쪽 설명창에 칸이 가리지 않게 화면 위쪽으로 올려 담음
		_move_camera((lo + hi) * 0.5 + Vector3(0, 0, 1.7 * z).rotated(Vector3.UP, _view_yaw()), z, 0.8)
	await get_tree().create_timer(0.8, false).timeout
	var rings := []
	if mine:
		for t in spots:
			rings.append(_spot_ring(t))
	_pick_allowed = spots
	_pick_quick = true
	var t: int = await _pick_tile(p, tr("Pick a space to hide the banana peel."), best, "90_banana_pick", true, tr("%s IS HIDING A BANANA PEEL"))
	_pick_allowed = []
	_pick_quick = false
	for rg in rings:
		(rg as Node).queue_free()
	if not t in spots:
		t = best
	_bananas[t] = int(p["slot"])
	_banana_mark_off(t)      # 남이 숨겨 둔 자리에 겹쳐 놓으면 새 껍질이 됨
	if mine:
		_banana_marks[t] = _banana_mark(t)
		Audio.play("place")
	await get_tree().create_timer(1.1, false).timeout
	if _cam_follow_ok(p):
		_move_camera((p["node"] as Node3D).position + Vector3(0, 1.0, 0), _turn_zoom(1.6), 0.6)
		await get_tree().create_timer(0.6, false).timeout
		_follow = p["node"]


## 껍질을 놓을 수 있는 칸: 앞뒤 BANANA_REACH 칸 (출발 · 도착 · 관문 · 사람이 서 있는 칸 · 이미 내 껍질이 있는 칸은 빼고)
func _banana_spots(p: Dictionary) -> Array:
	var back := {}
	for i in world.spaces.size():
		for o in world.spaces[i].get("next", []):
			if not back.has(int(o)):
				back[int(o)] = []
			(back[int(o)] as Array).append(i)
	var out := []
	for ahead in [true, false]:
		var edge := [int(p["tile"])]
		for k in BANANA_REACH:
			var nxt := []
			for t in edge:
				for o in (world.spaces[t].get("next", []) if ahead else back.get(t, [])):
					if not int(o) in nxt:
						nxt.append(int(o))
			for t in nxt:
				if not t in out:
					out.append(t)
			edge = nxt
	var busy := _pawns.map(func(q: Dictionary) -> int: return int(q["tile"]))
	out = out.filter(func(t: int) -> bool:
		var kind := String(world.spaces[t]["kind"])
		return t != world.start_index and t != _goal and not GATES.has(kind) and not t in busy and int(_bananas.get(t, -1)) != int(p["slot"]))
	out.sort()
	return out


## 가장 많은 상대가 앞으로 지나갈 칸 (같으면 상대에게 가까운 쪽). 난수를 쓰지 않으므로 모든 PC 에서 같음
func _banana_best(p: Dictionary, spots: Array) -> int:
	var best := int(spots[0])
	var bs := -INF
	for t in spots:
		var sc := 0.0
		for q in _rivals(p):
			var at := int(q["tile"])
			for k in 14:
				var nx: Array = world.spaces[at].get("next", [])
				if nx.is_empty():
					break
				var go := int(nx[0])
				for o in nx:
					if int(_dist.get(int(o), 999)) < int(_dist.get(go, 999)):
						go = int(o)
				at = go
				if at == t:
					sc += 1.0 + (14 - k) * 0.03
					break
		if sc > bs:
			bs = sc
			best = int(t)
	return best


## 고를 수 있는 칸 둘레의 밝은 고리
func _spot_ring(t: int) -> MeshInstance3D:
	var r := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.96
	tm.outer_radius = 1.2
	tm.rings = 36
	tm.ring_segments = 6
	r.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.62, 0.05, 0.95)
	r.material_override = m
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.scale.y = 0.4
	r.position = (world.spaces[t]["pos"] as Vector3) + Vector3(0, 0.06, 0)
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.98
	cm.bottom_radius = 0.98
	cm.height = 0.01
	disc.mesh = cm
	var dm := m.duplicate() as StandardMaterial3D
	dm.albedo_color = Color(1.0, 0.7, 0.1, 0.4)
	disc.material_override = dm
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.add_child(disc)
	add_child(r)
	return r


## 내가 숨긴 껍질 (내 화면에만): 껍질 + 노란 고리 + 머리 위 표지
func _banana_mark(t: int) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	root.position = world.spaces[t]["pos"]
	var peel := BananaPeel.make()
	peel.scale = Vector3.ONE * 1.25
	peel.rotation.y = t * 1.3
	root.add_child(peel)
	var ring := _spot_ring(t)
	ring.reparent(root)
	var sg := Sprite3D.new()
	sg.texture = BoardWorld.ICONS["banana"]
	sg.pixel_size = 0.9 / maxf(1.0, sg.texture.get_width())
	sg.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sg.modulate = Color(1.0, 0.86, 0.3)
	sg.no_depth_test = true
	sg.render_priority = 4
	sg.position.y = 2.3
	root.add_child(sg)
	var tw := root.create_tween().set_loops()
	tw.tween_property(sg, "position:y", 2.5, 0.8).set_trans(Tween.TRANS_SINE)
	tw.tween_property(sg, "position:y", 2.3, 0.8).set_trans(Tween.TRANS_SINE)
	return root


func _banana_mark_off(t: int) -> void:
	if _banana_marks.has(t):
		if is_instance_valid(_banana_marks[t]):
			(_banana_marks[t] as Node).queue_free()
		_banana_marks.erase(t)


## 껍질을 밟음: 발이 하늘로 → 벌렁 넘어진 채 빙글빙글 뒤로 미끄러짐 → 벌떡
func _banana_slip(p: Dictionary) -> void:
	var tile := int(p["slip"])
	p.erase("slip")
	_banana_mark_off(tile)
	shot_hint = "91_banana_slip"
	var node: Node3D = p["node"]
	var peel := BananaPeel.make()
	peel.scale = Vector3.ONE * 1.25
	add_child(peel)
	peel.position = node.position + Vector3(0, 0.02, 0)
	await _closeup(p, 0.35, 1.25)
	Audio.play("whoosh")
	# 껍질은 앞으로 튀어 날아감
	var fly := _path_heading(int(p["tile"]))
	if fly.length() < 0.1:
		fly = Vector3(0, 0, -1)
	fly = fly.normalized()
	var p0 := peel.position
	var tp := create_tween()
	tp.tween_method(func(f: float) -> void:
		peel.position = p0 + fly * 4.2 * f + Vector3(0, 5.2 * f * (1.0 - f), 0)
		peel.rotation = Vector3(sin(f * 9.0) * 0.7, f * 11.0, sin(f * 7.0) * 0.6), 0.0, 1.0, 0.75)      # 노란 겉이 보이게 팽이처럼
	tp.tween_property(peel, "scale", Vector3.ONE * 0.01, 0.2)
	tp.tween_callback(peel.queue_free)
	# 발이 하늘로: 뒤로 벌렁
	var rot0 := node.rotation
	var back := -fly
	var axis := Vector3.UP.cross(back).normalized()
	var base := Basis.from_euler(rot0)
	var sc := node.scale
	var lie := func(f: float, spin: float) -> void:
		node.basis = Basis(Vector3.UP, spin) * Basis(axis, f * 1.35) * base * Basis.from_scale(sc)
	var y0 := node.position.y
	var tw := create_tween()
	tw.tween_method(func(f: float) -> void:
		lie.call(f, 0.0)
		node.position.y = y0 + sin(f * PI) * 0.9 + f * 0.3, 0.0, 1.0, 0.34)
	await tw.finished
	Audio.play("thud")
	_shake_camera(0.18, 0.25)
	if _cam_follow_ok(p):
		_move_camera(node.position + Vector3(0, 1.0, 0), _turn_zoom(1.5), 0.25)
	await _end_cine(0.3)
	if _cam_follow_ok(p):
		_follow = node
	# 지나온 길을 따라 주르륵
	var trail: Array = p.get("trail", [])
	var pts := [node.position]
	for k in BANANA_SLIDE:
		if trail.size() <= 1:
			break
		trail.pop_back()
		p["prev"] = -1
		p["tile"] = int(trail.back())
		p.erase("at_gate")
		p.erase("gate_ok")
		pts.append(_spot_on(int(p["tile"]), p) + Vector3(0, 0.3, 0))
	if pts.size() > 1:
		Audio.play("whoosh")
		var ts := create_tween()
		var n := pts.size() - 1
		ts.tween_method(func(f: float) -> void:
			var k := mini(int(f * n), n - 1)
			var u := f * n - k
			node.position = (pts[k] as Vector3).lerp(pts[k + 1], u)
			lie.call(1.0, f * TAU * 2.0), 0.0, 1.0, 0.24 * n + 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		await ts.finished
	_update_togo(p)
	await get_tree().create_timer(0.35, false).timeout
	# 벌떡
	var y1 := node.position.y - 0.3
	var tu := create_tween()
	tu.tween_method(func(f: float) -> void:
		lie.call(1.0 - f, 0.0)
		node.position.y = y1 + 0.3 * (1.0 - f) + sin(f * PI) * 0.5, 0.0, 1.0, 0.3)
	await tu.finished
	node.rotation = rot0
	node.scale = sc
	node.position.y = y1
	Audio.play("step")
	_squash(node)
	await get_tree().create_timer(0.35, false).timeout


func _sync_more() -> Dictionary:
	var m := super()
	m["bananas"] = _bananas.duplicate()
	m["coin_mods"] = _coin_mods.duplicate(true)
	return m


func _apply_more(m: Dictionary) -> void:
	super(m)
	if m.has("coin_mods") and var_to_str(m["coin_mods"]) != var_to_str(_coin_mods):
		print("BFIX coin_mods")
		_coin_mods = (m["coin_mods"] as Dictionary).duplicate(true)
	var b: Dictionary = m.get("bananas", {})
	if var_to_str(b) == var_to_str(_bananas):
		return
	print("BFIX bananas %s<-%s" % [_bananas, b])
	_bananas = b.duplicate()
	for t in _banana_marks.keys():
		if int(_bananas.get(t, -1)) != GameState.my_slot:
			_banana_mark_off(t)


# ── 몰래 고르고 한꺼번에 공개하는 칸 (눈치 게임 · 해적 가위바위보 · 해적의 맹세) ──
const SYM := {
	"ball": preload("res://textures/ui/cards/secret/ball.png"), "blade": preload("res://textures/ui/cards/secret/blade.png"),
	"sail": preload("res://textures/ui/cards/secret/sail.png"), "share": preload("res://textures/ui/cards/secret/share.png"),
	"grab": preload("res://textures/ui/cards/secret/grab.png"),
}
var _secret_pick := -1


func _shown_name(q: Dictionary) -> String:
	return String(q["name"]) if bool(q.get("custom_name", false)) else tr(String(q["name"]))


## 밟은 사람부터 차례 순서로, 아직 달리는 사람들
func _secret_who(p: Dictionary) -> Array:
	var who := []
	var st := _pawns.find(p)
	for k in _pawns.size():
		var q: Dictionary = _pawns[(st + k) % _pawns.size()]
		if not bool(q.get("finished", false)):
			who.append(q)
	return who


## 밟은 말이 화면 위쪽에 오도록 가까이 (아래쪽은 카드 자리)
func _secret_stage(p: Dictionary) -> void:
	Engine.time_scale = 1.0
	var at: Vector3 = (p["node"] as Node3D).position
	_stage_d = _stage_dir(p)
	_follow = null
	_cinematic(at + _stage_d * STAGE_BACK + Vector3(0, STAGE_UP, 0), at + Vector3(0, -2.5, 0), 1.0, 0.6)
	await get_tree().create_timer(0.6, false).timeout


const STAGE_BACK := 9.2
const STAGE_UP := 4.0
var _stage_d := Vector3.BACK


## 언덕 · 절벽에 묻히거나 다른 말에 가리지 않으면서 지금 시점과 가장 가까운 방향
func _stage_dir(p: Dictionary) -> Vector3:
	var at: Vector3 = (p["node"] as Node3D).position
	var cur := _camera.global_position - at
	cur.y = 0.0
	cur = cur.normalized() if cur.length() > 0.1 else Vector3.BACK
	var near: Array[AABB] = []
	for bb: AABB in world.prop_boxes:
		if bb.get_center().distance_squared_to(at) < 170.0:
			near.append(bb.grow(0.12))
	var best := cur
	var bs := -INF
	for k in 24:
		var d := cur.rotated(Vector3.UP, k * TAU / 24.0)
		var sc := d.dot(cur) * 1.2
		for i in range(2, 10):      # 말에서 카메라까지 이은 선이 땅에 닿는지
			var f := i / 8.0
			var q := at + d * STAGE_BACK * f
			var need: float = world.ground_height(q.x, q.z) + 0.7
			var have := at.y + 0.6 + (STAGE_UP - 0.6) * f
			if need > have:
				sc -= 2.0 + (need - have)
		var eye := at + d * STAGE_BACK + Vector3(0, STAGE_UP, 0)
		var hid := 0.0
		for bb in near:            # 기둥 · 등불 · 나무가 앞을 막는지
			for up: float in [0.5, 1.3]:
				if bb.intersects_segment(eye, at + Vector3(0, up, 0)):
					hid += 0.35
		sc -= minf(hid, 1.6)
		for o in _pawns:
			if o == p:
				continue
			var v := (o["node"] as Node3D).position - at
			v.y = 0.0
			if v.length() > 0.3 and v.length() < STAGE_BACK and v.normalized().dot(d) > 0.9:
				sc -= 1.5
		if sc > bs:
			bs = sc
			best = d
	return best


func _secret_open(title: String, text: String, who: Array, versus := false) -> Dictionary:
	Audio.play("card_draw")
	var dlg := _rule_dialog(title, text)
	_dialog_open = true
	var row := dlg.add_row(18)
	var cards := {}
	for k in who.size():
		var q: Dictionary = who[k]
		if versus and k == 1:      # 밟은 사람 ⚔ 나머지
			var x := HudStyle.tex(SYM["blade"], Vector2(46, 46))
			x.modulate = Color(4.8, 6.9, 8.0)      # 먹색 그림을 놋쇠빛으로
			x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(x)
		var cd := SecretCard.new()
		cd.setup(_shown_name(q), q["color"])
		row.add_child(cd)
		cards[int(q["slot"])] = cd
	var hold := CenterContainer.new()      # 내가 고를 카드 자리
	dlg.body.add_child(hold)
	return {"dlg": dlg, "cards": cards, "hold": hold, "who": who}


## 모두의 선택을 모음 → slot → 고른 번호(0 부터). cpu: 그 사람이 고를 번호를 _rng 로 정하는 함수
func _secret_gather(sr: Dictionary, faces: Array, cpu: Callable) -> Dictionary:
	var who: Array = sr["who"]
	var cards: Dictionary = sr["cards"]
	var hold: Container = sr["hold"]
	var pick := {}
	# CPU 는 먼저 정해 둠 (모든 PC 가 같은 _rng 순서)
	for q in who:
		if bool(q["cpu"]):
			pick[int(q["slot"])] = int(cpu.call(q))
	var aux := func(q: Dictionary) -> int:
		var keep := _use_aux(q)
		var v := int(cpu.call(q))
		_rng = keep
		return v
	var w := 104.0 if faces.size() > 3 else 150.0
	var me_in := who.any(func(q: Dictionary) -> bool: return _ctl(q) == "me" and not _is_auto(q))
	hold.custom_minimum_size = Vector2(0, w * 1.45 + 40.0 if me_in else 34.0)
	await get_tree().create_timer(0.45, false).timeout
	for q in who:
		if pick.has(int(q["slot"])):
			(cards[int(q["slot"])] as SecretCard).seal()
			Audio.play("card_pass")
			await get_tree().create_timer(0.14, false).timeout
	var order := who.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _ctl(a) == "me" and _ctl(b) != "me")
	for q in order:
		if bool(q["cpu"]):
			continue
		var v := 0
		match _ctl(q):
			"me":
				if _is_auto(q):
					await get_tree().create_timer(0.8, false).timeout
					v = int(aux.call(q))
				else:
					v = await _secret_input(sr["dlg"], hold, faces, w, aux.bind(q))
				_put_dec(q, v)
			"proxy":
				v = int(aux.call(q))
				_put_dec(q, v)
			_:
				if hold.get_child_count() == 0:
					hold.add_child(RuleDialog.text_label(tr("Waiting for the others…"), 19, Color(HudStyle.BRASS_HI, 0.9)))
				v = int(await _get_dec(q, 0))
		pick[int(q["slot"])] = clampi(v, 0, faces.size() - 1)
		(cards[int(q["slot"])] as SecretCard).seal()
		Audio.play("snap")
	for c in hold.get_children():
		c.queue_free()
	create_tween().tween_property(hold, "custom_minimum_size:y", 0.0, 0.25).set_trans(Tween.TRANS_SINE)
	await get_tree().create_timer(0.55, false).timeout
	return pick


func _secret_input(dlg: RuleDialog, hold: Container, faces: Array, w: float, fallback: Callable) -> int:
	for c in hold.get_children():
		c.queue_free()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	hold.add_child(row)
	_secret_pick = -1
	for k in faces.size():
		var b := SecretChoice.new()
		b.setup(faces[k], k + 1, w)
		row.add_child(b)
		dlg.bind_key(b)
		b.pressed.connect(func() -> void:
			if _secret_pick < 0:
				_secret_pick = k)
	_idle_begin()
	while _secret_pick < 0 and is_inside_tree():
		if _idle_up():
			_secret_pick = int(fallback.call())
		await get_tree().process_frame
	_idle_end()
	dlg.buttons.clear()
	return _secret_pick


## 공개 직전: 카드가 박자에 맞춰 세 번 들썩
func _secret_beat(sr: Dictionary) -> void:
	for k in 3:
		Audio.play("dice_shake")
		for s in sr["cards"]:
			(sr["cards"][s] as SecretCard).bob()
		await get_tree().create_timer(0.34, false).timeout


func _secret_close(sr: Dictionary) -> void:
	await get_tree().create_timer(1.5, false).timeout
	_dialog_open = false
	(sr["dlg"] as RuleDialog).close()
	await _end_cine(0.4)


## 결과대로 움직임: 뒤로 가는 사람부터, 그다음 앞으로. moves: [[말, 칸 수(음수 = 뒤로)]]
func _secret_moves(p: Dictionary, moves: Array) -> void:
	var back := moves.filter(func(m: Array) -> bool: return int(m[1]) < 0)
	var fwd := moves.filter(func(m: Array) -> bool: return int(m[1]) > 0)
	for mv in back + fwd:
		if _game_over:
			break
		var q: Dictionary = mv[0]
		var n := int(mv[1])
		if n < 0 and (q.get("trail", []) as Array).size() <= 1:
			continue      # 출발 칸: 더 못 물러남
		_follow = null
		if _cam_follow_ok(q):
			_move_camera((q["node"] as Node3D).position + Vector3(0, 1.0, 0), _turn_zoom(1.4), 0.45)
		await get_tree().create_timer(0.5, false).timeout
		_float_text(q, "%+d" % n, GOLD if n > 0 else Color(1.0, 0.45, 0.38), null)
		await get_tree().create_timer(0.3, false).timeout
		if n > 0:
			await _race_move(q, n)
		else:
			await _push_back(q, -n)
		await get_tree().create_timer(0.25, false).timeout
	if _cam_follow_ok(p):
		_follow = p["node"]


# ── 눈치 게임 ────────────────────────────────────────────────
## 모두가 1~5 를 몰래 고르고 한꺼번에 공개. 혼자 고른 수면 그만큼 앞으로, 겹치면 겹친 사람 모두 그만큼 뒤로
const BLUFF_MAX := 5


func _bluff(p: Dictionary) -> void:
	await _secret_stage(p)
	shot_hint = "92_bluff"
	var who := _secret_who(p)
	var sr := _secret_open(tr("MIND GAME"), tr("Secretly pick a number from 1 to 5.\nIf nobody else picks it, move that many spaces forward. If you match, you all move that many back."), who)
	var faces := range(1, BLUFF_MAX + 1).map(func(n: int) -> Dictionary: return {"num": n})
	var pick := await _secret_gather(sr, faces, _cpu_bluff)
	# 공개: 작은 수부터
	shot_hint = "93_bluff_reveal"
	var moves := []
	for k in BLUFF_MAX:
		var same: Array = who.filter(func(q: Dictionary) -> bool: return int(pick[int(q["slot"])]) == k)
		if same.is_empty():
			continue
		var bad := same.size() > 1
		Audio.play("card_flip")
		for q in same:
			(sr["cards"][int(q["slot"])] as SecretCard).flip(faces[k])
			moves.append([q, -(k + 1) if bad else k + 1])
		await get_tree().create_timer(0.55, false).timeout
		Audio.play("thud" if bad else "add")
		for q in same:
			(sr["cards"][int(q["slot"])] as SecretCard).result("%+d" % (-(k + 1) if bad else k + 1), -1 if bad else 1)
		await get_tree().create_timer(0.6, false).timeout
	await _secret_close(sr)
	await _secret_moves(p, moves)


## CPU: 쉬움은 욕심내서 5 · 4 를 자주 고름 (겹치기 쉬움), 나머지는 고르게 섞어 읽히지 않게
func _cpu_bluff(q: Dictionary) -> int:
	var w := [1, 1, 2, 3, 5] if _cpu_level(q) == 0 else [4, 4, 5, 5, 5]
	var sum := 0
	for x in w:
		sum += int(x)
	var r := _rng.randi() % sum
	for k in w.size():
		r -= int(w[k])
		if r < 0:
			return k
	return BLUFF_MAX - 1


# ── 해적 가위바위보 ──────────────────────────────────────────
## 밟은 사람 혼자 나머지 모두와 한 번에 겨룸. 대포알(바위)은 칼을 부러뜨리고, 칼(가위)은 돛을 찢고, 돛(보)은 대포알을 감쌈.
## 이긴 상대마다 RPS_STEP 칸 앞으로, 진 상대마다 그만큼 뒤로 (밟은 사람만 움직임)
const RPS_STEP := 2


func _rps(p: Dictionary) -> void:
	var who := _secret_who(p)
	if who.size() < 2:
		return
	await _secret_stage(p)
	shot_hint = "94_rps"
	var sr := _secret_open(tr("PIRATE ROCK PAPER SCISSORS"), tr("%s takes on everyone else at once.\nMove %d forward for every rival beaten, and %d back for every loss.") % [_shown_name(p), RPS_STEP, RPS_STEP], who, true)
	var faces := [
		{"tex": SYM["ball"], "name": tr("Rock"), "sub": tr("Cannonball")},
		{"tex": SYM["blade"], "name": tr("Scissors"), "sub": tr("Cutlass")},
		{"tex": SYM["sail"], "name": tr("Paper"), "sub": tr("Sail")},
	]
	var pick := await _secret_gather(sr, faces, func(_q: Dictionary) -> int: return _rng.randi() % 3)
	await _secret_beat(sr)
	shot_hint = "95_rps_reveal"
	Audio.play("card_flip")
	for q in who:
		(sr["cards"][int(q["slot"])] as SecretCard).flip(faces[int(pick[int(q["slot"])])])
	await get_tree().create_timer(0.8, false).timeout
	var mine := int(pick[int(p["slot"])])
	var net := 0
	for q in who:
		if q == p:
			continue
		var d := (int(pick[int(q["slot"])]) - mine + 3) % 3      # 1 = 내가 이김 · 2 = 짐 · 0 = 비김
		var cd: SecretCard = sr["cards"][int(q["slot"])]
		if d == 1:
			net += RPS_STEP
			cd.result(tr("Beaten"), -1)
			Audio.play("snap")
		elif d == 2:
			net -= RPS_STEP
			cd.result(tr("Victory"), 1)
			Audio.play("thud")
		else:
			cd.result(tr("Tied"), 0)
			Audio.play("tick")
		await get_tree().create_timer(0.45, false).timeout
	(sr["cards"][int(p["slot"])] as SecretCard).result("%+d" % net if net != 0 else tr("Stays put"), signi(net))
	Audio.play("coins" if net > 0 else ("remove" if net < 0 else "tick"))
	await _secret_close(sr)
	await _secret_moves(p, [[p, net]])


# ── 해적의 맹세 ──────────────────────────────────────────────
## 모래 속에서 보물상자를 찾음. 모두 몰래 [나누기 · 독차지].
## 모두 나누면 다 같이 PACT_SHARE 칸 앞으로 · 혼자만 독차지하면 PACT_GRAB 칸 앞으로 · 둘 이상이 독차지하면 그 사람들이 PACT_FAIL 칸 뒤로
const PACT_SHARE := 3
const PACT_GRAB := 8
const PACT_FAIL := 4


func _pact(p: Dictionary) -> void:
	var who := _secret_who(p)
	if who.size() < 2:
		return
	await _secret_stage(p)
	# 말 옆 모래에서 보물상자가 솟아 열림
	var d := _stage_d
	var side := Vector3(d.z, 0, -d.x)
	var foot: Vector3 = (p["node"] as Node3D).position
	var ch: Dictionary = world.pirate_chest()
	var box: Node3D = ch["root"]
	add_child(box)
	box.scale = Vector3.ONE * 0.95
	box.rotation.y = atan2(d.x, d.z) + 0.25
	box.position = foot - side * 1.75 + d * 0.3 + Vector3(0, -1.3, 0)
	Audio.play("dig_sand")
	_shake_camera(0.12, 0.6)
	var t := create_tween()
	t.tween_property(box, "position:y", foot.y, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.15)
	t.tween_callback(func() -> void: Audio.play("creak"))
	t.tween_property(ch["lid"], "rotation:x", -1.9, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(ch["glow"], "light_energy", 2.6, 0.5)
	await t.finished
	Audio.play("coins")
	shot_hint = "96_pact"
	await get_tree().create_timer(0.35, false).timeout
	var sr := _secret_open(tr("PIRATE'S OATH"), tr("Secretly choose what to do with the treasure.\nIf everyone shares, all move %d forward. A lone thief moves %d forward, but two or more thieves move %d back.") % [PACT_SHARE, PACT_GRAB, PACT_FAIL], who)
	var faces := [
		{"tex": SYM["share"], "name": tr("Share it"), "sub": tr("Everyone %+d") % PACT_SHARE},
		{"tex": SYM["grab"], "name": tr("Take it all"), "sub": tr("Alone %+d\nNot alone %+d") % [PACT_GRAB, -PACT_FAIL]},
	]
	var pick := await _secret_gather(sr, faces, _cpu_pact)
	await _secret_beat(sr)
	shot_hint = "97_pact_reveal"
	# 약속을 지킨 사람부터, 독차지는 한 명씩
	var good: Array = who.filter(func(q: Dictionary) -> bool: return int(pick[int(q["slot"])]) == 0)
	var thief: Array = who.filter(func(q: Dictionary) -> bool: return int(pick[int(q["slot"])]) == 1)
	if not good.is_empty():
		Audio.play("card_flip")
		for q in good:
			(sr["cards"][int(q["slot"])] as SecretCard).flip(faces[0])
		await get_tree().create_timer(0.8, false).timeout
	for q in thief:
		Audio.play("card_flip")
		(sr["cards"][int(q["slot"])] as SecretCard).flip(faces[1])
		await get_tree().create_timer(0.3, false).timeout
		Audio.play("snap")
		await get_tree().create_timer(0.5, false).timeout
	var moves := []
	for q in who:
		var n := 0
		if thief.is_empty():
			n = PACT_SHARE
		elif q in thief:
			n = PACT_GRAB if thief.size() == 1 else -PACT_FAIL
		moves.append([q, n])
		(sr["cards"][int(q["slot"])] as SecretCard).result("%+d" % n if n != 0 else tr("Stays put"), signi(n))
	Audio.play("coins" if thief.size() < 2 else "thud")
	# 싸우면 상자가 쾅 닫힘, 나누거나 혼자 챙기면 동전이 튀어나옴
	var te := create_tween()
	if thief.size() > 1:
		te.tween_property(ch["lid"], "rotation:x", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		te.parallel().tween_property(ch["glow"], "light_energy", 0.0, 0.16)
	await _secret_close(sr)
	var tb := create_tween()
	tb.tween_property(box, "position:y", foot.y - 1.6, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tb.parallel().tween_property(ch["glow"], "light_energy", 0.0, 0.4)
	tb.tween_callback(box.queue_free)
	await _secret_moves(p, moves)


## CPU: 셋이 넷 중 하나쯤만 욕심내야 손익이 비슷함 (모의 계산 24 %). 쉬움은 더 욕심쟁이, 뒤처지면 조금 더 노림
func _cpu_pact(q: Dictionary) -> int:
	var pr := 0.42 if _cpu_level(q) == 0 else 0.24
	if _rivals(q).all(func(o: Dictionary) -> bool: return to_goal(o) < to_goal(q)):
		pr += 0.12
	return 1 if _rng.randf() < pr else 0


## 갈매기 도둑: 갈매기가 내 동전 5개를 물고 날아가 꼴찌에게 떨어뜨림.
##   내가 꼴찌면 반대로 1등의 동전 5개를 물어다 나에게 줌
const GULL_STEAL := 5


func _gull_thief(p: Dictionary) -> void:
	await _closeup(p, 0.4)
	shot_hint = "88_gull_thief"
	await _rule_card(tr("GULL THIEF"), tr("A gull snatches %d of your coins and drops them on the player in last place.\nIf you are in last place, it robs the leader for you instead.") % GULL_STEAL, 3.0)
	var others := []
	for q in _pawns:
		if q != p and not bool(q.get("finished", false)):
			others.append(q)
	if others.is_empty():
		await _end_cine(0.3)
		return
	var last: Dictionary = others[0]
	var lead: Dictionary = others[0]
	for q in others:
		if to_goal(q) > to_goal(last):
			last = q
		if to_goal(q) < to_goal(lead):
			lead = q
	var i_am_last := to_goal(p) >= to_goal(last)
	var from: Dictionary = lead if i_am_last else p
	var to: Dictionary = p if i_am_last else last
	var amount := mini(GULL_STEAL, int(from["coins"]))
	if amount <= 0:
		Audio.play("whoosh")
		await get_tree().create_timer(0.6, false).timeout
		await _end_cine(0.3)
		return
	# 1. 갈매기가 내려와 동전 주머니를 낚아챔
	if from != p:
		await _closeup(from, 0.4)
	var gull := _gull_model()
	add_child(gull)
	var fpos: Vector3 = (from["node"] as Node3D).position
	var tpos: Vector3 = (to["node"] as Node3D).position
	# 카메라에서 보이게: 말 머리 옆 (카메라 쪽에서 봤을 때 오른쪽)
	var fd := _closeup_dir(from)
	var fside := Vector3(fd.z, 0, -fd.x) * 0.9 + fd * 0.3
	var td := _closeup_dir(to)
	var tside := Vector3(td.z, 0, -td.x) * 0.8 + td * 0.3
	gull.position = fpos + Vector3(5, 7, 3)
	gull.look_at(fpos + fside + Vector3(0, 1.5, 0), Vector3.UP)
	Audio.play("whoosh")
	var t := create_tween()
	t.tween_property(gull, "position", fpos + fside + Vector3(0, 1.5, 0), 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await t.finished
	var pouch := ItemModels.make("coin")
	pouch.scale = Vector3.ONE * 0.4
	gull.add_child(pouch)
	pouch.position = Vector3(0, -0.3, -0.15)
	_add_coins(from, -amount)
	Audio.play("whoosh")
	var up := create_tween()
	up.tween_property(gull, "position", fpos + Vector3(0, 6, 0), 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await up.finished
	# 2. 받는 사람 머리 위로 날아가 떨어뜨림
	await _closeup(to, 0.45)
	gull.position = tpos + Vector3(-5, 7, 3)
	gull.look_at(tpos + tside + Vector3(0, 1.6, 0), Vector3.UP)
	var t2 := create_tween()
	t2.tween_property(gull, "position", tpos + tside + Vector3(0, 1.6, 0), 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await t2.finished
	pouch.queue_free()
	_coin_fx(to, amount)
	_add_coins(to, amount)
	var away := create_tween()
	away.tween_property(gull, "position", tpos + Vector3(6, 9, -4), 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	away.tween_callback(gull.queue_free)
	await get_tree().create_timer(1.0, false).timeout
	if to == p:
		await _end_cine(0.3)
	else:
		await _dip_back(p)      # 멀리 떨어진 사람에게서 돌아올 때 산을 뚫고 지나가지 않게 어둡게 끊어 돌아옴
	if _cam_follow_ok(p):
		_follow = p["node"]


## 짧게 어두워졌다가 p 를 따라가는 보통 카메라로 바로 돌아옴
func _dip_back(p: Dictionary) -> void:
	var blk := ColorRect.new()
	blk.color = Color(0, 0, 0, 0)
	blk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(blk)
	var t := create_tween()
	t.tween_property(blk, "color:a", 1.0, 0.15)
	await t.finished
	_cine = 0.0
	_focus = (p["node"] as Node3D).position
	_follow = p["node"]
	var f := _path_heading(int(p["tile"]))
	if f.length() > 0.5:
		_yaw = atan2(-f.x, -f.z)
		_yaw_goal = _yaw
	_yaw_key = str(int(p["tile"]))
	_apply_camera()
	var t2 := create_tween()
	t2.tween_property(blk, "color:a", 0.0, 0.25)
	t2.tween_callback(blk.queue_free)
	await t2.finished


## 갈매기 도둑 (힘차게 날갯짓)
func _gull_model() -> Node3D:
	var g := Node3D.new()
	var b := Gull.make(1.0, 13.0)
	g.add_child(b)
	g.scale = Vector3.ONE * 1.3
	return g


## 태풍: 아직 달리는 사람 모두의 자리가 무작위로 뒤섞임
func _storm(p: Dictionary) -> void:
	await _closeup(p, 0.4)
	shot_hint = "84_storm"
	Audio.play("kraken_rumble")
	_shake_camera(0.6, 1.0)
	await get_tree().create_timer(0.45, false).timeout      # (상황 알림 문구는 뺌)
	var racers := []
	for q in _pawns:
		if not bool(q.get("finished", false)):
			racers.append(q)
	if racers.size() < 2:
		return
	var spots := []
	for q in racers:
		spots.append([int(q["tile"]), (q.get("trail", [int(q["tile"])]) as Array).duplicate()])
	# 모두가 다른 자리로 가게 한 칸씩 밀어 섞음 (+ 무작위 회전)
	var shift := _rng.randi_range(1, racers.size() - 1)
	_follow = null
	_move_camera(world.overview, world.overview_zoom * 0.8, 0.8)
	await get_tree().create_timer(0.8, false).timeout
	for k in racers.size():
		var q: Dictionary = racers[k]
		var sp: Array = spots[(k + shift) % racers.size()]
		if int(sp[0]) != int(q["tile"]):
			await _warp_to(q, int(sp[0]))
		q["trail"] = (sp[1] as Array).duplicate()
		q.erase("at_gate")
		q.erase("gate_ok")
		q["prev"] = -1
		_update_togo(q)
	await _end_cine(0.4)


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
				nxt = int(await _get_dec(p, opts[0]))
			elif _is_auto(p):
				await get_tree().create_timer(0.4, false).timeout
				var keep := _use_aux(p)
				nxt = _cpu_pick_path(p, opts)
				_rng = keep
				_put_dec(p, nxt)
			else:
				nxt = await _choose(p, opts, -1)
				_put_dec(p, nxt)
		if not await _before_step(p, nxt):
			p["gate_fail"] = true
			break
		await _hop(p, nxt)
		if _stop_here(p, nxt):
			break
	p.erase("gate_fail")      # 주사위 차례가 아니므로 흔적을 남기지 않음 (남기면 다음 차례 칸 효과가 사라짐)
	if p.has("slip"):
		await _banana_slip(p)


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
		q.erase("at_gate")      # 뒤로 밀리면 관문은 다시 처음부터
		q.erase("gate_ok")
	return moved


# ── 칸 효과 ──────────────────────────────────────────────────
func _tile_effect(p: Dictionary) -> void:
	if p.has("slip"):      # 걷다가 남의 바나나 껍질을 밟음 → 미끄러지고 이번 차례 끝 (칸 효과 없음)
		await _banana_slip(p)
		return
	if _tile_mods.has(int(p["tile"])):      # 타일 변환 카드로 바뀐 칸: 보이는 그림대로 (전에는 그림만 동전 칸이고 옛 효과가 났음)
		await super(p)
		return
	match String(world.spaces[int(p["tile"])]["kind"]):
		"wave":
			await _wave(p)
		"rope":
			await _rope(p)
		"current":
			await _current(p)
		"goal":
			pass
		"gate_tide", "gate_cliff", "gate_stairs":
			var kind := String(world.spaces[int(p["tile"])]["kind"])
			if p.has("at_gate"):
				await _closeup(p, 0.4)
				shot_hint = "80_gate_stop"
				await get_tree().create_timer(0.45, false).timeout      # (상황 알림 문구는 뺌)
				await _end_cine(0.3)
		"coin_plus", "coin_minus":
			if _tile_mods.has(int(p["tile"])):
				await super(p)
			else:
				var plus := String(world.spaces[int(p["tile"])]["kind"]) == "coin_plus"
				await _closeup(p, 0.35)
				Audio.play("toast")
				var amt := Rules.COIN_SPACE_AMOUNT   # 칸 문양에 적힌 대로 ±5
				if plus:
					await _coin_fx(p, amt)
				_add_coins(p, amt if plus else -amt)
				await get_tree().create_timer(0.45, false).timeout      # (상황 알림 문구는 뺌)
				await _end_cine(0.3)
		"undertow":
			await _closeup(p, 0.4)
			shot_hint = "81_undertow"
			Audio.play("splash")
			await get_tree().create_timer(0.45, false).timeout      # (상황 알림 문구는 뺌)
			await _end_cine(0.3)
			await _push_back(p, Rules.RACE_WAVE_BACK)
		"statue_blue":
			await _statue(p, 6)
		"statue_red":
			await _statue(p, -6)
		"duel":
			await _duel(p)
		"gull":
			await _gull(p)
		"coconut":
			await _coconut(p)
		"tailwind":
			await _tailwind(p)
		"gull_thief":
			await _gull_thief(p)
		"banana":
			await _banana(p)
		"bluff":
			await _bluff(p)
		"rps":
			await _rps(p)
		"pact":
			await _pact(p)
		"storm":
			await _storm(p)
		_:
			await super(p)


## 석상 칸: 안내창 → 석상과 말이 함께 보이게 카메라가 돌아감 → 석상 눈이 켜지며 두 줄기 빛 → 말 발밑에 석상 색 포탈
## → 말이 빨려 들어감 → 검은 화면 → n 칸 앞(뒤) 칸의 포탈에서 솟아오름
func _statue(p: Dictionary, n: int) -> void:
	var blue := n > 0
	var here := int(p["tile"])
	var node: Node3D = p["node"]
	await _rule_card(tr("BLUE STATUE") if blue else tr("RED STATUE"),
		tr("The statue moves the player 6 spaces forward.") if blue else tr("The statue moves the player 6 spaces back."), 2.4)
	var st: Dictionary = world.statues.get(here, {})
	var tint := [Color(0.02, 0.04, 0.16), Color(0.15, 0.38, 1.0), Color(0.8, 0.92, 1.0)] if blue else [Color(0.16, 0.01, 0.01), Color(1.0, 0.2, 0.1), Color(1.0, 0.85, 0.7)]
	var beam_c := Color(0.45, 0.75, 1.0) if blue else Color(1.0, 0.35, 0.2)
	var foot: Vector3 = node.position
	# 1. 석상과 말이 함께 보이는 옆 자리로 카메라가 삭 돌아감
	_follow = null
	if not st.is_empty():
		# 석상 얼굴을 앞에서 비스듬히: 말 너머 · 석상 맞은편에서 옆으로 비켜 서서 석상과 말을 함께 담음
		var sn: Node3D = st["node"]
		var sp := sn.position + Vector3(0, 3.9, 0)
		var mid := (sp + foot) * 0.5
		var ax := Vector3(foot.x - sp.x, 0, foot.z - sp.z).normalized()
		var side := Vector3(ax.z, 0, -ax.x)
		if side.dot(_camera.global_position - mid) < 0.0:
			side = -side
		_cinematic(foot + ax * 6.8 + side * 4.6 + Vector3(0, 3.0, 0), mid + Vector3(0, -0.2, 0), 1.0, 0.8)
	else:
		await _closeup(p, 0.6, 1.4)
	await get_tree().create_timer(0.85, false).timeout
	# 2. 눈이 켜짐
	Audio.play("portal")
	var te := create_tween()
	te.tween_method(func(v: float) -> void: world.statue_eyes(here, v), 0.0, 1.0, 0.45)
	await te.finished
	await get_tree().create_timer(0.25, false).timeout
	# 3. 두 눈에서 빛줄기가 뻗어 말 발밑을 맞힘
	var beams := []
	var eye_pts := []
	if not st.is_empty():
		for e in st["eyes"]:
			eye_pts.append((e as Node3D).global_position)
	var hit := foot + Vector3(0, 0.08, 0)
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(beam_c, 0.85)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.emission_enabled = true
	bm.emission = beam_c
	for ep: Vector3 in eye_pts:
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.06
		cyl.bottom_radius = 0.06
		cyl.radial_segments = 8
		cyl.height = 0.01
		var mi := MeshInstance3D.new()
		mi.mesh = cyl
		mi.material_override = bm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		beams.append([mi, ep])
	Audio.play("whoosh")
	var grow := func(t: float) -> void:
		for bb in beams:
			var mi: MeshInstance3D = bb[0]
			var ep: Vector3 = bb[1]
			var tip: Vector3 = ep.lerp(hit, t)
			var dv := tip - ep
			var L := maxf(dv.length(), 0.01)
			(mi.mesh as CylinderMesh).height = L
			var yv := dv / L
			var xv := yv.cross(Vector3(0, 0, 1) if absf(yv.z) < 0.9 else Vector3(1, 0, 0)).normalized()
			mi.global_transform = Transform3D(Basis(xv, yv, xv.cross(yv)), ep + dv * 0.5)
	var tg := create_tween()
	tg.tween_method(grow, 0.0, 1.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tg.finished
	# 4. 맞은 자리에 석상 색 포탈이 열림
	world.portal_burst(foot)
	var pt := world.open_whirlpool(foot, 1.5, tint)
	await get_tree().create_timer(0.6, false).timeout
	# 5. 말이 빙글빙글 빨려 들어감 · 빛줄기 사라짐
	var tw := create_tween().set_parallel(true)
	tw.tween_property(node, "rotation:y", node.rotation.y + TAU * 3.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(node, "position:y", foot.y - 1.5, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(node, "scale", Vector3.ONE * PAWN_SCALE * 0.3, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(bm, "albedo_color:a", 0.0, 0.6)
	await tw.finished
	node.visible = false
	for bb in beams:
		(bb[0] as Node).queue_free()
	# 6. 검은 화면
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 0)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popup_root.add_child(black)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await _fade_black(black, 1.0, 0.35)
	world.close_whirlpool(pt)
	world.statue_eyes(here, 0.0)
	# 7. 도착 칸 정하기 (앞으로: 남은 거리가 짧은 쪽 길 · 뒤로: 지나온 길)
	var trail: Array = p.get("trail", [here])
	var dest := here
	if blue:
		for k in n:
			var nx: Array = world.spaces[dest].get("next", [])
			if nx.is_empty():
				break
			var pick: int = nx[0]
			for o in nx:
				if int(_dist.get(int(o), 999)) < int(_dist.get(pick, 999)):
					pick = int(o)
			dest = pick
			trail.append(dest)
	else:
		for k in -n:
			if trail.size() <= 1:
				break
			trail.pop_back()
		dest = int(trail.back())
	p["trail"] = trail
	p["tile"] = dest
	p["prev"] = -1
	p.erase("at_gate")
	p.erase("gate_ok")
	_update_togo(p)
	var spot := _spot_on(dest, p)
	var to_cam := Vector3(0, 0, 1)
	var nb: Array = world.spaces[dest].get("next", [])
	if not nb.is_empty():
		var nbp: Vector3 = world.spaces[int(nb[0])]["base"]
		var fw := Vector3(nbp.x - spot.x, 0, nbp.z - spot.z).normalized()
		to_cam = Vector3(fw.z, 0, -fw.x)
	_cinematic(spot + to_cam * 5.0 + Vector3(0, 3.2, 0), spot + Vector3(0, 0.7, 0), 1.0, 0.01)
	await get_tree().create_timer(0.35, false).timeout
	var pt2 := world.open_whirlpool(spot, 1.5, tint)
	await _fade_black(black, 0.0, 0.35)
	black.queue_free()
	# 8. 도착 칸 포탈에서 솟아오름
	Audio.play("portal")
	node.position = spot + Vector3(0, -1.5, 0)
	node.rotation.y = 0.0
	node.visible = true
	var t2 := create_tween().set_parallel(true)
	t2.tween_property(node, "position", spot + Vector3(0, 0.6, 0), 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t2.tween_property(node, "scale", Vector3.ONE * PAWN_SCALE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t2.tween_property(node, "rotation:y", TAU * 2.0, 0.5)
	await t2.finished
	world.close_whirlpool(pt2)
	var t3 := create_tween()
	t3.tween_property(node, "position", spot, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	await t3.finished
	node.rotation.y = 0.0
	Audio.play("dice_land")
	shot_hint = "86_statue_arrive"
	await get_tree().create_timer(0.4, false).timeout
	await _end_cine(0.4)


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
		await get_tree().create_timer(0.45, false).timeout      # (상황 알림 문구는 뺌)
		return
	if not from_card:
		await _closeup(p, 0.4)
		await get_tree().create_timer(0.45, false).timeout      # (상황 알림 문구는 뺌)
	# CPU 는 대개 가장 앞선 상대를 노림
	var target: Dictionary = await _pick_player(p, cands, tr("Pick a player to hit with a big wave!"), "progress")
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
	await get_tree().create_timer(0.45, false).timeout      # (상황 알림 문구는 뺌)
	await _end_cine(0.4)


## 밧줄: 고른 상대가 다음 차례를 쉼 (말 발밑에 밧줄 고리)
func _rope(p: Dictionary, from_card: bool = false) -> void:
	var cands := _rivals(p)
	if cands.is_empty():
		await get_tree().create_timer(0.45, false).timeout      # (상황 알림 문구는 뺌)
		return
	if not from_card:
		await _closeup(p, 0.4)
	var target: Dictionary = await _pick_player(p, cands, tr("Pick a player to tie up!"), "progress")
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
	if from_card:
		# 찬스 카드 밧줄 덫: 묶인 채로 다음 차례 주사위가 1~3 만 나옴 (굴린 뒤 밧줄이 풀림)
		_free_net(target)
		target["netted"] = true
		target["net_node"] = root
		_float_text(target, tr("ROLL 1-3"), Color("ffe08a"), BoardWorld.ICONS["rope"])
		await get_tree().create_timer(0.9, false).timeout
		await _end_cine(0.4)
		return
	target["skip"] = int(target.get("skip", 0)) + 1
	var old = target.get("trap_node")
	if old is Node3D and is_instance_valid(old):
		(old as Node3D).queue_free()
	target["trap_node"] = root      # 차례를 쉬고 나면 저절로 풀림 (_skip_turn)
	await get_tree().create_timer(0.45, false).timeout      # (상황 알림 문구는 뺌)
	await _end_cine(0.4)


## 해류: 앞으로 RACE_CURRENT 칸 (칸 효과는 없음)
func _current(p: Dictionary) -> void:
	await _closeup(p, 0.4)
	shot_hint = "75_current"
	Audio.play("whoosh")
	if world.has_method("_spray_at"):
		world._spray_at((p["node"] as Node3D).position, 16, 0.8, true)
	await get_tree().create_timer(0.45, false).timeout      # (상황 알림 문구는 뺌)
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


## 해변 레이스용 카드 그림 (없으면 원래 그림)
func _card_art_path(id: String) -> String:
	var p := "res://textures/ui/cards/art_beach/%s.png" % id
	return p if ResourceLoader.exists(p) else super(id)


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
		"treasure":
			return BoardWorld.ICONS["pearl"]
		"gull_ride":
			return BoardWorld.ICONS["gull"]
		"ebb":
			return BoardWorld.ICONS["undertow"]
		"typhoon":
			return BoardWorld.ICONS["storm"]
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
		"treasure":
			await _closeup(p, 0.4)
			Audio.play("add")
			_add_coins(p, 15)
			await get_tree().create_timer(0.6, false).timeout
			await _end_cine(0.3)
		"gull_ride":
			await _gull(p)
		"ebb":
			await _closeup(p, 0.4)
			Audio.play("splash")
			await get_tree().create_timer(0.3, false).timeout
			await _end_cine(0.3)
			await _push_back(p, 3)
		"typhoon":
			await _storm(p)
		"swap":
			var cands := _rivals(p)
			if cands.is_empty():
				return
			var q: Dictionary = await _pick_player(p, cands, tr("Swap places with whom?"), "progress")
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
		_process(0.0)            # 첫 프레임에 왼쪽 위 구석에서 번쩍이지 않게 바로 제자리로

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
