extends Button
## 화물칸 나무상자 하나 (크라켄의 배 · 화물칸 칸). 눌러서 고르면 뚜껑이 튀어 열리고 안에 든 것이 떠오름.
## 몸통 · 뚜껑은 3D 로 만든 나무상자를 찍은 그림, 번호는 놋쇠 명판.

const W := 150.0
const H := 138.0
const TOP := 26.0          ## 위 뚜껑(윗면) 높이
const BODY := preload("res://textures/ui/crate_body.png")      ## quick_shot 의 crateart 모드로 3D 에서 뽑은 그림
const LID := preload("res://textures/ui/crate_lid.png")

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
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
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
	var oy := 60.0 - (6.0 if hov else 0.0) + absf(sin(_t * 31.0)) * shake * -3.0
	var o := Vector2(ox, oy)
	var k := 1.0 - dim * 0.6
	var tint := Color(k, k, k)
	var full := Rect2(o, Vector2(W, H))
	# 바닥 그림자 (들리면 조금 옅고 넓게)
	HudStyle.glow(self, Vector2(o.x + W * 0.5, 60.0 + H - 4.0), W * 0.62, Color(0, 0, 0, 0.42 if hov else 0.55))
	# 고른 상자 · 마우스를 올린 상자: 뒤에서 놋쇠빛이 번짐
	if picked or hov:
		HudStyle.glow(self, full.get_center(), W * 0.95, Color(HudStyle.BRASS_HI, 0.55 if picked else 0.36 + 0.08 * sin(_t * 5.0)))
	draw_texture_rect(BODY, full, false, tint * (Color(1.14, 1.12, 1.06) if hov or picked else Color.WHITE))
	# 번호: 놋쇠 명판
	var c := o + Vector2(W * 0.496, H * 0.655)
	draw_circle(c + Vector2(0, 2), 19.5, Color(0, 0, 0, 0.45))
	draw_circle(c, 18.5, Color(0.42, 0.32, 0.15) * tint)
	draw_circle(c, 16.0, Color(0.09, 0.075, 0.05) * tint)
	draw_arc(c, 18.0, 0, TAU, 40, Color(HudStyle.BRASS_HI, 0.9) * Color(k, k, k, 1), 1.5, true)
	var num := str(number)
	var ns := HudStyle.OLD.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, 27)
	draw_string(HudStyle.OLD, c + Vector2(-ns.x * 0.5, 8.5), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, HudStyle.BRASS_HI * tint)
	if lid > 0.0:
		# 안에 든 것: 상자 속에서 떠오름
		if content_tex:
			var cy := o.y + TOP - rise * 46.0
			var isz := 62.0
			HudStyle.glow(self, Vector2(o.x + W * 0.5, cy - 8), 78.0 * rise, Color(1.0, 0.86, 0.5, 0.6 * rise))
			draw_texture_rect(content_tex, Rect2(o.x + W * 0.5 - isz * 0.5, cy - isz * 0.5 - 8, isz, isz), false, Color(content_tint, minf(1.0, rise * 1.6)))
		# 날아가는 뚜껑
		var cen := o + Vector2(W * 0.5, H * 0.16)
		var la := clampf(1.25 - lid * 1.25, 0.0, 1.0)
		draw_set_transform(cen + Vector2(-24.0, -64.0) * lid, -0.7 * lid, Vector2.ONE)
		draw_texture_rect(LID, Rect2(o - cen, Vector2(W, H)), false, Color(1, 1, 1, la))
		draw_set_transform(Vector2.ZERO)
	else:
		draw_texture_rect(LID, full, false, tint * (Color(1.14, 1.12, 1.06) if hov or picked else Color.WHITE))
	# 아래 글씨 (안에 든 것)
	if content_text != "" and rise > 0.3:
		var font: Font = HudStyle.SERIF
		var ts := font.get_string_size(content_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
		var tp := Vector2(size.x * 0.5 - ts.x * 0.5, o.y + H + 30)
		draw_string_outline(font, tp, content_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Color(0, 0, 0, 0.8))
		draw_string(font, tp, content_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, content_col)


func _has_point(point: Vector2) -> bool:
	return Rect2(Vector2((size.x - W) * 0.5, 50.0), Vector2(W, H + 14.0)).has_point(point)
