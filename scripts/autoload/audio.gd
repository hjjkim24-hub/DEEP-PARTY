extends Node
## 배경음악 + 효과음.
##   Audio.play("click")      효과음 (audio/sfx/<이름>.wav)
##   Audio.play_music()        메뉴 음악 시작 (서서히 커짐, 끝없이 반복)
## 모든 버튼은 자동으로 마우스 올리면 "hover", 누르면 "click" 소리가 납니다.
## 버튼마다 누를 때 다른 소리를 내려면  button.set_meta("sfx", "back")  (누르는 소리 없음은 "")
## 음악은 "Music" 버스, 효과음은 "SFX" 버스 → 설정의 음량 슬라이더가 그대로 적용돼요.

const MUSIC_PATH := "res://audio/music/menu_theme.ogg"
## 배경음악 (FreePD 퍼블릭 도메인 곡 · tools/build_audio.py 로 다듬음, audio/CREDITS.md)
const TRACKS := {
	"menu": "res://audio/music/menu_theme.ogg",
	"board": "res://audio/music/board_theme.ogg",
	"ship": "res://audio/music/ship_theme.ogg",
	"mg_intro": "res://audio/music/mg_intro.ogg",
	"results": "res://audio/music/results.ogg",
	"race_beach": "res://audio/music/race_beach.ogg",     ## 해변 레이스 보드 (tools/music/beach_race.py 로 직접 만듦)
	"kraken_wake": "res://audio/music/kraken_wake.ogg",   ## 크라켄 등장 (한 번만, 반복 없음)
	"mg_hall": "res://audio/music/mg_hall.ogg",           ## 미니게임 모음 (고르는 화면)
}
const ONE_SHOT := ["kraken_wake"]
## 미니게임별 곡 (2026-12-04: 잔잔하던 곡은 빠르고 신나는 곡으로 바꿈)
const MG_MAP := {
	"treasure_dive": "mg_d",      ## Gotta Keep On Movin (예전: The Lagoon)
	"clam_snatch": "mg_a",        ## Going Bananas (예전: Neptunian Princess)
	"slippery_deck": "mg_c",      ## Wakka Wakka
	"mast_climb": "mg_f",         ## Adventures of Flying Jack
	"water_cannon": "mg_e",       ## Funshine
	"tilting_raft": "mg_tentacle_tug",
	"cargo_haul": "mg_ink_paint",
	"beach_dig": "mg_c",
	"quick_draw": "mg_cannon_volley",   ## Heroic Adventure
	"captains_orders": "mg_d",
	"count_critters": "mg_chest_shuffle",
	"rum_pour": "mg_ink_paint",
	"row_race": "mg_f",
	"sand_castle": "mg_e",               ## Funshine (햇살 해변)
	"coconut_catch": "mg_e",
	"flag_grab": "mg_c",
	"sea_shanty": "mg_e",                ## 소개 화면 동안만 (게임이 시작되면 직접 만든 뱃노래로 바꿈)
}
const MG_PITCH := 1.04         ## 미니게임 음악은 살짝 빠르게
const HURRY_PITCH := 1.12      ## 끝나기 10 초 전부터 더 빠르게 (두근두근)
## 미니게임 음악: 게임마다 고유한 곡 audio/music/mg_<id>.ogg (겹치지 않게).
## 전용 곡이 없는 새 미니게임만 아래 예비 곡 중 하나를 id 로 골라 씀 (전용 곡들과 겹치지 않는 곡들)
const MG_TRACKS := ["mg_a", "mg_c", "mg_d", "mg_e", "mg_f"]
const SFX_DIR := "res://audio/sfx/"
const SFX_NAMES := [
	"hover", "click", "back", "toggle_on", "toggle_off", "tick", "tab", "color",
	"equip", "unequip", "add", "remove", "start", "toast", "bubbles", "splash",
	"box_rumble", "box_burst", "box_whoosh", "dice_shake", "dice_land",
	"cannon", "explode", "whoosh", "portal", "card_spin", "card_flip", "coins", "roar", "thud", "creak",
	"kraken_rumble", "kraken_slam", "kraken_rise", "zap", "snap",
	"card_draw", "card_pass", "aura", "pump", "spray", "mg_start", "mg_end", "det_beep", "det_ping", "dig_sand",
	"step", "trophy", "mark", "place", "count", "trap_set", "race_victory", "popper",
	"order_a", "order_b", "order_c", "order_d",
	"emo_wave", "emo_laugh", "emo_cry", "emo_angry", "emo_tease", "emo_dance", "emo_shock", "emo_sleep",
	"emo_spin", "emo_rocket", "emo_flat", "emo_rich", "emo_kraken", "emo_bow",
]
## 소리별 음량(dB). 파일은 모두 최고점 -1dB 로 맞춰 두었으니 여기서 크기를 정함. 자주 나는 소리는 작게.
const SFX_DB := {
	"hover": -20.0, "tick": -14.0, "click": -9.0, "back": -9.0, "tab": -10.0,
	"color": -10.0, "equip": -8.0, "unequip": -9.0, "add": -7.0, "remove": -7.0,
	"start": -8.0, "toast": -10.0, "toggle_on": -10.0, "toggle_off": -10.0, "bubbles": -14.0, "splash": -8.0,
	"box_rumble": -6.0, "box_burst": -5.0, "box_whoosh": -7.0, "dice_shake": -8.0, "dice_land": -6.0,
	"cannon": -2.0, "explode": -3.0, "whoosh": -8.0, "portal": -6.0, "card_spin": -8.0, "card_flip": -7.0,
	"coins": -7.0, "roar": -1.0, "thud": -6.0, "creak": -9.0,
	"kraken_rumble": -2.0, "kraken_slam": -2.0, "kraken_rise": -5.0,
	"zap": -4.0, "snap": -3.0, "trap_set": -4.0,
	"card_draw": -5.0, "card_pass": -13.0, "aura": -6.0,
	"race_victory": -3.0, "popper": -6.0, "order_a": -9.0, "order_b": -9.0, "order_c": -8.0, "order_d": -9.0,
	"emo_wave": -9.0, "emo_laugh": -10.0, "emo_cry": -11.0, "emo_angry": -9.0, "emo_tease": -12.0, "emo_dance": -8.0, "emo_shock": -8.0, "emo_sleep": -11.0,
	"emo_spin": -13.0, "emo_rocket": -10.0, "emo_flat": -9.0, "emo_rich": -8.0, "emo_kraken": -8.0, "emo_bow": -9.0,
	"step": -12.0, "place": -6.0, "count": -5.0, "trophy": -4.0, "mark": -7.0, "mg_start": -4.0, "mg_end": -4.0,
}
## 반복되는 배경 소리 (크라켄의 배 위 바람 등)
const AMBIENCE := {"wind": "res://audio/sfx/wind.wav", "surf": "res://audio/sfx/surf.wav"}
const PITCH_JITTER := {"hover": 0.06, "click": 0.04, "tick": 0.05, "bubbles": 0.15, "color": 0.03, "thud": 0.1, "coins": 0.05,
	"cannon": 0.05, "explode": 0.06, "kraken_slam": 0.08, "splash": 0.1, "dice_land": 0.04,
	"step": 0.08, "mark": 0.06, "place": 0.07, "popper": 0.08}
const MIN_INTERVAL_MS := 40
const VOICES := 10
const MUSIC_DB := -4.0
var _stopping := false
var _track := ""

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _last := {}
var _music: AudioStreamPlayer
var _music_tween: Tween
var _amb: AudioStreamPlayer
var _amb_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in SFX_NAMES:
		var path: String = SFX_DIR + n + ".wav"
		if ResourceLoader.exists(path):
			_streams[n] = load(path)
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	_music.finished.connect(_on_music_finished)
	add_child(_music)
	_amb = AudioStreamPlayer.new()
	_amb.bus = "SFX"
	add_child(_amb)
	get_tree().node_added.connect(_on_node_added)


func play(sfx_name: String, min_interval_ms: int = MIN_INTERVAL_MS) -> void:
	if not _streams.has(sfx_name):
		return
	var now := Time.get_ticks_msec()
	if now - int(_last.get(sfx_name, -100000)) < min_interval_ms:
		return
	_last[sfx_name] = now
	var p: AudioStreamPlayer = null
	for i in VOICES:   # 쉬고 있는 재생기 찾기, 없으면 가장 오래된 것
		var cand := _players[(_next + i) % VOICES]
		if not cand.playing:
			p = cand
			break
	if p == null:
		p = _players[_next]
	_next = (_players.find(p) + 1) % VOICES
	p.stream = _streams[sfx_name]
	p.volume_db = float(SFX_DB.get(sfx_name, -4.0))
	var j: float = PITCH_JITTER.get(sfx_name, 0.0)
	p.pitch_scale = 1.0 + randf_range(-j, j)
	p.play()


## 배경음악: 화면이 나타나는 순간 불러서 첫 박부터 들리게 (fade_time 0 = 바로 제 소리)
func play_music(fade_time: float = 0.0, track: String = "menu") -> void:
	if _music.playing and not _stopping and track == _track:
		return
	_stopping = false
	_track = track
	if not (track in ONE_SHOT):
		_base_track = track
	if _music_tween:
		_music_tween.kill()
	var path: String = TRACKS.get(track, "")
	if path == "" and MG_MAP.has(track):
		path = "res://audio/music/%s.ogg" % MG_MAP[track]
	if path == "" and track != "" and ResourceLoader.exists("res://audio/music/mg_%s.ogg" % track):
		path = "res://audio/music/mg_%s.ogg" % track
	if path == "":
		# 미니게임: id 로 골고루 (같은 미니게임은 늘 같은 곡)
		var k: String = MG_TRACKS[absi(hash(track)) % MG_TRACKS.size()] if track != "" else "mg_a"
		path = "res://audio/music/%s.ogg" % k
	var stream := load(path) as AudioStreamOggVorbis
	if stream == null:
		return
	stream.loop = not (track in ONE_SHOT)
	_music.stop()
	_music.stream = stream
	_hurry = false
	# 미니게임 곡(메뉴 · 보드 · 소개 화면이 아닌 곡)은 살짝 빠르게
	_music.pitch_scale = MG_PITCH if not TRACKS.has(track) and track != "" else 1.0
	if fade_time <= 0.05:
		_music.volume_db = MUSIC_DB
		_music.play()
	else:
		_music.volume_db = -40.0
		_music.play()
		_fade_music(MUSIC_DB, fade_time)


var _hurry := false
var _hurry_tw: Tween
## 한 번만 나오는 곡(크라켄 등장)이 끝나면 돌아갈 곡
var _base_track := "menu"


func _on_music_finished() -> void:
	# 한 번만 나오는 곡이 끝났는데 아무도 다음 곡을 안 틀었으면 → 원래 곡으로 (음악이 뚝 끊기지 않게)
	if _stopping:
		return
	if _track in ONE_SHOT and _base_track != "":
		play_music(1.5, _base_track)
	elif not (_track in ONE_SHOT) and _track != "":
		_music.play()


## 미니게임 막판: 음악이 점점 빨라짐 (on=false 면 원래 빠르기로)
func hurry(on: bool) -> void:
	if on == _hurry or _music == null or not _music.playing:
		return
	_hurry = on
	if _hurry_tw:
		_hurry_tw.kill()
	_hurry_tw = create_tween()
	_hurry_tw.tween_property(_music, "pitch_scale", HURRY_PITCH if on else MG_PITCH, 1.2 if on else 0.3)


func current_track() -> String:
	return _track if _music.playing and not _stopping else ""


func stop_music(fade_time: float = 0.6) -> void:
	if not _music.playing:
		return
	_stopping = true
	_fade_music(-40.0, fade_time)
	var tw := _music_tween
	await tw.finished
	# 끄는 동안 다른 화면에서 다시 틀었으면 끄지 않음
	if _stopping and tw == _music_tween:
		_music.stop()
		_stopping = false


func _fade_music(target_db: float, time: float) -> void:
	if _music_tween:
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(_music, "volume_db", target_db, time).set_trans(Tween.TRANS_SINE)


# ── 모든 버튼에 자동으로 소리 달기 ────────────────────────────
func _on_node_added(node: Node) -> void:
	var b := node as BaseButton
	if b == null or b.has_meta("_sfx_hooked"):
		return
	b.set_meta("_sfx_hooked", true)
	b.mouse_entered.connect(_on_button_hover.bind(b))
	b.pressed.connect(_on_button_pressed.bind(b))


func _on_button_hover(b: BaseButton) -> void:
	if not b.disabled:
		play("hover")


func _on_button_pressed(b: BaseButton) -> void:
	var s := "click"
	if b.has_meta("sfx"):
		s = String(b.get_meta("sfx"))
	if s != "":
		play(s)


# 게임을 끌 때 재생 중인 소리를 정리 (종료 시 리소스 누수 경고 방지)
func _exit_tree() -> void:
	if _music_tween:
		_music_tween.kill()
	if _music:
		_music.stop()
		_music.stream = null
	for p in _players:
		p.stop()
		p.stream = null
	_streams.clear()



## 배경 소리 (끝없이 반복): name = "" 이면 서서히 끔
func play_ambience(amb_name: String, db: float = -10.0, fade_time: float = 1.5) -> void:
	if _amb_tween:
		_amb_tween.kill()
	if amb_name == "" or not AMBIENCE.has(amb_name):
		# 끌 때: 재생 중일 때만 페이드 (빈 트윈을 만들면 오류)
		if _amb.playing:
			_amb_tween = create_tween()
			_amb_tween.tween_property(_amb, "volume_db", -60.0, fade_time)
			_amb_tween.tween_callback(_amb.stop)
		return
	var st := load(AMBIENCE[amb_name]) as AudioStreamWAV
	if st == null:
		return
	_amb_tween = create_tween()
	st = st.duplicate() as AudioStreamWAV
	st.loop_mode = AudioStreamWAV.LOOP_FORWARD
	st.loop_begin = 0
	st.loop_end = int(st.get_length() * st.mix_rate)
	_amb.stream = st
	_amb.volume_db = -60.0
	_amb.play()
	_amb_tween.tween_property(_amb, "volume_db", db, fade_time)
