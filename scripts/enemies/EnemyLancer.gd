extends "res://scripts/enemies/EnemyBase.gd"

## Lancer: Elevated precision turret firing clearly telegraphed volleys (ideal LT Parry fuel).

var telegraph_time: float = 0.48
var fire_interval: float = 2.0
var _clock: float = 1.4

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

func _physics_process(delta: float) -> void:
	_clock -= delta
	if _clock <= 0.0:
		_clock = fire_interval
		var p := _find_player()
		if p != null:
			var d := Vector2(p.global_position.x - global_position.x, (p.global_position.y + 0.45) - global_position.y).normalized()
			_fire_projectile(d, 2.6, 12, Color(1.0, 0.78, 0.35))
