extends "res://scripts/dev/cosmetic_gallery.gd"
## 개발용: 꾸미기 확대 (게임 카메라처럼 비스듬히 위에서) — 선글라스 · 모자 위치 점검


func _ready() -> void:
	super._ready()
	for p in pawns:
		p.visible = false
	var show := [8, 3, 4, 10]   # 선글라스 · 왕관 · 비니 · 망토
	for k in show.size():
		var p: Node3D = pawns[show[k]]
		p.visible = true
		p.position = Vector3((k - 1.5) * 1.3, 0, 0)
		p.rotation.y = 0.0
	cam.fov = 30
	cam.position = Vector3(0, 4.2, 5.2)
	cam.look_at(Vector3(0, 1.1, 0))
