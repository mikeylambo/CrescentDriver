extends "res://scripts/enemies/EnemyBase.gd"
const Art = preload("res://scripts/enemies/EnemyArt.gd")
const SiblingRigScript = preload("res://scripts/visual/SiblingRig.gd")

## Kanon — Eldest Brother (Electric Blue · Sunline Skyway · Ricochet).
## Phase 1: Telegraphed electric-blue volleys + visible front mirror barrier.
## Phase 2 (<= 50% HP): 0.85s aura telegraph, faster 5-shot spreads, aerial dives, + 2 grounded Chaser adds.
##
## Readable openings (tuning pass 2026-12-16):
## - Every volley has a visible wind-up (cannon charge pulse); aim locks at wind-up start, so moving dodges.
## - Phase 1 mirror turns slowly: it only swings after you've stayed on the other side for SHIELD_TURN_DELAY.
## - After each Phase 1 volley he vents: mirror lowered for VENT_TIME, so a front hit lands.
## - Phase 2 dive: rises (tell), drops on your locked position, then sits winded for DIVE_RECOVER.

const ChaserScript = preload("res://scripts/enemies/EnemyChaser.gd")

signal phase_changed(new_phase: int)
signal hp_changed(hp: int, max_hp: int)
signal boss_defeated

var phase: int = 1
var game_state_override: Node = null
var _clock: float = 0.0
var _volley_timer: float = 1.6
var _phase_telegraph_timer: float = 0.0
var _spawned_adds: Array[Node] = []
var _shield_mesh: MeshInstance3D = null
var _visual_root: Node3D = null

const WINDUP_P1 := 0.55
const WINDUP_P2 := 0.40
const VENT_TIME := 0.9
const SHIELD_TURN_DELAY := 0.45
const DIVE_EVERY := 3
const DIVE_TELL := 0.65
const DIVE_DROP := 0.32
const DIVE_RECOVER := 0.95
const DIVE_RETURN := 0.55

var _windup: float = 0.0
var _aim_ang: float = 0.0
var _vent: float = 0.0
var _turn_t: float = 0.0
var _volleys_since_dive: int = 0
## "", "tell", "drop", "recover", "return"
var dive_state: String = ""
var _dive_t: float = 0.0
var _dive_from: Vector3 = Vector3.ZERO
var _dive_to: Vector3 = Vector3.ZERO
var _facing: float = -1.0

func _init() -> void:
	max_hp = 480
	hp = 480
	hit_radius = 0.55
	shield_dir_x = -1.0
	contact_damage = 16

func _build_mesh() -> void:
	_visual_root = Node3D.new()
	add_child(_visual_root)

	var mat_blue := HeroRigScript.make_toon_mat(Color(0.0, 0.47, 1.0))
	var mat_white := HeroRigScript.make_toon_mat(Color(0.95, 0.96, 0.99))
	var mat_cyan := HeroRigScript.make_toon_mat(Color(0.45, 0.96, 1.0), Color(0.45, 0.96, 1.0), 2.0)

	var torso := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.55, 0.95, 0.45)
	torso.mesh = bm
	torso.material_override = mat_white
	_visual_root.add_child(torso)

	var cannon := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.14
	cm.bottom_radius = 0.18
	cm.height = 0.72
	cannon.mesh = cm
	cannon.rotation_degrees = Vector3(0, 0, 90)
	cannon.position = Vector3(-0.45, 0.1, 0)
	cannon.material_override = mat_blue
	_visual_root.add_child(cannon)

	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	core.mesh = sm
	core.position = Vector3(0, 0.25, 0.22)
	core.material_override = mat_cyan
	_visual_root.add_child(core)

	_shield_mesh = MeshInstance3D.new()
	# Crescent mirror barrier on his guarded side; a pearl rim + bright inner edge (Ricochet's mirror).
	_shield_mesh.mesh = Art.extrude(Art.crescent(0.72, 0.2), 0.18)
	_shield_mesh.position = Vector3(0.15, 0.08, 0.0)
	_shield_mesh.material_override = HeroRigScript.make_toon_mat(Color(0.1, 0.55, 1.0), Color(0.15, 0.7, 1.0), 1.4)
	_visual_root.add_child(_shield_mesh)
	var edge := MeshInstance3D.new()
	edge.mesh = Art.extrude(Art.crescent(0.66, 0.2), 0.22)
	edge.scale = Vector3(1.0, 0.94, 1.0)
	edge.position = Vector3(0.02, 0, 0)
	edge.material_override = HeroRigScript.make_toon_mat(Color(0.7, 0.95, 1.0), Color(0.7, 0.95, 1.0), 2.4)
	_shield_mesh.add_child(edge)
	SiblingRigScript.attach(_visual_root, "Kanon", Color(0.35, 0.7, 1.0), "Idle_Shield", [torso, cannon, core], 1.15,
		{"attack": ["Spell_Simple_Shoot", "Pistol_Fire"], "hit": "Hit_Chest", "phase": "Power_Up", "move": "Flying_Forward", "move_speed": 2.6})
	var rig := _visual_root.get_node_or_null("SiblingRig")
	if rig != null:
		rig.face_lock = func() -> float: return -1.0 if _shield_mesh != null and _shield_mesh.visible else 0.0

func reset_encounter() -> void:
	hp = max_hp
	phase = 1
	_clock = 0.0
	_volley_timer = 1.6
	_phase_telegraph_timer = 0.0
	stagger_timer = 0.0
	shield_dir_x = -1.0
	_windup = 0.0
	_vent = 0.0
	_turn_t = 0.0
	_volleys_since_dive = 0
	dive_state = ""
	_dive_t = 0.0
	if _shield_mesh != null:
		_shield_mesh.visible = true
	if is_inside_tree():
		global_position = home_pos
		for node in get_tree().get_nodes_in_group("transient_entities"):
			if is_instance_valid(node):
				node.queue_free()
	for add_node in _spawned_adds:
		if is_instance_valid(add_node):
			add_node.queue_free()
	_spawned_adds.clear()
	hp_changed.emit(hp, max_hp)

func take_hit(damage: int, impact_pos: Vector2, knockback: float = 0.0, is_radial: bool = false) -> bool:
	if hp <= 0:
		return false
	var my_pos := Vector2(global_position.x, global_position.y) if is_inside_tree() else Vector2(position.x, position.y)
	if not is_radial and phase == 1 and CombatResolverScript.is_blocked_by_directional_shield(impact_pos, my_pos, shield_dir_x):
		blocked_hit.emit(impact_pos)
		return false
	hp = maxi(0, hp - damage)
	_hit_react(impact_pos, damage)
	hp_changed.emit(hp, max_hp)

	if phase == 1 and hp > 0 and hp <= max_hp / 2:
		phase = 2
		_phase_telegraph_timer = 0.85
		shield_dir_x = 0.0
		_windup = 0.0
		_vent = 0.0
		_volleys_since_dive = 0
		if _shield_mesh != null:
			_shield_mesh.visible = false
		phase_changed.emit(2)
		_spawn_phase2_adds()

	if hp <= 0:
		var gs := game_state_override if game_state_override != null else (get_node_or_null("/root/GameState") if is_inside_tree() else null)
		var is_boss_rush := (gs != null and "run_mode" in gs and str(gs.run_mode) == "boss_rush")
		if gs != null and not is_boss_rush:
			gs.ricochet_unlocked = true
			var sm := get_node_or_null("/root/SaveManager") if is_inside_tree() else null
			if sm != null:
				sm.save_state(gs)
		boss_defeated.emit()
		defeated.emit(self)
		if is_inside_tree():
			queue_free()
		return true
	return false

func _spawn_phase2_adds() -> void:
	if not is_inside_tree() or get_parent() == null:
		return
	for ox in [-2.2, 2.2]:
		var ch := ChaserScript.new()
		ch.add_to_group("transient_entities")
		get_parent().add_child(ch)
		ch.global_position = Vector3(home_pos.x + ox, 0.4, 0.0)
		ch.home_pos = ch.global_position
		ch.arrive()
		_spawned_adds.append(ch)

func is_vulnerable_front() -> bool:
	return phase == 2 or _vent > 0.0

func _physics_process(delta: float) -> void:
	if stagger_timer > 0.0:
		stagger_timer = maxf(0.0, stagger_timer - delta)
		return
	_clock += delta
	if _phase_telegraph_timer > 0.0:
		_phase_telegraph_timer = maxf(0.0, _phase_telegraph_timer - delta)
		return
	var p := _find_player()
	if dive_state != "":
		_update_dive(delta, p)
	else:
		var spd := 1.35 if phase == 2 else 0.75
		global_position.x = home_pos.x + sin(_clock * spd) * 1.6
		global_position.y = home_pos.y + sin(_clock * 1.15) * 0.9
	global_position.z = 0.0

	if p != null:
		var dir_to_p := signf(p.global_position.x - global_position.x)
		if phase == 1:
			_update_shield(delta, dir_to_p)
		elif dir_to_p != 0.0 and dive_state == "":
			_facing = dir_to_p
		var dist := Vector2(global_position.x - p.global_position.x, global_position.y - (p.global_position.y + 0.46)).length()
		# No contact damage while winded after a dive: that's the punish window.
		if dist < hit_radius + 0.30 and dive_state != "recover":
			p.receive_hit("melee", contact_damage, self)
	_update_visual()

	if dive_state != "":
		return
	if _windup > 0.0:
		_windup -= delta
		if _windup <= 0.0:
			_fire_volley()
		return
	_volley_timer -= delta
	if _volley_timer <= 0.0 and p != null:
		if phase == 2 and _volleys_since_dive >= DIVE_EVERY:
			_start_dive(p)
			return
		_windup = WINDUP_P2 if phase == 2 else WINDUP_P1
		var base_dir := Vector2(p.global_position.x - global_position.x, (p.global_position.y + 0.45) - global_position.y).normalized()
		_aim_ang = atan2(base_dir.y, base_dir.x)
		if phase == 1:
			_force_face(signf(base_dir.x))

## Mirror only swings after the player has held the other side for SHIELD_TURN_DELAY; lowered while venting.
func _update_shield(delta: float, dir_to_p: float) -> void:
	if _vent > 0.0:
		_vent = maxf(0.0, _vent - delta)
		shield_dir_x = 0.0
		if _shield_mesh != null:
			_shield_mesh.visible = _vent <= 0.0
		if _vent <= 0.0:
			shield_dir_x = _facing
		return
	if dir_to_p != 0.0 and dir_to_p != _facing:
		_turn_t += delta
		if _turn_t >= SHIELD_TURN_DELAY:
			_force_face(dir_to_p)
	else:
		_turn_t = 0.0
	shield_dir_x = _facing

func _force_face(dir: float) -> void:
	if dir == 0.0:
		return
	_facing = dir
	_turn_t = 0.0
	if phase == 1 and _vent <= 0.0:
		shield_dir_x = dir

func _fire_volley() -> void:
	var angles: Array[float] = []
	angles.assign([-0.4, -0.2, 0.0, 0.2, 0.4] if phase == 2 else [-0.24, 0.0, 0.24])
	var p_spd := 3.1 if phase == 2 else 2.5
	for a in angles:
		var ang := _aim_ang + a
		_fire_projectile(Vector2(cos(ang), sin(ang)), p_spd, 14, Color(0.0, 0.68, 1.0))
	_volley_timer = 1.35 if phase == 2 else 2.10
	_volleys_since_dive += 1
	if phase == 1:
		_vent = VENT_TIME
		shield_dir_x = 0.0
		if _shield_mesh != null:
			_shield_mesh.visible = false

func _start_dive(p: Node3D) -> void:
	dive_state = "tell"
	_dive_t = 0.0
	_volleys_since_dive = 0
	_dive_from = global_position
	_dive_to = Vector3(p.global_position.x, p.global_position.y + 0.45, 0.0)
	_facing = signf(_dive_to.x - _dive_from.x) if _dive_to.x != _dive_from.x else _facing
	var jm := get_node_or_null("/root/JuiceManager") if is_inside_tree() else null
	if jm != null and jm.has_method("spawn_vfx"):
		jm.spawn_vfx(global_position, Color(0.45, 0.96, 1.0), 1.6, DIVE_TELL, 8)

func _update_dive(delta: float, _p: Node3D) -> void:
	_dive_t += delta
	match dive_state:
		"tell":
			# Rise and shiver: the "here it comes" read.
			var k := minf(1.0, _dive_t / DIVE_TELL)
			global_position = _dive_from + Vector3(sin(_dive_t * 70.0) * 0.04, 0.7 * k, 0.0)
			if _dive_t >= DIVE_TELL:
				_dive_from = global_position
				dive_state = "drop"
				_dive_t = 0.0
		"drop":
			var k := minf(1.0, _dive_t / DIVE_DROP)
			global_position = _dive_from.lerp(_dive_to, k * k)
			if _dive_t >= DIVE_DROP:
				dive_state = "recover"
				_dive_t = 0.0
				var jm := get_node_or_null("/root/JuiceManager") if is_inside_tree() else null
				if jm != null and jm.has_method("trigger_shake"):
					jm.trigger_shake(0.12, 0.14)
		"recover":
			if _dive_t >= DIVE_RECOVER:
				dive_state = "return"
				_dive_t = 0.0
				_dive_from = global_position
		"return":
			var k := minf(1.0, _dive_t / DIVE_RETURN)
			var spd := 1.35
			var path := Vector3(home_pos.x + sin(_clock * spd) * 1.6, home_pos.y + sin(_clock * 1.15) * 0.9, 0.0)
			global_position = _dive_from.lerp(path, k * k * (3.0 - 2.0 * k))
			if _dive_t >= DIVE_RETURN:
				dive_state = ""
				_volley_timer = 0.9

## Facing + tells: cannon charge pulses during wind-up, winded droop during dive recovery.
func _update_visual() -> void:
	if _visual_root == null:
		return
	var s := 1.0
	if _windup > 0.0:
		var w := WINDUP_P2 if phase == 2 else WINDUP_P1
		var k := 1.0 - _windup / w
		s = 1.0 + 0.10 * k + 0.03 * sin(_clock * 60.0) * k
	var sy := s
	if dive_state == "recover":
		sy = 0.86
	_visual_root.scale = Vector3(-_facing * s, sy, s)
