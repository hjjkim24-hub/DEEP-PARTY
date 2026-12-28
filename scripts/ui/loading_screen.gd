extends Control
## 맵을 여는 동안 보이는 화면: 천천히 도는 놋쇠 나침반 + 맵 이름 + 차오르는 줄.
## progress 를 0 ~ 1 로 올려 주면 줄이 부드럽게 따라감

const HudStyle := preload("res://scripts/ui/hud_style.gd")
const COMPASS := preload("res://textures/ui/map/compass.png")

var progress := 0.0
var title := ""
var note := ""        ## 아래 작은 글 ("" = 불러오는 중...)
var _shown := 0.0
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS


func open(t: String) -> void:
	title = t
	progress = 0.0
	_shown = 0.0
	visible = true
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var d := minf(delta, 0.1)
	_t += d
	_shown = lerpf(_shown, progress, 1.0 - exp(-d * 5.0))
	queue_redraw()


func _draw() -> void:
	var s := size
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.008, 0.024, 0.03))
	var c := s * 0.5 + Vector2(0, -60 if title != "" else -20)
	# 나침반: 바늘은 천천히 흔들리며 돌아감 (갈색 그림을 놋쇠빛으로 밝혀서)
	var r := 105.0
	draw_set_transform(c, _t * 0.5 + sin(_t * 1.3) * 0.25, Vector2.ONE)
	draw_texture_rect(COMPASS, Rect2(-r, -r, r * 2, r * 2), false, Color(2.1, 1.75, 1.15, 0.9))
	draw_set_transform(Vector2.ZERO)
	var y := c.y + r + 64.0
	if title != "":
		_center(title, 46, y, HudStyle.BONE_HI, HudStyle.SERIF)
		y += 34.0
	# 차오르는 줄 (양 끝 마름모)
	var w := 360.0
	var x0 := s.x * 0.5 - w * 0.5
	draw_line(Vector2(x0, y), Vector2(x0 + w, y), Color(HudStyle.BRASS, 0.25), 2.0)
	draw_line(Vector2(x0, y), Vector2(x0 + w * clampf(_shown, 0.0, 1.0), y), HudStyle.BRASS_HI, 3.0)
	for px in [x0, x0 + w]:
		var p := Vector2(px, y)
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -5), p + Vector2(5, 0), p + Vector2(0, 5), p + Vector2(-5, 0)]), HudStyle.BRASS)
	_center(note if note != "" else tr("Loading..."), 22, y + 40.0, HudStyle.MUTED, HudStyle.SERIF)


func _center(t: String, fs: int, y: float, col: Color, font: Font) -> void:
	var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2(size.x * 0.5 - tw * 0.5, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
