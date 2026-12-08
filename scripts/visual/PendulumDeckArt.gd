extends RefCounted

const DECK_SHADER := preload("res://scripts/visual/StageDeck.gdshader")

const PEARL := Color("#eeeefa")
const COBALT := Color("#233963")
const AMBER := Color("#ffad2b")
const BRASS := Color("#bf7f2c")

static func finish_deck(body: Node3D, size: Vector3) -> void:
	var top := size.y * 0.5
	var front := size.z * 0.5
	var shell := box(body, size, Vector3.ZERO, PEARL)
	var panels := ShaderMaterial.new()
	panels.shader = DECK_SHADER
	panels.set_shader_parameter("surface_color", PEARL)
	panels.set_shader_parameter("side_color", COBALT.lightened(0.42))
	panels.set_shader_parameter("accent_color", AMBER)
	panels.set_shader_parameter("panel_length", 1.07)
	shell.material_override = panels
	box(body, Vector3(size.x, 0.065, 0.045), Vector3(0, top - 0.045, front + 0.012), AMBER)
	box(body, Vector3(size.x - 0.12, 0.16, size.z - 0.10), Vector3(0, -top - 0.05, 0), COBALT)
	for side in [-1.0, 1.0]:
		box(body, Vector3(0.12, size.y + 0.025, size.z + 0.04),
			Vector3(side * (size.x * 0.5 - 0.06), 0, 0), AMBER)
	if size.x < 5.0:
		for side in [-1.0, 1.0]:
			box(body, Vector3(0.07, 0.27, 0.07), Vector3(side * (size.x * 0.5 - 0.22), top + 0.12, -front + 0.13), BRASS)
		box(body, Vector3(size.x - 0.38, 0.047, 0.055), Vector3(0, top + 0.24, -front + 0.13), AMBER)

static func box(parent: Node3D, size: Vector3, offset: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return part(parent, mesh, offset, color)

static func part(parent: Node3D, mesh: Mesh, offset: Vector3, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	instance.mesh = mesh
	instance.position = offset
	instance.material_override = material
	parent.add_child(instance)
	return instance
