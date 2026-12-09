class_name CrewCard
extends Control

const Rules := preload("res://scripts/board/rules.gd")
## 보드 상태창 한 장 (장부형): 지금 차례면 펼침(초상 · 이름 · 하트 · 동전 · 가방 3칸), 아니면 한 줄로 접힘.
##   바깥쪽 변에 팀 색 띠, 가는 놋쇠 선, 네 모서리 꺾쇠. 오른쪽 열은 좌우를 뒤집어 그림.

const EXP_W := 384.0
const EXP_H := 80.0
const FOLD_H := 42.0
const SLOT := 42.0
const SLOT_F := 26.0

var p: Dictionary
var right := false
var expanded := false
var now := false
var team_col := HudStyle.CRIMSON
var item_tex: Dictionary = {}
var trophy_tex: Texture2D

var _face_clip: Control
var _face: TextureRect
var _face_frame: Panel
var _name: Label
var _ord: Label
var _fx: Label
var _now_tag: Label
var _hearts: Array[TextureRect] = []
var _coin: TextureRect
var _coins: Label
var _troph: TextureRect
var _trophs: Label
var _items: Array[TextureRect] = []
var _slot_rects: Array[Rect2] = []     ## 그릴 가방 칸 (비어 있어도)
var _face_rect := Rect2()
var _content: Control                  ## 펼침/접힘 때 함께 사라졌다 나타나는 것들


func setup(pawn: Dictionary, is_right: bool, face_tex: Texture2D, items: Dictionary, trophy: Texture2D) -> void:
	p = pawn
	right = is_right
	item_tex = items
	trophy_tex = trophy
	team_col = HudStyle.team_color(String(p.get("team", "")), int(p.get("slot", 0)))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content = Control.new()
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_content)
	_face_clip = Control.new()
	_face_clip.clip_contents = true
	_face_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(_face_clip)
	_face = TextureRect.new()
	_face.texture = face_tex
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_face_clip.add_child(_face)
	_face_frame = Panel.new()
	_face_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ff := StyleBoxFlat.new()
	ff.bg_color = Color(0, 0, 0, 0)
	ff.border_color = Color(HudStyle.BRASS, 0.75)
	ff.set_border_width_all(1)
	_face_frame.add_theme_stylebox_override("panel", ff)
	_content.add_child(_face_frame)
	_name = HudStyle.label(String(p.get("name", "")), 19, HudStyle.BONE_HI)
	_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED if bool(p.get("custom_name", false)) else Node.AUTO_TRANSLATE_MODE_INHERIT
	_name.clip_text = true
	_content.add_child(_name)
	_ord = HudStyle.label(HudStyle.ROMAN[clampi(int(p.get("slot", 0)), 0, 3)], 13, Color(HudStyle.BRASS, 0.9), HudStyle.OLD)
	_ord.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_content.add_child(_ord)
	_fx = HudStyle.label("", 11, Color(0.75, 0.89, 0.92), HudStyle.SERIF)
	var fxs := StyleBoxFlat.new()
	fxs.bg_color = Color(HudStyle.INK, 0.8)
	fxs.border_color = Color(HudStyle.SEA, 0.55)
	fxs.set_border_width_all(1)
	fxs.set_corner_radius_all(3)
	fxs.content_margin_left = 6
	fxs.content_margin_right = 6
	fxs.content_margin_top = 0
	fxs.content_margin_bottom = 1
	_fx.add_theme_stylebox_override("normal", fxs)
	_content.add_child(_fx)
	for k in 3:
		var h := HudStyle.tex(HudStyle.HEART, Vector2(24, 22))
		_content.add_child(h)
		_hearts.append(h)
	_coin = HudStyle.tex(HudStyle.COIN, Vector2(24, 24))
	_content.add_child(_coin)
	_coins = HudStyle.label("0", 21, HudStyle.GOLD_NUM, HudStyle.OLD)
	_coins.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_content.add_child(_coins)
	_troph = HudStyle.tex(trophy_tex, Vector2(24, 24))
	_content.add_child(_troph)
	_trophs = HudStyle.label("0", 21, HudStyle.GOLD_NUM, HudStyle.OLD)
	_trophs.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_content.add_child(_trophs)
	for k in Rules.BAG_SIZE:
		var it := HudStyle.tex(null, Vector2(36, 36))
		_content.add_child(it)
		_items.append(it)
	# '차례' 꼬리표 (판 위 가장자리에 걸침)
	_now_tag = HudStyle.label("TURN", 11, Color(0.16, 0.11, 0.03), HudStyle.SERIF)
	var ns := StyleBoxFlat.new()
	ns.bg_color = Color(0.85, 0.7, 0.38)
	ns.border_color = Color(1.0, 0.92, 0.7)
	ns.border_width_top = 1
	ns.content_margin_left = 9
	ns.content_margin_right = 9
	ns.content_margin_top = 0
	ns.content_margin_bottom = 1
	_now_tag.add_theme_stylebox_override("normal", ns)
	_now_tag.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	_now_tag.visible = false
	add_child(_now_tag)
	refresh()


func set_face(t: Texture2D) -> void:
	_face.texture = t


## 하트 · 동전 · 가방 · 효과를 p 에 맞춤
func refresh() -> void:
	var surv := p.has("hearts") and not bool(p.get("no_hearts", false))   # 해변 레이스는 하트 없음
	var hp := int(p.get("hearts", 0))
	for k in _hearts.size():
		_hearts[k].visible = surv
		_hearts[k].texture = HudStyle.HEART if k < hp else HudStyle.HEART_EMPTY
	_troph.visible = not surv
	_trophs.visible = not surv
	_trophs.text = str(int(p.get("trophies", 0)))
	if p.has("togo"):
		# 해변 레이스: 트로피 자리에 도착까지 남은 칸 (체크 깃발)
		_troph.texture = p["togo_tex"]
		_trophs.text = str(int(p["togo"]))
	_coins.text = str(int(p.get("coins", 0)))
	var fx := ""
	if int(p.get("shield", 0)) > 0:
		fx = tr("SHIELD")
	if bool(p.get("netted", false)):
		fx = tr("NET")
	if int(p.get("skip", 0)) > 0:
		fx = tr("TRAPPED")
	_fx.text = fx
	_fx.visible = fx != ""
	var items: Array = p.get("items", [])
	for k in _items.size():
		_items[k].texture = item_tex.get(String(items[k])) if k < items.size() else null
	modulate = Color(1, 1, 1) if bool(p.get("alive", true)) else Color(0.6, 0.55, 0.58, 0.7)
	_layout()


func set_state(is_expanded: bool, is_now: bool, animate := true) -> void:
	var changed := is_expanded != expanded
	expanded = is_expanded
	now = is_now
	_now_tag.visible = now and expanded
	if not changed or not animate or not is_inside_tree():
		_layout()
		return
	_layout()
	_content.modulate.a = 0.0
	create_tween().tween_property(_content, "modulate:a", 1.0, 0.2)
	if not expanded:
		scale = Vector2.ONE
	if expanded:
		scale = Vector2(0.96, 0.96)
		pivot_offset = Vector2(size.x if right else 0.0, 0.0)
		create_tween().tween_property(self, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## 하트를 잃었을 때: 잃은 칸이 붉게 번쩍 → 비고, 판이 좌우로 흔들림
func hurt(from_hp: int, to_hp: int) -> void:
	for k in range(to_hp, mini(from_hp, _hearts.size())):
		var h := _hearts[k]
		h.texture = HudStyle.HEART
		h.modulate = Color(2.2, 0.6, 0.6)
		var t := create_tween()
		t.tween_property(h, "scale", Vector2(1.5, 1.5), 0.08)
		t.tween_property(h, "scale", Vector2.ONE, 0.18)
		t.tween_callback(func() -> void:
			h.texture = HudStyle.HEART_EMPTY
			h.modulate = Color.WHITE)
	var x0 := position.x
	var sh := create_tween()
	for k in 6:
		sh.tween_property(self, "position:x", x0 + (7.0 if k % 2 == 0 else -7.0) * (1.0 - k / 6.0), 0.04)
	sh.tween_property(self, "position:x", x0, 0.04)


# ───────── 배치 ─────────
## 왼쪽 열 기준 좌표를 넣으면, 오른쪽 열이면 좌우를 뒤집음
func _place(c: Control, x: float, y: float, w: float, h: float) -> void:
	c.custom_minimum_size = Vector2(w, h)    # 최소 크기가 남아 있으면 오른쪽 열에서 옆 글자와 겹침
	c.size = Vector2(w, h)
	c.position = Vector2(size.x - x - w if right else x, y)


func _rect(x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(Vector2(size.x - x - w if right else x, y), Vector2(w, h))


func _text_w(l: Label) -> float:
	var f: Font = l.get_theme_font("font")
	return f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x


func _layout() -> void:
	if _name == null:
		return
	_slot_rects.clear()
	var surv := p.has("hearts") and not bool(p.get("no_hearts", false))   # 해변 레이스는 하트 없음
	var items: Array = p.get("items", [])
	if expanded:
		custom_minimum_size = Vector2(EXP_W, EXP_H)
		size = custom_minimum_size
		_face_rect = _rect(9, 9, 62, 62)
		_place(_face_clip, 9, 9, 62, 62)
		_place(_face_frame, 9, 9, 62, 62)
		_face.size = Vector2(70, 70)
		_face.position = Vector2(-4, -2)
		_name.add_theme_font_size_override("font_size", 19)
		var nw := minf(_text_w(_name), 150.0)
		_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
		_place(_name, 82, 8, nw + 2, 28)
		_ord.visible = true
		_place(_ord, 82 + nw + 8, 13, 24, 18)
		if _fx.visible:
			_place(_fx, 82 + nw + 30, 13, _text_w(_fx) + 12, 18)
		var x := 82.0
		for k in _hearts.size():
			_hearts[k].size = Vector2(24, 22)
			_place(_hearts[k], x + k * 26.0, 44, 24, 22)
		if surv:
			x += 3 * 26.0 + 12.0
		else:
			_place(_troph, x, 42, 24, 24)
			_trophs.add_theme_font_size_override("font_size", 21)
			_place(_trophs, x + 28, 39, _text_w(_trophs) + 4, 28)
			x += 70.0
		_place(_coin, x, 42, 24, 24)
		_coins.add_theme_font_size_override("font_size", 21)
		_place(_coins, x + 28, 39, _text_w(_coins) + 4, 28)
		_coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
		var bx := EXP_W - 12.0 - 3 * SLOT - 2 * 6.0
		for k in _items.size():
			var r := _rect(bx + k * (SLOT + 6.0), 19, SLOT, SLOT)
			_slot_rects.append(r)
			_items[k].visible = _items[k].texture != null
			_items[k].size = Vector2(36, 36)
			_items[k].position = r.position + Vector2(3, 2)
		_now_tag.position = Vector2(size.x - 96.0 - _now_tag.size.x if right else 82.0, -9)
	else:
		# 한 줄: [얼굴] 이름 · 하트 · 동전 · (가진 아이템만)
		_name.add_theme_font_size_override("font_size", 15)
		var nw := minf(_text_w(_name), 110.0)
		_trophs.add_theme_font_size_override("font_size", 16)
		var tw := _text_w(_trophs)
		var w := 5.0 + 32.0 + 8.0 + nw + 10.0
		var hw := 3 * 17.0 - 1.0 if surv else 18.0 + 4.0 + tw
		w += hw + 10.0
		_coins.add_theme_font_size_override("font_size", 16)
		var ctw := _text_w(_coins)
		var cw := 17.0 + 5.0 + ctw
		w += cw
		var owned := mini(items.size(), _items.size())
		if owned > 0:
			w += 10.0 + owned * (SLOT_F + 4.0) - 4.0
		w += 9.0     # 오른쪽 끝 여백 (왼쪽 얼굴 여백과 비슷하게)
		# 최소 크기를 먼저 줄여야 크기가 실제로 줄어듦 (순서가 반대면 펼친 크기로 남음)
		custom_minimum_size = Vector2(w, FOLD_H)
		size = custom_minimum_size
		_face_rect = _rect(5, 5, 32, 32)
		_place(_face_clip, 5, 5, 32, 32)
		_place(_face_frame, 5, 5, 32, 32)
		_face.size = Vector2(38, 38)
		_face.position = Vector2(-3, -1)
		var x := 45.0
		_place(_name, x, 9, nw + 2, 24)
		x += nw + 10.0
		_ord.visible = false
		_fx.visible = false
		for k in _hearts.size():
			_place(_hearts[k], x + k * 17.0, 13, 16, 15)
		if not surv:
			_place(_troph, x, 12, 18, 18)
			_trophs.add_theme_font_size_override("font_size", 16)
			_place(_trophs, x + 22, 10, tw + 2, 22)
		x += hw + 10.0
		_place(_coin, x, 12, 17, 17)
		_place(_coins, x + 22, 10, ctw + 2, 22)
		_coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
		_trophs.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
		x += cw + 10.0
		for k in _items.size():
			_items[k].visible = k < owned
			if k < owned:
				var r := _rect(x + k * (SLOT_F + 4.0), 8, SLOT_F, SLOT_F)
				_slot_rects.append(r)
				_items[k].size = Vector2(22, 22)
				_items[k].position = r.position + Vector2(2, 2)
	queue_redraw()


func _draw() -> void:
	HudStyle.draw_plate(self, Rect2(Vector2.ZERO, size), team_col, right, now)
	# 초상 뒤 바탕 + 놋쇠 테
	draw_rect(_face_rect, Color(0.09, 0.2, 0.23), true)
	draw_rect(Rect2(_face_rect.position, Vector2(_face_rect.size.x, _face_rect.size.y * 0.5)), Color(0.16, 0.3, 0.33, 0.6), true)
	# 가방 칸: 놋쇠 테 + 어두운 유리
	var items: Array = p.get("items", [])
	for k in _slot_rects.size():
		var r: Rect2 = _slot_rects[k]
		var full := k < items.size()
		if full:
			draw_rect(r, Color(0.62, 0.47, 0.2), true)
			draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * 0.45)), Color(0.92, 0.8, 0.5, 0.55), true)
			var g := r.grow(-2.0)
			draw_rect(g, Color(0.03, 0.08, 0.1), true)
			draw_rect(Rect2(g.position, Vector2(g.size.x, g.size.y * 0.55)), Color(0.2, 0.38, 0.42, 0.45), true)
			draw_rect(Rect2(g.position + Vector2(2, 1), Vector2(g.size.x - 4, 3)), Color(1, 1, 1, 0.12), true)
		else:
			draw_rect(r, Color(HudStyle.BRASS, 0.28), false, 1.0)
			draw_rect(r.grow(-1.0), Color(0.02, 0.06, 0.07, 0.55), true)
			var c := r.get_center()
			var d := 3.5
			draw_polyline(PackedVector2Array([c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0), c + Vector2(0, -d)]), Color(HudStyle.BRASS, 0.35), 1.0)


func _ready() -> void:
	_layout()
