extends "res://scripts/enemies/EnemyBase.gd"
const Art = preload("res://scripts/enemies/EnemyArt.gd")
const SiblingRigScript = preload("res://scripts/visual/SiblingRig.gd")

## Kanon — Eldest Brother (Electric Blue · Sunline Skyway · Ricochet).
## Phase 1: Telegraphed electric-blue volleys + visible front mirror barrier.
## Phase 2 (<= 50% HP): 0.85s aura telegraph, faster 5-shot spreads, aerial dives, + 2 grounded Chaser adds.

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
		_spawned_adds.append(ch)

func _physics_process(delta: float) -> void:
	if stagger_timer > 0.0:
		stagger_timer = maxf(0.0, stagger_timer - delta)
		return
	_clock += delta
	if _phase_telegraph_timer > 0.0:
		_phase_telegraph_timer = maxf(0.0, _phase_telegraph_timer - delta)
		return
	var spd := 1.35 if phase == 2 else 0.75
	global_position.x = home_pos.x + sin(_clock * spd) * 1.6
	global_position.y = home_pos.y + sin(_clock * 1.15) * 0.9
	global_position.z = 0.0

	var p := _find_player()
	if p != null:
		var dir_to_p := signf(p.global_position.x - global_position.x)
		if dir_to_p != 0.0:
			if phase == 1:
				shield_dir_x = dir_to_p
			if _visual_root != null:
				_visual_root.scale.x = -dir_to_p
		var dist := Vector2(global_position.x - p.global_position.x, global_position.y - (p.global_position.y + 0.46)).length()
		if dist < hit_radius + 0.30:
			p.receive_hit("melee", contact_damage, self)

	_volley_timer -= delta
	if _volley_timer <= 0.0 and p != null:
		var angles: Array[float] = []
		angles.assign([-0.4, -0.2, 0.0, 0.2, 0.4] if phase == 2 else [-0.24, 0.0, 0.24])
		var base_dir := Vector2(p.global_position.x - global_position.x, (p.global_position.y + 0.45) - global_position.y).normalized()
		var base_ang := atan2(base_dir.y, base_dir.x)
		var p_spd := 3.1 if phase == 2 else 2.5
		for a in angles:
			var ang := base_ang + a
			_fire_projectile(Vector2(cos(ang), sin(ang)), p_spd, 14, Color(0.0, 0.68, 1.0))
		_volley_timer = 1.35 if phase == 2 else 2.10
