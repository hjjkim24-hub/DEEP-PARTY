extends "res://scripts/board/board_session.gd"
## 튜토리얼: 작은 연습 섬에서 꼭 알아야 할 것만 (1분 남짓). 메인화면 TUTORIAL 을 누르면 바로 여기로.
##   주사위 → 칸 효과(찬스 카드 · 동전) → 갈림길 고르기 → 붉은 칸(크라켄) → 두 보드에서 이기는 법
## 자세한 것은 본 게임에서 그때그때 설명창이 알려 줌 (2026-12-31 새로 만듦 · 예전엔 메뉴를 하나씩 눌러 보게 했음)

const BOX_PALM := preload("res://textures/boards/palm_shore_box.png")
const BOX_SUNKEN := preload("res://textures/boards/sunken_island_box.png")

var _pages: WinPages


func _ready() -> void:
	board_music = "race_beach"
	board_ambience = "surf"
	super()


func map_id() -> String:
	return "practice"


func board_title() -> String:
	return tr("PRACTICE ISLAND")


func _after_intro() -> void:
	_run_tutorial()


## 내 차례 한 번. rig = 나올 수. 갈림길에서는 직접 고름
func _guided_turn(rig: int, roll_text: String, fork_text: String) -> void:
	var me := _my_pawn()
	_play_turn(me, rig)
	await _wait_for(func() -> bool: return _awaiting_roll)
	await _say({"text": roll_text, "target": func() -> Control: return _dice_btn, "pad": 6.0,
		"until": func() -> bool: return _dice_hit, "auto": _hit_dice, "shot": "22_dice"})
	while not _landed:
		if _choosing:
			await _say({"text": fork_text, "dim": false, "open": true,
				"until": func() -> bool: return not _choosing, "auto": _pick_forced, "shot": "24_fork"})
		await get_tree().process_frame
	await _tile_effect(me)


func _run_tutorial() -> void:
	_overlay = TutorialOverlay.new()
	_overlay.name = "Tutorial"
	_ui.add_child(_overlay)
	_overlay.finished.connect(_on_tutorial_finished)
	_overlay.skipped.connect(_exit_to_menu)
	var me := _my_pawn()

	# 1) 주사위 → 찬스 칸
	rig_card = "coins5"
	await _guided_turn(3, "Click the die above your pawn to roll it. You move that many spaces.", "")
	rig_card = ""
	await _say({"text": "Something happens on the space you stop on: chance cards, shops, minigames and more. Coins buy items at shops.",
		"target": func() -> Control: return me["chip"], "pad": 10.0, "shot": "23_coins"})

	# 2) 갈림길
	await _guided_turn(3, "It's your turn again. Roll the die!", "The path splits here. Click an arrow to pick your way.")

	# 3) 크라켄: 바로 앞 칸을 붉게 표시하고 실제로 내려침
	var ahead := int(world.spaces[int(me["tile"])]["next"][0])
	_follow = null
	_move_camera(world.spaces[ahead]["pos"], 1.6, 0.8)
	await get_tree().create_timer(0.8, false).timeout
	world.mark_danger(ahead)
	Audio.play("tick")
	await _say({"text": "On Sunken Island, the kraken smashes the spaces that glow red. Standing on one costs you a heart.",
		"dim": false, "shot": "25_kraken_red"})
	Audio.play("kraken_rise")
	world.tentacle_strike(ahead)
	await world.tentacle_slammed
	Audio.play("kraken_slam")
	_shake_camera(0.55, 0.4)
	await get_tree().create_timer(1.2, false).timeout

	# 4) 이기는 법
	_highlight_chip({})
	_pages = WinPages.new()
	_popup_root.add_child(_pages)
	shot_hint = "26_win_pages"
	await _pages.closed
	_overlay.finish()


func _on_tutorial_finished() -> void:
	GameState.tutorial_active = false
	Feats.add("tutorial")
	Audio.play("start")
	_exit_to_menu()


## 마지막 장: 두 보드의 상자 그림과 이기는 법을 나란히 (설명창과 같은 모양)
class WinPages:
	extends Control
	signal closed

	const W := 1180.0
	const H := 640.0
	var _box: Control
	var _born := Time.get_ticks_msec()

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		draw.connect(func() -> void: draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.03, 0.04, 0.6)))
		_box = Control.new()
		_box.custom_minimum_size = Vector2(W, H)
		_box.size = Vector2(W, H)
		_box.draw.connect(func() -> void:
			RuleCard.paint(_box)
			_box.draw_line(Vector2(W * 0.5, 130), Vector2(W * 0.5, H - 116), Color(HudStyle.BRASS, 0.35), 1.0))
		add_child(_box)
		resized.connect(_place)
		var title := _text(tr("HOW TO WIN"), 34, HudStyle.BONE_HI, Rect2(0, 34, W, 50), 6)
		_box.add_child(title)
		_half(0, BOX_PALM, tr("FREE-FOR-ALL") + "  ·  " + tr("PALM SHORE"), tr("Reach the lighthouse first, or be the first to collect 60 coins."))
		_half(1, BOX_SUNKEN, tr("2 VS 2") + "  ·  " + tr("SUNKEN ISLAND"), tr("Dodge the kraken and outlast the other team."))
		var b := HudStyle.key_button("SPACE", tr("GOT IT"), true)
		_box.add_child(b)
		b.pressed.connect(_close)
		b.resized.connect(func() -> void: b.position = Vector2((W - b.size.x) * 0.5, H - b.size.y - 34.0))
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.25)
		_place()
		if GameState.debug_autoplay:
			get_tree().create_timer(3.0).timeout.connect(_close)

	func _place() -> void:
		_box.position = ((size - Vector2(W, H)) * 0.5).round()

	func _half(i: int, tex: Texture2D, head: String, body: String) -> void:
		var x := 40.0 + i * (W * 0.5 - 10.0)
		var w := W * 0.5 - 70.0
		var pic := HudStyle.tex(tex, Vector2(w, 268))
		pic.position = Vector2(x, 100)
		_box.add_child(pic)
		_box.add_child(_text(head, 22, HudStyle.BRASS_HI, Rect2(x, 384, w, 34), 1))
		_box.add_child(_text(body, 23, HudStyle.BONE_HI, Rect2(x + 20, 424, w - 40, 100), 0))

	func _text(t: String, fs: int, col: Color, r: Rect2, gap: int) -> Label:
		var l := HudStyle.label(HudStyle.keep_words(t), fs, col, HudStyle.SERIF)
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if gap > 0:
			var fv := FontVariation.new()
			fv.base_font = HudStyle.SERIF
			fv.spacing_glyph = gap
			l.add_theme_font_override("font", fv)
		l.position = r.position
		l.size = r.size
		return l

	func _close() -> void:
		if is_queued_for_deletion() or Time.get_ticks_msec() - _born < 500:
			return
		queue_free()
		closed.emit()

	func _unhandled_key_input(e: InputEvent) -> void:
		var ke := e as InputEventKey
		if ke and ke.pressed and not ke.echo and ke.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			get_viewport().set_input_as_handled()
			Audio.play("click")
			_close()
