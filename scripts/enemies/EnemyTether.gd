extends "res://scripts/enemies/EnemyBase.gd"
const Art = preload("res://scripts/enemies/EnemyArt.gd")

## Tether: Emerald prism buoy projecting a lane-restricting energy beam (disrupted when struck).

var beam_active: bool = true
var beam_span: float = 2.4
var _disrupt_timer: float = 0.0
var _beam_mesh: MeshInstance3D = null

func _init() -> void:
	max_hp = 85
	hp = 85
	hit_radius = 0.34
	contact_damage = 10

func _build_mesh() -> void:
	# Emerald crystal pylon on a slate socket.
	Art.part(self, Art.cyl(0.12, 0.18, 0.14, 6), Art.mat(Art.SLATE), Vector3(0, -0.28, 0))
	Art.part(self, Art.crystal(0.17, 0.62), Art.mat(Color(0.0, 0.78, 0.46), 1.2), Vector3(0, 0.05, 0))
	Art.part(self, Art.crystal(0.08, 0.26), Art.mat(Color(0.7, 1.0, 0.85), 1.8), Vector3(0, 0.05, 0.1))
	Art.part(self, Art.torus(0.17, 0.21), Art.mat(Art.PEARL), Vector3(0, -0.16, 0))

	_beam_mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(beam_span, 0.10, 0.10)
	_beam_mesh.mesh = bm
	_beam_mesh.position = Vector3(-beam_span * 0.5, 0.0, 0.0)
	_beam_mesh.material_override = HeroRigScript.make_toon_mat(Color(0.25, 0.95, 0.85), Color(0.25, 0.95, 0.85), 2.0)
	add_child(_beam_mesh)

func take_hit(damage: int, impact_pos: Vector2, knockback: float = 0.0, is_radial: bool = false) -> bool:
	if arriving:
		return false
	beam_active = false
	_disrupt_timer = 2.6
	if _beam_mesh != null:
		_beam_mesh.visible = false
	return super.take_hit(damage, impact_pos, knockback, is_radial)

func _physics_process(delta: float) -> void:
	stagger_timer = maxf(0.0, stagger_timer - delta)
	_touch_player()
	if not beam_active:
		_disrupt_timer -= delta
		if _disrupt_timer <= 0.0:
			beam_active = true
			if _beam_mesh != null:
				_beam_mesh.visible = true
		return
	var p := _find_player()
	if p != null:
		var px := p.global_position.x
		var py := p.global_position.y + 0.46
		if px >= global_position.x - beam_span and px <= global_position.x and absf(py - global_position.y) < 0.25:
			p.receive_hit("melee", contact_damage, self)
