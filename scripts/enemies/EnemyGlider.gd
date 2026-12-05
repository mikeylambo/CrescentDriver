extends "res://scripts/enemies/EnemyBase.gd"

## Glider: High-altitude agile aerial skimmer solved by aimed Piercing Line or boost-chaining.

var _clock: float = 0.0
var _shot_clock: float = 2.2

func _init() -> void:
	max_hp = 75
	hp = 75
	hit_radius = 0.32
	is_aerial = true

func _build_mesh() -> void:
	var wing := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.75, 0.16, 0.36)
	wing.mesh = bm
	wing.material_override = HeroRigScript.make_toon_mat(Color(0.92, 0.95, 0.98))
	add_child(wing)

func _physics_process(delta: float) -> void:
	_clock += delta
	knockback_vx *= exp(-delta * 7.0)
	global_position.x = home_pos.x + sin(_clock * 1.3) * 1.2 + knockback_vx * delta
	global_position.y = home_pos.y + sin(_clock * 2.0) * 0.5
	global_position.z = 0.0
	_shot_clock -= delta
	if _shot_clock <= 0.0:
		_shot_clock = 2.5
		var p := _find_player()
		if p != null:
			var d := Vector2(p.global_position.x - global_position.x, (p.global_position.y + 0.45) - global_position.y).normalized()
			_fire_projectile(d, 2.2, 10, Color(0.45, 0.78, 1.0))
