extends "res://scripts/enemies/EnemyBase.gd"
const SiblingRigScript = preload("res://scripts/visual/SiblingRig.gd")

## Tyra — Visionary Sister (Royal Violet · Keystone Heights · Construct Overdrive).
## Phase 1: Drafting-ring halo projects hardlight barriers & elevated violet volleys.
## Phase 2 (<= 50% HP): Sculpted barrier maze + faster multi-elevation volleys.

const DrafterScript = preload("res://scripts/enemies/EnemyDrafter.gd")

signal phase_changed(new_phase: int)
signal hp_changed(hp: int, max_hp: int)
signal boss_defeated

var phase: int = 1
var adaptation: String = "balanced"
var game_state_override: Node = null
var _clock: float = 0.0
var _attack_timer: float = 1.8
var _wall_timer: float = 3.2
var _phase_telegraph_timer: float = 0.0

func _init() -> void:
	max_hp = 540
	hp = 540
	hit_radius = 0.55
	contact_damage = 16

func _build_mesh() -> void:
	var mat_violet := HeroRigScript.make_toon_mat(Color(0.48, 0.23, 1.0), Color(0.58, 0.30, 1.0), 1.6)
	var mat_gold := HeroRigScript.make_toon_mat(Color(1.0, 0.80, 0.28))
	var mat_white := HeroRigScript.make_toon_mat(Color(0.96, 0.94, 0.99))

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.54, 1.02, 0.44)
	body.mesh = bm
	body.material_override = mat_white
	add_child(body)

	var halo := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.55
	tm.outer_radius = 0.66
	halo.mesh = tm
	halo.position = Vector3(0, 0.25, -0.15)
	halo.rotation_degrees = Vector3(70, 0, 0)
	halo.material_override = mat_gold
	add_child(halo)

	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	core.mesh = sm
	core.position = Vector3(0, 0.25, 0.22)
	core.material_override = mat_violet
	add_child(core)
	SiblingRigScript.attach(self, "Tyra", Color(0.75, 0.55, 1.0), "Levitate_Idle", [body, core], 1.15,
		{"attack": ["Spell_Simple_Shoot", "Two_Handed_Overhead_Slam"], "hit": "Hit_Chest", "phase": "Power_Up"})

func reset_encounter() -> void:
	hp = max_hp
	phase = 1
	_clock = 0.0
	_attack_timer = 1.8
	_wall_timer = 3.2
	_phase_telegraph_timer = 0.0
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
			gs.construct_overdrive_unlocked = true
			var sm := get_node_or_null("/root/SaveManager") if is_inside_tree() else null
			if sm != null:
				sm.save_state(gs)
		boss_defeated.emit()
		defeated.emit(self)
		if is_inside_tree():
			queue_free()
		return true
	return false

func check_melee_contact(p: Node3D) -> void:
	if p == null:
		return
	var dist := Vector2(global_position.x - p.global_position.x, global_position.y - (p.global_position.y + 0.46)).length()
	if dist < hit_radius + 0.30:
		p.receive_hit("melee", contact_damage, self)

func _physics_process(delta: float) -> void:
	if stagger_timer > 0.0:
		stagger_timer = maxf(0.0, stagger_timer - delta)
		return
	_clock += delta
	if _phase_telegraph_timer > 0.0:
		_phase_telegraph_timer = maxf(0.0, _phase_telegraph_timer - delta)
		return

	var y_amp := 1.6 if (phase == 2 and adaptation == "aerial_sweep") else 1.0
	global_position.x = home_pos.x + sin(_clock * 0.8) * 1.8
	global_position.y = home_pos.y + sin(_clock * 1.0) * y_amp
	global_position.z = 0.0

	var p := _find_player()
	if p != null:
		check_melee_contact(p)
		_attack_timer -= delta
		if _attack_timer <= 0.0:
			var base := Vector2(p.global_position.x - global_position.x, (p.global_position.y + 0.46) - global_position.y).normalized()
			var base_ang := atan2(base.y, base.x)
			var spread: Array[float] = [-0.18, 0.18]
			if phase == 2:
				spread = [-0.35, 0.0, 0.35]
			for off in spread:
				var a: float = base_ang + off
				_fire_projectile(Vector2(cos(a), sin(a)), 2.9, 14, Color(0.62, 0.32, 1.0))
			var base_int := 1.45 if phase == 2 else 2.0
			_attack_timer = base_int * 0.8 if (phase == 2 and adaptation == "shorter_openings") else base_int

		_wall_timer -= delta
		if _wall_timer <= 0.0 and is_inside_tree() and get_parent() != null:
			_wall_timer = 2.2 if (phase == 2 and adaptation == "deploy_barriers") else (3.2 if phase == 2 else 4.5)
			var helper := DrafterScript.new()
			var wall := helper.create_barrier_node()
			helper.free()
			get_parent().add_child(wall)
			var mid_x := lerpf(p.global_position.x, global_position.x, 0.5)
			if absf(mid_x - p.global_position.x) < 0.85:
				mid_x = global_position.x - signf(global_position.x - p.global_position.x) * 1.1
			wall.global_position = Vector3(mid_x, 0.9, 0.0)
			get_tree().create_timer(3.5).timeout.connect(func():
				if is_instance_valid(wall):
					wall.queue_free()
			)
