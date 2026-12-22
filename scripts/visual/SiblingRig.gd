extends "res://scripts/visual/HeroRigSetup.gd"

## Rigged, toon-shaded sibling body for a boss. Same pipeline as Crescent: Meshy rig retargeted
## to SkeletonProfileHumanoid at import, so the shared Mixamo clip library drives it.
## Falls back to nothing (the boss keeps its primitive body) if the model isn't available.

@export var model_path: String = ""
@export var target_height: float = 1.1
@export var rim: Color = Color(0.55, 0.92, 1.0)
@export var idle_clip: String = "Idle"
## Clip set: attack (Array, alternated), hit, phase, move. Missing clips are skipped.
var clips: Dictionary = {}
## Optional facing lock: returns -1/+1 to force a side (e.g. Kanon faces his mirror), 0 = face player.
var face_lock: Callable = Callable()

var _boss: Node3D = null
var _yaw := 1.0
var _last_hp := -1
var _last_phase := 1
var _oneshot := 0.0
var _oneshot_pri := 0
var _attack_i := 0
var _last_x := 0.0
var _speed := 0.0
var _cur_loop := ""

func _ready() -> void:
	if not load_sibling():
		return
	_try_load_mixamo_clips()
	_boss = get_parent() as Node3D
	while _boss != null and not ("hp" in _boss):
		_boss = _boss.get_parent() as Node3D
	if _boss != null:
		_last_hp = int(_boss.get("hp"))
		_last_x = _boss.global_position.x
		if _boss.has_signal("attacked"):
			_boss.connect("attacked", _on_attacked)
	_loop(idle_clip)

## Siblings play clips straight from the AnimationPlayer. Crescent's AnimationTree would hold the
## skeleton and leave them frozen in a T-pose.
func _build_tree() -> void:
	pass

func _has(c: String) -> bool:
	return c != "" and _anim_player != null and _anim_player.has_animation(c)

func _loop(c: String) -> void:
	if not _has(c) or _cur_loop == c:
		return
	_cur_loop = c
	_anim_player.get_animation(c).loop_mode = Animation.LOOP_LINEAR
	_anim_player.play(c, 0.18)
	active_anim = c

## One-shot with priority: phase (3) > hit (2) > attack (1). Returns to the loop clip afterwards.
func _oneshot_play(c: String, pri: int, cap: float = 1.1) -> void:
	if not _has(c) or (_oneshot > 0.0 and pri < _oneshot_pri):
		return
	_oneshot_pri = pri
	_oneshot = minf(cap, _anim_player.get_animation(c).length)
	_cur_loop = ""
	_anim_player.play(c, 0.08)
	active_anim = c

func _on_attacked(_dir: Vector2) -> void:
	var atk: Array = clips.get("attack", [])
	if atk.is_empty() or (_oneshot > 0.0 and _oneshot_pri >= 1):
		return
	_oneshot_play(str(atk[_attack_i % atk.size()]), 1, 0.9)
	_attack_i += 1

func _process(delta: float) -> void:
	if _boss == null or _anim_player == null:
		return
	# Damage / phase reactions
	var hp := int(_boss.get("hp"))
	if hp < _last_hp:
		_oneshot_play(str(clips.get("hit", "")), 2, 0.45)
	_last_hp = hp
	var ph := int(_boss.get("phase")) if "phase" in _boss else 1
	if ph != _last_phase:
		_oneshot_play(str(clips.get("phase", "")), 3, 1.3)
		_last_phase = ph
	# Movement: speed drives an optional travel clip and a lean into the motion
	var x := _boss.global_position.x
	var vx := (x - _last_x) / maxf(delta, 0.0001)
	_last_x = x
	_speed = lerpf(_speed, vx, minf(1.0, delta * 8.0))
	if _oneshot > 0.0:
		_oneshot -= delta
	else:
		var mv := str(clips.get("move", ""))
		_loop(mv if mv != "" and absf(_speed) > float(clips.get("move_speed", 2.2)) else idle_clip)
	# Facing: turn toward Crescent (or the locked side), easing through the turn
	var side := 0.0
	if face_lock.is_valid():
		side = float(face_lock.call())
	if side == 0.0:
		var pl := get_tree().get_first_node_in_group("player") as Node3D
		if pl != null:
			side = 1.0 if pl.global_position.x >= _boss.global_position.x else -1.0
	# Mirror (sprite-style) instead of spinning: same three-quarter read on both sides, squash-turn.
	if side != 0.0:
		_yaw = lerpf(_yaw, side, minf(1.0, delta * 14.0))
	var m := get_node_or_null("MeshyHeroModel") as Node3D
	if m != null:
		var fx := _yaw if absf(_yaw) > 0.15 else 0.15 * signf(_yaw + 0.0001)
		scale = Vector3(fx, 1.0, 1.0)
		m.rotation_degrees.y = 50.0
		m.rotation_degrees.z = 0.0
		rotation_degrees.z = clampf(-_speed * 2.5, -12.0, 12.0)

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
static func attach(parent: Node3D, sibling: String, rim_col: Color, idle: String, stand_ins: Array, height: float = 1.15, clip_set: Dictionary = {}) -> Node3D:
	var path := "res://assets/models/characters/%s_rigged.glb" % sibling
	if not ResourceLoader.exists(path):
		return null
	var rig: Node3D = load("res://scripts/visual/SiblingRig.gd").new()
	rig.name = "SiblingRig"
	rig.set("model_path", path)
	rig.set("target_height", height)
	rig.set("rim", rim_col)
	rig.set("idle_clip", idle)
	rig.set("clips", clip_set)
	rig.position = Vector3(0, -0.5, 0)
	parent.add_child(rig)
	if not bool(rig.get("using_meshy_model")):
		rig.queue_free()
		return null
	for n in stand_ins:
		if n is Node3D:
			(n as Node3D).visible = false
	return rig
