extends "res://scripts/enemies/EnemyBase.gd"

## Kanon — Eldest Brother (Electric Blue · Sunline Skyway · Ricochet).
## Phase 1: Telegraphed electric-blue volleys + front mirror barrier.
## Phase 2 (<= 50% HP): 0.85s aura telegraph, faster 5-shot spreads, aerial dives, + 2 Chaser adds.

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

func _init() -> void:
	max_hp = 480
	hp = 480
	hit_radius = 0.55
	shield_dir_x = -1.0
	contact_damage = 16

func _build_mesh() -> void:
	var mat_blue := HeroRigScript.make_toon_mat(Color(0.0, 0.47, 1.0))
	var mat_white := HeroRigScript.make_toon_mat(Color(0.95, 0.96, 0.99))
	var mat_cyan := HeroRigScript.make_toon_mat(Color(0.45, 0.96, 1.0), Color(0.45, 0.96, 1.0), 2.0)

	var torso := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.55, 0.95, 0.45)
	torso.mesh = bm
	torso.material_override = mat_white
	add_child(torso)

	var cannon := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.14
	cm.bottom_radius = 0.18
	cm.height = 0.72
	cannon.mesh = cm
	cannon.rotation_degrees = Vector3(0, 0, 90)
	cannon.position = Vector3(-0.45, 0.1, 0)
	cannon.material_override = mat_blue
	add_child(cannon)

	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	core.mesh = sm
	core.position = Vector3(0, 0.25, 0.22)
	core.material_override = mat_cyan
	add_child(core)

func reset_encounter() -> void:
	hp = max_hp
	phase = 1
	_clock = 0.0
	_volley_timer = 1.6
	_phase_telegraph_timer = 0.0
	shield_dir_x = -1.0
	if is_inside_tree():
		global_position = home_pos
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
	hp_changed.emit(hp, max_hp)

	if phase == 1 and hp > 0 and hp <= max_hp / 2:
		phase = 2
		_phase_telegraph_timer = 0.85
		shield_dir_x = 0.0 # Drops static front shield in Phase 2 to favor aerial dives
		phase_changed.emit(2)
		_spawn_phase2_adds()

	if hp <= 0:
		var gs := game_state_override if game_state_override != null else (get_node_or_null("/root/GameState") if is_inside_tree() else null)
		if gs != null:
			gs.ricochet_unlocked = true
		var sm := get_node_or_null("/root/SaveManager") if is_inside_tree() else null
		if sm != null and gs != null:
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
		get_parent().add_child(ch)
		ch.global_position = Vector3(home_pos.x + ox, home_pos.y - 0.8, 0.0)
		_spawned_adds.append(ch)

func _physics_process(delta: float) -> void:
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
		if phase == 1:
			shield_dir_x = signf(p.global_position.x - global_position.x)
		var dist := Vector2(global_position.x - p.global_position.x, global_position.y - (p.global_position.y + 0.46)).length()
		if dist < hit_radius + 0.30:
			p.receive_hit("melee", contact_damage, self)

	_volley_timer -= delta
	if _volley_timer <= 0.0 and p != null:
		var angles: Array[float] = [-0.4, -0.2, 0.0, 0.2, 0.4] if phase == 2 else [-0.24, 0.0, 0.24]
		var base_dir := Vector2(p.global_position.x - global_position.x, (p.global_position.y + 0.45) - global_position.y).normalized()
		var base_ang := atan2(base_dir.y, base_dir.x)
		var p_spd := 3.1 if phase == 2 else 2.5
		for a in angles:
			var ang := base_ang + a
			_fire_projectile(Vector2(cos(ang), sin(ang)), p_spd, 14, Color(0.0, 0.68, 1.0))
		_volley_timer = 1.35 if phase == 2 else 2.10
