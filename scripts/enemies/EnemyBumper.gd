extends "res://scripts/enemies/EnemyBase.gd"
const Art = preload("res://scripts/enemies/EnemyArt.gd")

## Bumper: Solar-gold shock-bot with 0.52s telegraph -> radial knockback pulse.

var telegraph_time: float = 0.52
var pulse_interval: float = 2.4
var pulse_radius: float = 1.9
var _clock: float = 1.5
var _ring_mesh: MeshInstance3D = null

func _init() -> void:
	max_hp = 110
	hp = 110
	hit_radius = 0.40
	contact_damage = 10

func _build_mesh() -> void:
	# Puck: pearl body, navy rim, red bumper eye; gold shock ring pulses.
	Art.part(self, Art.cyl(0.3, 0.34, 0.4), Art.mat(Art.PEARL), Vector3.ZERO, Vector3(90, 0, 0))
	Art.part(self, Art.cyl(0.35, 0.35, 0.12), Art.mat(Art.NAVY), Vector3(0, 0, -0.1), Vector3(90, 0, 0))
	Art.part(self, Art.cyl(0.14, 0.16, 0.06), Art.mat(Art.NAVY), Vector3(0, 0, 0.21), Vector3(90, 0, 0))
	Art.eye(self, Vector3(0, 0, 0.24), 0.08, Art.RED)

	_ring_mesh = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.34
	tm.outer_radius = 0.44
	_ring_mesh.mesh = tm
	_ring_mesh.rotation_degrees.x = 90.0
	_ring_mesh.material_override = HeroRigScript.make_toon_mat(Color(1.0, 0.72, 0.12), Color(1.0, 0.75, 0.15), 1.8)
	add_child(_ring_mesh)

func should_knockback_player(outcome: String) -> bool:
	return not (outcome in ["parry", "iframe", "invuln", "cooldown", "ring_absorb"])

func _physics_process(delta: float) -> void:
	_touch_player()
	knockback_vx *= exp(-delta * 7.0)
	global_position.x += knockback_vx * delta
	global_position.z = 0.0
	if stagger_timer > 0.0:
		stagger_timer = maxf(0.0, stagger_timer - delta)
		return
	_clock -= delta
	if _ring_mesh != null:
		if _clock > 0.0 and _clock <= telegraph_time:
			var s := lerpf(1.35, 0.75, 1.0 - (_clock / telegraph_time))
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
				if should_knockback_player(str(res.get("outcome", "damage"))):
					var push := signf(p.global_position.x - global_position.x)
					if push == 0.0:
						push = -1.0
					if p.has_method("apply_external_knockback"):
						p.apply_external_knockback(push * 6.0, 3.2, 0.22)
					else:
						p.velocity.x = push * 6.0
						p.velocity.y = 3.2
