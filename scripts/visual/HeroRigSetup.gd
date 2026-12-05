extends Node3D

## Builds Crescent's cel-shaded placeholder humanoid (hot-swappable for Meshy .glb)
## and provides Mixamo _RM root-motion stripping for exported-model.glb.

const TOON_SHADER := preload("res://scripts/visual/ToonShader.gdshader")
const ANIM_LIB_PATH := "res://assets/animations/exported-model.glb"

static func make_toon_mat(albedo: Color, emission: Color = Color.BLACK, emission_str: float = 0.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = TOON_SHADER
	mat.set_shader_parameter("albedo_color", albedo)
	mat.set_shader_parameter("emission_color", emission)
	mat.set_shader_parameter("emission_strength", emission_str)
	return mat

static func strip_root_motion(anim: Animation, clip_name: String) -> bool:
	if anim == null or not clip_name.ends_with("_RM"):
		return false
	var modified := false
	for i in range(anim.get_track_count()):
		if anim.track_get_type(i) != Animation.TYPE_POSITION_3D:
			continue
		var path_str := str(anim.track_get_path(i))
		if "Hips" in path_str or "root" in path_str.to_lower():
			for k in range(anim.track_get_key_count(i)):
				var v: Vector3 = anim.track_get_key_value(i, k)
				anim.track_set_key_value(i, k, Vector3(0.0, v.y, 0.0))
			modified = true
	return modified

func _ready() -> void:
	_build_crescent_placeholder()

func _build_crescent_placeholder() -> void:
	var mat_suit := make_toon_mat(Color(0.16, 0.17, 0.24))
	var mat_white := make_toon_mat(Color(0.95, 0.94, 0.96))
	var mat_red := make_toon_mat(Color(0.88, 0.24, 0.30))
	var mat_cyan := make_toon_mat(Color(0.28, 0.95, 1.0), Color(0.28, 0.95, 1.0), 1.8)
	var mat_skin := make_toon_mat(Color(0.72, 0.46, 0.31))

	# Torso + white chest plate + cyan core
	_add_part(CapsuleMesh.new(), Vector3(0.24, 0.42, 0.20), Vector3(0, 0.48, 0), mat_suit)
	_add_part(BoxMesh.new(), Vector3(0.30, 0.22, 0.22), Vector3(0, 0.56, 0), mat_white)
	_add_part(BoxMesh.new(), Vector3(0.10, 0.08, 0.24), Vector3(0.05, 0.55, 0), mat_cyan)

	# Head + Crescent crest
	_add_part(SphereMesh.new(), Vector3(0.24, 0.24, 0.24), Vector3(0, 0.78, 0), mat_skin)
	_add_part(TorusMesh.new(), Vector3(0.22, 0.22, 0.08), Vector3(-0.04, 0.88, 0), mat_red)

	# Right forearm Pulse Ring (asymmetric signature hardware)
	_add_part(TorusMesh.new(), Vector3(0.18, 0.18, 0.07), Vector3(0.24, 0.46, 0.06), mat_red)
	_add_part(TorusMesh.new(), Vector3(0.14, 0.14, 0.05), Vector3(0.24, 0.46, 0.06), mat_cyan)

	# Hollow-ring propulsion boots
	for sx in [-0.09, 0.09]:
		_add_part(BoxMesh.new(), Vector3(0.16, 0.12, 0.18), Vector3(sx, 0.08, 0), mat_white)
		_add_part(TorusMesh.new(), Vector3(0.10, 0.10, 0.06), Vector3(sx - 0.05, 0.11, 0), mat_cyan)

func _add_part(mesh: Mesh, scale_v: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.scale = scale_v
	mi.position = pos
	mi.material_override = mat
	add_child(mi)
