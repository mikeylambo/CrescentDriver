extends "res://scripts/visual/HeroRigSetup.gd"

## Rigged, toon-shaded sibling body for a boss. Same pipeline as Crescent: Meshy rig retargeted
## to SkeletonProfileHumanoid at import, so the shared Mixamo clip library drives it.
## Falls back to nothing (the boss keeps its primitive body) if the model isn't available.

@export var model_path: String = ""
@export var target_height: float = 1.1
@export var rim: Color = Color(0.55, 0.92, 1.0)
@export var idle_clip: String = "Idle"

func _ready() -> void:
	if not load_sibling():
		return
	_try_load_mixamo_clips()
	if _anim_player != null:
		for c in [idle_clip, "Idle", "Fighting_Idle", "Breathing_Idle"]:
			if _anim_player.has_animation(c):
				play_anim(c)
				break

func load_sibling() -> bool:
	if model_path == "" or not ResourceLoader.exists(model_path):
		return false
	var packed = load(model_path)
	if not (packed is PackedScene):
		return false
	var inst: Node3D = packed.instantiate()
	inst.name = "MeshyHeroModel"
	var s := target_height / HERO_MODEL_HEIGHT_M
	inst.scale = Vector3(s, s, s)
	inst.rotation_degrees.y = 90.0
	var own_ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if own_ap != null:
		own_ap.stop()
	apply_toon_to_model(inst, rim)
	add_child(inst)
	using_meshy_model = true
	return true

## Attach a sibling body to a boss. If the rigged model loads, the primitive stand-in parts are hidden
## (gameplay parts such as shields, halos and cores stay). Returns the rig or null.
static func attach(parent: Node3D, sibling: String, rim_col: Color, idle: String, stand_ins: Array, height: float = 1.15) -> Node3D:
	var path := "res://assets/models/characters/%s_rigged.glb" % sibling
	if not ResourceLoader.exists(path):
		return null
	var rig: Node3D = load("res://scripts/visual/SiblingRig.gd").new()
	rig.name = "SiblingRig"
	rig.set("model_path", path)
	rig.set("target_height", height)
	rig.set("rim", rim_col)
	rig.set("idle_clip", idle)
	rig.position = Vector3(0, -0.5, 0)
	parent.add_child(rig)
	if not bool(rig.get("using_meshy_model")):
		rig.queue_free()
		return null
	for n in stand_ins:
		if n is Node3D:
			(n as Node3D).visible = false
	return rig
