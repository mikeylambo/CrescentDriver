extends "res://scripts/enemies/EnemyBase.gd"

## Bumper: Solar-gold shock-bot with 0.50s inward-contract telegraph -> radial knockback pulse.

var telegraph_time: float = 0.52
var pulse_interval: float = 2.4
var pulse_radius: float = 1.9
var _clock: float = 1.5
var _ring_mesh: MeshInstance3D = null

func _init() -> void:
	max_hp = 110
	hp = 110
	hit_radius = 0.40
	contact_damage = 14

func _build_mesh() -> void:
	var body := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.30
	cm.bottom_radius = 0.34
	cm.height = 0.56
	body.mesh = cm
	body.material_override = HeroRigScript.make_toon_mat(Color(0.95, 0.96, 0.98))
	add_child(body)

	_ring_mesh = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.34
	tm.outer_radius = 0.44
	_ring_mesh.mesh = tm
	_ring_mesh.material_override = HeroRigScript.make_toon_mat(Color(1.0, 0.72, 0.12), Color(1.0, 0.75, 0.15), 1.8)
	add_child(_ring_mesh)

func _physics_process(delta: float) -> void:
	_clock -= delta
	if _ring_mesh != null:
		if _clock > 0.0 and _clock <= telegraph_time:
			var s := lerpf(0.75, 1.35, 1.0 - (_clock / telegraph_time))
			_ring_mesh.scale = Vector3(s, 1.0, s)
		else:
			_ring_mesh.scale = Vector3.ONE
	if _clock <= 0.0:
		_clock = pulse_interval
		var p := _find_player()
		if p != null:
			var dist := Vector2(p.global_position.x - global_position.x, (p.global_position.y + 0.46) - global_position.y).length()
			if dist <= pulse_radius:
				var res: Dictionary = p.receive_hit("melee", contact_damage, self)
				if res.get("outcome") != "parry" and res.get("outcome") != "iframe":
					var push := signf(p.global_position.x - global_position.x)
					if push == 0.0:
						push = -1.0
					p.velocity.x = push * 6.0
					p.velocity.y = 3.2
