extends Node3D

## Gold sightline for a shot whose heading is committed during its windup.
var _line := MeshInstance3D.new()
var _ring := MeshInstance3D.new()

func _ready() -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.78, 0.20)
	var strip := BoxMesh.new()
	strip.size = Vector3(1.0, 0.025, 0.025)
	_line.mesh = strip
	_line.material_override = material
	add_child(_line)

	var ring := TorusMesh.new()
	ring.inner_radius = 0.12
	ring.outer_radius = 0.155
	_ring.mesh = ring
	_ring.material_override = material
	_ring.rotation_degrees.x = 90.0
	add_child(_ring)
	hide()

func aim(direction: Vector2, progress: float) -> void:
	if not visible:
		var audio := get_node_or_null("/root/AudioManager")
		if audio != null and audio.has_method("play_shot_warning"):
			audio.play_shot_warning()
	var origin := global_position
	var endpoint := origin + Vector3(direction.x, direction.y, 0.0) * 12.0
	var query := PhysicsRayQueryParameters3D.create(origin, endpoint, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		endpoint = hit.position
	var length := origin.distance_to(endpoint)
	rotation.z = direction.angle()
	_line.position = Vector3(length * 0.5, 0.0, 0.24)
	_line.scale.x = length
	_line.scale.y = lerpf(0.40, 1.0, progress)
	_ring.position = Vector3(minf(length, 0.65), 0.0, 0.24)
	_ring.scale = Vector3.ONE * lerpf(1.65, 0.85, progress)
	show()
