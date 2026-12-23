extends "res://scripts/enemies/EnemyBase.gd"
const Art = preload("res://scripts/enemies/EnemyArt.gd")
const SiblingRigScript = preload("res://scripts/visual/SiblingRig.gd")

## Hector — Strategist Brother (Vivid Emerald · Canopy Terraces · Split).
## Phase 1: Floating split-prisms firing dividing emerald beams.
## Phase 2 (<= 50% HP): Wide 5-way prism fan + Tether buoy hazards.

const TetherScript = preload("res://scripts/enemies/EnemyTether.gd")

signal phase_changed(new_phase: int)
signal hp_changed(hp: int, max_hp: int)
signal boss_defeated

var phase: int = 1
var adaptation: String = "balanced"
var game_state_override: Node = null
var _clock: float = 0.0
var _attack_timer: float = 1.7
var _phase_telegraph_timer: float = 0.0
var _prisms: Array[Node3D] = []

func _init() -> void:
	max_hp = 500
	hp = 500
	hit_radius = 0.52
	contact_damage = 10

func _build_mesh() -> void:
	var mat_em := HeroRigScript.make_toon_mat(Color(0.0, 0.78, 0.46), Color(0.0, 0.90, 0.55), 1.6)
	var mat_white := HeroRigScript.make_toon_mat(Color(0.94, 0.96, 0.95))

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.50, 0.95, 0.42)
	body.mesh = bm
	body.material_override = mat_white
	add_child(body)

	# Floating split-prisms: faceted emerald crystals in pearl frame rings, slowly turning.
	for ox in [-0.7, 0.7]:
		var prism := Node3D.new()
		prism.name = "Prism"
		prism.position = Vector3(ox, 0.3, 0.0)
		add_child(prism)
		Art.part(prism, Art.crystal(0.16, 0.5), mat_em)
		Art.part(prism, Art.crystal(0.07, 0.22), Art.mat(Color(0.75, 1.0, 0.88), 2.2), Vector3(0, 0, 0.06))
		Art.part(prism, Art.torus(0.2, 0.24), Art.mat(Art.PEARL), Vector3.ZERO, Vector3(90, 0, 0))
		_prisms.append(prism)
	SiblingRigScript.attach(self, "Hector", Color(0.4, 1.0, 0.7), "Idle_FoldArms", [body], 1.15,
		{"attack": ["Two-hand_Blast", "Spell_Simple_Shoot"], "hit": "Hit_Chest", "phase": "Angry"})

func reset_encounter() -> void:
	hp = max_hp
	phase = 1
	_clock = 0.0
	_attack_timer = 1.7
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
		spawn_phase2_tethers()
	if hp <= 0:
		var gs := game_state_override if game_state_override != null else (get_node_or_null("/root/GameState") if is_inside_tree() else null)
		var is_boss_rush := (gs != null and "run_mode" in gs and str(gs.run_mode) == "boss_rush")
		if gs != null and not is_boss_rush:
			gs.split_unlocked = true
			var sm := get_node_or_null("/root/SaveManager") if is_inside_tree() else null
			if sm != null:
				sm.save_state(gs)
		boss_defeated.emit()
		defeated.emit(self)
		if is_inside_tree():
			queue_free()
		return true
	return false

func spawn_phase2_tethers() -> void:
	if not is_inside_tree() or get_parent() == null:
		return
	for ox in [-2.6, 2.6]:
		var te := TetherScript.new()
		te.add_to_group("transient_entities")
		get_parent().add_child(te)
		te.global_position = Vector3(home_pos.x + ox, 1.5, 0.0)
		te.home_pos = te.global_position
		te.arrive()

func _physics_process(delta: float) -> void:
	for i in _prisms.size():
		var pr: Node3D = _prisms[i]
		pr.rotation.y += delta * (1.4 if i == 0 else -1.4)
		pr.position.y = 0.3 + sin(_clock * 2.0 + i * 1.6) * 0.06
	if stagger_timer > 0.0:
		stagger_timer = maxf(0.0, stagger_timer - delta)
		return
	_clock += delta
	if _phase_telegraph_timer > 0.0:
		_phase_telegraph_timer = maxf(0.0, _phase_telegraph_timer - delta)
		return

	var y_amp := 1.45 if (phase == 2 and adaptation == "aerial_sweep") else 0.8
	global_position.x = home_pos.x + sin(_clock * 0.9) * 2.0
	global_position.y = home_pos.y + cos(_clock * 1.1) * y_amp
	global_position.z = 0.0

	var p := _find_player()
	if p != null:
		var dist := Vector2(global_position.x - p.global_position.x, global_position.y - (p.global_position.y + 0.46)).length()
		if dist < hit_radius + 0.30:
			p.receive_hit("melee", contact_damage, self)
		_attack_timer -= delta
		if _attack_timer <= 0.0:
			var base := Vector2(p.global_position.x - global_position.x, (p.global_position.y + 0.46) - global_position.y).normalized()
			var base_ang := atan2(base.y, base.x)
			# Typed arrays can't take a ternary of untyped literals (the volley crashed every shot).
			var spread: Array[float] = [-0.30, 0.0, 0.30]
			if phase == 2:
				spread = [-0.48, -0.24, 0.0, 0.24, 0.48]
			for off in spread:
				var a := base_ang + off
				_fire_projectile(Vector2(cos(a), sin(a)), 2.8, 10, Color(0.0, 0.88, 0.52))
			var base_int := 1.45 if phase == 2 else 2.0
			_attack_timer = base_int * 0.8 if (phase == 2 and adaptation == "shorter_openings") else base_int
