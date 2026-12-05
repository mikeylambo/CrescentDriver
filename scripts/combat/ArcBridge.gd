extends StaticBody3D

## Temporary 5-second one-way Arc Bridge platform on Z = 0.

var life: float = 5.0
var _mesh_inst: MeshInstance3D = null

func setup(width: float = 1.6, duration: float = 5.0) -> void:
	life = duration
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

func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
	elif _mesh_inst != null and life < 1.0:
		_mesh_inst.visible = int(life * 16.0) % 2 == 0
