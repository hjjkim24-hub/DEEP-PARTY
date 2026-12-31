extends Control
## 도전 과제 한 장: 왼쪽에 보상 그림(감정 표현 메달 · 말 색 · 트로피), 가운데 이름 · 설명, 오른쪽에 진행도나 "달성".
##   popup = 달성 알림 (보상 안내 한 줄이 붙음)

const PieceDraw := preload("res://scripts/background/piece_draw.gd")
const TROPHY := preload("res://textures/ui/trophy.png")

var f: Dictionary
var popup := false


func setup(feat: Dictionary, as_popup := false) -> void:
	f = feat
	popup = as_popup
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(620, 112) if popup else Vector2(0, 84)


func _ready() -> void:
	Feats.changed.connect(queue_redraw)
	resized.connect(queue_redraw)


func _reward() -> String:
	if f.has("emote"):
		return tr("New emote: %s") % tr(GameState.EMOTE_NAMES[f["emote"]])
	if f.has("color"):
		return tr("New color: %s") % tr(GameState.PALETTE_NAMES[f["color"]])
	return ""


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var ok: bool = popup or Feats.has(f["id"])
	if popup:
		RuleCard.paint(self)
	else:
		var a := 0.86 if ok else 0.6
		draw_rect(r, Color(0.13, 0.095, 0.04, a) if ok else Color(HudStyle.INK, a))
		draw_rect(r, Color(HudStyle.BRASS_HI, 0.75) if ok else Color(HudStyle.BRASS, 0.28), false, 1.0)
	var h := size.y
	var c := Vector2(h * 0.5 + (14 if popup else 6), h * 0.5)
	var s := h * (0.74 if popup else 0.82)
	var dim := Color.WHITE if ok else Color(0.5, 0.52, 0.52, 0.75)
	if f.has("emote"):
		draw_texture_rect(EmoteKit.TEX[f["emote"]], Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false, dim)
	elif f.has("color"):
		PieceDraw.draw_pawn_real(self, c + Vector2(0, s * 0.46), s * 0.92, GameState.PALETTE[f["color"]] * Color(dim.r, dim.g, dim.b, dim.a), 1.0 if ok else 0.4)
	else:
		var ts := s * 0.8
		draw_texture_rect(TROPHY, Rect2(c - Vector2(ts, ts) * 0.5, Vector2(ts, ts)), false, dim)
	var x := h + (24.0 if popup else 14.0)
	var right := 0.0 if popup else 150.0
	var w := size.x - x - 16.0 - right
	if popup:
		_line(tr("CHALLENGE COMPLETE"), Vector2(x, 34), 16, Color(HudStyle.BRASS_HI, 0.95), w)
		_line(tr(f["name"]), Vector2(x, 66), 27, HudStyle.BONE_HI, w)
		_line(_reward() if _reward() != "" else tr(f["desc"]), Vector2(x, 92), 17, Color(HudStyle.BONE, 0.85), w)
		return
	_line(tr(f["name"]), Vector2(x, 36), 23, HudStyle.BONE_HI if ok else Color(HudStyle.BONE, 0.82), w)
	_line(tr(f["desc"]), Vector2(x, 63), 17, Color(HudStyle.BONE, 0.78 if ok else 0.62), w)
	# 오른쪽: 달성 / 진행 막대 + 보상
	var rx := size.x - right
	if ok:
		_line(tr("DONE"), Vector2(rx, h * 0.5 + 7), 20, HudStyle.BRASS_HI, right - 14, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var goal := int(f["goal"])
	var n: int = Feats.count(f["id"])
	var bar := Rect2(rx, h * 0.5 + 6, right - 20, 7)
	draw_rect(bar, Color(0, 0, 0, 0.45))
	if n > 0:
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * n / goal, bar.size.y)), HudStyle.BRASS)
	draw_rect(bar, Color(HudStyle.BRASS, 0.5), false, 1.0)
	_line("%d / %d" % [n, goal], Vector2(rx, h * 0.5 - 4), 18, Color(HudStyle.BONE, 0.8), right - 20, HORIZONTAL_ALIGNMENT_CENTER)


func _line(tx: String, at: Vector2, fs: int, col: Color, w: float, al := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	# 자리보다 길면 글씨를 조금 줄임
	var n := fs
	while n > 11 and HudStyle.SERIF.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x > w:
		n -= 1
	draw_string(HudStyle.SERIF, at + Vector2(0, 1), tx, al, w, n, Color(0, 0, 0, 0.6))
	draw_string(HudStyle.SERIF, at, tx, al, w, n, col)
