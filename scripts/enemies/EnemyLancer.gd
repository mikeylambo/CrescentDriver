extends "res://scripts/enemies/EnemyBase.gd"

## Lancer: Elevated precision turret firing clearly telegraphed volleys (ideal LT Parry fuel).

var telegraph_time: float = 0.48
var fire_interval: float = 2.0
var _clock: float = 1.4
const ShotTelegraph = preload("res://scripts/visual/ShotTelegraph.gd")

var _telegraph: Node3D
var _aim_direction := Vector2.ZERO

func _init() -> void:
	max_hp = 85
	hp = 85
	hit_radius = 0.35

func _build_mesh() -> void:
	var base := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.22
	cm.bottom_radius = 0.28
	cm.height = 0.55
	base.mesh = cm
	base.material_override = HeroRigScript.make_toon_mat(Color(0.94, 0.95, 0.98))
	add_child(base)

	var lens := MeshInstance3D.new()
	var barrel := BoxMesh.new()
	barrel.size = Vector3(0.66, 0.15, 0.24)
	lens.mesh = barrel
	lens.position = Vector3(0, 0.13, 0.12)
	lens.material_override = HeroRigScript.make_toon_mat(Color(0.06, 0.15, 0.34))
	add_child(lens)

	_telegraph = ShotTelegraph.new()
	add_child(_telegraph)

func _physics_process(delta: float) -> void:
	_clock -= delta
	if _clock > telegraph_time:
		return
	if _aim_direction == Vector2.ZERO:
		var player := _find_player()
		if player != null:
			var offset := player.global_position - global_position
			_aim_direction = Vector2(offset.x, offset.y + 0.45).normalized()
	if _clock > 0.0:
		if _telegraph != null and _aim_direction != Vector2.ZERO:
			_telegraph.aim(_aim_direction, 1.0 - _clock / telegraph_time)
		return
	if _aim_direction != Vector2.ZERO:
		_fire_projectile(_aim_direction, 2.6, 12, Color(1.0, 0.78, 0.35))
	_aim_direction = Vector2.ZERO
	_clock = fire_interval
	if _telegraph != null:
		_telegraph.hide()
