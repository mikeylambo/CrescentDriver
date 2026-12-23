extends "res://scripts/enemies/EnemyBase.gd"
const Art = preload("res://scripts/enemies/EnemyArt.gd")

## Lancer: Elevated precision turret firing clearly telegraphed volleys (ideal LT Parry fuel).

var telegraph_time: float = 0.48
var fire_interval: float = 2.0
var _clock: float = 1.4
var _telegraph_ring: MeshInstance3D = null

func _init() -> void:
	max_hp = 85
	hp = 85
	hit_radius = 0.35

func _build_mesh() -> void:
	# Turret: navy base, pearl dome, slate barrel, amber sight.
	Art.part(self, Art.cyl(0.24, 0.3, 0.2), Art.mat(Art.NAVY), Vector3(0, -0.18, 0))
	Art.part(self, Art.sphere(0.22), Art.mat(Art.PEARL), Vector3(0, 0.04, 0))
	Art.part(self, Art.cyl(0.05, 0.06, 0.34, 12), Art.mat(Art.SLATE), Vector3(0, 0.08, 0.2), Vector3(90, 0, 0))
	Art.part(self, Art.box(Vector3(0.3, 0.04, 0.3)), Art.mat(Art.RED), Vector3(0, -0.06, 0))
	Art.eye(self, Vector3(0.12, 0.14, 0.16), 0.045, Art.AMBER)

	_telegraph_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.28
	tm.outer_radius = 0.36
	_telegraph_ring.mesh = tm
	_telegraph_ring.rotation_degrees = Vector3(90, 0, 0)
	_telegraph_ring.material_override = HeroRigScript.make_toon_mat(Color(1.0, 0.82, 0.30), Color(1.0, 0.82, 0.30), 2.0)
	_telegraph_ring.visible = false
	add_child(_telegraph_ring)

func _physics_process(delta: float) -> void:
	stagger_timer = maxf(0.0, stagger_timer - delta)
	_touch_player()
	_clock -= delta
	if _telegraph_ring != null:
		_telegraph_ring.visible = _clock > 0.0 and _clock <= telegraph_time
	if _clock <= 0.0:
		_clock = fire_interval
		var p := _find_player()
		if p != null:
			var d := Vector2(p.global_position.x - global_position.x, (p.global_position.y + 0.45) - global_position.y).normalized()
			_fire_projectile(d, 2.6, 12, Color(1.0, 0.78, 0.35))
