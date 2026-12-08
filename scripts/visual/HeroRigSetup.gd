extends Node3D

## Builds Crescent's cel-shaded placeholder humanoid (hot-swappable for Meshy .glb),
## wires Mixamo animation playback from exported-model.glb (with _RM root-motion stripped),
## and drives expressive silhouette tilt poses on the placeholder rig.

const TOON_SHADER := preload("res://scripts/visual/ToonShader.gdshader")
const ANIM_LIB_PATH := "res://assets/animations/exported-model.glb"
const HERO_MODEL_PATH := "res://assets/models/crescent_hero.glb"

var active_anim: String = "Idle_A"
var using_meshy_model: bool = false
var _anim_player: AnimationPlayer = null
var _body: Node3D
var _arms: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _pose_clock := 0.0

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
	if not try_load_meshy_model(HERO_MODEL_PATH):
		_build_crescent_placeholder()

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
	add_child(inst)
	using_meshy_model = true
	if _anim_player != null:
		_anim_player.root_node = _anim_player.get_path_to(inst)
	else:
		_try_load_mixamo_clips()
	return true

func play_anim(clip_name: String) -> void:
	if active_anim == clip_name:
		return
	active_anim = clip_name
	_pose_clock = 0.0
	if _anim_player != null and _anim_player.has_animation(clip_name):
		_anim_player.play(clip_name)
func _process(delta: float) -> void:
	if using_meshy_model or _body == null:
		return
	_pose_clock += delta
	var swing := 0.0
	var leading_arm := 12.0
	var trailing_arm := -10.0
	var lead_leg := 4.0
	var trail_leg := -4.0
	var lean := 0.0
	var lift := sin(_pose_clock * 4.0) * 0.014
	match active_anim:
		"Run_Anime":
			swing = sin(_pose_clock * 17.0)
			leading_arm = 15.0 - swing * 34.0
			trailing_arm = -12.0 + swing * 34.0
			lead_leg = swing * 37.0
			trail_leg = -lead_leg
			lean = -10.0
			lift = absf(swing) * 0.025
		"Flying_Forward_Super", "Shield_Dash_RM":
			lean = -28.0
			leading_arm = 68.0 if active_anim == "Shield_Dash_RM" else -30.0
			trailing_arm = -32.0
			lead_leg = -16.0
			trail_leg = -38.0
		"Jump_Start", "Jump_air":
			leading_arm = 38.0
			trailing_arm = -26.0
			lead_leg = 32.0
			trail_leg = -23.0
		"Spell_Simple_Enter", "Spell_Simple_Idle", "Spell_Simple_Shoot":
			leading_arm = 72.0
			trailing_arm = -28.0
		"Defend", "Power_Burst":
			leading_arm = 70.0
			trailing_arm = 24.0
		"Hit_Knockback", "Death_A":
			lean = 18.0
			leading_arm = -40.0
			trailing_arm = -34.0
	_body.position.y = lift
	_body.rotation_degrees.z = lean
	_arms[0].rotation_degrees.z = leading_arm
	_arms[1].rotation_degrees.z = trailing_arm
	_legs[0].rotation_degrees.z = lead_leg
	_legs[1].rotation_degrees.z = trail_leg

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

	var mat_hair := make_toon_mat(Color(0.13, 0.11, 0.20))
	_body = Node3D.new()
	_body.name = "PlaceholderBody"
	add_child(_body)
	_add_part(_body, CapsuleMesh.new(), Vector3(0.31, 0.43, 0.25), Vector3(0, 0.52, 0), mat_suit)
	_add_part(_body, BoxMesh.new(), Vector3(0.34, 0.18, 0.255), Vector3(0, 0.59, 0), mat_white)
	_add_part(_body, BoxMesh.new(), Vector3(0.09, 0.09, 0.27), Vector3(0.035, 0.58, 0), mat_cyan).rotation_degrees.z = 45
	_add_part(_body, SphereMesh.new(), Vector3(0.27, 0.26, 0.24), Vector3(0.015, 0.81, 0), mat_skin)
	_add_part(_body, SphereMesh.new(), Vector3(0.28, 0.16, 0.25), Vector3(-0.015, 0.90, 0), mat_hair)
	_add_part(_body, SphereMesh.new(), Vector3(0.075, 0.22, 0.08), Vector3(-0.095, 0.96, 0.08), mat_red).rotation_degrees.z = -23
	_add_part(_body, SphereMesh.new(), Vector3(0.08, 0.08, 0.05), Vector3(-0.074, 0.84, 0.13), mat_cyan)

	for side in [1.0, -1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.17, 0.64, side * 0.095)
		_body.add_child(arm)
		_arms.append(arm)
		_add_part(arm, CapsuleMesh.new(), Vector3(0.11, 0.26, 0.115), Vector3(0, -0.13, 0), mat_suit)
		_add_part(arm, SphereMesh.new(), Vector3(0.13, 0.12, 0.14), Vector3(0, -0.025, 0), mat_white)
		_add_part(arm, SphereMesh.new(), Vector3(0.09, 0.10, 0.09), Vector3(0, -0.27, 0), mat_suit)
		if side > 0.0:
			_add_ring(arm, Vector3(0, -0.21, 0.015), 0.09, mat_red)
			_add_ring(arm, Vector3(0, -0.225, 0.017), 0.078, mat_cyan)
		else:
			_add_part(arm, BoxMesh.new(), Vector3(0.10, 0.05, 0.105), Vector3(0, -0.20, 0), mat_white)
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.077, 0.39, side * 0.062)
		_body.add_child(leg)
		_legs.append(leg)
		_add_part(leg, CapsuleMesh.new(), Vector3(0.13, 0.33, 0.14), Vector3(0, -0.16, 0), mat_suit)
		_add_part(leg, BoxMesh.new(), Vector3(0.16, 0.14, 0.16), Vector3(0.025, -0.32, 0), mat_white)
		_add_ring(leg, Vector3(-0.06, -0.32, 0.02), 0.061, mat_cyan).rotation_degrees.x = 90.0

func _add_ring(parent: Node3D, pos: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var ring := TorusMesh.new()
	ring.inner_radius = radius * 0.70
	ring.outer_radius = radius
	return _add_part(parent, ring, Vector3.ONE, pos, mat)

func _add_part(parent: Node3D, mesh: Mesh, scale_v: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.scale = scale_v
	part.position = pos
	part.material_override = mat
	parent.add_child(part)
	return part
