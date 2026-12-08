extends StaticBody3D

## Construct Overdrive temporary terrain (Tyra's unlocked capability).
## Kinds: "platform" (Line), "boost_ramp" (Crescent), "bounce_pad" (Circle).
## Always tagged "temporary_platforms" so it never corrupts safe_ledge_pos.

var kind: String = "platform"
var facing: float = 1.0
var life: float = 5.0
var _cooldown: float = 0.0
var _mesh_inst: MeshInstance3D = null

func setup(construct_kind: String, dir_x: float = 1.0, duration: float = 5.0) -> void:
	kind = construct_kind
	facing = 1.0 if dir_x >= 0.0 else -1.0
	life = duration
	collision_layer = 2
	collision_mask = 0
	add_to_group("temporary_platforms")
	add_to_group("transient_entities")

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.65, 0.14, 1.0)
	col.shape = box
	add_child(col)

	_mesh_inst = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.65, 0.12, 0.5)
	_mesh_inst.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	match kind:
		"boost_ramp":
			mat.albedo_color = Color(0.68, 0.42, 1.0, 0.88)
			rotation_degrees.z = 22.0 * facing
		"bounce_pad":
			mat.albedo_color = Color(1.0, 0.82, 0.32, 0.90)
		_:
			mat.albedo_color = Color(0.45, 0.92, 0.96, 0.85)
	mat.emission_enabled = true
	mat.emission = mat.albedo_color
	mat.emission_energy_multiplier = 1.8
	_mesh_inst.material_override = mat
	add_child(_mesh_inst)

	# Glowing hardlight edge rails for crisp 2.5D readability
	var rail := MeshInstance3D.new()
	rail.name = "HardlightRail"
	var rm := BoxMesh.new()
	rm.size = Vector3(1.70, 0.035, 0.56)
	rail.mesh = rm
	rail.position = Vector3(0.0, 0.07, 0.0)
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = Color(1.0, 1.0, 1.0)
	rmat.emission_enabled = true
	rmat.emission = mat.albedo_color.lightened(0.35)
	rmat.emission_energy_multiplier = 2.6
	rail.material_override = rmat
	_mesh_inst.add_child(rail)

func apply_to_player(player: Node) -> void:
	if player == null or _cooldown > 0.0:
		return
	_cooldown = 0.25
	if kind == "bounce_pad":
		player.velocity.y = 7.4
		if "air_boosts" in player and "cfg" in player and player.cfg != null:
			player.air_boosts = player.cfg.air_boost_max
			if player.has_signal("air_boosts_changed"):
				player.air_boosts_changed.emit(player.air_boosts)
	elif kind == "boost_ramp":
		if player.has_method("apply_external_knockback"):
			player.apply_external_knockback(facing * 6.8, 5.4, 0.28)
		else:
			player.velocity.x = facing * 6.8
			player.velocity.y = 5.4

func _physics_process(delta: float) -> void:
	life -= delta
	_cooldown = maxf(0.0, _cooldown - delta)
	if life <= 0.0:
		queue_free()
		return
	if _mesh_inst != null and life < 1.0:
		_mesh_inst.visible = int(life * 16.0) % 2 == 0
	if kind != "platform" and is_inside_tree():
		for p in get_tree().get_nodes_in_group("player"):
			if not is_instance_valid(p):
				continue
			var d := Vector2(p.global_position.x - global_position.x, p.global_position.y - global_position.y)
			var y_min := -0.65 if kind == "boost_ramp" else -0.15
			var y_max := 0.65 if kind == "boost_ramp" else 0.45
			if absf(d.x) <= 0.95 and d.y >= y_min and d.y <= y_max and p.velocity.y <= 0.5:
				apply_to_player(p)
