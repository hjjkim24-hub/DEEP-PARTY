class_name BluffCard
extends Control
## 눈치 게임 카드 한 장: 생각 중(…) → 엎어 놓음(?) → 숫자 공개 (혼자면 놋쇠빛 +n, 겹치면 붉은 -n)

const NUM := preload("res://fonts/Poppins-Bold.ttf")
const SZ := Vector2(150, 168)
var _col := Color.WHITE
var _name := ""
var _state := 0      ## 0 생각 중 · 1 엎어 놓음 · 2 공개
var _n := 0
var _match := false
var _t := 0.0


func setup(who: String, col: Color) -> void:
	_name = who
	_col = col
	custom_minimum_size = SZ
	pivot_offset = SZ * 0.5
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func seal() -> void:
	if _state == 0:
		await _flip(func() -> void: _state = 1)


func reveal(n: int, matched: bool) -> void:
	await _flip(func() -> void:
		_state = 2
		_n = n
		_match = matched)
	if matched:
		var t := create_tween()
		for k in 3:
			t.tween_property(self, "rotation", 0.05, 0.05)
			t.tween_property(self, "rotation", -0.05, 0.05)
		t.tween_property(self, "rotation", 0.0, 0.05)
	else:
		var t := create_tween()
		t.tween_property(self, "scale", Vector2.ONE * 1.1, 0.12)
		t.tween_property(self, "scale", Vector2.ONE, 0.16)


func _flip(mid: Callable) -> void:
	var t := create_tween()
	t.tween_property(self, "scale:x", 0.0, 0.1)
	t.tween_callback(func() -> void:
		mid.call()
		queue_redraw())
	t.tween_property(self, "scale:x", 1.0, 0.12)
	await t.finished


func _process(d: float) -> void:
	if _state == 0:
		_t += d
		queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, SZ)
	var edge := Color(HudStyle.BRASS, 0.55)
	var bg := Color(HudStyle.INK, 0.92)
	if _state == 1:
		bg = Color(0.1, 0.13, 0.19, 0.96)
	elif _state == 2:
		bg = Color(0.26, 0.06, 0.06, 0.96) if _match else Color(0.24, 0.18, 0.06, 0.96)
		edge = Color(0.95, 0.4, 0.34) if _match else HudStyle.BRASS_HI
	draw_rect(r, bg, true)
	draw_rect(Rect2(0, 0, SZ.x, 5), _col, true)
	draw_rect(r, edge, false, 2.0 if _state == 2 else 1.0)
	# 이름
	var f: Font = HudStyle.SERIF
	var fs := 16
	var nm := _name
	while nm.length() > 2 and f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > SZ.x - 16:
		nm = nm.substr(0, nm.length() - 2) + "…"
	draw_string(f, Vector2(8, 28), nm, HORIZONTAL_ALIGNMENT_CENTER, SZ.x - 16, fs, Color(HudStyle.BONE_HI, 0.95))
	var c := Vector2(SZ.x * 0.5, 94)
	match _state:
		0:
			for k in 3:
				var up := maxf(0.0, sin(_t * 5.0 - k * 0.7)) * 5.0
				draw_circle(c + Vector2((k - 1) * 18, -up), 4.0, Color(HudStyle.BONE, 0.7))
		1:
			for k in range(-3, 4):      # 카드 뒷면 빗금
				draw_line(Vector2(c.x + k * 20 - 14, 48), Vector2(c.x + k * 20 + 14, 148), Color(HudStyle.BRASS, 0.16), 2.0)
			draw_string(NUM, Vector2(0, 118), "?", HORIZONTAL_ALIGNMENT_CENTER, SZ.x, 62, Color(HudStyle.BRASS_HI, 0.95))
		2:
			draw_string(NUM, Vector2(0, 118), ("-%d" if _match else "+%d") % _n, HORIZONTAL_ALIGNMENT_CENTER, SZ.x, 64, Color(1.0, 0.62, 0.55) if _match else Color(1.0, 0.87, 0.45))
