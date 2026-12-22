extends Node3D

## Parryable enemy projectile on Z = 0. Reflects back at 2.2x speed when parried.

const HighContrastScript = preload("res://scripts/visual/HighContrast.gd")

var vel: Vector2 = Vector2.LEFT * 2.4
var damage: int = 12
var life: float = 4.5
var is_reflected: bool = false
var _mesh_inst: MeshInstance3D = null

func setup(dir: Vector2, speed: float = 2.4, dmg: int = 12, color: Color = Color(1.0, 0.56, 0.50)) -> void:
	add_to_group("transient_entities")
	add_to_group("enemy_projectiles")
	vel = dir.normalized() * speed
	damage = dmg
	_build_visual(color)

func _build_visual(color: Color) -> void:
	if _mesh_inst == null:
		_mesh_inst = MeshInstance3D.new()
		add_child(_mesh_inst)
	var sm := SphereMesh.new()
	sm.radius = 0.11
	sm.height = 0.22
	_mesh_inst.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.0
	_mesh_inst.material_override = mat

func _ready() -> void:
	apply_high_contrast(HighContrastScript.is_on(self))

func apply_high_contrast(on: bool) -> void:
	HighContrastScript.apply(self, on and not is_reflected)

func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	global_position += Vector3(vel.x * delta, vel.y * delta, 0.0)
	global_position.z = 0.0
	if not is_inside_tree():
		return

	var pos2 := Vector2(global_position.x, global_position.y)
	if not is_reflected:
		for p in get_tree().get_nodes_in_group("player"):
			if not is_instance_valid(p):
				continue
			var pp := Vector2(p.global_position.x, p.global_position.y + 0.46)
			var hit_r := 0.62 if (p.get("guard_held") or float(p.get("ring_shield_timer")) > 0.0) else 0.30
			if pos2.distance_to(pp) <= hit_r:
				var res: Dictionary = p.receive_hit("projectile", damage, self)
				if res.get("reflect", false):
					is_reflected = true
					vel = -vel * 2.2
					damage = 45
					life = 3.0
					_build_visual(Color(0.45, 0.96, 1.0))
				elif res.get("outcome") != "iframe" and res.get("outcome") != "invuln":
					queue_free()
				return
	else:
		for e in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(e) or e.get("arriving") == true:
				continue
			var ep := Vector2(e.global_position.x, e.global_position.y)
			var er: float = float(e.get("hit_radius")) if "hit_radius" in e else 0.35
			if pos2.distance_to(ep) <= er + 0.15:
				if e.has_method("take_hit"):
					e.take_hit(damage, pos2, 1.5, true)
				queue_free()
				return
