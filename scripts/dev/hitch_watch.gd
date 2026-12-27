extends Node
## 개발용: 한 프레임이 오래 걸린 순간을 그때 장면과 함께 출력 (HITCH=ms)
var limit := 45.0
var _last := 0
var _sum := {}
var _n := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	limit = float(OS.get_environment("HITCH"))
	_last = Time.get_ticks_usec()


func _process(_d: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	_last = now
	_n += 1
	if ms < limit:
		return
	var sc := get_tree().current_scene
	var where := String(sc.name) if sc else "?"
	if sc and "shot_hint" in sc:
		where += ":" + String(sc.shot_hint)
	for c in (sc.get_children() if sc else []):
		if c is CanvasLayer:
			for g in c.get_children():
				if "playing" in g and "demo" in g:
					where += "/" + String(g.name) + ("" if g.playing else "(준비)")
	print("HITCH %.0f ms  at %.1fs  %s  proc=%.1f" % [ms, now / 1000000.0, where, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
