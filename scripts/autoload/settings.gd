extends Node
## 게임 설정 저장/불러오기/적용 (user://settings.cfg 에 저장).
## 프로젝트 설정 > 자동 로드에 "Settings" 이름으로 등록되어 있어요.

const SAVE_PATH := "user://settings.cfg"

## 창 모드: 0 창 / 1 전체 화면(독점) / 2 테두리 없는 창(화면을 꽉 채운 창)
const WINDOW_MODES := ["Windowed", "Fullscreen", "Borderless"]
const RESOLUTIONS := [
	Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080),
	Vector2i(2560, 1440), Vector2i(3840, 2160),
]
## 0 = 제한 없음
const FPS_LIMITS := [30, 60, 120, 144, 165, 240, 0]
## [로케일 코드, 그 언어로 쓴 이름]
const LANGUAGES := [["en", "English"], ["ko", "한국어"]]
## 그래픽 품질: 0 낮음 / 1 중간 / 2 높음 (높음 = 원래 화면 그대로)
const GFX_QUALITIES := ["Low", "Medium", "High"]

# ---- 기본값
const DEFAULTS := {
	"master_volume": 0.8, "music_volume": 0.7, "sfx_volume": 0.8,
	"window_mode": 0, "resolution": Vector2i(1920, 1080), "max_fps": 0, "vsync": true, "gfx_quality": 2,
	"auto_follow": true, "auto_smooth": true,
}

var master_volume := 0.8
var music_volume := 0.7
var sfx_volume := 0.8
var window_mode := 0
var resolution := Vector2i(1920, 1080)
var max_fps := 0
var vsync := true
var gfx_quality := 2
var language := "en"
var auto_follow := true  ## 다른 사람 차례에 카메라가 그 말을 따라감 (끄면 카메라가 그대로 있음)
var quality_picked := false   ## 그래픽카드에 맞춰 품질을 한 번 골라 줬는지
var auto_smooth := true  ## 게임이 느려지면 3D 해상도를 살짝 낮췄다가 여유가 생기면 되돌림
var uid := ""           ## 이 컴퓨터의 이름표 (무작위). 끊겼다 돌아왔을 때 방장이 내 자리를 찾는 데 씀
var last_room := ""     ## 하던 온라인 판: "방코드|시각" (게임이 꺼졌다 켜졌을 때 다시 들어갈 수 있게). 제대로 끝내면 비움
var look := {}          ## 내 말 색 · 모자 · 옷 … (GameState.save_look)
var emotes: Array = []   ## 감정 표현 바퀴 여섯 칸 (꾸미기 화면에서 고름 · "" = 빈칸)
var nickname := ""      ## 내 말 이름 (꾸미기 화면에서 바꿈 · 비어 있으면 "You")


func _ready() -> void:
	_ensure_audio_buses()
	language = _system_language()
	emotes = GameState.EMOTES_FIRST.duplicate()
	load_settings()
	_pick_quality()
	apply_all()
	# 새로 생기는 3D 환경 · 화면에도 품질을 바로 맞춤 (보드 · 미니게임 · 메뉴 배경이 저마다 환경을 만듦)
	get_tree().node_added.connect(_on_node_added)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	# 점검용 촬영 · 화면 없는 실행에서는 해상도를 건드리지 않음
	set_process(DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().is_empty())


# ---------------------------------------------------------------- 저장 / 불러오기

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	master_volume = cfg.get_value("audio", "master", master_volume)
	music_volume = cfg.get_value("audio", "music", music_volume)
	sfx_volume = cfg.get_value("audio", "sfx", sfx_volume)
	window_mode = clampi(cfg.get_value("video", "window_mode", window_mode), 0, WINDOW_MODES.size() - 1)
	resolution = cfg.get_value("video", "resolution", resolution)
	max_fps = cfg.get_value("video", "max_fps", max_fps)
	vsync = cfg.get_value("video", "vsync", vsync)
	gfx_quality = clampi(int(cfg.get_value("video", "quality", gfx_quality)), 0, GFX_QUALITIES.size() - 1)
	language = cfg.get_value("general", "language", language)
	nickname = String(cfg.get_value("general", "nickname", nickname))
	auto_follow = bool(cfg.get_value("general", "auto_follow", auto_follow))
	auto_smooth = bool(cfg.get_value("video", "auto_smooth", auto_smooth))
	quality_picked = bool(cfg.get_value("video", "quality_picked", false))
	var lk = cfg.get_value("general", "look", {})
	look = lk if typeof(lk) == TYPE_DICTIONARY else {}
	look["color"] = clampi(int(look.get("color", 0)), 0, GameState.PALETTE.size() - 1)
	var em = cfg.get_value("general", "emotes", [])
	if typeof(em) == TYPE_ARRAY and (em as Array).size() == GameState.EMOTE_SLOTS:
		emotes = (em as Array).map(func(e: Variant) -> String: return String(e) if GameState.EMOTES.has(String(e)) else "")
	uid = String(cfg.get_value("online", "uid", ""))
	last_room = String(cfg.get_value("online", "last_room", ""))


## 처음 켤 때 한 번: 그래픽카드 이름을 보고 알맞은 품질로 시작 (예전엔 누구나 '높음' 이라 GTX 1060 급에서 버거웠음).
## 그 뒤로는 설정에서 고른 그대로 둠
func _pick_quality() -> void:
	if quality_picked or DisplayServer.get_name() == "headless" or not OS.get_cmdline_user_args().is_empty():
		return
	quality_picked = true
	gfx_quality = mini(gfx_quality, quality_for(RenderingServer.get_video_adapter_name()))
	save_settings()


func my_uid() -> String:
	var env := OS.get_environment("DP_UID")      # 점검용: 한 컴퓨터에 창 여러 개
	if env != "":
		return env
	if uid == "":
		uid = Crypto.new().generate_random_bytes(8).hex_encode()
		save_settings()
	return uid


func set_last_room(code: String) -> void:
	var v := "%s|%d" % [code, int(Time.get_unix_time_from_system())] if code != "" else ""
	if v == last_room:
		return
	last_room = v
	save_settings()


## 게임을 껐다 켰을 때 돌아갈 만한 방 (3시간 안)
func room_to_rejoin() -> String:
	var a := last_room.split("|")
	if a.size() < 2 or Time.get_unix_time_from_system() - float(a[1]) > 10800.0:
		return ""
	return a[0]


static func quality_for(gpu: String) -> int:
	var g := gpu.to_upper()
	var low := RegEx.create_from_string("INTEL|UHD|IRIS|LLVMPIPE|RADEON\\(TM\\) GRAPHICS|RADEON GRAPHICS|VEGA \\d+ GRAPHICS|GEFORCE MX|GT \\d{3,4}\\b|GTX [4-7]\\d\\d\\b|GTX 9[56]0|GTX 1050|R[579] 2\\d\\d|RX 5[56]0")
	if low.search(g) != null and g.find("ARC") < 0:
		return 0
	var mid := RegEx.create_from_string("GTX|RTX 20[56]0|RTX 3050|RTX 2050|RX 5[78]0|RX 590|RX 6[45]00|RX 5[56]00|ARC")
	return 1 if mid.search(g) != null else 2


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("video", "window_mode", window_mode)
	cfg.set_value("video", "resolution", resolution)
	cfg.set_value("video", "max_fps", max_fps)
	cfg.set_value("video", "vsync", vsync)
	cfg.set_value("video", "quality", gfx_quality)
	cfg.set_value("video", "auto_smooth", auto_smooth)
	cfg.set_value("video", "quality_picked", quality_picked)
	cfg.set_value("general", "language", language)
	cfg.set_value("general", "nickname", nickname)
	cfg.set_value("general", "look", look)
	cfg.set_value("general", "emotes", emotes)
	cfg.set_value("general", "auto_follow", auto_follow)
	cfg.set_value("online", "uid", uid)
	cfg.set_value("online", "last_room", last_room)
	cfg.save(SAVE_PATH)


func reset_defaults() -> void:
	master_volume = DEFAULTS["master_volume"]
	music_volume = DEFAULTS["music_volume"]
	sfx_volume = DEFAULTS["sfx_volume"]
	window_mode = DEFAULTS["window_mode"]
	resolution = DEFAULTS["resolution"]
	max_fps = DEFAULTS["max_fps"]
	vsync = DEFAULTS["vsync"]
	gfx_quality = DEFAULTS["gfx_quality"]
	auto_follow = DEFAULTS["auto_follow"]
	auto_smooth = DEFAULTS["auto_smooth"]
	apply_all()
	save_settings()


# ---------------------------------------------------------------- 적용

func apply_all() -> void:
	apply_audio()
	apply_video()
	apply_graphics()
	apply_language()


func apply_audio() -> void:
	_set_bus("Master", master_volume)
	_set_bus("Music", music_volume)
	_set_bus("SFX", sfx_volume)


func apply_video() -> void:
	match window_mode:
		1:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		2:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			var screen := DisplayServer.window_get_current_screen()
			# 작업 표시줄 · 창 제목 줄을 뺀 만큼 안에 들어가게 (모니터와 같은 크기면 아래쪽이 가려져 안 보임)
			var area := DisplayServer.screen_get_usable_rect(screen)
			if area.size.x < 640 or area.size.y < 360:
				area = Rect2i(DisplayServer.screen_get_position(screen), DisplayServer.screen_get_size(screen))
			var bar := 40
			var win := resolution
			var k := minf(1.0, minf(float(area.size.x) / win.x, float(area.size.y - bar) / win.y))
			win = Vector2i(Vector2(win) * k)
			DisplayServer.window_set_size(win)
			DisplayServer.window_set_position(area.position + Vector2i((area.size.x - win.x) / 2, bar * 3 / 4 + (area.size.y - bar - win.y) / 2))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = max_fps


## 그래픽 품질 적용 — 화면 전체(안티에일리어싱 · 렌더 배율 · 그림자)와 지금 떠 있는 모든 3D 환경
##   높음: 원래 그대로 (MSAA 4x · 그림자 2048 부드럽게 · SSAO · 물속 빛 안개)
##   중간: MSAA 2x · SSAO 절반 크기 · 빛 안개 해상도 낮춤 · 그림자 1024
##   낮음: MSAA 끔(FXAA) · 렌더 77% (FSR 로 키움) · SSAO · 빛 안개 끔(대신 주변광을 조금 올려 너무 어두워지지 않게) · 그림자 딱딱하게
func apply_graphics() -> void:
	var vp := get_viewport()
	if vp:
		_tune_viewport(vp)
	var fwd := RenderingServer.get_rendering_device() != null   # SSAO · 빛 안개는 Forward+ 전용 (저사양 렌더러엔 렌더링 장치가 없음)
	match gfx_quality:
		0:
			RenderingServer.directional_shadow_atlas_set_size(1024, true)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
			RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
		1:
			RenderingServer.directional_shadow_atlas_set_size(2048, true)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
			RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
			if fwd:
				RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_LOW, true, 0.5, 2, 50.0, 300.0)
				RenderingServer.environment_set_volumetric_fog_volume_size(48, 48)
		_:
			# 표본이 너무 적으면 그림자 가장자리가 점점이 찍혀 보임 → 한 단계 위 + 그림자 그림도 두 배 촘촘하게
			RenderingServer.directional_shadow_atlas_set_size(4096, true)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
			RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
			if fwd:
				RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2, 50.0, 300.0)
				RenderingServer.environment_set_volumetric_fog_volume_size(64, 64)
	if is_inside_tree():
		_tune_tree(get_tree().root)


## 크라켄 촉수 셰이더가 정점마다 곡선을 몇 번 나눠 계산할지 (낮을수록 가볍고, 높음은 원래 28)
func arm_steps() -> int:
	return [12, 18, 28][gfx_quality]


func _on_node_added(n: Node) -> void:
	if n is WorldEnvironment or n is SubViewport:
		_tune_node.call_deferred(n)   # 환경은 add_child 뒤에 채워지기도 해서 한 박자 늦게


func _tune_tree(n: Node) -> void:
	_tune_node(n)
	for c in n.get_children():
		_tune_tree(c)


func _tune_node(n: Node) -> void:
	if not is_instance_valid(n):
		return
	if n is WorldEnvironment and (n as WorldEnvironment).environment:
		_tune_env((n as WorldEnvironment).environment)
	elif n is SubViewport and (not (n as SubViewport).own_world_3d or n.has_meta("gfx_stage")):      # 미니게임 무대도 (작은 초상화 화면은 빼고)
		_tune_viewport(n as Viewport)


func _tune_viewport(vp: Viewport) -> void:
	var stage := vp.has_meta("gfx_stage")
	var sc := 1.0
	match gfx_quality:
		0:
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			sc = 0.77
		1:
			vp.msaa_3d = Viewport.MSAA_2X
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		_:
			vp.msaa_3d = Viewport.MSAA_2X if stage else Viewport.MSAA_4X
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if stage else Viewport.SCREEN_SPACE_AA_DISABLED
	if stage:
		RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
		if not _stages.has(vp):
			_stages.append(vp)
	_scale_viewport(vp, sc)


func _scale_viewport(vp: Viewport, base: float) -> void:
	var sc: float = base * float(AUTO_STEPS[_auto])
	vp.set_meta("gfx_scale", base)
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if sc < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = sc


# ── 느려지면 3D 해상도 자동 조절 ──
## 그래픽카드가 벅차서 60 프레임을 못 지키면 3D 화면 해상도를 한 칸씩 낮추고(FSR 로 또렷하게 키움), 여유가 넉넉해지면 한 칸씩 되돌림.
## 글씨 · 버튼 같은 2D 는 늘 원래 해상도
const AUTO_STEPS := [1.0, 0.88, 0.77, 0.67]
var _auto := 0
var _stages: Array = []
var _as_t := 0.0
var _as_n := 0
var _as_gpu := 0.0
var _as_last := 0
var _as_wait := 4.0        ## 화면이 바뀌거나 조절한 직후엔 잠깐 기다림
var _as_easy := 0
var _as_scene: Node = null


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var dt := (now - _as_last) / 1000000.0 if _as_last > 0 else 0.0
	_as_last = now
	if not auto_smooth:
		if _auto > 0:
			_set_auto(0)
		return
	if get_tree().current_scene != _as_scene:
		_as_scene = get_tree().current_scene
		_as_wait = 5.0
	if _as_wait > 0.0 or dt > 0.25 or not DisplayServer.window_is_focused():      # 불러오는 중 · 다른 창을 보는 중엔 안 셈
		_as_wait -= minf(dt, 0.25)
		_as_t = 0.0
		_as_n = 0
		_as_gpu = 0.0
		return
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	for vp in _stages.duplicate():
		if is_instance_valid(vp):
			gpu += RenderingServer.viewport_get_measured_render_time_gpu((vp as Viewport).get_viewport_rid())
		else:
			_stages.erase(vp)
	_as_t += dt
	_as_n += 1
	_as_gpu += gpu
	if _as_t < 1.5:
		return
	var frame := _as_t / _as_n * 1000.0
	gpu = _as_gpu / _as_n
	_as_t = 0.0
	_as_n = 0
	_as_gpu = 0.0
	var goal := 1000.0 / float(clampi(max_fps, 30, 60) if max_fps > 0 else 60)
	if frame > goal * 1.18 and gpu > goal * 0.85 and _auto < AUTO_STEPS.size() - 1:
		_set_auto(_auto + 1)
	elif _auto > 0 and gpu * pow(float(AUTO_STEPS[_auto - 1]) / float(AUTO_STEPS[_auto]), 2.0) < goal * 0.7:
		_as_easy += 1
		if _as_easy >= 6:          # 9 초쯤 내내 넉넉할 때만 되돌림 (오르락내리락하지 않게)
			_set_auto(_auto - 1)
	else:
		_as_easy = 0


func _set_auto(step: int) -> void:
	_auto = step
	_as_easy = 0
	_as_wait = 1.5
	for vp in [get_viewport()] + _stages:
		if is_instance_valid(vp):
			_scale_viewport(vp, float(vp.get_meta("gfx_scale", 1.0)))


## 환경마다 원래 값을 기억해 두고, 품질에 따라 켜고 끔 (높음으로 돌아오면 원래대로)
func _tune_env(env: Environment) -> void:
	if not env.has_meta("gfx_base"):
		env.set_meta("gfx_base", {"ssao": env.ssao_enabled, "vfog": env.volumetric_fog_enabled,
			"amb": env.ambient_light_energy, "ssil": env.ssil_enabled, "ssr": env.ssr_enabled})
	var b: Dictionary = env.get_meta("gfx_base")
	var low := gfx_quality == 0
	env.ssao_enabled = bool(b["ssao"]) and not low
	env.ssil_enabled = bool(b["ssil"]) and gfx_quality == 2
	env.ssr_enabled = bool(b["ssr"]) and gfx_quality == 2
	env.volumetric_fog_enabled = bool(b["vfog"]) and not low
	# 빛 안개가 꺼지면 물속이 꽤 어두워져서 주변광으로 조금 메꿈
	env.ambient_light_energy = float(b["amb"]) * (1.25 if low and bool(b["vfog"]) else 1.0)


func apply_language() -> void:
	TranslationServer.set_locale(language)


# ---------------------------------------------------------------- 도우미

## 모니터보다 큰 해상도는 빼고 보여줘요
func available_resolutions() -> Array[Vector2i]:
	var screen_size := DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
	var out: Array[Vector2i] = []
	for r in RESOLUTIONS:
		var rv: Vector2i = r
		if rv.x <= screen_size.x and rv.y <= screen_size.y:
			out.append(rv)
	if out.is_empty():
		out.append(Vector2i(1280, 720))
	if not out.has(resolution):
		out.append(resolution)
	return out


func _set_bus(bus_name: String, volume: float) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus < 0:
		return
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume, 0.0001)))
	AudioServer.set_bus_mute(bus, volume <= 0.001)


## 음악/효과음 버스가 없으면 만들어요 (음악 재생 노드는 bus = "Music", 효과음은 bus = "SFX" 로 설정하세요)
func _ensure_audio_buses() -> void:
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")


## 처음 실행할 때는 컴퓨터 언어를 따라가요 (지원하지 않으면 영어)
func _system_language() -> String:
	var sys := OS.get_locale_language()
	for l in LANGUAGES:
		if l[0] == sys:
			return sys
	return "en"
