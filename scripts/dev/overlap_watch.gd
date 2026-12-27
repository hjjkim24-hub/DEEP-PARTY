extends Node
## 개발용: 화면에서 서로 겹치는 글(Label)을 찾아 한 번씩 출력 (OVERLAP=1)
var _seen := {}
var _n := {}      ## 겹친 채로 이어진 횟수 (사라지는 중 잠깐 겹치는 건 빼려고 0.6 초 넘게 이어진 것만)
var _t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _layer(n: Node) -> CanvasLayer:
	while n and not n is CanvasLayer:
		n = n.get_parent()
	return n


func _alpha(c: CanvasItem) -> float:
	var a := c.self_modulate.a
	var n: Node = c
	while n is CanvasItem:
		a *= (n as CanvasItem).modulate.a
		n = n.get_parent()
	return a


func _text_rect(l: Label) -> Rect2:
	var r := l.get_global_rect()
	var f := l.get_theme_font("font")
	var fs := l.get_theme_font_size("font_size")
	var w := 0.0
	for ln in l.text.split("\n"):
		w = maxf(w, f.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	w = minf(w, r.size.x)
	var h := minf(r.size.y, f.get_height(fs) * maxi(1, l.get_line_count()))
	var x := r.position.x
	match l.horizontal_alignment:
		HORIZONTAL_ALIGNMENT_CENTER:
			x += (r.size.x - w) * 0.5
		HORIZONTAL_ALIGNMENT_RIGHT:
			x += r.size.x - w
	var y := r.position.y
	match l.vertical_alignment:
		VERTICAL_ALIGNMENT_CENTER:
			y += (r.size.y - h) * 0.5
		VERTICAL_ALIGNMENT_BOTTOM:
			y += r.size.y - h
	return Rect2(x, y, w, h).grow(-3.0)


func _process(d: float) -> void:
	_t += d
	if _t < 0.15:
		return
	_t = 0.0
	var items := []
	for n in get_tree().root.find_children("*", "Label", true, false):
		var l := n as Label
		if l.text.strip_edges() == "" or not l.is_visible_in_tree() or _alpha(l) < 0.35:
			continue
		items.append([l, _text_rect(l)])
	var now := {}
	for i in items.size():
		for j in range(i + 1, items.size()):
			var ov: Rect2 = (items[i][1] as Rect2).intersection(items[j][1])
			if ov.size.x * ov.size.y < 60.0:
				continue
			var a: Label = items[i][0]
			var b: Label = items[j][0]
			if _layer(a) != _layer(b) and _layer(a) != Chat and _layer(b) != Chat:      # 미니게임 화면이 보드를 통째로 덮은 것
				continue
			var rx := RegEx.create_from_string("[0-9.…]+")
			var key := rx.sub(a.text, "#", true) + " || " + rx.sub(b.text, "#", true)
			now[key] = int(_n.get(key, 0)) + 1
			if not _seen.has(key) and int(now[key]) >= 5:
				_seen[key] = true
				print("OVERLAP ", key.replace("\n", "/"), "  @", (items[i][1] as Rect2).position.round(), (items[j][1] as Rect2).position.round(), " ", a.get_path().get_concatenated_names().right(60), " / ", b.get_path().get_concatenated_names().right(60))
	_n = now
