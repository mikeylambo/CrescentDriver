extends StaticBody3D

## Temporary 5-second one-way Arc Bridge platform on Z = 0.

signal hit_enemy(enemy: Node, is_radial: bool, killed: bool)

var life: float = 5.0
var _half_w := 0.8
var _mesh_inst: MeshInstance3D = null

func setup(width: float = 1.6, duration: float = 5.0) -> void:
	life = duration
	_half_w = maxf(0.8, width) * 0.5
	collision_layer = 2 # One-way platform layer
	collision_mask = 0
	add_to_group("temporary_platforms")
	add_to_group("transient_entities")

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(maxf(0.8, width), 0.12, 1.0)
	col.shape = box
	add_child(col)

	_mesh_inst = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(maxf(0.8, width), 0.10, 0.45)
	_mesh_inst.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.45, 0.92, 0.96, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.45, 0.92, 0.96)
	mat.emission_energy_multiplier = 1.6
	_mesh_inst.material_override = mat
	add_child(_mesh_inst)

## The bridge rises from floor_y to where it stands and strikes whatever is in the way.
## Contact is on its own surface, so directional shields still check the side it touches.
func rise(damage: int, is_fresh: bool, floor_y: float) -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.get("arriving") == true or not e.has_method("take_hit"):
			continue
		var r: float = float(e.get("hit_radius")) if "hit_radius" in e else 0.35
		var ep := Vector2(e.global_position.x, e.global_position.y)
		var contact := Vector2(clampf(ep.x, global_position.x - _half_w, global_position.x + _half_w),
			clampf(ep.y, floor_y, global_position.y))
		if ep.distance_to(contact) > r:
			continue
		var killed: bool = e.take_hit(damage, contact, 1.2, false)
		hit_enemy.emit(e, false, killed)
		var jm := get_node_or_null("/root/JuiceManager")
		if jm != null and jm.has_method("on_impact"):
			jm.on_impact(Vector3(contact.x, contact.y, 0.0), damage, is_fresh, false, "KO!" if killed else "", Vector2.UP)
		var am := get_node_or_null("/root/AudioManager")
		if am != null and am.has_method("play_ko" if killed else "play_hit"):
			if killed:
				am.play_ko()
			else:
				am.play_hit(is_fresh)

## Solid light stops enemy shots, from either side. Reflected shots are yours and pass.
func _block_shots() -> void:
	for s in get_tree().get_nodes_in_group("enemy_projectiles"):
		if s.get("is_reflected") == true or s.is_queued_for_deletion():
			continue
		var d: Vector3 = s.global_position - global_position
		if absf(d.x) <= _half_w + 0.11 and absf(d.y) <= 0.17:
			var jm := get_node_or_null("/root/JuiceManager")
			if jm != null and jm.has_method("spawn_vfx"):
				jm.spawn_vfx(s.global_position, Color(0.45, 0.92, 0.96), 0.7, 0.18, 4)
			s.queue_free()

func _physics_process(delta: float) -> void:
	life -= delta
	_block_shots()
	if life <= 0.0:
		queue_free()
	elif _mesh_inst != null and life < 1.0:
		_mesh_inst.visible = int(life * 16.0) % 2 == 0
