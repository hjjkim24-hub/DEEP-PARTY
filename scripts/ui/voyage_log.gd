class_name VoyageLog
extends Control

const Rules := preload("res://scripts/board/rules.gd")
## 가운데 위 항해 일지: "항해 · 라운드" + 3 / 20, 그 아래 크라켄의 분노 (다음 크라켄 차례까지 칸 막대)
##   보드 진행 상태는 세션에서 매 프레임 읽어 옴 (바뀔 때만 다시 그림)

const KRAKEN := preload("res://textures/ui/hud/kraken.png")
var W := 320.0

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
	_cap = HudStyle.label("", 13, Color(HudStyle.BRASS_HI, 0.85), HudStyle.SERIF)
	_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_cap)
	_num = HudStyle.label("", 32, HudStyle.BONE_HI, HudStyle.OLD)
	_num.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_num)
	_icon = HudStyle.tex(KRAKEN, Vector2(22, 22))
	add_child(_icon)
	_threat = HudStyle.label("", 14, Color(0.95, 0.66, 0.6), HudStyle.SERIF)
	add_child(_threat)
	_count = HudStyle.label("", 14, Color(HudStyle.BONE, 0.85), HudStyle.SERIF)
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
			threat = tr("UNTIL THE KRAKEN RISES")
			seg = Rules.KRAKEN_WAKE_ROUND
			fill = clampi(r, 0, seg)
			var left: int = Rules.KRAKEN_WAKE_ROUND - r + 1
			count = tr("THIS ROUND") if left <= 1 else tr("%d RND") % left
		else:
			threat = tr("KRAKEN ATTACK")
			seg = Rules.kraken_every(r)
			fill = clampi(seg - int(cd) + 1, 0, seg)
			count = tr("THIS ROUND") if int(cd) <= 1 else tr("%d RND") % int(cd)
			if s.has_method("_rage_due") and bool(s.call("_rage_due", r)):      # 사나워지는 라운드: 끝나자마자 바로 공격
				fill = seg
				count = tr("THIS ROUND")
	if s.has_method("race_status"):
		# 해변 레이스: 크라켄 대신 우승 조건
		var rs: Array = s.call("race_status")
		threat = String(rs[0])
		count = String(rs[1])
		if rs.size() > 2 and rs[2] is Texture2D:
			_icon.texture = rs[2]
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
	# 글 길이에 맞춰 판 폭을 넉넉히 (양옆 46px 이상 여백)
	var bar := 120.0 if _seg > 0 else 0.0
	var tw := _tw(_threat)
	var cw := _tw(_count)
	var total := 0.0
	if _show_threat:
		total = 26.0 + 8.0 + tw + (14.0 + bar if bar > 0 else 0.0) + 14.0 + cw
	W = maxf(320.0, total + 96.0)
	var h := 104.0 if _show_threat else 66.0
	size = Vector2(W, h)
	position = Vector2((get_parent_area_size().x - W) * 0.5, 12.0)
	_cap.position = Vector2(0, 9)
	_cap.size = Vector2(W, 16)
	_num.position = Vector2(0, 21)
	_num.size = Vector2(W, 36)
	_icon.visible = _show_threat
	_threat.visible = _show_threat
	_count.visible = _show_threat
	if _show_threat:
		var x := (W - total) * 0.5
		_icon.size = Vector2(22, 22)
		_icon.position = Vector2(x + 2, 71)
		set_meta("medal", Vector2(x + 13, 82))
		x += 26.0 + 8.0
		_threat.position = Vector2(x, 72)
		_threat.size = Vector2(tw + 2, 20)
		x += tw + 14.0
		set_meta("bar_x", x)
		set_meta("bar_w", bar)
		x += bar + (14.0 if bar > 0 else 0.0)
		_count.position = Vector2(x, 72)
		_count.size = Vector2(cw + 2, 20)
	queue_redraw()


func _draw() -> void:
	var mid := size.x * 0.5
	# 판: 가운데 짙고 양 끝으로 옅어지는 먹색 + 위아래 두 줄 놋쇠 선
	var c0 := Color(HudStyle.INK, 0.35)
	var c1 := Color(HudStyle.INK, 0.92)
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(mid, 0), Vector2(mid, size.y), Vector2(0, size.y)]), PackedColorArray([c0, c1, c1, c0]))
	draw_polygon(PackedVector2Array([Vector2(mid, 0), Vector2(size.x, 0), Vector2(size.x, size.y), Vector2(mid, size.y)]), PackedColorArray([c1, c0, c0, c1]))
	for y in [0.0, size.y]:
		_fade_line(y, Color(HudStyle.BRASS, 0.7), 1.0)
		_fade_line(y + (3.0 if y == 0.0 else -3.0), Color(HudStyle.BRASS, 0.28), 1.0)
	# 위 가운데 놋쇠 마름모 장식
	_diamond(Vector2(mid, 0), 4.5, HudStyle.BRASS_HI)
	_diamond(Vector2(mid, size.y), 4.5, HudStyle.BRASS_HI)
	# 라운드 숫자 양옆 가는 선 + 작은 마름모
	var nw := _tw(_num) * 0.5 + 20.0
	for sgn in [-1.0, 1.0]:
		var a := Vector2(mid + sgn * nw, 40)
		draw_line(a, a + Vector2(sgn * 60.0, 0), Color(HudStyle.BRASS, 0.55), 1.0)
		_diamond(a + Vector2(sgn * 66.0, 0), 3.0, Color(HudStyle.BRASS, 0.8))
	if _show_threat:
		# 구분선
		var y := 62.0
		draw_line(Vector2(mid - size.x * 0.32, y), Vector2(mid + size.x * 0.32, y), Color(HudStyle.BRASS, 0.22), 1.0)
		# 크라켄 표식 둥근 메달
		var m: Vector2 = get_meta("medal", Vector2.ZERO)
		draw_circle(m, 14.0, Color(0.16, 0.03, 0.04, 0.95))
		draw_arc(m, 14.0, 0, TAU, 40, Color(HudStyle.CRIMSON, 0.85), 1.2)
		draw_arc(m, 16.5, 0, TAU, 40, Color(HudStyle.BRASS, 0.35), 1.0)
		var bw: float = get_meta("bar_w", 0.0)
		if bw > 0.0 and _seg > 0:
			var bx: float = get_meta("bar_x", 0.0)
			var gap := 4.0
			var sw := (bw - gap * (_seg - 1)) / _seg
			var hot: bool = _fill >= _seg
			var glow: float = 0.75 + 0.25 * sin(_pulse * 5.0) if hot else 1.0
			for k in _seg:
				var r := Rect2(bx + k * (sw + gap), 79, sw, 6)
				draw_rect(r.grow(1.0), Color(HudStyle.BRASS, 0.35), false, 1.0)
				draw_rect(r, Color(0.2, 0.05, 0.06, 0.95), true)
				if k < _fill:
					draw_rect(r, Color(HudStyle.CRIMSON.lightened(0.12), glow), true)
					draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), Color(1, 0.72, 0.64, 0.55 * glow), true)
					if hot:
						draw_rect(r.grow(3.0), Color(HudStyle.CRIMSON, 0.12 * glow), true)


func _fade_line(y: float, c: Color, w: float) -> void:
	var n := 24
	for i in n:
		var t0 := float(i) / n
		var t1 := float(i + 1) / n
		var a := 1.0 - absf((t0 + t1) - 1.0)
		draw_line(Vector2(size.x * t0, y), Vector2(size.x * t1, y), Color(c, c.a * a), w)


func _diamond(c: Vector2, d: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0)]), col)
