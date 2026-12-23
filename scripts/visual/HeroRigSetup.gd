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
## Ghost replays have no body to read motion from: {"velocity": Vector3, "on_floor": bool}.
var motion_override = null
const UnlocksScript := preload("res://data/Unlocks.gd")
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
	var n: Node = get_parent()
	while n != null and not (n is CharacterBody3D):
		n = n.get_parent()
	_body = n as CharacterBody3D
	var sk := find_child("GeneralSkeleton", true, false) as Skeleton3D
	if _body != null and sk != null and "boost_dir" in _body:
		var fx := HeroFX.new()
		fx.name = "HeroFX"
		add_child(fx)
		fx.setup(sk, _body)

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
	var gs := get_node_or_null("/root/GameState") if is_inside_tree() else null
	apply_suit(str(gs.active_suit) if gs != null else "original")
	var sk := inst.find_child("GeneralSkeleton", true, false) as Skeleton3D
	if sk != null:
		var lift := HeadLift.new()
		lift.name = "HeadLift"
		sk.add_child(lift)
		_plant = FootPlant.new()
		_plant.name = "FootPlant"
		sk.add_child(_plant)
	using_meshy_model = true
	if _anim_player != null:
		_anim_player.root_node = _anim_player.get_path_to(inst)
	return true

## Recolour Crescent's suit (data/Unlocks.gd). Purely cosmetic.
func apply_suit(id: String) -> void:
	var model := get_node_or_null("MeshyHeroModel")
	if model == null:
		return
	var s: Dictionary = UnlocksScript.suit(id)
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		for i in mi.mesh.get_surface_count() if mi.mesh != null else 0:
			var m := mi.get_surface_override_material(i) as ShaderMaterial
			if m == null:
				continue
			m.set_shader_parameter("suit", s.has("accent"))
			if s.has("accent"):
				m.set_shader_parameter("suit_accent", s["accent"])
				m.set_shader_parameter("suit_shell", s["shell"])
				m.set_shader_parameter("suit_base", s["base"])

## Gameplay sends clip names (PlayerController.animation_state_changed). Each name maps to a
## looping/held locomotion state (crossfaded), a full-body one-shot, or an upper-body one-shot
## that plays over whatever the legs are doing — drawing and casting never freeze the run.
const LOCO_CLIPS := {
	"idle": "Fighting_Idle", "run": "Sprint", "rise": "Jump_air", "fall": "Freefall",
	"guard": "Defend", "draw": "Spell_Simple_Idle", "boost": "Flying_Forward_Super",
	"shield_boost": "Flying_Forward_Super", "dead": "Death_A",
}
const LOOPING := ["idle", "run", "rise", "fall", "draw", "boost", "shield_boost"]
const NAME_TO_LOCO := {
	"Idle_A": "idle", "Run_Anime": "run", "Run": "run", "Jump_air": "air", "Jump_Start": "air",
	"Defend": "guard", "Spell_Simple_Idle": "draw", "Flying_Forward_Super": "boost",
	"Shield_Dash_RM": "shield_boost", "Death_A": "dead",
}
## Upper-body one-shots: [clip, hold seconds before fading out (0 = whole clip)].
const UPPER_SHOTS := {
	"Spell_Simple_Enter": ["Spell_Simple_Enter", 0.0], "Spell_Simple_Shoot": ["Spell_Simple_Shoot", 0.0],
	"Power_Burst": ["Power_Burst", 0.55],
}
const FULL_SHOTS := {"Hit_Knockback": ["Hit_Knockback", 0.45], "Land": ["Jump_Land", 0.22]}
const UPPER_BONES := ["Spine", "Chest", "UpperChest", "Neck", "Head",
	"LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand",
	"RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand"]
const RUN_REF_SPEED := 2.6  # m/s at which the run clip plays at 1x
## Standing states whose boots are planted flat on the deck.
const PLANTED := ["idle", "draw", "guard"]
const HeadLift := preload("res://scripts/visual/HeadLift.gd")
const FootPlant := preload("res://scripts/visual/FootPlant.gd")
const HeroFX := preload("res://scripts/visual/HeroFX.gd")
const XFADE := 0.12

var _tree: AnimationTree = null
var _loco_state := "idle"
var _shot_timers := {"full": 0.0, "upper": 0.0}
var _was_air := false
var _body: CharacterBody3D = null
var _plant: SkeletonModifier3D = null
var _arm := 0.0  # drawing arm held out over running or airborne legs

func play_anim(clip_name: String) -> void:
	active_anim = clip_name
	if _tree == null:
		_placeholder_tilt(clip_name)
		return
	if UPPER_SHOTS.has(clip_name):
		_fire("upper", UPPER_SHOTS[clip_name][0], UPPER_SHOTS[clip_name][1])
	elif FULL_SHOTS.has(clip_name):
		_fire("full", FULL_SHOTS[clip_name][0], FULL_SHOTS[clip_name][1])
	elif NAME_TO_LOCO.has(clip_name):
		if _loco_state == "dead" and _body != null and int(_body.get("integrity")) <= 0:
			return  # stay down until the sector resets health
		_loco_state = NAME_TO_LOCO[clip_name]
		if _loco_state == "dead":
			_cancel_shots()

func current_loco() -> String:
	if _tree == null:
		return ""
	return str(_tree.get("parameters/loco/current_state"))

func _fire(slot: String, clip: String, hold: float) -> void:
	if not _anim_player.has_animation(clip):
		return
	var node := (_tree.tree_root as AnimationNodeBlendTree).get_node(slot + "_anim") as AnimationNodeAnimation
	node.animation = clip
	_tree.set("parameters/%s/request" % slot, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	_shot_timers[slot] = hold

func _cancel_shots() -> void:
	for slot in ["full", "upper"]:
		_tree.set("parameters/%s/request" % slot, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
		_shot_timers[slot] = 0.0

func _process(delta: float) -> void:
	if _tree == null:
		return
	for slot in _shot_timers:
		if _shot_timers[slot] > 0.0:
			_shot_timers[slot] -= delta
			if _shot_timers[slot] <= 0.0:
				_tree.set("parameters/%s/request" % slot, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	var vel := _body.velocity if _body != null else Vector3.ZERO
	var on_floor := _body.is_on_floor() if _body != null else true
	if motion_override != null:
		vel = motion_override["velocity"]
		on_floor = motion_override["on_floor"]
	var target := _loco_state
	# Drawing never freezes the legs: he keeps running or falling with his arm held out.
	if target == "draw" and not on_floor:
		target = "air"
	elif target == "draw" and absf(vel.x) > 0.4:
		target = "run"
	var arm_out := _body != null and bool(_body.get("is_drawing")) and target != "draw"
	_arm = move_toward(_arm, 1.0 if arm_out else 0.0, delta * 10.0)
	_tree.set("parameters/arm/blend_amount", _arm)
	if _plant != null:
		var planted: bool = on_floor and target in PLANTED and _shot_timers["full"] <= 0.0
		_plant.weight = move_toward(_plant.weight, 1.0 if planted else 0.0, delta * 10.0)
	_aim_boost(delta)
	if target == "air":
		target = "rise" if vel.y > 0.5 else "fall"
	if _was_air and on_floor and _loco_state in ["idle", "run"]:
		_fire("full", "Jump_Land", FULL_SHOTS["Land"][1])
	_was_air = not on_floor
	if current_loco() != target:
		_tree.set("parameters/loco/transition_request", target)
	var ts := 1.0
	if target == "run":
		ts = clampf(absf(vel.x) / RUN_REF_SPEED, 0.7, 1.6)
	elif target == "dead":
		ts = 3.0  # the clip takes 3.5 s to reach the ground; Game Over waits about one
	_tree.set("parameters/loco_ts/scale", ts)

## Boosting, his whole body points where he is going, turning about his middle (GDD: rotated along the boost).
func _aim_boost(delta: float) -> void:
	const PIVOT := Vector3(0.0, 0.5, 0.0)
	if _body == null or not "boost_dir" in _body:
		return  # ghosts and menu previews place this node themselves
	var want := 0.0
	if float(_body.get("dash_timer")) > 0.0:
		var d: Vector2 = _body.get("boost_dir")
		want = atan2(d.y, absf(d.x))
	rotation.z = lerp_angle(rotation.z, want, 1.0 - exp(-delta * (45.0 if want != 0.0 else 16.0)))
	position = PIVOT - Basis(Vector3(0, 0, 1), rotation.z) * PIVOT

func _build_tree() -> void:
	for st in LOCO_CLIPS:
		var a := _anim_player.get_animation(LOCO_CLIPS[st])
		if a != null and st in LOOPING:
			a.loop_mode = Animation.LOOP_LINEAR
	var bt := AnimationNodeBlendTree.new()
	var loco := AnimationNodeTransition.new()
	loco.xfade_time = XFADE
	var i := 0
	for st in LOCO_CLIPS:
		loco.add_input(st)
		var an := AnimationNodeAnimation.new()
		an.animation = LOCO_CLIPS[st]
		bt.add_node("a_" + st, an, Vector2(0, i * 60))
		i += 1
	bt.add_node("loco", loco, Vector2(250, 0))
	i = 0
	for st in LOCO_CLIPS:
		bt.connect_node("loco", i, "a_" + st)
		i += 1
	bt.add_node("loco_ts", AnimationNodeTimeScale.new(), Vector2(400, 0))
	bt.connect_node("loco_ts", 0, "loco")
	var full := AnimationNodeOneShot.new()
	full.fadein_time = 0.05
	full.fadeout_time = 0.15
	bt.add_node("full", full, Vector2(550, 0))
	bt.add_node("full_anim", AnimationNodeAnimation.new(), Vector2(400, 150))
	bt.connect_node("full", 0, "loco_ts")
	bt.connect_node("full", 1, "full_anim")
	var arm := AnimationNodeBlend2.new()
	arm.filter_enabled = true
	bt.add_node("arm", arm, Vector2(620, 0))
	var arm_anim := AnimationNodeAnimation.new()
	arm_anim.animation = LOCO_CLIPS["draw"]
	bt.add_node("arm_anim", arm_anim, Vector2(480, 220))
	bt.connect_node("arm", 0, "full")
	bt.connect_node("arm", 1, "arm_anim")
	var upper := AnimationNodeOneShot.new()
	upper.fadein_time = 0.06
	upper.fadeout_time = 0.18
	upper.filter_enabled = true
	for path in _upper_track_paths():
		upper.set_filter_path(path, true)
		arm.set_filter_path(path, true)
	bt.add_node("upper", upper, Vector2(700, 0))
	bt.add_node("upper_anim", AnimationNodeAnimation.new(), Vector2(550, 150))
	bt.connect_node("upper", 0, "arm")
	bt.connect_node("upper", 1, "upper_anim")
	bt.connect_node("output", 0, "upper")
	_tree = AnimationTree.new()
	_tree.name = "HeroAnimTree"
	add_child(_tree)
	_tree.anim_player = _tree.get_path_to(_anim_player)
	_tree.tree_root = bt
	_tree.root_node = _anim_player.root_node
	_tree.active = true
	_anim_player.stop()

func _upper_track_paths() -> Array:
	var out := []
	var a := _anim_player.get_animation("Spell_Simple_Shoot")
	if a == null:
		return out
	for t in a.get_track_count():
		var path := a.track_get_path(t)
		var bone := str(path.get_concatenated_subnames())
		if bone in UPPER_BONES:
			out.append(path)
	return out

## Tool hook (tools/anim/clip_sheet.gd): freeze a clip at a phase 0..1, bypassing the tree.
func debug_pose(clip: String, phase: float) -> void:
	if _anim_player == null or not _anim_player.has_animation(clip):
		return
	if _tree != null:
		_tree.active = false
	_anim_player.play(clip)
	_anim_player.seek(_anim_player.get_animation(clip).length * phase, true)
	_anim_player.pause()

func _placeholder_tilt(clip_name: String) -> void:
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

## One prepared clip library shared by every rig: copying and stripping 250+ clips per character cost
## 0.2-0.3 s each time a boss, ghost or preview appeared. Treat the clips as read-only after this.
static var _shared_clips: AnimationLibrary = null

static func shared_clips() -> AnimationLibrary:
	if _shared_clips != null:
		return _shared_clips
	if not ResourceLoader.exists(ANIM_LIB_PATH):
		return null
	var packed = load(ANIM_LIB_PATH)
	if not (packed is PackedScene):
		return null
	var inst: Node = packed.instantiate()
	var src_ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if src_ap != null:
		_shared_clips = AnimationLibrary.new()
		for anim_name in src_ap.get_animation_list():
			var anim := src_ap.get_animation(anim_name).duplicate() as Animation
			strip_root_motion(anim, anim_name)
			_shared_clips.add_animation(anim_name, anim)
	inst.free()
	return _shared_clips

func _try_load_mixamo_clips() -> void:
	var lib := shared_clips()
	if lib == null:
		return
	_anim_player = AnimationPlayer.new()
	_anim_player.name = "MixamoAnimPlayer"
	add_child(_anim_player)
	_anim_player.add_animation_library("", lib)
	var meshy := get_node_or_null("MeshyHeroModel")
	if meshy != null:
		_anim_player.root_node = _anim_player.get_path_to(meshy)
		_build_tree()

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
