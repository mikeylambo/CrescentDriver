extends "res://scripts/enemies/EnemyBase.gd"

## Zippora — Speedster Sister (Amber Gold · Pendulum Works · Afterimage).
## Phase 1: High-speed horizontal dashes leaving delayed amber-gold afterimage shots.
## Phase 2 (<= 50% HP): Rapid twin-echo cross-dashes + rhythmic projectile chimes.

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

func _init() -> void:
	max_hp = 460
	hp = 460
	hit_radius = 0.48
	contact_damage = 14

func _build_mesh() -> void:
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
	_pending_echoes.clear()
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

func _physics_process(delta: float) -> void:
	if stagger_timer > 0.0:
		stagger_timer = maxf(0.0, stagger_timer - delta)
		return
	_clock += delta
	if _phase_telegraph_timer > 0.0:
		_phase_telegraph_timer = maxf(0.0, _phase_telegraph_timer - delta)
		return

	# Process Zippora's delayed afterimage shots
	var keep: Array[Dictionary] = []
	for e in _pending_echoes:
		e["t"] = float(e["t"]) - delta
		if float(e["t"]) <= 0.0:
			_fire_projectile(e["dir"], 3.2, 12, Color(1.0, 0.72, 0.15))
		else:
			keep.append(e)
	_pending_echoes = keep

	var spd := 2.4 if phase == 2 else 1.5
	var y_amp := 1.9 if (phase == 2 and adaptation == "aerial_sweep") else 1.1
	global_position.x = home_pos.x + sin(_clock * spd) * 3.0
	global_position.y = home_pos.y + absf(sin(_clock * (spd * 1.4))) * y_amp
	global_position.z = 0.0

	var p := _find_player()
	if p != null:
		var dist := Vector2(global_position.x - p.global_position.x, global_position.y - (p.global_position.y + 0.46)).length()
		if dist < hit_radius + 0.30:
			p.receive_hit("melee", contact_damage, self)
		_attack_timer -= delta
		if _attack_timer <= 0.0:
			var d := Vector2(p.global_position.x - global_position.x, (p.global_position.y + 0.46) - global_position.y).normalized()
			_fire_projectile(d, 3.0, 12, Color(1.0, 0.62, 0.0))
			var echo_delay := 1.15 if (phase == 2 and adaptation == "delayed_feint") else 0.75
			_pending_echoes.append({"t": echo_delay, "dir": d})
			_attack_timer = get_adapted_interval()
