extends CanvasLayer
## 온라인 글 채팅: 로비 · 보드 · 미니게임 어디서나. Enter = 쓰기 / 보내기, ESC = 닫기.
##   쓰는 동안 누른 키가 게임으로 새지 않게 다른 것들의 키 입력을 잠깐 끔 (Net.typing 은 눌린 키를 직접 읽는 곳에서 확인)
##   게임 소식(Net.message)과는 따로 오가므로 (Net.chatted) 화면이 바뀌는 중에도 바로 보임

const MAX_LEN := 60
const KEEP := 40            ## 기억하는 줄 수
const SHOW := 5             ## 평소에 보이는 줄 수
const SHOW_TYPING := 9      ## 쓰는 동안 보이는 줄 수
const LINGER := 9.0         ## 새 글이 떠 있는 시간
const W := 440.0

## 글꼴 · 색 (HudStyle). 이름으로 바로 쓰면, 막 내려받아 글꼴을 가져오기 전인 프로젝트에서 이 자동 로드가 깨져 exe 만들기가 멈춤 → 켜질 때 불러옴
var _hs: Variant
var _box: VBoxContainer
var _list: VBoxContainer
var _entry: PanelContainer
var _edit: LineEdit
var _hint: Label
var _lines: Array = []      ## [{node, t}]
var _muted: Array = []      ## 쓰는 동안 입력을 꺼 둔 노드 [[node, input, unhandled, unhandled_key, shortcut]]
var _ime := ""
var _sending := false
var _last_ms := 0
var lift := 0.0            ## 아래쪽에 카드가 깔린 화면(미니게임 소개)에서는 그만큼 위로
var force_on := false      ## 촬영용


func _ready() -> void:
	_hs = load("res://scripts/ui/hud_style.gd")
	layer = 96
	process_mode = Node.PROCESS_MODE_ALWAYS
	_box = VBoxContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_constant_override("separation", 6)
	add_child(_box)
	_list = VBoxContainer.new()
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_theme_constant_override("separation", 4)
	_box.add_child(_list)
	_entry = PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(_hs.INK, 0.94)
	st.border_color = Color(_hs.BRASS_HI, 0.85)
	st.set_border_width_all(1)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 4
	st.content_margin_bottom = 4
	_entry.add_theme_stylebox_override("panel", st)
	_entry.custom_minimum_size = Vector2(W, 46)
	_box.add_child(_entry)
	_edit = LineEdit.new()
	_edit.max_length = MAX_LEN
	_edit.context_menu_enabled = false
	_edit.add_theme_font_override("font", _hs.SERIF)
	_edit.add_theme_font_size_override("font_size", 20)
	_edit.add_theme_color_override("font_color", _hs.BONE_HI)
	_edit.add_theme_color_override("font_placeholder_color", Color(_hs.BONE, 0.45))
	_edit.add_theme_color_override("caret_color", _hs.BRASS_HI)
	for s in ["normal", "focus", "read_only"]:
		_edit.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	_edit.text_submitted.connect(func(_t: String) -> void: _submit())
	_edit.gui_input.connect(_on_edit_key)
	_edit.focus_exited.connect(func() -> void:
		if Net.typing and not _sending:
			_close())
	_entry.add_child(_edit)
	_entry.visible = false
	_hint = _hs.label("", 15, Color(_hs.BONE, 0.85), _hs.SERIF)
	var hs := StyleBoxFlat.new()
	hs.bg_color = Color(_hs.INK, 0.6)
	hs.content_margin_left = 10
	hs.content_margin_right = 10
	hs.content_margin_top = 3
	hs.content_margin_bottom = 4
	_hint.add_theme_stylebox_override("normal", hs)
	_hint.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_hint.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_box.add_child(_hint)
	Net.chatted.connect(_on_chat)
	Net.disconnected.connect(_clear)
	Net.room_closed.connect(_clear)
	# Enter 를 다른 화면보다 먼저 받으려면 늘 맨 뒤 자식이어야 함
	get_tree().root.child_entered_tree.connect(func(n: Node) -> void:
		if n != self:
			_to_back.call_deferred())
	_to_back.call_deferred()
	get_tree().node_added.connect(func(n: Node) -> void:
		if Net.typing:
			_mute_later.call_deferred(n))


func _to_back() -> void:
	var r := get_tree().root
	if get_parent() == r and get_index() != r.get_child_count() - 1:
		r.move_child(self, -1)


## 같이 있는 사람이 있을 때만
func available() -> bool:
	return force_on or Net.is_guest() or (Net.is_host() and not Net.peers.is_empty())


func _process(_dt: float) -> void:
	var on := available()
	visible = on
	if not on:
		if Net.typing:
			_close()
		return
	if not Net.typing:
		_hint.text = tr("[Enter] Chat")
	_hint.visible = not Net.typing
	var now := Time.get_ticks_msec() / 1000.0
	var n := _lines.size()
	# 로비는 왼쪽 아래에 단추가 있어서 오른쪽 위 빈자리에
	var sc := get_tree().current_scene
	var lobby: bool = sc != null and sc.name == "MainMenu"
	_box.move_child(_hint, 0 if lobby else 2)
	var show := (3 if Net.typing else 2) if lobby else (SHOW_TYPING if Net.typing else SHOW)
	for k in n:
		var ln: Dictionary = _lines[k]
		var node: Control = ln["node"]
		var from_end := n - 1 - k
		if Net.typing:
			node.visible = from_end < show
			node.modulate.a = 1.0
		else:
			var a := clampf((LINGER - (now - float(ln["t"]))) / 0.8, 0.0, 1.0)
			node.visible = from_end < show and a > 0.0
			node.modulate.a = a
	var vs := get_viewport().get_visible_rect().size
	_box.reset_size()
	_box.position = Vector2(vs.x - W - 122, 22) if lobby else Vector2(26, vs.y - _box.size.y - 20 - lift)


func _input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if ke and ke.pressed and not ke.echo and not Net.typing and ke.keycode in [KEY_ENTER, KEY_KP_ENTER] and available() and not Net.menu_open:
		var f := get_viewport().gui_get_focus_owner()
		if f is LineEdit or f is TextEdit:      # 방 코드 · 이름을 쓰는 중
			return
		get_viewport().set_input_as_handled()
		_open()
		return
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and Net.typing and not _entry.get_global_rect().has_point(mb.position):
		_close()


func _open() -> void:
	Net.typing = true
	_ime = ""
	_edit.text = ""
	_edit.placeholder_text = tr("Type a message")
	_entry.visible = true
	_mute()
	_edit.grab_focus.call_deferred()
	Audio.play("tab")


func _close() -> void:
	if not Net.typing:
		return
	Net.typing = false
	_entry.visible = false
	_edit.release_focus()
	_edit.text = ""
	_unmute.call_deferred()      # 방금 누른 Enter 가 게임에 닿지 않게 한 박자 뒤에


func _on_edit_key(e: InputEvent) -> void:
	_track_ime.call_deferred()
	var ke := e as InputEventKey
	if ke and ke.pressed and ke.keycode == KEY_ESCAPE:
		_edit.accept_event()
		_close()


func _notification(what: int) -> void:
	if what == NOTIFICATION_OS_IME_UPDATE:
		_track_ime()


## 조합 중인 한글 글자를 기억해 둠 (Enter 로 보낼 때 마지막 글자가 빠지지 않게)
func _track_ime() -> void:
	if Net.typing and _edit and _edit.has_focus():
		_ime = DisplayServer.ime_get_text()


func _submit() -> void:
	if _sending:
		return
	_sending = true
	var pend := _ime
	await get_tree().process_frame
	await get_tree().process_frame
	var t := _edit.text
	if pend != "" and not t.ends_with(pend):
		t += pend
	_sending = false
	_close()
	say(t)


## 내 말 보내기
func say(text: String) -> void:
	var t := _clean(text)
	if t == "" or not available():
		return
	var now := Time.get_ticks_msec()
	if now - _last_ms < 250:
		return
	_last_ms = now
	Net.broadcast({"k": "chat", "s": GameState.my_slot, "t": t})
	_add(GameState.my_slot, t)


func _clean(text: String) -> String:
	var out := ""
	for c in text.strip_edges().substr(0, MAX_LEN):
		if c.unicode_at(0) >= 32:
			out += c
	return out


func _on_chat(_from: int, d: Dictionary) -> void:
	var t := _clean(String(d.get("t", "")))
	var s := int(d.get("s", -1))
	if t == "" or s < 0 or s >= GameState.players.size():
		return
	Audio.play("tab")
	_add(s, t)


func _who(slot: int) -> String:
	var n := GameState.nick(slot)
	if n != "":
		return n
	if slot == GameState.my_slot:
		return tr("You")
	return tr("Host") if String(GameState.players[slot].get("kind", "")) == "host" else tr("Player %d") % (slot + 1)


func _add(slot: int, text: String) -> void:
	var pn := PanelContainer.new()
	pn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(_hs.INK, 0.72)
	st.border_color = Color(GameState.player_color(slot).lerp(Color.WHITE, 0.15), 0.9)
	st.border_width_left = 3
	st.content_margin_left = 12
	st.content_margin_right = 12
	st.content_margin_top = 5
	st.content_margin_bottom = 6
	pn.add_theme_stylebox_override("panel", st)
	pn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = false
	rt.fit_content = true
	rt.scroll_active = false
	rt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rt.add_theme_font_override("normal_font", _hs.SERIF)
	rt.add_theme_font_size_override("normal_font_size", 19)
	rt.add_theme_color_override("default_color", _hs.BONE_HI)
	var who := _who(slot)
	var wide: float = _hs.SERIF.get_string_size(who + "  " + text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 6.0
	rt.custom_minimum_size = Vector2(minf(wide, W - 24.0), 0)
	rt.push_color(GameState.player_color(slot).lerp(Color.WHITE, 0.35))
	rt.add_text(who + "  ")
	rt.pop()
	rt.add_text(text)
	pn.add_child(rt)
	_list.add_child(pn)
	_lines.append({"node": pn, "t": Time.get_ticks_msec() / 1000.0})
	while _lines.size() > KEEP:
		(_lines.pop_front()["node"] as Node).queue_free()


func _clear() -> void:
	for ln in _lines:
		(ln["node"] as Node).queue_free()
	_lines.clear()
	_close()


# ── 쓰는 동안 다른 화면의 키 입력 끄기 ─────────────────────────
func _mute() -> void:
	_unmute()
	for n in get_tree().root.find_children("*", "", true, false):
		_mute_one(n)


func _mute_later(n: Node) -> void:
	if Net.typing and is_instance_valid(n) and n.is_inside_tree():
		_mute_one(n)


func _mute_one(n: Node) -> void:
	if n == self or is_ancestor_of(n):
		return
	if not (n.is_processing_input() or n.is_processing_unhandled_input() or n.is_processing_unhandled_key_input() or n.is_processing_shortcut_input()):
		return
	_muted.append([n, n.is_processing_input(), n.is_processing_unhandled_input(), n.is_processing_unhandled_key_input(), n.is_processing_shortcut_input()])
	n.set_process_input(false)
	n.set_process_unhandled_input(false)
	n.set_process_unhandled_key_input(false)
	n.set_process_shortcut_input(false)


func _unmute() -> void:
	if Net.typing and not _muted.is_empty() and _entry.visible and _edit.has_focus():
		return
	for m in _muted:
		if not is_instance_valid(m[0]):
			continue
		var n: Node = m[0]
		n.set_process_input(m[1])
		n.set_process_unhandled_input(m[2])
		n.set_process_unhandled_key_input(m[3])
		n.set_process_shortcut_input(m[4])
	_muted.clear()
