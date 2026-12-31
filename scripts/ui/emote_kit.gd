class_name EmoteKit
extends RefCounted
## 감정 표현 (배그처럼 정해 둔 것만). 목록 · 이름은 GameState.EMOTES / EMOTE_NAMES.
##   pose()    그 순간 말의 몸짓: {x, y (말 키의 배수), roll · lean · yaw (라디안), sx, sy}
##   draw_fx() 말 주위에 날리는 것 (눈물 · 음표 · 동전 …). 시간만으로 정해져서 3D 보드 · 꾸미기 미리보기 어디서나 같음
## 그림은 tools/make_emote_icons.py, 소리는 tools/make_emote_sfx.py 로 만듦

const TEX := {
	"wave": preload("res://textures/ui/emotes/wave.png"), "laugh": preload("res://textures/ui/emotes/laugh.png"),
	"cry": preload("res://textures/ui/emotes/cry.png"), "angry": preload("res://textures/ui/emotes/angry.png"),
	"tease": preload("res://textures/ui/emotes/tease.png"), "dance": preload("res://textures/ui/emotes/dance.png"),
	"shock": preload("res://textures/ui/emotes/shock.png"), "sleep": preload("res://textures/ui/emotes/sleep.png"),
	"spin": preload("res://textures/ui/emotes/spin.png"), "rocket": preload("res://textures/ui/emotes/rocket.png"),
	"flat": preload("res://textures/ui/emotes/flat.png"), "rich": preload("res://textures/ui/emotes/rich.png"),
	"kraken": preload("res://textures/ui/emotes/kraken.png"), "bow": preload("res://textures/ui/emotes/bow.png"),
}
## 길이 (초) — 소리 길이에 맞춤
const DUR := {"wave": 1.9, "laugh": 2.0, "cry": 3.2, "angry": 2.1, "tease": 1.9, "dance": 2.6, "shock": 1.7, "sleep": 3.0,
	"spin": 2.5, "rocket": 2.8, "flat": 2.5, "rich": 2.3, "kraken": 2.4, "bow": 2.2}
const COIN := preload("res://textures/ui/hud/coin.png")
const TEAR := Color(0.45, 0.75, 0.88)
const NOTE := Color(0.98, 0.9, 0.7)


static func _env(t: float, d: float, a := 0.2, r := 0.25) -> float:
	return smoothstep(0.0, a, t) * smoothstep(0.0, r, d - t)


static func pose(id: String, t: float) -> Dictionary:
	var d: float = DUR.get(id, 2.0)
	var p := {"x": 0.0, "y": 0.0, "roll": 0.0, "lean": 0.0, "yaw": 0.0, "sx": 1.0, "sy": 1.0}
	if t < 0.0 or t > d:
		return p
	var e := _env(t, d)
	match id:
		"wave":      # 좌우로 까딱까딱 인사
			p["roll"] = sin(t * 11.0) * 0.26 * e
			p["y"] = absf(sin(t * 5.5)) * 0.07 * e
		"laugh":     # 배꼽 잡고 들썩들썩
			var h := absf(sin(t * 19.0))
			p["y"] = h * 0.09 * e
			p["sy"] = 1.0 + (h - 0.5) * 0.14 * e
			p["sx"] = 1.0 - (h - 0.5) * 0.1 * e
			p["lean"] = -0.26 * e
			p["roll"] = sin(t * 6.0) * 0.1 * e
		"cry":       # 고개를 푹 숙이고 훌쩍
			p["lean"] = 0.34 * e
			p["y"] = -0.02 * e
			p["sy"] = 1.0 - 0.09 * e + sin(t * 26.0) * 0.012 * e
			p["roll"] = sin(t * 3.1) * 0.07 * e
		"angry":     # 부들부들 떨다가 쿵!
			var k := smoothstep(0.0, 0.85, t)
			if t < 0.92:
				p["x"] = sin(t * 71.0) * 0.022 * k
				p["sy"] = 1.0 - 0.1 * k
				p["sx"] = 1.0 + 0.1 * k
			else:
				var u := t - 0.92
				var j := maxf(0.0, sin(minf(u / 0.3, 1.0) * PI)) * 0.3
				p["y"] = j
				p["sy"] = 1.0 - 0.24 * exp(-maxf(0.0, u - 0.3) * 9.0) * (1.0 if u >= 0.3 else 0.0)
				p["sx"] = 1.0 + 0.2 * exp(-maxf(0.0, u - 0.3) * 9.0) * (1.0 if u >= 0.3 else 0.0)
		"tease":     # 뒤돌아 엉덩이 씰룩
			p["yaw"] = PI * smoothstep(0.0, 0.22, t) * smoothstep(0.0, 0.25, d - t)
			p["roll"] = sin(t * 17.0) * 0.2 * e
			p["lean"] = 0.2 * e
			p["x"] = sin(t * 17.0) * 0.05 * e
		"dance":     # 박자(0.25 초)에 맞춰 둠칫둠칫
			var b := t / 0.5
			p["roll"] = sin(b * PI) * 0.24 * e
			p["x"] = sin(b * PI) * 0.1 * e
			p["y"] = absf(sin(b * TAU)) * 0.1 * e
			p["yaw"] = TAU * smoothstep(1.35, 1.85, t)
			p["sy"] = 1.0 + cos(b * TAU * 2.0) * 0.05 * e
		"shock":     # 펄쩍!
			var j := maxf(0.0, sin(minf(t / 0.34, 1.0) * PI))
			p["y"] = j * 0.42
			p["sy"] = 1.0 + 0.22 * exp(-t * 3.2) * sin(minf(t * 18.0, PI * 0.5))
			p["sx"] = 1.0 - 0.13 * exp(-t * 3.2) * sin(minf(t * 18.0, PI * 0.5))
			p["lean"] = -0.16 * e
			p["x"] = sin(t * 60.0) * 0.012 * e * smoothstep(0.3, 0.5, t)
		"sleep":     # 꾸벅꾸벅
			var nod := pow(0.5 - 0.5 * cos(t * TAU / 1.5), 1.6)
			p["roll"] = 0.36 * e
			p["lean"] = 0.12 * nod * e
			p["sy"] = 1.0 + sin(t * TAU / 1.75) * 0.045 * e
			p["sx"] = 1.0 - sin(t * TAU / 1.75) * 0.03 * e
		"spin":      # 팽이처럼 돌다 비틀
			var u := clampf(t / 1.75, 0.0, 1.0)
			p["yaw"] = TAU * 7.0 * (u * u * (3.0 - 2.0 * u))
			p["roll"] = sin(t * 9.0) * 0.12 * e + (sin((t - 1.75) * 9.0) * 0.3 * exp(-(t - 1.75) * 3.0) if t > 1.75 else 0.0)
			p["y"] = 0.07 * sin(u * PI)
			p["sx"] = 1.0 - 0.1 * sin(u * PI)
			p["sy"] = 1.0 + 0.1 * sin(u * PI)
		"rocket":    # 움찔움찔 → 하늘로 슝 → 쿵
			if t < 0.5:
				p["x"] = sin(t * 80.0) * 0.02 * (t / 0.5)
				p["sy"] = 1.0 - 0.22 * (t / 0.5)
				p["sx"] = 1.0 + 0.14 * (t / 0.5)
			elif t < 2.12:
				var u := (t - 0.5) / 1.62
				p["y"] = 2.6 * (1.0 - pow(absf(u * 2.0 - 1.0), 2.2))
				p["yaw"] = TAU * 3.0 * smoothstep(0.0, 1.0, u)
				p["sy"] = 1.0 + 0.16 * sin(u * PI)
				p["sx"] = 1.0 - 0.1 * sin(u * PI)
			else:
				var q := exp(-(t - 2.12) * 9.0) * cos((t - 2.12) * 22.0)
				p["sy"] = 1.0 - 0.4 * q
				p["sx"] = 1.0 + 0.32 * q
		"flat":      # 납작해졌다가 뿅
			if t < 0.22:
				p["sy"] = 1.0 + 0.1 * (t / 0.22)
			elif t < 1.6:
				var q := 1.0 - exp(-(t - 0.22) * 34.0)
				p["sy"] = lerpf(1.1, 0.14 + 0.012 * sin(t * 40.0) * smoothstep(1.15, 1.5, t), q)
				p["sx"] = lerpf(1.0, 1.5, q)
			else:
				var u := t - 1.6
				p["sy"] = 1.0 - 0.86 * exp(-u * 11.0) * cos(u * 24.0)
				p["sx"] = 1.0 + 0.5 * exp(-u * 11.0) * cos(u * 24.0)
				p["y"] = maxf(0.0, sin(minf(u / 0.42, 1.0) * PI)) * 0.34
		"rich":      # 동전 비를 맞으며 덩실
			p["y"] = absf(sin(t * 7.4)) * 0.11 * e
			p["yaw"] = TAU * smoothstep(0.35, 1.7, t)
			p["roll"] = sin(t * 7.4) * 0.15 * e
		"kraken":    # 흐느적흐느적 커졌다 작아졌다
			p["roll"] = sin(t * 5.2) * 0.3 * e
			p["yaw"] = sin(t * 3.3) * 0.7 * e
			p["sx"] = 1.0 + (0.16 + 0.07 * sin(t * 9.0)) * e
			p["sy"] = 1.0 + (0.13 - 0.07 * sin(t * 9.0)) * e
			p["y"] = 0.04 * e
		"bow":       # 한 바퀴 돌고 정중히 절
			p["yaw"] = TAU * smoothstep(0.0, 0.55, t)
			p["y"] = maxf(0.0, sin(minf(t / 0.45, 1.0) * PI)) * 0.14
			p["lean"] = 0.72 * smoothstep(0.55, 0.95, t) * smoothstep(0.0, 0.4, d - t)
	return p


## 3D 말에 몸짓 입히기 (rig = 말 겉모습을 통째로 담은 노드 · 바닥이 0)
static func pose_3d(rig: Node3D, id: String, t: float) -> void:
	var p := pose(id, t)
	var b := Basis(Vector3.UP, float(p["yaw"])) * Basis(Vector3.BACK, float(p["roll"])) * Basis(Vector3.RIGHT, float(p["lean"]))
	b = b * Basis.from_scale(Vector3(float(p["sx"]), float(p["sy"]), float(p["sx"])))
	rig.transform = Transform3D(b, Vector3(float(p["x"]), float(p["y"]), 0))


## 2D 말 그림에: 바닥 가운데 base, 키 h → 그릴 때 쓸 변환 (도는 건 좌우 폭을 줄여 흉내)
static func pose_2d(id: String, t: float, base: Vector2, h: float) -> Transform2D:
	var p := pose(id, t)
	var turn := cos(float(p["yaw"]))
	var wx := float(p["sx"]) * (signf(turn) if absf(turn) > 0.0 else 1.0) * maxf(absf(turn), 0.16)
	var sy := float(p["sy"]) * (1.0 - absf(float(p["lean"])) * 0.16)
	var x := Transform2D(-float(p["roll"]), Vector2(wx, sy), 0.0, base + Vector2(float(p["x"]) * h, -float(p["y"]) * h))
	return x


static func _r(i: int, k: int) -> float:
	return fposmod(sin(float(i) * 127.1 + float(k) * 311.7) * 43758.5453, 1.0)


## 말 주위에 날리는 것. head = 머리 위치(화면), k = 화면에서 말 키(px)
static func draw_fx(ci: CanvasItem, id: String, t: float, head: Vector2, k: float) -> void:
	var d: float = DUR.get(id, 2.0)
	if t < 0.0 or t > d:
		return
	var foot := head + Vector2(0, k * 0.86)
	match id:
		"laugh":
			for i in 5:
				var u := (t - 0.1 - i * 0.28) / 0.9
				if u > 0.0 and u < 1.0:
					var sg := 1.0 if i % 2 == 0 else -1.0
					_text(ci, "ㅋ" if TranslationServer.get_locale().begins_with("ko") else "HA", head + Vector2(sg * k * (0.42 + u * 0.34), -k * (0.05 + u * 0.55)), k * (0.26 + 0.06 * _r(i, 1)), Color(NOTE, sin(u * PI)), sg * 0.25)
		"cry":
			for i in 14:
				var u := fposmod(t * 1.25 + i / 14.0 * 1.0 + _r(i, 2) * 0.4, 1.0)
				var sg := 1.0 if i % 2 == 0 else -1.0
				var a := _env(t, d)
				var q := head + Vector2(sg * k * (0.16 + u * (0.35 + 0.35 * _r(i, 3))), k * (-0.02 - 0.42 * sin(minf(u * 1.5, 1.0) * PI * 0.62) + u * u * 1.0))
				_drop(ci, q, k * 0.045 * (1.0 - u * 0.3), Color(TEAR, a * smoothstep(0.0, 0.15, u) * smoothstep(1.0, 0.8, u)))
		"angry":
			for i in 8:
				var u := (t - 0.12 - i * 0.11) / 0.7
				if u > 0.0 and u < 1.0:
					var sg := 1.0 if i % 2 == 0 else -1.0
					_puff(ci, head + Vector2(sg * k * (0.22 + u * 0.34), -k * (0.06 + u * 0.3)), k * (0.05 + u * 0.1), Color(0.96, 0.9, 0.84, 0.6 * (1.0 - u)))
			if t > 1.2:
				_ring(ci, foot, k, (t - 1.2) / 0.5)
		"tease":
			if t > 0.25:
				var tx := "메~롱" if TranslationServer.get_locale().begins_with("ko") else "Nyah~"
				_text(ci, tx, head + Vector2(k * 0.62, -k * (0.1 + 0.05 * sin(t * 9.0))), k * 0.23, Color(NOTE, _env(t - 0.25, d - 0.25)), 0.16)
		"dance":
			for i in 7:
				var u := (t - i * 0.3) / 1.0
				if u > 0.0 and u < 1.0:
					var sg := 1.0 if i % 2 == 0 else -1.0
					_note(ci, head + Vector2(sg * k * (0.36 + 0.3 * u + 0.05 * sin(u * 9.0)), k * (0.2 - u * 0.75)), k * 0.17, Color(NOTE, sin(u * PI)), sg * 0.2 * sin(u * 7.0))
		"shock":
			var a := smoothstep(0.0, 0.06, t) * smoothstep(0.0, 0.3, d - t)
			for i in 9:
				var an := -PI * 0.5 + (i - 4) * 0.36
				var r0 := k * (0.3 + 0.12 * minf(t * 6.0, 1.0))
				var v := Vector2(cos(an), sin(an))
				ci.draw_line(head + v * r0, head + v * (r0 + k * 0.17 * (1.0 - smoothstep(0.25, 0.9, t))), Color(NOTE, a), maxf(2.0, k * 0.022), true)
		"sleep":
			for i in 4:
				var u := (t - 0.25 - i * 0.66) / 1.35
				if u > 0.0 and u < 1.0:
					_text(ci, "Z", head + Vector2(-k * (0.3 + 0.3 * u + 0.05 * sin(u * 8.0)), -k * (0.05 + 0.62 * u)), k * (0.13 + 0.15 * u), Color(NOTE, sin(u * PI)), -0.2)
		"spin":
			var a := _env(t, 1.9)
			for i in 3:
				var y := foot.y - k * (0.12 + i * 0.26)
				var st := t * 15.0 + i * 2.1
				var pts := PackedVector2Array()
				var cols := PackedColorArray()
				for j in 15:
					var an := st - j * 0.17
					pts.append(Vector2(head.x + cos(an) * k * (0.42 - i * 0.06), y + sin(an) * k * 0.1))
					cols.append(Color(NOTE, a * 0.75 * (1.0 - j / 14.0)))
				ci.draw_polyline_colors(pts, cols, maxf(2.0, k * 0.022), true)
			if t > 1.7:
				for i in 3:
					var an := t * 6.0 + i * TAU / 3.0
					_star(ci, head + Vector2(cos(an) * k * 0.3, -k * 0.24 + sin(an) * k * 0.08), k * 0.06, Color(HudStyle.BRASS_HI, smoothstep(1.7, 1.85, t) * smoothstep(0.0, 0.25, d - t)))
		"rocket":
			var y0 := foot.y + float(pose(id, t)["y"]) * k      # 발사대(바닥)
			for i in 16:
				var born := 0.1 + i * 0.075
				var u := (t - born) / 0.85
				if u > 0.0 and u < 1.0:
					var by := float(pose(id, born)["y"]) * k
					_puff(ci, Vector2(foot.x + (_r(i, 4) - 0.5) * k * (0.24 + u * 0.4), y0 - by + u * k * 0.12), k * (0.07 + u * 0.13), Color(0.93, 0.9, 0.84, 0.55 * (1.0 - u)))
			if t > 0.5 and t < 1.3:
				var fl := k * (0.26 + 0.07 * sin(t * 70.0))
				ci.draw_colored_polygon(PackedVector2Array([foot + Vector2(-k * 0.11, -k * 0.02), foot + Vector2(k * 0.11, -k * 0.02), foot + Vector2(0, fl)]), Color(1.0, 0.66, 0.22, 0.95))
				ci.draw_colored_polygon(PackedVector2Array([foot + Vector2(-k * 0.055, -k * 0.02), foot + Vector2(k * 0.055, -k * 0.02), foot + Vector2(0, fl * 0.6)]), Color(1.0, 0.95, 0.7, 0.95))
			if t > 2.12:
				_ring(ci, foot, k * 1.2, (t - 2.12) / 0.55)
		"flat":
			if t > 0.22:
				_ring(ci, foot, k * 1.1, (t - 0.22) / 0.5)
			if t > 1.72:
				for i in 6:
					var u := (t - 1.72) / 0.6
					if u < 1.0:
						var an := -PI * (0.12 + 0.76 * i / 5.0)
						_star(ci, head + Vector2(cos(an), sin(an)) * k * (0.3 + 0.4 * u), k * 0.055 * (1.0 - u * 0.6), Color(HudStyle.BRASS_HI, 1.0 - u))
		"rich":
			for i in 20:
				var u := (t - i * 0.078) / 0.85
				if u > 0.0 and u < 1.0:
					var x := head.x + (_r(i, 5) - 0.5) * k * 1.7
					var w := absf(cos(t * (7.0 + 5.0 * _r(i, 6)) + i)) * 0.85 + 0.15
					var s := k * (0.13 + 0.06 * _r(i, 7))
					var y := lerpf(head.y - k * 1.0, foot.y, u * u * 0.75 + u * 0.25)
					ci.draw_texture_rect(COIN, Rect2(x - s * w * 0.5, y - s * 0.5, s * w, s), false, Color(1, 1, 1, smoothstep(0.0, 0.12, u) * smoothstep(1.0, 0.86, u)))
		"kraken":
			for i in 16:
				var u := fposmod(t * 0.85 + _r(i, 8), 1.0)
				var a := _env(t, d)
				var q := head + Vector2((_r(i, 9) - 0.5) * k * 1.15 + sin(u * 9.0 + i) * k * 0.04, k * (0.8 - 1.35 * u))
				var r := k * (0.025 + 0.04 * _r(i, 10))
				ci.draw_circle(q, r, Color(0.45, 0.95, 0.62, 0.26 * a * sin(u * PI)))
				ci.draw_arc(q, r, 0, TAU, 20, Color(0.7, 1.0, 0.78, 0.8 * a * sin(u * PI)), maxf(1.0, k * 0.01), true)
		"bow", "wave":
			var n := 9 if id == "bow" else 4
			for i in n:
				var u := (t - 0.25 - i * 0.13) / 0.8
				if u > 0.0 and u < 1.0:
					var an := -PI * _r(i, 11)
					_star(ci, head + Vector2(cos(an) * k * (0.3 + 0.3 * u), k * 0.1 + sin(an) * k * (0.3 + 0.35 * u)), k * 0.05 * sin(u * PI), Color(HudStyle.BRASS_HI, sin(u * PI)))


## 머리 위에 뜨는 메달 그림. 통 튀어나와 살랑이다 쏙 들어감
static func draw_badge(ci: CanvasItem, id: String, t: float, at: Vector2, size: float) -> void:
	var d: float = DUR.get(id, 2.0)
	if t < 0.0 or t > d or not TEX.has(id):
		return
	var s := 1.0
	if t < 0.32:
		var u := t / 0.32
		s = 1.0 + 2.7 * pow(u - 1.0, 3.0) + 1.7 * pow(u - 1.0, 2.0)      # 살짝 넘쳤다 돌아오기
	s *= smoothstep(0.0, 0.18, d - t)
	if s <= 0.01:
		return
	var rot := sin(t * 5.0) * 0.07
	ci.draw_set_transform(at + Vector2(0, sin(t * 3.4) * size * 0.03), rot, Vector2.ONE * s)
	ci.draw_texture_rect(TEX[id], Rect2(-size * 0.5, -size * 0.5, size, size), false)
	ci.draw_set_transform(Vector2.ZERO)


static func _text(ci: CanvasItem, tx: String, at: Vector2, fs: float, col: Color, rot: float) -> void:
	var f := HudStyle.SERIF
	var n := int(maxf(8.0, fs))
	var w := f.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x
	ci.draw_set_transform(at, rot)
	ci.draw_string_outline(f, Vector2(-w * 0.5, n * 0.35), tx, HORIZONTAL_ALIGNMENT_LEFT, -1, n, maxi(4, n / 6), Color(0.08, 0.05, 0.02, col.a * 0.85))
	ci.draw_string(f, Vector2(-w * 0.5, n * 0.35), tx, HORIZONTAL_ALIGNMENT_LEFT, -1, n, col)
	ci.draw_set_transform(Vector2.ZERO)


static func _drop(ci: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array([at + Vector2(0, -r * 2.1)])
	for i in 13:
		var a := -0.35 + (PI + 0.7) * i / 12.0
		pts.append(at + Vector2(cos(a), sin(a)) * r)
	ci.draw_colored_polygon(pts, col)
	ci.draw_circle(at + Vector2(-r * 0.3, 0), r * 0.26, Color(1, 1, 1, col.a * 0.8))


static func _puff(ci: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	HudStyle.glow(ci, at, r * 1.7, col)


static func _ring(ci: CanvasItem, at: Vector2, k: float, u: float) -> void:
	if u <= 0.0 or u >= 1.0:
		return
	var pts := PackedVector2Array()
	for i in 41:
		var a := TAU * i / 40.0
		pts.append(at + Vector2(cos(a) * k * (0.25 + 0.6 * u), sin(a) * k * (0.07 + 0.16 * u)))
	ci.draw_polyline(pts, Color(NOTE, 0.8 * (1.0 - u)), maxf(2.0, k * 0.035 * (1.0 - u)), true)


static func _star(ci: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	if r < 0.5:
		return
	var pts := PackedVector2Array()
	for i in 8:
		var a := TAU * i / 8.0
		pts.append(at + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.32))
	ci.draw_colored_polygon(pts, col)


static func _note(ci: CanvasItem, at: Vector2, s: float, col: Color, rot: float) -> void:
	for pass_ in 2:      # 어두운 테두리 → 밝은 음표
		var c := Color(0.08, 0.05, 0.02, col.a * 0.8) if pass_ == 0 else col
		var g := s * 0.09 if pass_ == 0 else 0.0
		ci.draw_set_transform(at, rot - 0.3, Vector2(1.35, 1.0))
		ci.draw_circle(Vector2.ZERO, s * 0.2 + g, c)
		ci.draw_set_transform(at, rot)
		ci.draw_line(Vector2(s * 0.22, 0), Vector2(s * 0.22, -s * 0.95), c, s * 0.09 + g * 2.0, true)
		ci.draw_line(Vector2(s * 0.22, -s * 0.93), Vector2(s * 0.52, -s * 0.56), c, s * 0.12 + g * 2.0, true)
	ci.draw_set_transform(Vector2.ZERO)
