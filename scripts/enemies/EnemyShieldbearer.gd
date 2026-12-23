extends "res://scripts/enemies/EnemyBase.gd"
const Art = preload("res://scripts/enemies/EnemyArt.gd")

## Shieldbearer: Physical Electric Blue front shield (contact-side checked).
## Solved by Reverse Crescent behind, Boost-flank, or Radial Burst.
## Its body is solid: walking into it hurts and shoves you back out. Boosting passes through.

func _init() -> void:
	max_hp = 100
	hp = 100
	hit_radius = 0.38
	shield_dir_x = -1.0
	contact_damage = 10

func _physics_process(delta: float) -> void:
	stagger_timer = maxf(0.0, stagger_timer - delta)
	var p := _find_player()
	if p == null or stagger_timer > 0.0 or p.dash_timer > 0.0 or p.carry_timer > 0.0:
		return
	var d := Vector2(p.global_position.x - global_position.x, p.global_position.y + 0.46 - global_position.y)
	if absf(d.x) > hit_radius + 0.08 or absf(d.y) > 0.75:
		return
	var outcome := str(p.receive_hit("melee", contact_damage, self).get("outcome", "damage"))
	if outcome in ["parry", "iframe", "ring_absorb"]:
		return
	var side: float = signf(d.x) if d.x != 0.0 else -p.facing
	p.apply_external_knockback(side * 4.2, 1.6 if outcome in ["damage", "guard_break"] else 0.0, 0.18)

func _build_mesh() -> void:
	# Squat mech: navy legs, pearl torso + head with cyan visor, glowing crescent shield.
	var navy := Art.mat(Art.NAVY)
	var pearl := Art.mat(Art.PEARL)
	for sx in [-0.13, 0.13]:
		Art.part(self, Art.box(Vector3(0.14, 0.26, 0.2)), navy, Vector3(sx, -0.2, 0))
		Art.part(self, Art.box(Vector3(0.2, 0.06, 0.26)), Art.mat(Art.SLATE), Vector3(sx, -0.33, 0.02))
	Art.part(self, Art.box(Vector3(0.48, 0.32, 0.4)), pearl, Vector3(0, 0.05, 0))
	Art.part(self, Art.box(Vector3(0.5, 0.06, 0.42)), Art.mat(Art.RED), Vector3(0, -0.1, 0))
	Art.part(self, Art.box(Vector3(0.26, 0.16, 0.26)), pearl, Vector3(0, 0.3, 0))
	Art.part(self, Art.box(Vector3(0.2, 0.05, 0.04)), Art.mat(Art.CYAN, 2.4), Vector3(0, 0.31, 0.13))
	# Shield on its guarded side (actual contact side decides blocks, never this mesh).
	var side := signf(shield_dir_x) if shield_dir_x != 0.0 else 1.0
	var shield := Node3D.new()
	shield.position = Vector3(side * 0.36, 0.02, 0.0)
	add_child(shield)
	Art.part(shield, Art.box(Vector3(0.08, 0.7, 0.5)), navy)
	Art.part(shield, Art.torus(0.22, 0.29), Art.mat(Art.CYAN, 1.8), Vector3(side * 0.05, 0, 0), Vector3(0, 0, 90), Vector3(1, 1.25, 0.7))
	Art.part(shield, Art.box(Vector3(0.1, 0.56, 0.04)), Art.mat(Art.CYAN, 1.8), Vector3(0, 0, 0.26))
