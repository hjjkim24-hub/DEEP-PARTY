extends CanvasLayer
## 도전 과제. 깨면 화면 위에 알림이 뜨고, 어떤 것은 특별한 감정 표현이나 말 색을 줌. user://feats.cfg 에 저장.
##   Feats.add("emotes")          하나 셈 (goal 만큼 모이면 달성)
##   Feats.best("rich", 23)       지금까지 가장 큰 값으로
##   Feats.once("mg_all", "row_race")   서로 다른 것만 셈
## 스팀에 올릴 때는 _done() 한 곳에서 스팀 도전 과제도 같이 켜면 됨 (id 그대로 쓰기)
##
## (이 파일은 자동 로드라서 HudStyle 같은 이름을 바로 쓰지 않고, 화면을 만들 때 불러옴)

signal changed

const PATH := "user://feats.cfg"
const LIST := [
	{"id": "tutorial", "name": "Ready to Sail", "desc": "Finish the tutorial.", "goal": 1},
	{"id": "first_win", "name": "First Victory", "desc": "Win a game on any board.", "goal": 1},
	{"id": "lighthouse", "name": "Lighthouse Keeper", "desc": "Win on Palm Shore by reaching the lighthouse first.", "goal": 1, "emote": "rocket"},
	{"id": "coin_win", "name": "Golden Voyage", "desc": "Win on Palm Shore by collecting 60 coins.", "goal": 1, "color": 12},
	{"id": "survivor", "name": "Kraken Survivor", "desc": "Win on Sunken Island.", "goal": 1, "emote": "kraken"},
	{"id": "unscathed", "name": "Not a Scratch", "desc": "Win on Sunken Island with all your hearts left.", "goal": 1, "color": 13},
	{"id": "mg_king", "name": "Minigame King", "desc": "Finish first in 10 minigames.", "goal": 10, "emote": "spin"},
	{"id": "mg_all", "name": "Jack of All Games", "desc": "Play 20 different minigames.", "goal": 20},
	{"id": "bridge", "name": "Tightrope Walker", "desc": "Cross the hanging bridge 3 times.", "goal": 3},
	{"id": "fall", "name": "Bungee Jump", "desc": "Fall off the hanging bridge.", "goal": 1, "emote": "flat"},
	{"id": "rich", "name": "Deep Pockets", "desc": "Hold 40 coins at once.", "goal": 40, "emote": "rich"},
	{"id": "six", "name": "Lucky Sixes", "desc": "Roll a 6 ten times.", "goal": 10},
	{"id": "last", "name": "Dead Last", "desc": "Finish last in a free-for-all.", "goal": 1},
	{"id": "friends", "name": "Crew of Friends", "desc": "Finish a game online with a friend.", "goal": 1},
	{"id": "regular", "name": "Old Salt", "desc": "Finish 10 games.", "goal": 10, "emote": "bow"},
	{"id": "emotes", "name": "Chatterbox", "desc": "Use emotes 20 times.", "goal": 20},
]

var _n := {}            ## id → 센 수
var _seen := {}         ## id → {본 것: true} (once)
var _queue: Array = []
var _busy := false
var _dirty := false


func _ready() -> void:
	layer = 118
	process_mode = Node.PROCESS_MODE_ALWAYS
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		_n = cfg.get_value("feats", "count", {})
		_seen = cfg.get_value("feats", "seen", {})


static func find(id: String) -> Dictionary:
	for f in LIST:
		if f["id"] == id:
			return f
	return {}


func count(id: String) -> int:
	return mini(int(_n.get(id, 0)), int(find(id).get("goal", 1)))


func has(id: String) -> bool:
	return int(_n.get(id, 0)) >= int(find(id).get("goal", 1))


func done_count() -> int:
	return LIST.filter(func(f: Dictionary) -> bool: return has(f["id"])).size()


## 이 감정 표현 · 색을 주는 도전 과제 (없으면 빈 것 = 처음부터 쓸 수 있음)
func gate(kind: String, v: Variant) -> Dictionary:
	for f in LIST:
		if f.has(kind) and f[kind] == v:
			return f
	return {}


func unlocked(kind: String, v: Variant) -> bool:
	var f := gate(kind, v)
	return f.is_empty() or has(f["id"])


## 자동 점검 중엔 세지 않음 (시험이 내 기록을 건드리지 않게)
func _off() -> bool:
	return (GameState.debug_autoplay or not OS.get_cmdline_user_args().is_empty()) and OS.get_environment("FEATS") == ""


func add(id: String, n: int = 1) -> void:
	_put(id, int(_n.get(id, 0)) + n)


func best(id: String, v: int) -> void:
	if v > int(_n.get(id, 0)):
		_put(id, v)


func once(id: String, what: String) -> void:
	if _off() or has(id):
		return
	var s: Dictionary = _seen.get(id, {})
	if s.has(what):
		return
	s[what] = true
	_seen[id] = s
	_put(id, s.size())


func _put(id: String, v: int) -> void:
	if _off() or has(id):
		return
	_n[id] = v
	if has(id):
		_done(find(id))
	if not _dirty:
		_dirty = true
		_save.call_deferred()
	changed.emit()


func _save() -> void:
	_dirty = false
	var cfg := ConfigFile.new()
	cfg.set_value("feats", "count", _n)
	cfg.set_value("feats", "seen", _seen)
	cfg.save(PATH)


func _done(f: Dictionary) -> void:
	if OS.is_debug_build():
		print("FEAT ", f["id"])
	# 새로 얻은 감정 표현은 빈칸이 있으면 바로 넣어 줌
	if f.has("emote") and not Settings.emotes.has(f["emote"]):
		var k: int = Settings.emotes.find("")
		if k >= 0:
			Settings.emotes[k] = f["emote"]
			Settings.save_settings()
	_queue.append(f)
	if not _busy:
		_show()


## 화면 위 가운데에 잠깐 (여러 개면 하나씩)
func _show() -> void:
	_busy = true
	while not _queue.is_empty():
		var f: Dictionary = _queue.pop_front()
		var c: Control = load("res://scripts/ui/feat_card.gd").new()
		c.setup(f, true)
		add_child(c)
		var vs := get_viewport().get_visible_rect().size
		c.size = c.custom_minimum_size
		var x := (vs.x - c.size.x) * 0.5
		c.position = Vector2(x, -c.size.y - 20.0)
		Audio.play("trophy")
		var t := c.create_tween()
		t.tween_property(c, "position:y", 84.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_interval(3.4)
		t.tween_property(c, "position:y", -c.size.y - 20.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		await t.finished
		c.queue_free()
	_busy = false
