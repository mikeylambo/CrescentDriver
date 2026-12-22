extends RefCounted
## Accessibility: bright outline shell around every enemy, boss and enemy shot.
## One shared shell material per kind is hung on each mesh's `next_pass`, so it stacks with the hit
## flash (which uses material_overlay). The InkOutline pass then adds a dark line outside it.

const SHELL := preload("res://scripts/visual/HighContrastShell.gdshader")
const COLOR := Color(1.0, 0.30, 0.05)

static var _mats := {}

static func shell(centered: bool) -> ShaderMaterial:
	if not _mats.has(centered):
		var m := ShaderMaterial.new()
		m.shader = SHELL
		m.set_shader_parameter("shell_color", COLOR)
		m.set_shader_parameter("from_center", centered)
		_mats[centered] = m
	return _mats[centered]

static func is_on(n: Node) -> bool:
	var gs := n.get_node_or_null("/root/GameState") if n.is_inside_tree() else null
	return gs != null and bool(gs.high_contrast)

static func apply(root: Node, on: bool) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or mi.is_in_group("no_outline"):
			continue
		# Hard-edged primitives have split normals, which would tear the shell at the corners.
		var pass_mat := shell(mi.mesh is BoxMesh or mi.mesh is PrismMesh or mi.mesh is CylinderMesh) if on else null
		if mi.material_override != null:
			mi.material_override.next_pass = pass_mat
			continue
		for s in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(s)  # never touch materials shared through the mesh
			if m != null:
				m.next_pass = pass_mat
