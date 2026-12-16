extends "res://scripts/enemies/EnemyBase.gd"
const SiblingRigScript = preload("res://scripts/visual/SiblingRig.gd")

## Zippora — Speedster Sister (Amber Gold · Pendulum Works · Afterimage).
## Phase 1: High-speed horizontal dashes leaving delayed amber-gold afterimage shots.
## Phase 2 (<= 50% HP): Rapid twin-echo cross-dashes + rhythmic projectile chimes.

signal phase_changed(new_phase: int)
signal hp_changed(hp: int, max_hp: int)
signal boss_defeated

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
	var mat_gold := HeroRigScript.make_toon_mat(Color(1.0, 0.62, 0.0), Color(1.0, 0.68, 0.10), 1.4)
	var mat_white := HeroRigScript.make_toon_mat(Color(0.96, 0.95, 0.94))

	var body := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.24
	cm.height = 0.85
	body.mesh = cm
	body.material_override = mat_white
	add_child(body)

	var visor := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.45, 0.18, 0.28)
	visor.mesh = pm
	visor.position = Vector3(0, 0.36, 0)
	visor.material_override = mat_gold
	add_child(visor)
	SiblingRigScript.attach(self, "Zippora", Color(1.0, 0.8, 0.35), "Fighting_Idle", [body, visor], 1.15,
		{"attack": ["Knife_Throw", "Kick_Spin", "OverhandThrow"], "hit": "Hit_Head", "phase": "Power_Burst", "move": "Run_Anime", "move_speed": 3.0})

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
	_hit_react(impact_pos, damage)
	hp_changed.emit(hp, max_hp)
	if phase == 1 and hp > 0 and hp <= max_hp / 2:
		phase = 2
		_phase_telegraph_timer = 0.85
		phase_changed.emit(2)
	if hp <= 0:
		var gs := game_state_override if game_state_override != null else (get_node_or_null("/root/GameState") if is_inside_tree() else null)
		var is_boss_rush := (gs != null and "run_mode" in gs and str(gs.run_mode) == "boss_rush")
		if gs != null and not is_boss_rush:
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
