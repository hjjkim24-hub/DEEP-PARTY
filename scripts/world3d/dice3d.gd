extends Node3D
## 3D 주사위. 말 머리 위에 떠서 빙글빙글 돌다가, roll_to(n) 하면 n 이 위로 오게 멈춰요.
##   show_at(pos)   나타나기 (뿅)
##   roll_to(n)     굴리기 (await 가능) — 결과는 미리 정해 줌 (튜토리얼은 정해진 숫자, 보통은 랜덤)
##   hide_dice()    사라지기

const MeshKit := preload("res://scripts/world3d/mesh_kit.gd")
const ATLAS := preload("res://textures/dice/dice_atlas.png")
const NORMAL := preload("res://textures/dice/dice_normal.png")
const ROUGH := preload("res://textures/dice/dice_rough.png")
const SIZE := 1.15

## 눈 n 이 위(+Y)로 오게 하는 회전
static func face_up(n: int) -> Basis:
	match n:
		2: return Basis(Vector3(1, 0, 0), -PI / 2)
		3: return Basis(Vector3(0, 0, 1), PI / 2)
		4: return Basis(Vector3(0, 0, 1), -PI / 2)
		5: return Basis(Vector3(1, 0, 0), PI / 2)
		6: return Basis(Vector3(1, 0, 0), PI)
	return Basis()


var spinning := false
var _body: MeshInstance3D
var _spin_axis := Vector3(0.6, 1.0, 0.3).normalized()
var _spin_speed := 4.0
var _bob := 0.0
var _anchor := Vector3.ZERO


func _ready() -> void:
	_body = MeshInstance3D.new()
	_body.mesh = MeshKit.rounded_box(Vector3.ONE * SIZE, SIZE * 0.17, true, 6)
	# 오래된 상아 주사위: 결·긁힘·드릴로 판 눈(노멀맵), 잉크 부분은 번들, 표면은 반들반들 (클리어코트)
	var m := StandardMaterial3D.new()
	m.albedo_texture = ATLAS
	m.normal_enabled = true
	m.normal_texture = NORMAL
	m.normal_scale = 1.4
	m.roughness_texture = ROUGH
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.roughness = 1.0
	m.metallic_specular = 0.6
	m.clearcoat_enabled = true
	m.clearcoat = 0.45
	m.clearcoat_roughness = 0.25
	# (속살 비침 SSS 는 화면 전체 후처리라 주사위가 뜰 때마다 렉 → 끔. 대신 가장자리 빛으로 상아 느낌)
	m.rim_enabled = true
	m.rim = 0.3
	m.rim_tint = 0.6
	m.emission_enabled = true
	m.emission = Color(0.14, 0.11, 0.07)   # 물빛에 묻혀도 상아색이 살아 있게
	_body.material_override = m
	add_child(_body)
	visible = false


## 주사위 겉모습 바꾸기 (해변 레이스 특수 주사위). skin = "" 이면 보통 상아 주사위
##   textures/dice/race/<skin>_atlas.png · _normal.png · _rough.png
var _skin := ""
var _skins := {}


func set_skin(skin: String) -> void:
	if skin == _skin or _body == null:
		return
	_skin = skin
	var m := _body.material_override as StandardMaterial3D
	if not _skins.has(skin):
		if skin == "":
			_skins[skin] = [ATLAS, NORMAL, ROUGH]
		else:
			var base := "res://textures/dice/race/%s_" % skin
			if not ResourceLoader.exists(base + "atlas.png"):
				return
			_skins[skin] = [load(base + "atlas.png"), load(base + "normal.png"), load(base + "rough.png")]
	var t: Array = _skins[skin]
	m.albedo_texture = t[0]
	m.normal_texture = t[1]
	m.roughness_texture = t[2]
	# 상아 빛(에미션)은 상아 주사위에만 (검붉은 도박 주사위가 뿌옇게 뜨지 않게)
	m.emission = Color(0.14, 0.11, 0.07) if skin in ["", "even", "odd", "small", "big", "golden"] else Color(0.03, 0.01, 0.01)


func _process(delta: float) -> void:
	if not visible:
		return
	_bob += delta
	position = _anchor + side + Vector3(0, sin(_bob * 2.4) * 0.12, 0)
	if spinning:
		_body.basis = (Basis(_spin_axis, delta * _spin_speed) * _body.basis).orthonormalized()
		_spin_axis = _spin_axis.rotated(Vector3.UP, delta * 0.7).normalized()


var side := Vector3.ZERO   ## 두 개를 나란히 띄울 때 옆으로 비킨 만큼
var view_yaw := 0.0   ## 보드 카메라가 돈 각도 (숫자 면이 카메라 쪽으로 기울게)


func show_at(p: Vector3) -> void:
	_anchor = p
	position = p
	visible = true
	spinning = true
	_spin_speed = 4.0
	scale = Vector3.ONE * 0.01
	var t := create_tween()
	t.tween_property(self, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func move_anchor(p: Vector3) -> void:
	_anchor = p


## 면마다 글자가 카메라에서 똑바로 보이게 돌릴 각도 (숫자가 적힌 주사위: 9 가 6 으로 보이지 않게)
const UPRIGHT := {1: 0.0, 2: 0.0, 3: -PI / 2, 4: PI / 2, 5: PI, 6: 0.0}


func landing(n: int) -> Basis:
	n = clampi(n, 1, 6)
	return Basis(Vector3.UP, view_yaw) * Basis(Vector3(1, 0, 0), 0.42) * Basis(Vector3.UP, 0.35 + float(UPRIGHT[n])) * face_up(n)


## n 이 위로 오게 멈추기. 멈추는 순간 살짝 통통.
func roll_to(n: int) -> void:
	_spin_speed = 16.0
	var t0 := create_tween()
	t0.tween_property(self, "_anchor", _anchor + Vector3(0, 0.7, 0), 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t0.tween_property(self, "_anchor", _anchor, 0.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	await get_tree().create_timer(0.55, false).timeout
	spinning = false
	# 위로 온 면이 카메라 쪽으로 살짝 기울어 보이게 (카메라가 돌아가 있으면 그쪽으로)
	var target := landing(n)
	var from := _body.basis.get_rotation_quaternion()
	var to := target.get_rotation_quaternion()
	var tw := create_tween()
	tw.tween_method(func(f: float) -> void: _body.basis = Basis(from.slerp(to, f)), 0.0, 1.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished
	_sparkle()
	var pop := create_tween()
	pop.tween_property(self, "scale", Vector3.ONE * 1.25, 0.1)
	pop.tween_property(self, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK)
	await pop.finished


## 숫자가 정해지는 순간 금빛 반짝이가 톡 터짐
func _sparkle() -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 26
	p.lifetime = 0.7
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.2
	p.gravity = Vector3(0, -2.5, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var q := SphereMesh.new()
	q.radius = 0.05
	q.height = 0.1
	q.radial_segments = 6
	q.rings = 3
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.albedo_color = Color(1.0, 0.85, 0.4)
	q.material = mm
	p.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = g
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


func hide_dice() -> void:
	var t := create_tween()
	t.tween_property(self, "scale", Vector3.ONE * 0.01, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	await t.finished
	visible = false
	spinning = false


## 화면에서 주사위가 차지하는 네모 (클릭 영역·튜토리얼 표시용)
func screen_rect(cam: Camera3D) -> Rect2:
	var r := Rect2()
	var first := true
	var s := SIZE * 0.75 * scale.x
	for c in [Vector3(-s, -s, 0), Vector3(s, -s, 0), Vector3(-s, s, 0), Vector3(s, s, 0), Vector3(0, 0, -s), Vector3(0, 0, s)]:
		var wp: Vector3 = global_position + c
		if cam.is_position_behind(wp):
			continue
		var p := cam.unproject_position(wp)
		if first:
			r = Rect2(p, Vector2.ZERO)
			first = false
		else:
			r = r.expand(p)
	return r
