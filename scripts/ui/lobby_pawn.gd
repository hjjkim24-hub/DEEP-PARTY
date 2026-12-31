extends Control
## 로비 카드 안의 큰 말 그림. 받침대 위에 서서 살짝 둥실거려요.
## 빈자리는 흐릿한 실루엣으로 보여줘요.
## (나중에 말 커스터마이징을 넣으면 여기서 모자·무늬 등을 그리면 돼요)

const PieceDraw := preload("res://scripts/background/piece_draw.gd")

var color := Color("eafffa")
var empty := false
var look: Dictionary = {}   ## 꾸미기 {"hat": "crown", ...}
var size_factor := 0.62     ## 영역 높이 대비 말 크기 (위쪽은 모자 자리)
var base_frac := 0.9        ## 받침대 위치 (영역 높이 비율)
var _t := 0.0
var _emo := ""              ## 미리 보는 감정 표현
var _emo_t := 0.0


func play_emote(id: String) -> void:
	_emo = id
	_emo_t = 0.0


func _ready() -> void:
	_t = randf() * 10.0


func _process(delta: float) -> void:
	_t += delta
	if _emo != "":
		_emo_t += delta
		if _emo_t > float(EmoteKit.DUR[_emo]):
			_emo = ""
	queue_redraw()


func _draw() -> void:
	var h := minf(size.y * size_factor, size.x * 1.25)
	var base := Vector2(size.x * 0.5, size.y * base_frac)
	# 받침대 + 은은한 빛
	var glow_a := 0.05 if empty else 0.12
	for i in 10:      # 여러 겹을 아주 옅게 → 띠 없이 부드럽게 번짐
		var k := 0.5 + float(i) * 0.13
		PieceDraw.poly(self, PieceDraw.ellipse(base + Vector2(0, -h * 0.35), h * 0.42 * k, h * 0.5 * k, 48), Color(color, glow_a * 0.16))
	PieceDraw.poly(self, PieceDraw.ellipse(base + Vector2(0, 6), h * 0.5, h * 0.12, 40), Color(0.0, 0.05, 0.05, 0.35))
	PieceDraw.poly(self, PieceDraw.ellipse(base, h * 0.5, h * 0.12, 40), Color(color, 0.10 if empty else 0.22))
	var rim: PackedVector2Array = PieceDraw.ellipse(base, h * 0.5, h * 0.12, 48)   # 받침대 테두리 (바닥에 누운 원)
	rim.append(rim[0])
	draw_polyline(rim, Color(color, 0.18 if empty else 0.5), 1.5, true)
	if empty:
		PieceDraw.draw_pawn_real(self, base, h, Color(color, 0.14), 0.0)
		return
	if _emo != "":
		draw_set_transform_matrix(EmoteKit.pose_2d(_emo, _emo_t, base, h))
		PieceDraw.draw_pawn_real(self, Vector2.ZERO, h, color, 1.0, look)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		var head := base + Vector2(0, -h * (0.86 + float(EmoteKit.pose(_emo, _emo_t)["y"])))
		EmoteKit.draw_fx(self, _emo, _emo_t, head, h)
		EmoteKit.draw_badge(self, _emo, _emo_t, Vector2(size.x - 66.0, 66.0), 124.0)
		return
	var bob := absf(sin(_t * 1.8)) * h * 0.03
	PieceDraw.draw_pawn_real(self, base + Vector2(0, -bob), h, color, 1.0, look)
