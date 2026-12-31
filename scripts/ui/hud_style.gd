class_name HudStyle
extends RefCounted
## 보드 HUD 공통 모양: 먹색 바탕 · 뼈색 글씨 · 놋쇠 선 · 진홍(A) / 청록(B)
##   (게임 분위기를 진지하게: 형광색 · 두꺼운 외곽선 대신 가는 놋쇠 선과 명조 글씨)

const SERIF := preload("res://fonts/GowunBatang-Bold.ttf")     ## 이름 · 문장
const OLD := preload("res://fonts/Almendra-Bold.ttf")           ## 숫자 · 작은 영문 머리글

const INK := Color(0.02, 0.063, 0.078)          ## 판 바탕 (먹색)
const BONE := Color(0.914, 0.875, 0.784)        ## 글씨 (뼈색)
const BONE_HI := Color(0.957, 0.925, 0.855)
const BRASS := Color(0.784, 0.639, 0.353)       ## 놋쇠
const BRASS_HI := Color(0.965, 0.863, 0.604)
const GOLD_NUM := Color(0.95, 0.82, 0.5)        ## 동전 숫자
const CRIMSON := Color(0.769, 0.322, 0.29)      ## A 팀 · 크라켄
const SEA := Color(0.373, 0.69, 0.761)          ## B 팀
const MUTED := Color(0.914, 0.875, 0.784, 0.55)

const HEART := preload("res://textures/ui/hud/heart.png")
const HEART_EMPTY := preload("res://textures/ui/hud/heart_empty.png")
const COIN := preload("res://textures/ui/hud/coin.png")
const ROMAN := ["I", "II", "III", "IV"]


static func team_color(team: String, slot: int) -> Color:
	if team == "A":
		return CRIMSON
	if team == "B":
		return SEA
	return [CRIMSON, SEA, Color(0.55, 0.75, 0.45), BRASS][clampi(slot, 0, 3)]


## 자동 해적 글씨 효과(PirateFonts) 없이 깔끔한 라벨
static func label(text: String, size: int, col: Color, font: Font = SERIF) -> Label:
	var l := Label.new()
	l.set_meta("pirate_done", true)
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("outline_size", 0)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.add_theme_constant_override("shadow_outline_size", 3)
	return l


## 한글이 단어 한가운데서 줄이 바뀌지 않게 (글자 사이 줄바꿈 금지 문자)
static func keep_words(t: String) -> String:
	var out := ""
	for i in t.length():
		out += t[i]
		if i + 1 < t.length() and t[i] != " " and t[i + 1] != " " and t[i] != "\n" and t[i + 1] != "\n":
			out += char(0x2060)
	return out


static func tex(t: Texture2D, sz: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS      # 작게 줄여도 자글거리지 않게
	r.texture = t
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.size = sz
	r.custom_minimum_size = sz
	r.pivot_offset = sz * 0.5
	return r


## 판 그리기: 먹색 (안쪽 → 바깥 옅게) + 가는 놋쇠 선 + 네 모서리 꺾쇠 + 바깥쪽 팀 색 띠
static func draw_plate(ci: CanvasItem, rect: Rect2, team: Color, right: bool, lit: bool, alpha := 1.0) -> void:
	var a0 := 0.9 * alpha
	var a1 := 0.62 * alpha
	var c_in := Color(INK, a0)
	var c_out := Color(INK, a1)
	var pts := PackedVector2Array([rect.position, rect.position + Vector2(rect.size.x, 0), rect.end, rect.position + Vector2(0, rect.size.y)])
	var cols := PackedColorArray([c_out, c_in, c_in, c_out]) if right else PackedColorArray([c_in, c_out, c_out, c_in])
	if lit:
		# 지금 차례: 판 뒤로 놋쇠빛이 은은하게 번짐
		for k in 4:
			var g := rect.grow(4.0 + k * 5.0)
			ci.draw_rect(g, Color(BRASS, 0.05 * alpha), true)
	ci.draw_polygon(pts, cols)
	var line := Color(BRASS_HI, 0.9 * alpha) if lit else Color(BRASS, 0.38 * alpha)
	ci.draw_rect(rect, line, false, 1.0)
	# 팀 색 띠 (바깥쪽 변)
	var sx := rect.end.x - 3.0 if right else rect.position.x
	ci.draw_rect(Rect2(sx, rect.position.y, 3.0, rect.size.y), Color(team, alpha), true)
	for k in 3:
		ci.draw_rect(Rect2(sx - 2.0 - k * 2.0 if right else sx + 3.0 + k * 2.0, rect.position.y, 2.0, rect.size.y), Color(team, 0.12 * alpha * (3 - k)), true)
	# 네 모서리 꺾쇠
	var bc := Color(BRASS_HI if lit else BRASS, alpha)
	var L := 10.0 if rect.size.y > 50.0 else 7.0
	var o := 3.0
	for c in [[rect.position + Vector2(-o, -o), Vector2(1, 0), Vector2(0, 1)],
			[Vector2(rect.end.x + o, rect.position.y - o), Vector2(-1, 0), Vector2(0, 1)],
			[Vector2(rect.position.x - o, rect.end.y + o), Vector2(1, 0), Vector2(0, -1)],
			[rect.end + Vector2(o, o), Vector2(-1, 0), Vector2(0, -1)]]:
		var p: Vector2 = c[0]
		ci.draw_line(p, p + (c[1] as Vector2) * L, bc, 1.5)
		ci.draw_line(p, p + (c[2] as Vector2) * L, bc, 1.5)


## 키 모양 글자 (테두리만 있는 작은 판)
static func keycap(key: String, main := false) -> Label:
	var k := label(Pad.key_name(key), 12, Color(0.16, 0.11, 0.03) if main else BONE_HI, SERIF)
	k.set_meta("key", key)
	k.add_to_group("keycap")      # 패드로 바꾸면 Pad 가 이 무리의 글자를 [A] 처럼 바꿔 줌
	k.tree_entered.connect(func() -> void: k.text = Pad.key_name(key))
	k.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	k.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.86, 0.71, 0.4) if main else Color(0, 0, 0, 0.35)
	st.border_color = Color(1, 0.93, 0.72) if main else Color(BONE, 0.6)
	st.set_border_width_all(1)
	st.border_width_bottom = 2
	st.set_corner_radius_all(3)
	st.content_margin_left = 7
	st.content_margin_right = 7
	st.content_margin_top = 1
	st.content_margin_bottom = 2
	k.add_theme_stylebox_override("normal", st)
	k.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0 if main else 0.6))
	k.custom_minimum_size = Vector2(26, 24)
	k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return k


## [키] 글 (누를 수 없는 안내)
static func key_hint(key: String, text: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 8)
	h.add_child(keycap(key))
	var l := label(text, 16, Color(BONE, 0.8), SERIF)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	return h


## [키] 글 버튼: 먹색 바탕 + 가는 놋쇠 선. main 이면 놋쇠빛이 짙음 (주사위 던지기 같은 주된 행동)
static func key_button(key: String, text: String, main := false) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.set_meta("pirate_done", true)
	for s: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var st := StyleBoxFlat.new()
		var hot: bool = s == "hover" or s == "pressed"
		if main:
			st.bg_color = Color(0.2, 0.14, 0.05, 0.92) if not hot else Color(0.3, 0.21, 0.08, 0.95)
			st.border_color = Color(BRASS_HI, 0.95 if hot else 0.75)
		else:
			st.bg_color = Color(INK, 0.82 if not hot else 0.92)
			st.border_color = Color(BRASS, 0.75 if hot else 0.4)
		if s == "disabled":
			st.bg_color = Color(INK, 0.55)
			st.border_color = Color(BRASS, 0.18)
		if s == "focus":
			st.bg_color = Color(0, 0, 0, 0)
			st.border_color = Color(0, 0, 0, 0)
		st.set_border_width_all(1)
		st.content_margin_left = 12
		st.content_margin_right = 16
		b.add_theme_stylebox_override(s, st)
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 10)
	b.add_child(h)
	var cap := keycap(key, main)
	cap.name = "Key"
	h.add_child(cap)
	var l := label(text, 18 if main else 16, BONE_HI if main else Color(BONE, 0.9), SERIF)
	l.name = "Text"
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	var fit := func() -> void:
		var m := h.get_combined_minimum_size()
		b.custom_minimum_size = Vector2(m.x + 30.0, 46.0 if main else 42.0)
		h.position = (Vector2(maxf(b.size.x, b.custom_minimum_size.x), maxf(b.size.y, b.custom_minimum_size.y)) - m) * 0.5      # 버튼이 늘어나도 늘 한가운데
		h.size = m
	h.minimum_size_changed.connect(fit)
	b.resized.connect(fit)
	b.ready.connect(fit)
	# 못 누를 때는 글씨까지 흐리게
	b.draw.connect(func() -> void: h.modulate.a = 0.4 if b.disabled else 1.0)
	return b


## 부드러운 빛 번짐 (원을 여러 겹 겹치면 나이테처럼 띠가 보여서, 매끈하게 옅어지는 그림 하나로)
static var _glow_tex: GradientTexture2D

static func glow(ci: CanvasItem, center: Vector2, radius: float, col: Color) -> void:
	if _glow_tex == null:
		var g := Gradient.new()
		var off := PackedFloat32Array()
		var cols := PackedColorArray()
		for i in 9:
			var t := i / 8.0
			off.append(t)
			cols.append(Color(1, 1, 1, pow(0.5 + 0.5 * cos(t * PI), 1.4)))
		g.offsets = off
		g.colors = cols
		_glow_tex = GradientTexture2D.new()
		_glow_tex.gradient = g
		_glow_tex.width = 256
		_glow_tex.height = 256
		_glow_tex.fill = GradientTexture2D.FILL_RADIAL
		_glow_tex.fill_from = Vector2(0.5, 0.5)
		_glow_tex.fill_to = Vector2(1.0, 0.5)
	ci.draw_texture_rect(_glow_tex, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, col)


static func key_text(b: Button, text: String) -> void:
	var l: Label = b.find_child("Text", true, false)
	if l and l.text != text:
		l.text = text
