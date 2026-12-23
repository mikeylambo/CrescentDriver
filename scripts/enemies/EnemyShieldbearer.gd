extends "res://scripts/enemies/EnemyBase.gd"
const Art = preload("res://scripts/enemies/EnemyArt.gd")

## Shieldbearer: Physical Electric Blue front shield (contact-side checked).
## Solved by Reverse Crescent behind, Boost-flank, or Radial Burst.

func _init() -> void:
	max_hp = 100
	hp = 100
	hit_radius = 0.38
	shield_dir_x = -1.0

func _physics_process(delta: float) -> void:
	stagger_timer = maxf(0.0, stagger_timer - delta)
	_touch_player()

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
