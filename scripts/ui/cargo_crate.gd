extends Button
## 화물칸 나무상자 하나 (크라켄의 배 · 화물칸 칸). 눌러서 고르면 뚜껑이 튀어 열리고 안에 든 것이 떠오름.
## 그림은 전부 _draw 로 그림: 널판 3장 + 대각선 버팀목 + 쇠 모서리 + 위 뚜껑(살짝 입체).

const W := 150.0
const H := 138.0
const TOP := 26.0          ## 위 뚜껑(윗면) 높이
const WOOD := Color("8a5a2c")
const WOOD_LT := Color("a8743c")
const WOOD_DK := Color("5a3818")
const LINE := Color("2a170a")
const IRON := Color("3a3a40")
const GOLD := Color("ffd76a")

var number := 1
var lid := 0.0             ## 0 = 닫힘, 1 = 뚜껑이 완전히 날아감
var shake := 0.0           ## 덜컹거림 세기
var dim := 0.0             ## 고르지 않은 상자: 어둡게
var picked := false
var content_tex: Texture2D
var content_tint := Color.WHITE
var content_text := ""
var content_col := Color.WHITE
var rise := 0.0            ## 안에 든 것이 떠오른 정도 0..1
var _t := 0.0
var _hover := false


func _ready() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(W + 60.0, H + 100.0)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func() -> void: _hover = true)
	mouse_exited.connect(func() -> void: _hover = false)
	set_meta("sfx", "tick")


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var hov := _hover and not disabled and lid <= 0.0
	var ox := (size.x - W) * 0.5 + sin(_t * 47.0) * shake * 5.0
	var oy := 60.0 - (4.0 if hov else 0.0) + absf(sin(_t * 31.0)) * shake * -3.0
	var o := Vector2(ox, oy)
	var k := 1.0 - dim * 0.55
	var tint := Color(k, k, k)
	# 그림자
	draw_rect(Rect2(o + Vector2(8, H - 6), Vector2(W - 16, 12)), Color(0, 0, 0, 0.35))
	# 앞면
	var front := Rect2(o + Vector2(0, TOP), Vector2(W, H - TOP))
	draw_rect(front, WOOD * tint)
	var fx0 := front.position.x
	var fy0 := front.position.y
	var fw := front.size.x
	var fh := front.size.y
	# 널판 3장 (틈 + 나뭇결)
	var ph := fh / 3.0
	for i in 3:
		var y := fy0 + i * ph
		var c := (WOOD if i % 2 == 0 else WOOD.lightened(0.06)) * tint
		draw_rect(Rect2(fx0 + 2, y + 2, fw - 4, ph - 4), c)
		for g in 3:
			var gy := y + ph * (0.3 + g * 0.22)
			draw_line(Vector2(fx0 + 14, gy), Vector2(fx0 + fw - 14, gy + sin(i * 3.1 + g) * 2.0), Color(WOOD_DK * tint, 0.35), 1.2)
		draw_line(Vector2(fx0, y), Vector2(fx0 + fw, y), LINE * tint, 2.0)
	# 테두리 각목
	var bt := 13.0
	for r in [Rect2(fx0, fy0, bt, fh), Rect2(fx0 + fw - bt, fy0, bt, fh)]:
		draw_rect(r, WOOD_LT * tint)
		draw_rect(r, LINE * tint, false, 2.0)
	# 대각선 버팀목
	var a := Vector2(fx0 + bt, fy0 + fh - 4)
	var b := Vector2(fx0 + fw - bt, fy0 + 4)
	var n := (b - a).normalized().orthogonal() * 8.0
	var brace := PackedVector2Array([a + n, b + n, b - n, a - n])
	draw_colored_polygon(brace, WOOD_LT * tint)
	draw_polyline(PackedVector2Array([a + n, b + n, b - n, a - n, a + n]), LINE * tint, 2.0)
	# 쇠 모서리 + 못
	for cx in [fx0, fx0 + fw]:
		for cy in [fy0, fy0 + fh]:
			var sx := 1.0 if cx == fx0 else -1.0
			var sy := 1.0 if cy == fy0 else -1.0
			var pts := PackedVector2Array([Vector2(cx, cy), Vector2(cx + sx * 26, cy), Vector2(cx + sx * 26, cy + sy * 8), Vector2(cx + sx * 8, cy + sy * 8), Vector2(cx + sx * 8, cy + sy * 26), Vector2(cx, cy + sy * 26)])
			draw_colored_polygon(pts, IRON * tint)
			draw_circle(Vector2(cx + sx * 4.5, cy + sy * 4.5), 2.4, Color(0.75, 0.75, 0.8) * tint)
	draw_rect(front, LINE * tint, false, 3.0)
	# 스텐실 번호
	var font := get_theme_default_font()
	var num := str(number)
	var ns := font.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, 30)
	var np := Vector2(fx0 + fw * 0.5 - ns.x * 0.5, fy0 + fh * 0.5 + 11)
	draw_circle(Vector2(fx0 + fw * 0.5, fy0 + fh * 0.5), 20, Color(WOOD_DK * tint, 0.9))
	draw_string(font, np, num, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1.0, 0.92, 0.75) * tint)
	# 윗면: 닫혔으면 뚜껑, 열렸으면 어두운 속 + 날아가는 뚜껑
	var tl := o + Vector2(0, TOP)
	var tr_ := o + Vector2(W, TOP)
	var back_r := o + Vector2(W - 16, 0)
	var back_l := o + Vector2(16, 0)
	var top := PackedVector2Array([tl, tr_, back_r, back_l])
	if lid > 0.0:
		draw_colored_polygon(top, Color(0.08, 0.05, 0.03))
		draw_polyline(PackedVector2Array([tl, tr_, back_r, back_l, tl]), LINE, 2.0)
		# 안에 든 것: 상자 속에서 떠오름
		if content_tex or content_text != "":
			var cy := o.y + TOP - rise * 46.0
			if content_tex:
				var isz := 62.0
				var glow := Color(1.0, 0.86, 0.5, 0.3 * rise)
				draw_circle(Vector2(o.x + W * 0.5, cy - 8), 46.0 * rise, glow)
				draw_texture_rect(content_tex, Rect2(o.x + W * 0.5 - isz * 0.5, cy - isz * 0.5 - 8, isz, isz), false, Color(content_tint, minf(1.0, rise * 1.6)))
		# 날아가는 뚜껑
		var lift := Vector2(-24.0 * lid, -64.0 * lid)
		var ang := -0.7 * lid
		var cen := (tl + tr_ + back_r + back_l) * 0.25
		var lid_pts := PackedVector2Array()
		for p in top:
			lid_pts.append(cen + (p - cen).rotated(ang) + lift)
		var la := clampf(1.25 - lid * 1.25, 0.0, 1.0)
		draw_colored_polygon(lid_pts, Color(WOOD_LT, la))
		lid_pts.append(lid_pts[0])
		draw_polyline(lid_pts, Color(LINE, la), 2.0)
	else:
		draw_colored_polygon(top, WOOD_LT * tint)
		for i in 3:
			var f := (i + 1) / 4.0
			draw_line(tl.lerp(back_l, f), tr_.lerp(back_r, f), Color(LINE * tint, 0.6), 1.5)
		draw_polyline(PackedVector2Array([tl, tr_, back_r, back_l, tl]), LINE * tint, 2.5)
	# 고른 상자: 금빛 테두리
	if picked or hov:
		var gc := Color(GOLD, 0.95 if picked else 0.6 + 0.3 * sin(_t * 6.0))
		draw_polyline(PackedVector2Array([back_l, back_r, tr_, o + Vector2(W, H), o + Vector2(0, H), tl, back_l]), gc, 4.0)
	# 아래 글씨 (안에 든 것)
	if content_text != "" and rise > 0.3:
		var ts := font.get_string_size(content_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
		var tp := Vector2(size.x * 0.5 - ts.x * 0.5, o.y + H + 28)
		draw_string_outline(font, tp, content_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Color(0, 0, 0, 0.8))
		draw_string(font, tp, content_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, content_col)


func _has_point(point: Vector2) -> bool:
	return Rect2(Vector2((size.x - W) * 0.5, 50.0), Vector2(W, H + 14.0)).has_point(point)
