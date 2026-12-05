extends "res://scripts/enemies/EnemyBase.gd"

## Shieldbearer: Physical Electric Blue front shield (contact-side checked).
## Solved by Reverse Crescent behind, Boost-flank, or Radial Burst.

func _init() -> void:
	max_hp = 100
	hp = 100
	hit_radius = 0.38
	shield_dir_x = -1.0

func _build_mesh() -> void:
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.50, 0.62, 0.45)
	body.mesh = bm
	body.material_override = HeroRigScript.make_toon_mat(Color(0.24, 0.30, 0.46))
	add_child(body)

	var shield := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.10, 0.72, 0.52)
	shield.mesh = sm
	shield.position = Vector3(signf(shield_dir_x) * 0.34, 0.0, 0.0)
	shield.material_override = HeroRigScript.make_toon_mat(Color(0.0, 0.55, 1.0), Color(0.0, 0.65, 1.0), 1.6)
	add_child(shield)
