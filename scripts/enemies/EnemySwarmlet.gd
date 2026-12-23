extends "res://scripts/enemies/EnemyBase.gd"
const Art = preload("res://scripts/enemies/EnemyArt.gd")

## Swarmlet: Tiny agile aerial drone attacking in tight clusters (ideal for Pulse Ring / Split).

var dive_speed: float = 2.6
var _clock: float = 0.0

func _init() -> void:
	max_hp = 35
	hp = 35
	hit_radius = 0.24
	is_aerial = true
	contact_damage = 10

func _build_mesh() -> void:
	# Dart: red arrowhead, pearl tail fins, amber spark.
	Art.part(self, Art.prism(Vector3(0.2, 0.3, 0.12)), Art.mat(Art.RED, 0.3), Vector3.ZERO, Vector3(0, 0, -90))
	Art.part(self, Art.prism(Vector3(0.18, 0.1, 0.04)), Art.mat(Art.PEARL), Vector3(-0.14, 0.06, 0), Vector3(0, 0, 30))
	Art.part(self, Art.prism(Vector3(0.18, 0.1, 0.04)), Art.mat(Art.PEARL), Vector3(-0.14, -0.06, 0), Vector3(0, 0, 150))
	Art.part(self, Art.sphere(0.04, 12, 6), Art.mat(Art.AMBER, 2.5), Vector3(-0.17, 0, 0))

func _physics_process(delta: float) -> void:
	_clock += delta
	stagger_timer = maxf(0.0, stagger_timer - delta)
	knockback_vx *= exp(-delta * 7.0)
	var p := _find_player()
	if stagger_timer > 0.0:
		position.x += knockback_vx * delta
	elif p != null:
		var target := Vector2(p.global_position.x, p.global_position.y + 0.55)
		var pos2 := Vector2(global_position.x, global_position.y)
		var to_p := target - pos2
		var d := to_p.length()
		if d > 0.25:
			var vel2 := to_p.normalized() * dive_speed + Vector2(knockback_vx, sin(_clock * 6.0) * 0.6)
			global_position.x += vel2.x * delta
			global_position.y += vel2.y * delta
		if d < hit_radius + 0.28:
			p.receive_hit("melee", contact_damage, self)
	if is_inside_tree():
		global_position.z = 0.0
	else:
		position.z = 0.0
