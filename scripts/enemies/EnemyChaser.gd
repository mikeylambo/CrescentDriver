extends "res://scripts/enemies/EnemyBase.gd"
const Art = preload("res://scripts/enemies/EnemyArt.gd")

## Chaser: Fast pursuit drone solved by Pulse Ring Radial Burst or Timed Parry.

var chase_speed: float = 1.35
var lunge_telegraph: float = 0.35

func _init() -> void:
	max_hp = 70
	hp = 70
	hit_radius = 0.30
	contact_damage = 10

func _build_mesh() -> void:
	# Round pursuit drone: pearl shell, navy belt, red fins, cyan eye.
	Art.part(self, Art.sphere(0.24), Art.mat(Art.PEARL))
	Art.part(self, Art.torus(0.22, 0.27), Art.mat(Art.NAVY), Vector3.ZERO, Vector3(90, 0, 0), Vector3(1, 0.6, 1))
	var fin := Art.mat(Art.RED)
	Art.part(self, Art.prism(Vector3(0.16, 0.22, 0.05)), fin, Vector3(0, 0.27, 0))
	Art.part(self, Art.prism(Vector3(0.14, 0.2, 0.05)), fin, Vector3(-0.27, 0.02, 0), Vector3(0, 0, 90))
	Art.part(self, Art.prism(Vector3(0.14, 0.2, 0.05)), fin, Vector3(0.27, 0.02, 0), Vector3(0, 0, -90))
	Art.eye(self, Vector3(0, 0.02, 0.2), 0.075, Art.CYAN)

func _physics_process(delta: float) -> void:
	stagger_timer = maxf(0.0, stagger_timer - delta)
	knockback_vx *= exp(-delta * 7.0)
	var p := _find_player()
	var vx := knockback_vx
	if p != null and stagger_timer <= 0.0:
		var dx := p.global_position.x - global_position.x
		if absf(dx) > 0.25:
			vx += signf(dx) * chase_speed
		var dist := Vector2(global_position.x - p.global_position.x, global_position.y - (p.global_position.y + 0.46)).length()
		if dist < hit_radius + 0.28:
			p.receive_hit("melee", contact_damage, self)
	global_position.x += vx * delta
	global_position.z = 0.0
