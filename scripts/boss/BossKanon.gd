extends "res://scripts/enemies/EnemyBase.gd"

## Kanon — Eldest Brother (Electric Blue · Sunline Skyway · Ricochet).
## Phase 1: Telegraphed electric-blue volleys + visible front mirror barrier.
## Phase 2 (<= 50% HP): 0.85s aura telegraph, faster 5-shot spreads, aerial dives, + 2 grounded Chaser adds.

const ShotTelegraph = preload("res://scripts/visual/ShotTelegraph.gd")
const VOLLEY_WINDUP := 0.48

const ChaserScript = preload("res://scripts/enemies/EnemyChaser.gd")

signal phase_changed(new_phase: int)
signal hp_changed(hp: int, max_hp: int)
signal boss_defeated

var award_ricochet := true
var phase: int = 1
var game_state_override: Node = null
var _clock: float = 0.0
var _volley_timer: float = 1.6
var _phase_telegraph_timer: float = 0.0
var _spawned_adds: Array[Node] = []
var _shield_mesh: MeshInstance3D = null
var _visual_root: Node3D = null
var _telegraph: Node3D
var _phase_aura: MeshInstance3D
var _aim_direction := Vector2.ZERO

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
	var sh := BoxMesh.new()
	sh.size = Vector3(0.12, 1.05, 0.65)
	_shield_mesh.mesh = sh
	_shield_mesh.position = Vector3(-0.55, 0.0, 0.0)
	_shield_mesh.material_override = HeroRigScript.make_toon_mat(Color(0.0, 0.60, 1.0), Color(0.0, 0.75, 1.0), 1.8)
	_visual_root.add_child(_shield_mesh)

	_telegraph = ShotTelegraph.new()
	add_child(_telegraph)

	_phase_aura = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.65
	ring.outer_radius = 0.72
	_phase_aura.mesh = ring
	_phase_aura.rotation_degrees.x = 90
	_phase_aura.material_override = mat_cyan
	_phase_aura.hide()
	add_child(_phase_aura)

func reset_encounter() -> void:
	hp = max_hp
	phase = 1
	_clock = 0.0
	_volley_timer = 1.6
	_phase_telegraph_timer = 0.0
	stagger_timer = 0.0
	shield_dir_x = -1.0
	_cancel_windup()
	if _phase_aura != null:
		_phase_aura.hide()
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
	hp_changed.emit(hp, max_hp)

	if phase == 1 and hp > 0 and hp <= max_hp / 2:
		phase = 2
		_phase_telegraph_timer = 0.85
		_volley_timer = 0.95
		_cancel_windup()
		if _phase_aura != null:
			_phase_aura.scale = Vector3.ONE
			_phase_aura.show()
		shield_dir_x = 0.0
		if _shield_mesh != null:
			_shield_mesh.visible = false
		phase_changed.emit(2)
		_spawn_phase2_adds()

	if hp <= 0:
		var gs := game_state_override if game_state_override != null else (get_node_or_null("/root/GameState") if is_inside_tree() else null)
		var is_boss_rush := (gs != null and "run_mode" in gs and str(gs.run_mode) == "boss_rush")
		if award_ricochet and gs != null and not is_boss_rush:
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
		ch.position = get_parent().to_local(Vector3(home_pos.x + ox, 0.4, 0.0))
		get_parent().add_child(ch)
		_spawned_adds.append(ch)

func _cancel_windup() -> void:
	_aim_direction = Vector2.ZERO
	if _telegraph != null:
		_telegraph.hide()

func on_parried(player_pos: Vector3) -> void:
	super.on_parried(player_pos)
	_cancel_windup()
	_volley_timer = maxf(_volley_timer, VOLLEY_WINDUP + 0.15)

func _physics_process(delta: float) -> void:
	if stagger_timer > 0.0:
		stagger_timer = maxf(0.0, stagger_timer - delta)
		return
	if _phase_telegraph_timer > 0.0:
		_phase_telegraph_timer = maxf(0.0, _phase_telegraph_timer - delta)
		if _phase_aura != null:
			_phase_aura.scale = Vector3.ONE * lerpf(1.8, 1.0, _phase_telegraph_timer / 0.85)
			_phase_aura.visible = _phase_telegraph_timer > 0.0
		return

	if _aim_direction == Vector2.ZERO:
		_clock += delta
		var speed := 1.35 if phase == 2 else 0.75
		global_position = home_pos + Vector3(sin(_clock * speed) * 1.6, sin(_clock * 1.15) * 0.9, 0.0)

	var player := _find_player()
	if player == null:
		_cancel_windup()
		return
	var offset := player.global_position - global_position
	var toward_player := Vector2(offset.x, offset.y + 0.46)
	if _aim_direction == Vector2.ZERO and not is_zero_approx(toward_player.x):
		var facing := signf(toward_player.x)
		if phase == 1:
			shield_dir_x = facing
		if _visual_root != null:
			_visual_root.scale.x = -facing
	if toward_player.length() < hit_radius + 0.30:
		player.receive_hit("melee", contact_damage, self)

	_volley_timer -= delta
	if _volley_timer > VOLLEY_WINDUP:
		return
	if _aim_direction == Vector2.ZERO:
		_aim_direction = toward_player.normalized()
	if _volley_timer > 0.0:
		if _telegraph != null and _aim_direction != Vector2.ZERO:
			_telegraph.aim(_aim_direction, 1.0 - _volley_timer / VOLLEY_WINDUP)
		return

	var angles: Array[float] = []
	angles.assign([-0.4, -0.2, 0.0, 0.2, 0.4] if phase == 2 else [-0.24, 0.0, 0.24])
	var projectile_speed := 3.1 if phase == 2 else 2.5
	for angle in angles:
		_fire_projectile(_aim_direction.rotated(angle), projectile_speed, 14, Color(0.0, 0.68, 1.0))
	_cancel_windup()
	_volley_timer = 1.35 if phase == 2 else 2.10
