extends "res://scripts/enemies/EnemyBase.gd"

## Zippora — Speedster Sister (Amber Gold · Pendulum Works · Afterimage).
## Phase 1: High-speed horizontal dashes leaving delayed amber-gold afterimage shots.
## Phase 2 (<= 50% HP): Rapid twin-echo cross-dashes + rhythmic projectile chimes.

const ShotTelegraph := preload("res://scripts/visual/ShotTelegraph.gd")
const WINDUP_TIME := 0.36
const ECHO_COLOR := Color(1.0, 0.68, 0.16)

signal phase_changed(new_phase: int)
signal hp_changed(hp: int, max_hp: int)
signal boss_defeated

var award_afterimage := true
var phase: int = 1
var adaptation: String = "balanced"
var game_state_override: Node = null
var _clock: float = 0.0
var _attack_timer: float = 1.4
var _phase_telegraph_timer: float = 0.0
var _pending_echoes: Array[Dictionary] = []
var _shot_tell: Node3D
var _shot_direction := Vector2.ZERO

func _init() -> void:
	max_hp = 460
	hp = 460
	hit_radius = 0.48
	contact_damage = 14

func _build_mesh() -> void:
	_shot_tell = ShotTelegraph.new()
	add_child(_shot_tell)
	var pearl := Color("#f6f2ee")
	var gold := Color("#ff9e00")
	var suit := Color("#232638")
	var art = preload("res://scripts/visual/PendulumDeckArt.gd")
	var torso := CapsuleMesh.new()
	torso.radius = 0.20
	torso.height = 0.42
	art.part(self, torso, Vector3(0, 0, 0), suit)
	art.box(self, Vector3(0.42, 0.19, 0.29), Vector3(0, 0.13, 0), pearl)
	var head := SphereMesh.new()
	head.radius = 0.145
	head.height = 0.29
	art.part(self, head, Vector3(0, 0.34, 0), Color("#a56a43"))
	var visor := PrismMesh.new()
	visor.size = Vector3(0.35, 0.15, 0.18)
	art.part(self, visor, Vector3(0, 0.43, 0.11), gold).rotation_degrees.z = 180.0
	for side in [-1.0, 1.0]:
		art.box(self, Vector3(0.11, 0.28, 0.12), Vector3(side * 0.24, -0.01, 0), suit).rotation_degrees.z = side * 16.0
		art.box(self, Vector3(0.13, 0.29, 0.14), Vector3(side * 0.12, -0.25, 0), suit)
		art.box(self, Vector3(0.17, 0.15, 0.23), Vector3(side * 0.14, -0.42, 0), pearl)
		var turbine := TorusMesh.new()
		turbine.inner_radius = 0.06
		turbine.outer_radius = 0.087
		art.part(self, turbine, Vector3(side * 0.14, -0.40, 0.13), gold).rotation_degrees.x = 90.0

func reset_encounter() -> void:
	hp = max_hp
	phase = 1
	_clock = 0.0
	_attack_timer = 1.4
	_phase_telegraph_timer = 0.0
	_clear_attack_cues()
	if is_inside_tree():
		global_position = home_pos
	hp_changed.emit(hp, max_hp)

func take_hit(damage: int, impact_pos: Vector2, knockback: float = 0.0, is_radial: bool = false) -> bool:
	if hp <= 0:
		return false
	hp = maxi(0, hp - damage)
	hp_changed.emit(hp, max_hp)
	if phase == 1 and hp > 0 and hp <= max_hp / 2:
		phase = 2
		_phase_telegraph_timer = 0.85
		_clear_attack_cues()
		_attack_timer = get_adapted_interval()
		phase_changed.emit(2)
	if hp <= 0:
		var gs := game_state_override if game_state_override != null else (get_node_or_null("/root/GameState") if is_inside_tree() else null)
		var is_boss_rush := (gs != null and "run_mode" in gs and str(gs.run_mode) == "boss_rush")
		if award_afterimage and gs != null and not is_boss_rush:
			gs.afterimage_unlocked = true
			var sm := get_node_or_null("/root/SaveManager") if is_inside_tree() else null
			if sm != null:
				sm.save_state(gs)
		boss_defeated.emit()
		defeated.emit(self)
		if is_inside_tree():
			queue_free()
		return true
	return false

func get_adapted_interval() -> float:
	var base := 1.15 if phase == 2 else 1.85
	if phase == 2 and adaptation == "shorter_openings":
		return base * 0.78
	if phase == 2 and adaptation == "delayed_feint":
		return base * 1.15
	return base

func _clear_attack_cues() -> void:
	_shot_direction = Vector2.ZERO
	if _shot_tell != null:
		_shot_tell.hide()
	for echo in _pending_echoes:
		var tell: Node3D = echo["tell"]
		if is_instance_valid(tell):
			tell.queue_free()
	_pending_echoes.clear()

func _schedule_echo() -> void:
	var echo_delay := 1.15 if (phase == 2 and adaptation == "delayed_feint") else 0.75
	var tell := ShotTelegraph.new()
	add_child(tell)
	# Freeze the tell in world space as Zippora moves away.
	tell.top_level = true
	tell.global_position = global_position
	_pending_echoes.append({"remaining": echo_delay, "duration": echo_delay, "direction": _shot_direction, "tell": tell})

func _update_echoes(delta: float) -> void:
	for index in range(_pending_echoes.size() - 1, -1, -1):
		var echo := _pending_echoes[index]
		var tell: Node3D = echo["tell"]
		var direction: Vector2 = echo["direction"]
		echo["remaining"] = float(echo["remaining"]) - delta
		if echo["remaining"] <= 0.0:
			_fire_projectile(direction, 3.2, 12, ECHO_COLOR, tell.global_position)
			tell.queue_free()
			_pending_echoes.remove_at(index)
		else:
			tell.aim(direction, 1.0 - float(echo["remaining"]) / float(echo["duration"]))

func _physics_process(delta: float) -> void:
	if _phase_telegraph_timer > 0.0:
		_phase_telegraph_timer = maxf(0.0, _phase_telegraph_timer - delta)
		return
	_update_echoes(delta)
	if stagger_timer > 0.0:
		stagger_timer = maxf(0.0, stagger_timer - delta)
		_shot_direction = Vector2.ZERO
		_attack_timer = maxf(_attack_timer, WINDUP_TIME + 0.15)
		if _shot_tell != null:
			_shot_tell.hide()
		return

	if _shot_direction == Vector2.ZERO:
		_clock += delta
		var speed := 2.4 if phase == 2 else 1.5
		var height := 1.9 if (phase == 2 and adaptation == "aerial_sweep") else 1.1
		global_position = home_pos + Vector3(sin(_clock * speed) * 3.0,
			absf(sin(_clock * speed * 1.4)) * height, 0.0)

	var player := _find_player()
	if player == null:
		return
	var offset := player.global_position - global_position
	var toward_player := Vector2(offset.x, offset.y + 0.46)
	if toward_player.length() < hit_radius + 0.30:
		player.receive_hit("melee", contact_damage, self)
		if stagger_timer > 0.0:
			return

	_attack_timer -= delta
	if _attack_timer > WINDUP_TIME:
		return
	if _shot_direction == Vector2.ZERO:
		_shot_direction = toward_player.normalized()
	if _attack_timer > 0.0:
		if _shot_direction != Vector2.ZERO:
			_shot_tell.aim(_shot_direction, 1.0 - _attack_timer / WINDUP_TIME)
		return
	if _shot_direction != Vector2.ZERO:
		_fire_projectile(_shot_direction, 3.0, 12, ECHO_COLOR)
		_schedule_echo()
	_shot_direction = Vector2.ZERO
	_shot_tell.hide()
	_attack_timer = get_adapted_interval()
