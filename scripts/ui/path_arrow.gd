extends Button
## 갈림길에서 고르는 화살표: 물속에서 은은하게 빛나는 화살표 하나 (나침반 · 원판 없이).
##   꼬리는 투명하게 사라지고 끝으로 갈수록 밝은 청록빛, 바깥에 옅은 빛무리,
##   빛 한 줄기가 꼬리에서 끝으로 천천히 흐르고, 작은 빛 알갱이 몇 개가 곁에서 떠다님.
##   마우스를 올리면 조금 커지며 밝아지고 가리키는 쪽으로 살짝 나아감 / 잠기면 잿빛.
## 화면 위치는 보드 스크립트가 매 프레임 3D 칸 위치에 맞춰 옮겨 줘요.

const GLOW := Color(0.55, 0.95, 0.95)      ## 청록빛
const HALO := Color(0.45, 0.55, 1.0)       ## 바깥 빛무리 (살짝 보랏빛)
const CORE := Color(0.95, 1.0, 0.98)
const LEN := 74.0                          ## 화살표 길이 (꼬리 ~ 끝)

var angle := 0.0
var tile := -1
var locked := false
var _t := 0.0
var _hover := false
var _h := 0.0


func _ready() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(LEN * 2.0, LEN * 2.0)
	size = custom_minimum_size
	pivot_offset = size * 0.5
	for k in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(k, StyleBoxEmpty.new())
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func() -> void: _hover = true)
	mouse_exited.connect(func() -> void: _hover = false)
	set_meta("sfx", "tick")
	_t = randf() * 3.0
	modulate.a = 0.0
	scale = Vector2.ONE * 0.6
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "modulate:a", 1.0, 0.35)
	tw.tween_property(self, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_t += delta
	disabled = locked
	mouse_default_cursor_shape = Control.CURSOR_ARROW if locked else Control.CURSOR_POINTING_HAND
	_h = move_toward(_h, 1.0 if _hover and not locked else 0.0, delta * 5.0)
	queue_redraw()


## 화살표 모양 (가운데 기준, +x 방향): 가는 몸통 + 날렵한 머리, s = 굵기 배율
func _shape(s: float, push: float) -> PackedVector2Array:
	var tail := -LEN * 0.55 + push
	var neck := LEN * 0.12 + push
	var tip := LEN * 0.5 + push
	var bw := 4.5 * s
	var hw := 15.0 * s
	return PackedVector2Array([
		Vector2(tail, -bw * 0.4), Vector2(neck, -bw), Vector2(neck - 6.0 * s, -hw),
		Vector2(tip, 0), Vector2(neck - 6.0 * s, hw), Vector2(neck, bw), Vector2(tail, bw * 0.4)])


func _xf(pts: PackedVector2Array, c: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(c + p.rotated(angle))
	return out


func _draw() -> void:
	var c := size * 0.5
	var a := 0.4 if locked else 1.0
	var breath := 0.5 + 0.5 * sin(_t * 2.2)
	var push := sin(_t * 2.2) * 2.5 + _h * 6.0            # 가리키는 쪽으로 숨 쉬듯 나아갔다 돌아옴
	var gcol := GLOW.lerp(Color(0.7, 0.72, 0.72), 1.0 if locked else 0.0)
	var hcol := HALO.lerp(Color(0.5, 0.5, 0.5), 1.0 if locked else 0.0)
	# 바깥 빛무리 (크게 → 작게, 아주 옅게 겹침)
	for k in 5:
		var s := 2.6 - k * 0.3 + _h * 0.3
		var col := hcol.lerp(gcol, k / 4.0)
		draw_colored_polygon(_xf(_shape(s, push), c), Color(col, (0.035 + 0.02 * breath + _h * 0.03) * a))
	# 몸통: 꼬리는 투명, 끝으로 갈수록 밝게 (꼭짓점 색으로 그러데이션)
	var body := _xf(_shape(1.0 + _h * 0.12, push), c)
	var cols := PackedColorArray()
	var raw := _shape(1.0, push)
	for p in raw:
		var f := clampf((p.x - (-LEN * 0.55 + push)) / LEN, 0.0, 1.0)
		cols.append(Color(gcol.lerp(CORE, f * 0.6), (0.08 + 0.85 * pow(f, 0.8)) * a))
	draw_polygon(body, cols)
	# 가장자리 가는 빛선 (머리 쪽만 또렷하게)
	var head := PackedVector2Array([body[2], body[3], body[4]])
	draw_polyline(head, Color(CORE, (0.7 + 0.3 * breath) * a), 1.4, true)
	# 꼬리에서 끝으로 흐르는 빛 한 줄기
	var u := fmod(_t * 0.6, 1.0)
	var along := Vector2.from_angle(angle)
	var px := lerpf(-LEN * 0.5, LEN * 0.42, u) + push
	var sweep := c + along * px
	var sw_a := sin(u * PI) * (0.55 + _h * 0.3) * a
	draw_circle(sweep, 5.0, Color(CORE, sw_a * 0.35))
	draw_circle(sweep, 2.2, Color(CORE, sw_a))
	# 곁에서 떠다니는 작은 빛 알갱이 3 개
	var side := along.orthogonal()
	for k in 3:
		var ph := _t * (0.5 + k * 0.17) + k * 2.1
		var q := c + along * (sin(ph) * LEN * 0.35 + push * 0.5) + side * (cos(ph * 1.3) * 22.0 + (k - 1) * 10.0)
		var ma := (0.25 + 0.25 * sin(ph * 2.0)) * a
		draw_circle(q, 1.6, Color(CORE, ma))
		draw_circle(q, 4.0, Color(gcol, ma * 0.25))


func _has_point(point: Vector2) -> bool:
	# 화살표 둘레 (빛무리 포함) 만 누를 수 있게
	var d := (point - size * 0.5).rotated(-angle)
	return d.x > -LEN * 0.6 and d.x < LEN * 0.6 and absf(d.y) < 26.0
