extends AnimatableBody3D

## Each district's pit has a different traveling foothold.
const PendulumDeckArt = preload("res://scripts/visual/PendulumDeckArt.gd")

var district_id := "pendulum"
var _elapsed := 0.0
var _arm: MeshInstance3D
var _pivot: MeshInstance3D

func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	add_to_group("temporary_platforms")
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.25, 0.22, 1.4)
	collider.shape = box
	add_child(collider)

	var accent := Color(1.0, 0.63, 0.16)
	match district_id:
		"canopy":
			accent = Color(0.15, 0.93, 0.59)
		"keystone":
			accent = Color(0.65, 0.43, 1.0)
	if district_id == "pendulum":
		PendulumDeckArt.finish_deck(self, box.size)
		_arm = PendulumDeckArt.box(self, Vector3(0.14, 1.0, 0.10), Vector3.ZERO, PendulumDeckArt.BRASS)
		var pin := CylinderMesh.new()
		pin.top_radius = 0.21
		pin.bottom_radius = 0.21
		pin.height = 0.14
		_pivot = PendulumDeckArt.part(get_parent(), pin, Vector3(0, 4.25, -0.72), PendulumDeckArt.AMBER)
		_pivot.rotation_degrees.x = 90.0
	else:
		_add_box(box.size, Vector3.ZERO, Color(0.85, 0.90, 0.98))
		_add_box(Vector3(2.22, 0.06, 0.05), Vector3(0, 0.08, 0.71), accent)
		_add_box(Vector3(1.58, 0.13, 0.85), Vector3(0, -0.16, 0), accent)
	position = _route_position()
	_update_arm()

func _exit_tree() -> void:
	if is_instance_valid(_pivot):
		_pivot.queue_free()

func _physics_process(delta: float) -> void:
	_elapsed += delta
	position = _route_position()
	_update_arm()

func _route_position() -> Vector3:
	match district_id:
		"canopy":
			return Vector3(0, 1.65 - 0.53 * cos(_elapsed * 1.5), 0)
		"keystone":
			# Two docks with a short, smooth transit and a dwell at each end.
			var half_cycle := fmod(_elapsed, 3.0)
			var direction := 1.0 if fmod(_elapsed, 6.0) < 3.0 else -1.0
			var blend := smoothstep(1.45, 2.8, half_cycle)
			return Vector3(0.85 * direction * (2.0 * blend - 1.0), 1.66, 0)
		_:
			var angle := sin(_elapsed * 1.25) * 0.48
			return Vector3(2.75 * sin(angle), 4.25 - 2.75 * cos(angle), 0)

func _update_arm() -> void:
	if _arm == null:
		return
	var to_anchor := Vector3(-position.x, 4.25 - position.y, -0.28)
	_arm.position = to_anchor * 0.5 + Vector3(0, 0, -0.72)
	_arm.scale.y = to_anchor.length()
	_arm.rotation.z = atan2(-to_anchor.x, to_anchor.y)

func _add_box(size: Vector3, offset: Vector3, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.position = offset
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	instance.material_override = material
	add_child(instance)
	return instance
