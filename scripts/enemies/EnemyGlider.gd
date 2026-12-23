extends "res://scripts/enemies/EnemyBase.gd"
const Art = preload("res://scripts/enemies/EnemyArt.gd")

## Glider: High-altitude agile aerial skimmer solved by aimed Piercing Line or boost-chaining.

var _clock: float = 0.0
var _shot_clock: float = 2.2

func _init() -> void:
	max_hp = 75
	hp = 75
	hit_radius = 0.32
	is_aerial = true

func _build_mesh() -> void:
	# Crescent-winged flyer: pearl swept wings with red tips around a cyan core.
	var pearl := Art.mat(Art.PEARL)
	var red := Art.mat(Art.RED)
	for sx in [-1.0, 1.0]:
		Art.part(self, Art.prism(Vector3(0.18, 0.42, 0.08)), pearl, Vector3(sx * 0.22, 0.04, 0), Vector3(0, 0, -sx * 70.0))
		Art.part(self, Art.prism(Vector3(0.08, 0.16, 0.06)), red, Vector3(sx * 0.42, 0.12, 0), Vector3(0, 0, -sx * 40.0))
	Art.part(self, Art.sphere(0.12), Art.mat(Art.NAVY))
	Art.eye(self, Vector3(0, 0, 0.1), 0.06, Art.CYAN)

func _physics_process(delta: float) -> void:
	stagger_timer = maxf(0.0, stagger_timer - delta)
	_touch_player()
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
