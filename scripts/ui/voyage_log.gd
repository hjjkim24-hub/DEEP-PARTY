class_name VoyageLog
extends Control

const Rules := preload("res://scripts/board/rules.gd")
## 가운데 위 항해 일지: "항해 · 라운드" + 3 / 20, 그 아래 크라켄의 분노 (다음 크라켄 차례까지 칸 막대)
##   보드 진행 상태는 세션에서 매 프레임 읽어 옴 (바뀔 때만 다시 그림)

const KRAKEN := preload("res://textures/ui/hud/kraken.png")
const W := 300.0

var s: Node                      ## 보드 세션
var _cap: Label
var _num: Label
var _threat: Label
var _count: Label
var _icon: TextureRect
var _key := ""
var _seg := 0
var _fill := 0
var _show_threat := false
var _pulse := 0.0


func setup(session: Node) -> void:
	s = session
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cap = HudStyle.label("", 12, Color(HudStyle.BRASS, 0.95), HudStyle.SERIF)
	_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_cap)
	_num = HudStyle.label("", 30, HudStyle.BONE_HI, HudStyle.OLD)
	_num.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_num)
	_icon = HudStyle.tex(KRAKEN, Vector2(18, 18))
	add_child(_icon)
	_threat = HudStyle.label("", 12, Color(0.93, 0.62, 0.56), HudStyle.SERIF)
	add_child(_threat)
	_count = HudStyle.label("", 12, Color(HudStyle.BONE, 0.8), HudStyle.SERIF)
	_count.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	add_child(_count)


func _process(delta: float) -> void:
	if s == null:
		return
	var rl: Control = s.get("_round_label")
	visible = rl != null and rl.visible
	if not visible:
		return
	var r := int(s.get("_round")) if s.get("_round") != null else 0
	var lim := int(s.call("_round_limit")) if s.has_method("_round_limit") else 0
	var cd = s.get("_attack_cd")
	var threat := ""
	var count := ""
	var seg := 0
	var fill := 0
	if cd != null and not bool(s.get("_over_shown") if s.get("_over_shown") != null else false):
		var awake := bool(s.get("_kraken_awake"))
		var w = s.get("world")
		var ship: bool = w != null and bool(w.get("on_ship"))
		if ship:
			threat = tr("ABOARD THE KRAKEN'S SHIP")
			var left: int = int(s.get("_ship_until")) - r + 1
			count = tr("%d RND") % maxi(left, 1)
		elif not awake:
			threat = tr("THE KRAKEN SLUMBERS")
			seg = Rules.KRAKEN_WAKE_ROUND
			fill = clampi(r, 0, seg)
			var left: int = Rules.KRAKEN_WAKE_ROUND - r + 1
			count = tr("THIS ROUND") if left <= 1 else tr("%d RND") % left
		else:
			threat = tr("KRAKEN'S WRATH")
			seg = Rules.kraken_every(r)
			fill = clampi(seg - int(cd) + 1, 0, seg)
			count = tr("THIS ROUND") if int(cd) <= 1 else tr("%d RND") % int(cd)
	var key := "%d|%d|%s|%s|%d|%d" % [r, lim, threat, count, seg, fill]
	if key != _key:
		_key = key
		_cap.text = tr("VOYAGE  ·  ROUND")
		_num.text = "%d / %d" % [maxi(r, 1), lim]
		_threat.text = threat
		_count.text = count
		_seg = seg
		_fill = fill
		_show_threat = threat != ""
		_layout()
	# 크라켄 차례가 이번 라운드면 막대가 천천히 맥박침
	_pulse += delta
	if _show_threat and _seg > 0 and _fill >= _seg:
		queue_redraw()


func _tw(l: Label) -> float:
	return l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x


func _layout() -> void:
	var h := 96.0 if _show_threat else 64.0
	size = Vector2(W, h)
	position = Vector2((get_parent_area_size().x - W) * 0.5, 14.0)
	_cap.position = Vector2(0, 8)
	_cap.size = Vector2(W, 16)
	_num.position = Vector2(0, 20)
	_num.size = Vector2(W, 36)
	_icon.visible = _show_threat
	_threat.visible = _show_threat
	_count.visible = _show_threat
	if _show_threat:
		var bar := 110.0 if _seg > 0 else 0.0
		var tw := _tw(_threat)
		var cw := _tw(_count)
		var total := 18.0 + 6.0 + tw + (10.0 + bar if bar > 0 else 0.0) + 10.0 + cw
		var x := (W - total) * 0.5
		_icon.position = Vector2(x, 66)
		x += 24.0
		_threat.position = Vector2(x, 66)
		_threat.size = Vector2(tw + 2, 18)
		x += tw + 10.0
		set_meta("bar_x", x)
		set_meta("bar_w", bar)
		x += bar + (10.0 if bar > 0 else 0.0)
		_count.position = Vector2(x, 66)
		_count.size = Vector2(cw + 2, 18)
	queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	# 가운데가 진하고 양 끝이 옅은 먹색 판
	var c0 := Color(HudStyle.INK, 0.55)
	var c1 := Color(HudStyle.INK, 0.9)
	var mid := rect.size.x * 0.5
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(mid, 0), Vector2(mid, size.y), Vector2(0, size.y)]), PackedColorArray([c0, c1, c1, c0]))
	draw_polygon(PackedVector2Array([Vector2(mid, 0), Vector2(size.x, 0), Vector2(size.x, size.y), Vector2(mid, size.y)]), PackedColorArray([c1, c0, c0, c1]))
	draw_line(Vector2(0, 0), Vector2(size.x, 0), Color(HudStyle.BRASS, 0.45), 1.0)
	draw_line(Vector2(0, size.y), Vector2(size.x, size.y), Color(HudStyle.BRASS, 0.45), 1.0)
	# 라운드 숫자 양옆 가는 선
	var nw := _tw(_num) * 0.5 + 18.0
	for sgn in [-1.0, 1.0]:
		var a := Vector2(mid + sgn * nw, 38)
		draw_line(a, a + Vector2(sgn * 52.0, 0), Color(HudStyle.BRASS, 0.5), 1.0)
		var d := a + Vector2(sgn * 58.0, 0)
		draw_colored_polygon(PackedVector2Array([d + Vector2(0, -3), d + Vector2(3, 0), d + Vector2(0, 3), d + Vector2(-3, 0)]), Color(HudStyle.BRASS, 0.7))
	# 모서리 꺾쇠
	for c in [[Vector2(-3, -3), 1.0, 1.0], [Vector2(size.x + 3, -3), -1.0, 1.0], [Vector2(-3, size.y + 3), 1.0, -1.0], [Vector2(size.x + 3, size.y + 3), -1.0, -1.0]]:
		var p: Vector2 = c[0]
		draw_line(p, p + Vector2(c[1] * 9.0, 0), HudStyle.BRASS, 1.5)
		draw_line(p, p + Vector2(0, c[2] * 9.0), HudStyle.BRASS, 1.5)
	if _show_threat:
		draw_line(Vector2(40, 60), Vector2(size.x - 40, 60), Color(HudStyle.BRASS, 0.18), 1.0)
		var bw: float = get_meta("bar_w", 0.0)
		if bw > 0.0 and _seg > 0:
			var bx: float = get_meta("bar_x", 0.0)
			var gap := 3.0
			var sw := (bw - gap * (_seg - 1)) / _seg
			var hot: bool = _fill >= _seg
			var glow: float = 0.75 + 0.25 * sin(_pulse * 5.0) if hot else 1.0
			for k in _seg:
				var r := Rect2(bx + k * (sw + gap), 73, sw, 5)
				draw_rect(r, Color(0.25, 0.06, 0.07, 0.9), true)
				if k < _fill:
					draw_rect(r, Color(HudStyle.CRIMSON.lightened(0.1), glow), true)
					draw_rect(Rect2(r.position, Vector2(r.size.x, 1.5)), Color(1, 0.7, 0.62, 0.5 * glow), true)
				draw_rect(r, Color(0, 0, 0, 0.6), false, 1.0)
