extends Node3D

## Builds Crescent's cel-shaded placeholder humanoid (hot-swappable for Meshy .glb),
## wires Mixamo animation playback from exported-model.glb (with _RM root-motion stripped),
## and drives expressive silhouette tilt poses on the placeholder rig.

const TOON_SHADER := preload("res://scripts/visual/ToonShader.gdshader")
const ANIM_LIB_PATH := "res://assets/animations/exported-model.glb"
const HERO_MODEL_PATH := "res://assets/models/characters/Crescent_rigged.glb"
## Meshy rig is 1.70 m; gameplay hero stands ~1.0 m like the placeholder.
const HERO_MODEL_HEIGHT_M := 1.70
const HERO_TARGET_HEIGHT_M := 1.0

var active_anim: String = "Idle_A"
var using_meshy_model: bool = false
var _anim_player: AnimationPlayer = null

static func make_toon_mat(albedo: Color, emission: Color = Color.BLACK, emission_str: float = 0.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = TOON_SHADER
	mat.set_shader_parameter("albedo_color", albedo)
	mat.set_shader_parameter("emission_color", emission)
	mat.set_shader_parameter("emission_strength", emission_str)
	return mat

## Swaps a Meshy model's PBR materials for the cel shader, keeping its painted albedo,
## so the hero reads with the same flat bands + rim as every other actor.
static func apply_toon_to_model(model: Node, rim: Color = Color(0.55, 0.92, 1.0)) -> int:
	var swapped := 0
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_inst := mi as MeshInstance3D
		if mesh_inst.mesh == null:
			continue
		for s in mesh_inst.mesh.get_surface_count():
			var src := mesh_inst.get_active_material(s)
			var toon := make_toon_mat(Color.WHITE)
			if src is BaseMaterial3D and (src as BaseMaterial3D).albedo_texture != null:
				toon.set_shader_parameter("albedo_texture", (src as BaseMaterial3D).albedo_texture)
				toon.set_shader_parameter("use_texture", true)
			toon.set_shader_parameter("shadow_tint", Color(0.62, 0.66, 0.86))
			toon.set_shader_parameter("rim_color", rim)
			toon.set_shader_parameter("rim_strength", 0.35)
			toon.set_shader_parameter("highlight_cap", 1.0)
			mesh_inst.set_surface_override_material(s, toon)
			swapped += 1
	return swapped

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
	if not try_load_meshy_model(HERO_MODEL_PATH):
		_build_crescent_placeholder()
	_try_load_mixamo_clips()

func try_load_meshy_model(model_path: String = HERO_MODEL_PATH) -> bool:
	if model_path == "" or not ResourceLoader.exists(model_path):
		return false
	var packed = load(model_path)
	if packed == null or not (packed is PackedScene):
		return false
	var inst: Node = packed.instantiate()
	if inst == null:
		return false
	# Remove placeholder parts or any previous Meshy model cleanly
	for c in get_children():
		if c != _anim_player:
			c.queue_free()
	inst.name = "MeshyHeroModel"
	# Both rigs are retargeted to SkeletonProfileHumanoid (%GeneralSkeleton) at import
	# via res://data/retarget/*_bone_map.tres, so Mixamo clips drive this skeleton directly.
	var s := HERO_TARGET_HEIGHT_M / HERO_MODEL_HEIGHT_M
	inst.scale = Vector3(s, s, s)
	inst.rotation_degrees.y = 90.0  # model faces +Z; VisualRoot flips by facing, so face +X
	var own_ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if own_ap != null:
		own_ap.stop()
	apply_toon_to_model(inst)
	add_child(inst)
	using_meshy_model = true
	if _anim_player != null:
		_anim_player.root_node = _anim_player.get_path_to(inst)
	return true

func play_anim(clip_name: String) -> void:
	active_anim = clip_name
	if _anim_player != null and _anim_player.has_animation(clip_name):
		_anim_player.play(clip_name)
	# Expressive silhouette feedback on placeholder rig only (don't stack tilts over Meshy skeletal clips)
	if using_meshy_model:
		rotation_degrees.z = 0.0
		return
	match clip_name:
		"Flying_Forward_Super", "Shield_Dash_RM":
			rotation_degrees.z = -18.0
		"Run_Anime":
			rotation_degrees.z = -8.0
		"Jump_Start", "Jump_air":
			rotation_degrees.z = 6.0
		_:
			rotation_degrees.z = 0.0

func _try_load_mixamo_clips() -> void:
	if not ResourceLoader.exists(ANIM_LIB_PATH):
		return
	var packed = load(ANIM_LIB_PATH)
	if packed == null or not (packed is PackedScene):
		return
	var inst: Node = packed.instantiate()
	var src_ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if src_ap != null:
		_anim_player = AnimationPlayer.new()
		_anim_player.name = "MixamoAnimPlayer"
		add_child(_anim_player)
		var lib := AnimationLibrary.new()
		for anim_name in src_ap.get_animation_list():
			var anim := src_ap.get_animation(anim_name).duplicate() as Animation
			strip_root_motion(anim, anim_name)
			lib.add_animation(anim_name, anim)
		_anim_player.add_animation_library("", lib)
		var meshy := get_node_or_null("MeshyHeroModel")
		if meshy != null:
			_anim_player.root_node = _anim_player.get_path_to(meshy)
	inst.free()

func _build_crescent_placeholder() -> void:
	var mat_suit := make_toon_mat(Color(0.16, 0.17, 0.24))
	var mat_white := make_toon_mat(Color(0.95, 0.94, 0.96))
	var mat_red := make_toon_mat(Color(0.88, 0.24, 0.30))
	var mat_cyan := make_toon_mat(Color(0.28, 0.95, 1.0), Color(0.28, 0.95, 1.0), 1.8)
	var mat_skin := make_toon_mat(Color(0.72, 0.46, 0.31))

	_add_part(CapsuleMesh.new(), Vector3(0.24, 0.42, 0.20), Vector3(0, 0.48, 0), mat_suit)
	_add_part(BoxMesh.new(), Vector3(0.30, 0.22, 0.22), Vector3(0, 0.56, 0), mat_white)
	_add_part(BoxMesh.new(), Vector3(0.10, 0.08, 0.24), Vector3(0.05, 0.55, 0), mat_cyan)
	_add_part(SphereMesh.new(), Vector3(0.24, 0.24, 0.24), Vector3(0, 0.78, 0), mat_skin)
	_add_part(TorusMesh.new(), Vector3(0.22, 0.22, 0.08), Vector3(-0.04, 0.88, 0), mat_red)
	_add_part(TorusMesh.new(), Vector3(0.18, 0.18, 0.07), Vector3(0.24, 0.46, 0.06), mat_red)
	_add_part(TorusMesh.new(), Vector3(0.14, 0.14, 0.05), Vector3(0.24, 0.46, 0.06), mat_cyan)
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
