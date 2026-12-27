class_name SecretCard
extends Control
## 몰래 고르고 한꺼번에 공개하는 칸(눈치 게임 · 해적 가위바위보 · 해적의 맹세)의 카드 한 장.
##   찬스 카드와 같은 나침반 뒷면 · 양피지 앞면. 생각 중(어두운 뒷면 + …) → 고름(뒷면 + 붉은 밀랍 봉인) → 뒤집힘(먹 문양) → 결과 띠

const FRONT := preload("res://textures/ui/cards/secret/front.png")
const BACK := preload("res://textures/ui/cards/secret/back.png")
const CARD := Vector2(134, 194)
const INK_C := Color(0.17, 0.1, 0.055)
const GOOD := Color(1.0, 0.86, 0.45)
const BAD := Color(1.0, 0.5, 0.42)

var _name := ""
var _col := Color.WHITE
var _state := 0         ## 0 생각 중 · 1 봉인 · 2 앞면
var _face := {}         ## {num} 또는 {tex, name}
var _res := ""          ## 결과 띠 글 ("+3" · "-4" · "승" …)
var _tone := 0          ## 1 좋음 · -1 나쁨 · 0 그대로
var _glow := 0.0
var _t := 0.0


func setup(who: String, col: Color) -> void:
	_name = who
	_col = col
	custom_minimum_size = CARD + Vector2(0, 36)
	pivot_offset = CARD * 0.5
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func seal() -> void:
	if _state != 0:
		return
	_state = 1
	queue_redraw()
	var t := create_tween()
	t.tween_property(self, "scale", Vector2.ONE * 1.07, 0.08)
	t.tween_property(self, "scale", Vector2.ONE, 0.14)


func flip(face: Dictionary) -> void:
	var t := create_tween()
	t.tween_property(self, "scale:x", 0.0, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void:
		_state = 2
		_face = face
		queue_redraw())
	t.tween_property(self, "scale:x", 1.0, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func result(text: String, tone: int) -> void:
	_res = text
	_tone = tone
	queue_redraw()
	var t := create_tween()
	t.tween_method(func(v: float) -> void:
		_glow = v
		queue_redraw(), 0.0, 1.0, 0.25)
	var b := create_tween()
	if tone < 0:
		for k in 3:
			b.tween_property(self, "rotation", 0.045, 0.05)
			b.tween_property(self, "rotation", -0.045, 0.05)
		b.tween_property(self, "rotation", 0.0, 0.05)
	elif tone > 0:
		b.tween_property(self, "scale", Vector2.ONE * 1.08, 0.12)
		b.tween_property(self, "scale", Vector2.ONE, 0.18)


## 공개 직전 들썩 (박자)
func bob() -> void:
	var t := create_tween()
	t.tween_property(self, "scale", Vector2(1.03, 0.95), 0.08)
	t.tween_property(self, "scale", Vector2.ONE, 0.12)


func _process(d: float) -> void:
	if _state == 0:
		_t += d
		queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, CARD)
	for k in 4:      # 그림자 · 결과 빛
		draw_rect(r.grow(2.0 + k * 3.0), Color(0, 0, 0, 0.1), true)
	if _tone != 0 and _glow > 0.0:
		var gc := GOOD if _tone > 0 else BAD
		for k in 6:
			draw_rect(r.grow(2.0 + k * 2.5), Color(gc, 0.13 * _glow), true)
	if _state < 2:
		draw_texture_rect(BACK, r, false, Color(0.42, 0.45, 0.5) if _state == 0 else Color.WHITE)
		if _state == 0:
			for k in 3:
				var up := maxf(0.0, sin(_t * 5.0 - k * 0.7)) * 6.0
				var c := Vector2(CARD.x * 0.5 + (k - 1) * 20.0, CARD.y * 0.5 - up)
				draw_circle(c, 7.0, Color(0, 0, 0, 0.55))
				draw_circle(c, 5.0, HudStyle.BONE_HI)
		else:
			_wax(Vector2(CARD.x * 0.5, CARD.y - 26.0))
	else:
		face(self, r, _face, Color(1.0, 0.8, 0.76) if _tone < 0 else Color.WHITE, _res == "")
		if _res != "":
			_ribbon()
	# 이름표: 먹색 띠 + 말 색 줄
	var np := Rect2(0, CARD.y + 8, CARD.x, 27)
	draw_rect(np, Color(HudStyle.INK, 0.85), true)
	draw_rect(Rect2(np.position, Vector2(CARD.x, 3)), _col, true)
	var fs := 16
	var nm := _name
	while nm.length() > 2 and HudStyle.SERIF.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > CARD.x - 12:
		nm = nm.substr(0, nm.length() - 2) + "…"
	draw_string(HudStyle.SERIF, np.position + Vector2(6, 21), nm, HORIZONTAL_ALIGNMENT_CENTER, CARD.x - 12, fs, HudStyle.BONE_HI)


## 양피지 앞면: 먹 문양(또는 숫자) + 아래 이름. 고르는 카드(SecretChoice)도 같이 씀
static func face(c: CanvasItem, r: Rect2, f: Dictionary, tint := Color.WHITE, caption := true) -> void:
	c.draw_texture_rect(FRONT, r, false, tint)
	var w := r.size.x
	var h := r.size.y
	if f.has("num"):
		var fs := int(h * 0.5)
		var s := str(f["num"])
		var y := r.position.y + h * 0.5 + fs * 0.33
		c.draw_string(HudStyle.OLD, Vector2(r.position.x, y), s, HORIZONTAL_ALIGNMENT_CENTER, w, fs, INK_C)
		return
	var sz := w * 0.64
	var top := 0.2
	c.draw_texture_rect(f["tex"], Rect2(r.position + Vector2((w - sz) * 0.5, h * top), Vector2(sz, sz)), false)
	if caption:
		var fs := int(w * 0.135)
		c.draw_string(HudStyle.SERIF, r.position + Vector2(0, h * 0.745), String(f["name"]), HORIZONTAL_ALIGNMENT_CENTER, w, fs, INK_C)
		var lines := String(f.get("sub", "")).split("\n")
		for k in lines.size():
			c.draw_string(HudStyle.SERIF, r.position + Vector2(0, h * (0.815 + 0.065 * k)), lines[k], HORIZONTAL_ALIGNMENT_CENTER, w, int(w * 0.093), Color(INK_C, 0.85))


## 붉은 밀랍 봉인 (닻 자국)
func _wax(c: Vector2) -> void:
	var pts := PackedVector2Array()
	for k in 28:
		var a := k * TAU / 28.0
		pts.append(c + Vector2(cos(a), sin(a)) * (17.0 + 1.6 * sin(a * 5.0 + 1.0) + 1.0 * sin(a * 3.0)))
	var sh := PackedVector2Array()
	for v in pts:
		sh.append(v + Vector2(1.5, 3.0))
	draw_colored_polygon(sh, Color(0, 0, 0, 0.45))
	draw_colored_polygon(pts, Color(0.55, 0.07, 0.07))
	draw_arc(c, 12.0, 0, TAU, 28, Color(0.36, 0.03, 0.04), 2.0, true)
	draw_arc(c + Vector2(-1, -1), 15.0, 3.4, 5.0, 10, Color(0.88, 0.32, 0.28, 0.8), 2.0, true)
	var ink := Color(0.32, 0.02, 0.03)
	draw_circle(c + Vector2(0, -6), 2.4, ink)
	draw_line(c + Vector2(0, -5), c + Vector2(0, 7), ink, 2.4)
	draw_line(c + Vector2(-4, -2), c + Vector2(4, -2), ink, 2.0)
	draw_arc(c + Vector2(0, 1), 6.0, 0.3, PI - 0.3, 10, ink, 2.4)


## 결과 띠: 카드 아래쪽을 가로지르는 리본
func _ribbon() -> void:
	var y := CARD.y - 58.0
	var rr := Rect2(-5, y, CARD.x + 10, 38)
	var bg := Color(0.33, 0.24, 0.07) if _tone > 0 else (Color(0.42, 0.06, 0.06) if _tone < 0 else Color(0.13, 0.17, 0.18))
	for s in [0, 1]:      # 뒤로 접힌 끝
		var x := rr.position.x if s == 0 else rr.end.x
		var d := 1.0 if s == 0 else -1.0
		draw_colored_polygon(PackedVector2Array([Vector2(x, rr.end.y), Vector2(x + 5 * d, rr.end.y), Vector2(x + 5 * d, rr.end.y + 7)]), bg.darkened(0.55))
	draw_rect(rr, bg, true)
	var edge := HudStyle.BRASS_HI if _tone >= 0 else Color(0.95, 0.5, 0.42)
	draw_line(rr.position + Vector2(0, 3), Vector2(rr.end.x, y + 3), Color(edge, 0.75), 1.0)
	draw_line(Vector2(rr.position.x, rr.end.y - 3), rr.end - Vector2(0, 3), Color(edge, 0.75), 1.0)
	var num := _res.is_valid_int() or _res.begins_with("+")
	var f: Font = HudStyle.OLD if num else HudStyle.SERIF
	var fs := 32 if num else 22
	draw_string(f, Vector2(0, y + (30 if num else 27)), _res, HORIZONTAL_ALIGNMENT_CENTER, CARD.x, fs, GOOD if _tone > 0 else (Color(1.0, 0.84, 0.8) if _tone < 0 else HudStyle.BONE_HI))
