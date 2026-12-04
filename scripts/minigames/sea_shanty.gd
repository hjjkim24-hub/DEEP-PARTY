extends "res://scripts/minigames/minigame_3d.gd"
## 뱃노래 박자 (← → 또는 A D): 노을 진 갑판에서 다 같이 뱃노래! 화면 아래 각자의 악보 줄로 음표가 내려와요.
## 음표가 선에 닿는 순간 맞는 쪽 키를 누르기. 딱 맞으면 PERFECT 3점, GREAT 2점, GOOD 1점.
## 곡은 직접 만든 노래(tools/make_shanty.py)라 음표가 박자에 딱 맞음. 노래가 끝날 때 점수가 높은 순.

const Chart := preload("res://scripts/minigames/shanty_chart.gd")
const SONG := preload("res://audio/music/mg_sea_shanty.ogg")
const LEAD := 1.7             ## 음표가 위에서 내려오는 시간
const WIN := [0.055, 0.1, 0.15]   ## PERFECT · GREAT · GOOD
const GRADES := ["PERFECT!", "GREAT!", "GOOD"]
const GRADE_COLS := [Color(1.0, 0.85, 0.3), Color(0.55, 1.0, 0.7), Color(0.6, 0.85, 1.0)]

var _song_t := -1.0
var _running := false
var _player: AudioStreamPlayer
var _judged := {}             ## slot → {음표 번호: 등급(0~2) 또는 -1 놓침}
var _cpu_next := {}           ## slot → 다음에 판정할 음표 번호
var _rows := {}               ## slot → {pawn, x}
var _tracks := {}             ## slot → TrackView
var _flash := {}              ## slot → [줄별 누른 빛 0..1]
var _clock := 0.0


## 한 사람의 악보 줄 (두 줄 · 판정선 · 내려오는 음표)
class TrackView extends Control:
	const C := preload("res://scripts/minigames/shanty_chart.gd")
	const LEAD_T := 1.7
	var game
	var slot := 0
	var col := Color.WHITE
	var mine := false
	var label := ""

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var hit_y := h - 46.0
		draw_rect(Rect2(0, 0, w, h), Color(0.03, 0.06, 0.08, 0.72 if mine else 0.55))
		draw_rect(Rect2(0, 0, w, h), Color(col, 0.9 if mine else 0.45), false, 4.0 if mine else 2.0)
		var lw := w * 0.5
		var fl: Array = game._flash.get(slot, [0.0, 0.0])
		for k in 2:
			var cx := lw * (k + 0.5)
			if k == 0:
				draw_line(Vector2(lw, 8), Vector2(lw, h - 8), Color(1, 1, 1, 0.08), 2.0)
			# 판정 고리 (누르면 반짝)
			draw_arc(Vector2(cx, hit_y), 26.0, 0, TAU, 32, Color(1, 1, 1, 0.35 + 0.6 * float(fl[k])), 4.0, true)
			draw_string(ThemeDB.fallback_font, Vector2(cx - 10, hit_y + 9), "◀" if k == 0 else "▶", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, 0.5))
		# 음표
		var t: float = game._song_t
		var judged: Dictionary = game._judged.get(slot, {})
		var notes: Array = C.NOTES
		for i in notes.size():
			var nt := float(notes[i][0])
			var dt := nt - t
			if dt > LEAD_T or dt < -0.3:
				continue
			if judged.has(i) and int(judged[i]) >= 0:
				continue
			var lane := int(notes[i][1])
			var y := hit_y - dt / LEAD_T * (hit_y - 10.0)
			var cx := lw * (lane + 0.5)
			var miss := judged.has(i)
			var c := Color(0.5, 0.5, 0.5, 0.5) if miss else col.lightened(0.25)
			draw_circle(Vector2(cx, y), 21.0, Color(0, 0, 0, 0.5))
			draw_circle(Vector2(cx, y), 18.0, c)
			draw_string(ThemeDB.fallback_font, Vector2(cx - 9, y + 8), "◀" if lane == 0 else "▶", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.05, 0.05, 0.08))
		draw_string(ThemeDB.fallback_font, Vector2(10, 26), label, HORIZONTAL_ALIGNMENT_LEFT, w - 20, 20, Color(1, 1, 1, 0.85))


func _init() -> void:
	auto_bake = true
	title = "SEA SHANTY"
	how_to = "Sing along with the crew! Notes fall down your track - when one reaches the ring, press the matching key: LEFT for left notes, RIGHT for right notes. Spot on is PERFECT (3), close is GREAT (2) or GOOD (1). Highest score when the song ends wins!"
	goal = "Keep the beat!"
	controls = "ROWS"
	control_rows = [[[["←", "→"], ["A", "D"]], "Hit the notes on the beat"]]
	duration = 999.0
	show_timer = false


# ── 무대: 노을 진 갑판 · 술통 북 ────────────────────────────
func _build_stage() -> void:
	env_sea_day()
	sun.rotation_degrees = Vector3(-10, 200, 0)
	sun.light_color = Color(1.0, 0.62, 0.38)
	sun.light_energy = 1.1
	if env.sky and env.sky.sky_material is ProceduralSkyMaterial:
		var sk := env.sky.sky_material as ProceduralSkyMaterial
		sk.sky_top_color = Color(0.25, 0.25, 0.5)
		sk.sky_horizon_color = Color(1.0, 0.5, 0.32)
	ocean(-1.6, 220.0, 0.0)
	cam.fov = 46.0
	cam.position = Vector3(0, 2.9, 7.0)
	cam.look_at(Vector3(0, 0.9, -1.5))
	box(Vector3(17, 0.4, 8), wood_mat(Color(0.5, 0.35, 0.21), Vector3(1, 0, 0), 0.05), Vector3(0, -0.2, 0))
	var rail_m := wood_mat(Color(0.38, 0.24, 0.13), Vector3(1, 0, 0), 0.05)
	box(Vector3(17, 0.12, 0.16), rail_m, Vector3(0, 1.0, -3.8))
	for k in 13:
		box(Vector3(0.12, 1.0, 0.12), rail_m, Vector3(-8.0 + k * 1.333, 0.5, -3.8))
	var mast := CylinderMesh.new()
	mast.top_radius = 0.16
	mast.bottom_radius = 0.22
	mast.height = 9.0
	add_mesh(mast, wood_mat(Color(0.42, 0.28, 0.16), Vector3(0, 1, 0), 0.05), Vector3(-4.5, 4.3, -2.8))
	# 가운데 술통 북 + 양옆 등불 · 통
	barrel(world3, Vector3(0, 0, -3.0), 0.5, 0.95, Color(0.42, 0.27, 0.15))
	for sd: float in [-1.0, 1.0]:
		lantern(world3, Vector3(sd * 6.0, 0, -3.3))
		barrel(world3, Vector3(sd * 7.0, 0, -2.6), 0.4, 0.95, Color(0.38, 0.24, 0.13))
	island(Vector3(24, -1.2, -50), 8.0, 4.0, 11)
	gulls(4, Vector3(0, 0, -14), 14.0, 8.0, 2)
	sky_clouds(10, 90.0, 22.0, Vector3.ZERO, Vector2(-PI * 0.9, -PI * 0.1))


func _setup_game() -> void:
	var n := players.size()
	for i in n:
		var p: Dictionary = players[i]
		var s := int(p["slot"])
		scores[s] = 0
		_judged[s] = {}
		_cpu_next[s] = 0
		_flash[s] = [0.0, 0.0]
		var x := (float(i) - (n - 1) * 0.5) * 2.3
		var pawn := make_pawn(p)
		pawn.position = Vector3(x, 0, -1.5)
		_rows[s] = {"pawn": pawn, "x": x}


## 화면 아래 악보 줄들 (화면 글씨판이 생긴 뒤)
func _ensure_ui() -> void:
	if not _tracks.is_empty() or _overlay == null:
		return
	var n := players.size()
	var tw := 300.0
	var gap := 26.0
	var total := n * tw + (n - 1) * gap
	var vp_size := Vector2(1920, 1080)
	for i in n:
		var p: Dictionary = players[i]
		var s := int(p["slot"])
		var tv := TrackView.new()
		tv.game = self
		tv.slot = s
		tv.col = Color(p["color"])
		tv.mine = s == local_slot() and not demo
		tv.label = String(p["name"])
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.size = Vector2(tw, 360)
		tv.position = Vector2((vp_size.x - total) * 0.5 + i * (tw + gap), vp_size.y - 360 - 22)
		_overlay.add_child(tv)
		_tracks[s] = tv


# ── 진행 ─────────────────────────────────────────────────────
func _start_game() -> void:
	_ensure_ui()
	_song_t = -0.4
	_running = true
	if not demo:
		Audio.stop_music(0.15)
		_player = AudioStreamPlayer.new()
		_player.stream = SONG
		_player.bus = "Music"
		_player.volume_db = -3.0
		add_child(_player)
		_play_later()


func _play_later() -> void:
	await get_tree().create_timer(0.4, false).timeout
	if is_inside_tree() and _player:
		_song_t = 0.0
		_player.play()


func _is_done() -> bool:
	return _running and _song_t > float(Chart.END) + 1.2


func _exit_tree() -> void:
	if _player:
		_player.stop()
	super._exit_tree()


func _tick(delta: float) -> void:
	_clock += delta
	if _running:
		_song_t += delta
		# 실제 소리 재생 위치에 맞춤 (조금씩 어긋나면 당김)
		if _player and _player.playing:
			var pos := _player.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
			if pos > 0.2 and absf(pos - _song_t) > 0.04:
				_song_t = lerpf(_song_t, pos, 0.5)
	# 지나간 음표: 놓침 처리 (내 것은 내 PC 가, CPU 는 방장이)
	var me := local_slot()
	var notes: Array = Chart.NOTES
	if me >= 0 and _judged.has(me) and not demo and is_local(player_by_slot(me)):
		for i in notes.size():
			var nt := float(notes[i][0])
			if nt > _song_t - WIN[2]:
				break
			if not _judged[me].has(i):
				_judged[me][i] = -1
				net_input("hit", [i, -1])
	if not is_client():
		_cpu_play()
	for s in _flash:
		var fl: Array = _flash[s]
		fl[0] = maxf(0.0, float(fl[0]) - delta * 5.0)
		fl[1] = maxf(0.0, float(fl[1]) - delta * 5.0)
	# 선원들이 박자에 맞춰 들썩 (박마다 살짝 튐)
	var beat := 60.0 / float(Chart.BPM)
	var ph := fposmod(_song_t, beat) / beat
	for s in _rows:
		var pawn: Node3D = _rows[s]["pawn"]
		pawn.position.y = maxf(pawn.position.y - delta * 3.0, (1.0 - ph) * 0.06 if _song_t > 0.0 else 0.0)
		pawn.rotation.z = sin(_song_t * PI / beat) * 0.06


# ── 입력 · 판정 (내 PC 에서) ────────────────────────────────
func _input(e: InputEvent) -> void:
	if not playing or demo:
		return
	var k := e as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	var lane := -1
	match k.physical_keycode:
		KEY_LEFT, KEY_A:
			lane = 0
		KEY_RIGHT, KEY_D:
			lane = 1
	if lane < 0:
		return
	var me := local_slot()
	if me < 0 or not _judged.has(me) or not is_local(player_by_slot(me)):
		return
	(_flash[me] as Array)[lane] = 1.0
	# 이 줄에서 아직 안 친 가장 가까운 음표
	var notes: Array = Chart.NOTES
	var best := -1
	var bd := 99.0
	for i in notes.size():
		if int(notes[i][1]) != lane or _judged[me].has(i):
			continue
		var d := absf(float(notes[i][0]) - _song_t)
		if d < bd:
			bd = d
			best = i
		elif float(notes[i][0]) > _song_t:
			break
	if best < 0 or bd > WIN[2]:
		return
	var g := 0 if bd <= WIN[0] else (1 if bd <= WIN[1] else 2)
	_judged[me][best] = g
	net_input("hit", [best, g])


## 방장: 한 사람의 판정 받기 → 점수 · 모두에게 효과
func _net_input(slot: int, action: String, args: Array) -> void:
	if action != "hit" or args.size() < 2 or not _judged.has(slot):
		return
	var i := int(args[0])
	var g := int(args[1])
	if i < 0 or i >= Chart.NOTES.size():
		return
	if g >= 0:
		scores[slot] = int(scores[slot]) + (3 - clampi(g, 0, 2))
	net_call("_ss_fx", [slot, i, g])


func _ss_fx(s: int, i: int, g: int) -> void:
	if not _judged.has(s):
		return
	_judged[s][i] = g
	if not _rows.has(s):
		return
	var pawn: Node3D = _rows[s]["pawn"]
	if g >= 0:
		pawn.position.y = 0.3 if g == 0 else 0.18
		var lane := int(Chart.NOTES[i][1])
		(_flash[s] as Array)[lane] = 1.0
		if _tracks.has(s) and (g == 0 or s == local_slot()):
			var tv: Control = _tracks[s]
			float_text(tv.position + Vector2(tv.size.x * 0.5 - 60, tv.size.y - 120), tr(GRADES[g]), GRADE_COLS[g], 30)
	elif s == local_slot() and _tracks.has(s):
		var tv2: Control = _tracks[s]
		float_text(tv2.position + Vector2(tv2.size.x * 0.5 - 40, tv2.size.y - 120), tr("MISS"), Color(1.0, 0.45, 0.4), 26)


# ── CPU (방장) ───────────────────────────────────────────────
func _cpu_play() -> void:
	var notes: Array = Chart.NOTES
	for p in players:
		if is_human(p):
			continue
		var s := int(p["slot"])
		var i := int(_cpu_next[s])
		while i < notes.size() and float(notes[i][0]) <= _song_t:
			var sk := skill(p)
			var roll := rng.randf()
			var miss := 0.16 - sk * 0.08
			var perfect := 0.25 + sk * 0.17
			var great := 0.32
			var g := -1
			if roll >= miss:
				g = 0 if roll < miss + perfect else (1 if roll < miss + perfect + great else 2)
			_net_input(s, "hit", [i, g])
			i += 1
		_cpu_next[s] = i


func _ranking() -> Array:
	var order := players.duplicate()
	order.shuffle()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(scores[int(a["slot"])]) > int(scores[int(b["slot"])]))
	return order


func _score_text(p: Dictionary) -> String:
	return "%d" % int(scores[int(p["slot"])])


func _net_state() -> Dictionary:
	return {}
