extends CharacterBody3D

## Planar Z=0 Kinetic Controller for Crescent (v0.5+ feel + Fresh Ink + Parry + Mixamo hooks).

const GestureClassifierScript = preload("res://scripts/combat/GestureClassifier.gd")
const CombatResolverScript = preload("res://scripts/combat/CombatResolver.gd")
const EnergyConstructScript = preload("res://scripts/combat/EnergyConstruct.gd")
const ArcBridgeScript = preload("res://scripts/combat/ArcBridge.gd")

signal cast_executed(shape_data: Dictionary, is_fresh: bool)
signal parry_landed(pos: Vector3)
signal boost_started(dir: Vector2)
signal integrity_changed(hp: int)
signal energy_changed(en: float)
signal air_boosts_changed(count: int)
signal player_defeated
signal animation_state_changed(anim_name: String)

@export var cfg: Resource = preload("res://data/TuningConfig.tres")

var integrity: int = 100
var energy: float = 100.0
var facing: float = 1.0
var air_boosts: int = 2
var dash_timer: float = 0.0
var boost_cooldown: float = 0.0
var carry_timer: float = 0.0
var carry_vx: float = 0.0
var boost_dir: Vector2 = Vector2.RIGHT
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var drop_timer: float = 0.0
var guard_held: bool = false
var guard_elapsed: float = 9.0
var ring_shield_timer: float = 0.0
var regen_lock_timer: float = 0.0
var hurt_timer: float = 0.0

var is_drawing: bool = false
var stroke_points: PackedVector2Array = PackedVector2Array()
var last_cast_shape: Dictionary = {}
var last_cast_facing: float = 1.0
var safe_ledge_pos: Vector3 = Vector3.ZERO
var _rt_held_time: float = 0.0
var _draw_canceled: bool = false
var _smoothed_stick: Vector2 = Vector2.ZERO
var _stick_active: bool = false
var _current_anim: String = ""

func _ready() -> void:
	add_to_group("player")
	safe_ledge_pos = global_position
	integrity_changed.emit(integrity)
	energy_changed.emit(energy)
	air_boosts_changed.emit(air_boosts)

func has_boost_iframes() -> bool:
	if cfg == null:
		return false
	return dash_timer > (cfg.boost_time - cfg.boost_iframes)

func start_boost(input_dir: Vector2, on_ground: bool) -> bool:
	if boost_cooldown > 0.0 or dash_timer > 0.0:
		return false
	var d := input_dir
	if d.length() < 0.28:
		d = Vector2(facing, 0.0)
	var snapped_angle: float = round(atan2(d.y, d.x) / (PI / 4.0)) * (PI / 4.0)
	var bx := cos(snapped_angle)
	var by := sin(snapped_angle)
	if absf(bx) < 1e-6:
		bx = 0.0
	if absf(by) < 1e-6:
		by = 0.0
	var airborne := (not on_ground) or by > 0.0
	if airborne and air_boosts <= 0:
		return false
	if airborne:
		air_boosts -= 1
		air_boosts_changed.emit(air_boosts)
	boost_dir = Vector2(bx, by).normalized()
	if bx != 0.0:
		facing = signf(bx)
	dash_timer = cfg.boost_time
	boost_cooldown = cfg.boost_cooldown
	carry_timer = 0.0
	velocity = Vector3(boost_dir.x * cfg.boost_speed, boost_dir.y * cfg.boost_speed, 0.0)
	boost_started.emit(boost_dir)
	_set_anim("Shield_Dash_RM" if ring_shield_timer > 0.0 else "Flying_Forward_Super")
	return true

func on_aerial_boost_refresh() -> void:
	air_boosts = CombatResolverScript.apply_air_boost_refresh(air_boosts, cfg.air_boost_max)
	air_boosts_changed.emit(air_boosts)

func _get_gs() -> Node:
	return get_node_or_null("/root/GameState") if is_inside_tree() else null

func try_cast_stroke(points: PackedVector2Array, mode: String, is_fresh: bool, is_stick: bool = true) -> Dictionary:
	var gs := _get_gs()
	var assist_lvl: String = gs.assist if gs else "high"
	var shape: Dictionary = GestureClassifierScript.classify(points, mode, assist_lvl, is_stick, cfg)
	is_drawing = false
	stroke_points.clear()
	if shape.get("type", "none") == "none":
		return {"cast": false, "reason": "short_stroke"}
	var cost: int = int(shape.get("cost", 0))
	var inf_en: bool = gs.infinite_energy if gs else false
	if not inf_en and energy < float(cost):
		return {"cast": false, "reason": "insufficient_energy"}
	if not inf_en:
		energy = maxf(0.0, energy - float(cost))
		energy_changed.emit(energy)
	last_cast_shape = shape.duplicate(true)
	last_cast_facing = facing
	if gs:
		gs.record_cast(str(shape.get("type")), is_fresh)
	_spawn_construct(shape, is_fresh)
	cast_executed.emit(shape, is_fresh)
	return {"cast": true, "shape": shape, "is_fresh": is_fresh}

func quick_cast() -> Dictionary:
	if last_cast_shape.is_empty():
		var fallback := PackedVector2Array([Vector2(0.0, 0.0), Vector2(facing * 0.85, 0.0)])
		return try_cast_stroke(fallback, "hybrid", false, true)
	var shape := last_cast_shape.duplicate(true)
	if shape.get("type") == "line" and last_cast_facing != facing:
		var d: Vector2 = shape.get("dir", Vector2.RIGHT)
		shape["dir"] = Vector2(-d.x, d.y)
		var flipped := PackedVector2Array()
		for q in shape.get("pts", PackedVector2Array()):
			flipped.append(Vector2(-q.x, q.y))
		shape["pts"] = flipped
	var gs = get_node_or_null("/root/GameState")
	var cost: int = int(shape.get("cost", 12))
	var inf_en: bool = gs.infinite_energy if gs else false
	if not inf_en and energy < float(cost):
		return {"cast": false, "reason": "insufficient_energy"}
	if not inf_en:
		energy = maxf(0.0, energy - float(cost))
		energy_changed.emit(energy)
	if gs:
		gs.record_cast(str(shape.get("type")), false)
	_spawn_construct(shape, false)
	cast_executed.emit(shape, false)
	return {"cast": true, "shape": shape, "is_fresh": false}

func receive_hit(hit_kind: String, damage: int, attacker: Node = null) -> Dictionary:
	if hurt_timer > 0.0 and not (guard_held and guard_elapsed < cfg.parry_window):
		return {"outcome": "invuln", "energy_delta": 0.0, "reflect": false, "stagger_attacker": false}
	var res: Dictionary = CombatResolverScript.resolve_incoming_hit(
		hit_kind,
		ring_shield_timer > 0.0,
		guard_held,
		guard_elapsed,
		has_boost_iframes(),
		energy,
		cfg
	)
	var delta_e: float = float(res.get("energy_delta", 0.0))
	if delta_e != 0.0:
		energy = clampf(energy + delta_e, 0.0, cfg.max_energy)
		energy_changed.emit(energy)
	var outcome: String = str(res.get("outcome", "damage"))
	if outcome == "parry":
		var gs = get_node_or_null("/root/GameState")
		if gs:
			gs.parries_landed += 1
		parry_landed.emit(global_position)
		_set_anim("Defend")
		if res.get("stagger_attacker", false) and attacker != null and attacker.has_method("on_parried"):
			attacker.on_parried(global_position)
	elif outcome == "guard_block":
		regen_lock_timer = cfg.guard_regen_lock
	elif outcome == "guard_break" or outcome == "damage":
		if outcome == "guard_break":
			regen_lock_timer = 1.0
		apply_damage(damage)
	return res

func apply_damage(amount: int) -> void:
	if hurt_timer > 0.0:
		return
	hurt_timer = cfg.hurt_invuln
	integrity = clampi(integrity - amount, 0, 100)
	integrity_changed.emit(integrity)
	_set_anim("Hit_Knockback")
	if integrity <= 0:
		_set_anim("Death_A")
		player_defeated.emit()

func apply_pit_fall() -> void:
	hurt_timer = 0.0
	integrity = clampi(integrity - cfg.pit_damage, 0, 100)
	integrity_changed.emit(integrity)
	velocity = Vector3.ZERO
	dash_timer = 0.0
	var target := safe_ledge_pos + Vector3(0.0, 0.25, 0.0)
	if is_inside_tree():
		global_position = target
	else:
		position = target
	if integrity <= 0:
		player_defeated.emit()

func reset_for_sector(spawn_pos: Vector3) -> void:
	var target := Vector3(spawn_pos.x, spawn_pos.y, 0.0)
	if is_inside_tree():
		global_position = target
	else:
		position = target
	safe_ledge_pos = target
	velocity = Vector3.ZERO
	integrity = 100
	energy = cfg.max_energy
	air_boosts = cfg.air_boost_max
	dash_timer = 0.0
	boost_cooldown = 0.0
	carry_timer = 0.0
	ring_shield_timer = 0.0
	hurt_timer = 0.0
	is_drawing = false
	stroke_points.clear()
	integrity_changed.emit(integrity)
	energy_changed.emit(energy)
	air_boosts_changed.emit(air_boosts)

func _physics_process(delta: float) -> void:
	boost_cooldown = maxf(0.0, boost_cooldown - delta)
	ring_shield_timer = maxf(0.0, ring_shield_timer - delta)
	regen_lock_timer = maxf(0.0, regen_lock_timer - delta)
	hurt_timer = maxf(0.0, hurt_timer - delta)
	drop_timer = maxf(0.0, drop_timer - delta)
	collision_mask = 1 if drop_timer > 0.0 else 3

	var was_guard := guard_held
	guard_held = Input.is_action_pressed("guard")
	if guard_held and not was_guard:
		guard_elapsed = 0.0
	elif guard_held:
		guard_elapsed += delta
	else:
		guard_elapsed = 9.0

	if regen_lock_timer <= 0.0:
		var rate: float = cfg.guard_regen_rate if guard_held else cfg.regen_rate
		var prev_e := energy
		energy = minf(cfg.max_energy, energy + rate * delta)
		if absf(energy - prev_e) > 0.01:
			energy_changed.emit(energy)

	if Input.is_action_just_pressed("toggle_mode"):
		var gs = get_node_or_null("/root/GameState")
		if gs:
			gs.toggle_mode()

	_handle_draw_input(delta)

	var move_x := Input.get_axis("move_left", "move_right")
	var move_y := Input.get_axis("move_down", "move_up") # +Y is up in Godot 3D

	if Input.is_action_just_pressed("boost"):
		start_boost(Vector2(move_x, move_y), is_on_floor())

	if Input.is_action_just_pressed("jump"):
		if is_on_floor() and move_y < -0.55:
			drop_timer = cfg.drop_through_time
			velocity.y = -1.1
		else:
			jump_buffer_timer = cfg.jump_buffer
	else:
		jump_buffer_timer = maxf(0.0, jump_buffer_timer - delta)

	if is_on_floor():
		coyote_timer = cfg.coyote_time
		if dash_timer <= 0.0 and air_boosts != cfg.air_boost_max:
			air_boosts = cfg.air_boost_max
			air_boosts_changed.emit(air_boosts)
		safe_ledge_pos = global_position
	else:
		coyote_timer = maxf(0.0, coyote_timer - delta)

	if dash_timer > 0.0:
		dash_timer = maxf(0.0, dash_timer - delta)
		velocity = Vector3(boost_dir.x * cfg.boost_speed, boost_dir.y * cfg.boost_speed, 0.0)
		if dash_timer <= 0.0:
			velocity.y = 0.0
			carry_vx = boost_dir.x * cfg.boost_speed
			carry_timer = cfg.carry_time
	else:
		if absf(move_x) > 0.1:
			facing = signf(move_x)
		var target_vx: float = move_x * float(cfg.guard_walk_speed if guard_held else cfg.run_speed)
		if carry_timer > 0.0:
			var k: float = carry_timer / float(cfg.carry_time)
			velocity.x = carry_vx * k + (move_x * cfg.run_speed) * (1.0 - k)
			carry_timer = maxf(0.0, carry_timer - delta)
		else:
			velocity.x = target_vx

		if jump_buffer_timer > 0.0 and coyote_timer > 0.0:
			velocity.y = cfg.jump_velocity
			jump_buffer_timer = 0.0
			coyote_timer = 0.0
			_set_anim("Jump_Start")
		elif Input.is_action_just_released("jump") and velocity.y > 0.0:
			velocity.y *= cfg.jump_cut_mult

		velocity.y = maxf(-cfg.max_fall_speed, velocity.y - cfg.gravity * delta)

	velocity.z = 0.0
	move_and_slide()
	global_position.z = 0.0
	_update_locomotion_anim(move_x)

func _handle_draw_input(delta: float) -> void:
	var gs = get_node_or_null("/root/GameState")
	var dz: float = gs.deadzone if gs else 0.30
	var mode: String = gs.mode if gs else "hybrid"
	var rt_down := Input.is_action_pressed("draw_trigger")
	if rt_down and not is_drawing and not _draw_canceled:
		is_drawing = true
		stroke_points.clear()
		_rt_held_time = 0.0
		_smoothed_stick = Vector2.ZERO
		_stick_active = false
		_set_anim("Spell_Simple_Enter")
	if is_drawing:
		_rt_held_time += delta
		if Input.is_action_just_pressed("cancel_draw"):
			is_drawing = false
			_draw_canceled = true
			stroke_points.clear()
			return
		var rx := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
		var ry := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
		var mag := Vector2(rx, ry).length()
		_stick_active = (mag > dz * 0.75) if _stick_active else (mag > dz)
		if _stick_active:
			var r := clampf((mag - dz) / maxf(0.05, 1.0 - dz), 0.0, 1.0)
			var q := Vector2(rx, ry).normalized() * r
			if r > 0.09:
				_smoothed_stick = q if _smoothed_stick.length() < 0.01 else _smoothed_stick.lerp(q, 0.65)
				if stroke_points.is_empty() or _smoothed_stick.distance_to(stroke_points[stroke_points.size() - 1]) > 0.045:
					if stroke_points.size() < 200:
						stroke_points.append(_smoothed_stick)
	if not rt_down:
		if is_drawing:
			if stroke_points.size() >= 2:
				try_cast_stroke(stroke_points, mode, true, true)
			elif _rt_held_time < 0.32:
				is_drawing = false
				quick_cast()
			else:
				is_drawing = false
			stroke_points.clear()
		_draw_canceled = false

func _spawn_construct(shape: Dictionary, is_fresh: bool) -> void:
	if not is_inside_tree() or get_parent() == null:
		return
	var stype: String = str(shape.get("type", "line"))
	var gs = get_node_or_null("/root/GameState")
	var ricochet := 1 if (gs and gs.ricochet_unlocked and stype in ["line", "crescent"]) else 0

	if stype == "arch":
		var bridge := ArcBridgeScript.new()
		bridge.setup(1.6, cfg.bridge_duration)
		get_parent().add_child(bridge)
		bridge.global_position = Vector3(global_position.x + facing * 1.0, global_position.y + 0.54, 0.0)
		_set_anim("Spell_Simple_Shoot")
		return

	var c := EnergyConstructScript.new()
	var base_dmg := float(cfg.line_damage if stype == "line" else (cfg.ring_damage if stype == "circle" else cfg.crescent_damage))
	if stype == "raw":
		base_dmg = 18.0 + float(shape.get("cost", 15)) * 1.25
	var final_dmg: int = CombatResolverScript.calc_attack_damage(base_dmg, is_fresh, cfg)

	if stype == "circle":
		ring_shield_timer = cfg.ring_shield_duration
		c.setup({
			"type": "circle",
			"pts": shape.get("pts", PackedVector2Array()),
			"damage": final_dmg,
			"reach": clampf(1.25 + float(shape.get("cost", 25)) * 0.03, 1.70, 2.90) if shape.get("is_raw", false) else 2.20,
			"is_fresh": is_fresh,
			"owner_player": self,
		})
		get_parent().add_child(c)
		c.global_position = global_position
		c.hit_enemy.connect(_on_construct_hit_enemy)
		_set_anim("Power_Burst")
		return

	var d: Vector2 = shape.get("dir", Vector2(facing, 0.0)) if stype == "line" else Vector2(facing, 0.0)
	c.setup({
		"type": stype,
		"pts": shape.get("pts", PackedVector2Array()),
		"dir": d,
		"speed": cfg.line_speed if stype == "line" else cfg.crescent_speed,
		"damage": final_dmg,
		"is_fresh": is_fresh,
		"returning": stype == "crescent" and float(shape.get("turn", 0.0)) < 0.0,
		"ricochet_bounces": ricochet,
		"owner_player": self,
	})
	get_parent().add_child(c)
	c.global_position = global_position + Vector3(d.x * 0.55, -d.y * 0.55, 0.0)
	c.hit_enemy.connect(_on_construct_hit_enemy)
	_set_anim("Spell_Simple_Shoot")

func _on_construct_hit_enemy(_enemy: Node, is_radial: bool, killed: bool) -> void:
	if not is_on_floor() and (is_radial or killed):
		on_aerial_boost_refresh()

func _update_locomotion_anim(move_x: float) -> void:
	var vr := get_node_or_null("VisualRoot")
	if vr != null:
		vr.rotation.y = 0.0 if facing >= 0.0 else PI
	if dash_timer > 0.0:
		return
	if is_drawing:
		_set_anim("Spell_Simple_Idle")
	elif guard_held:
		_set_anim("Defend")
	elif not is_on_floor():
		_set_anim("Jump_air")
	elif absf(move_x) > 0.15:
		_set_anim("Run_Anime")
	else:
		_set_anim("Idle_A")

func _set_anim(anim_name: String) -> void:
	if _current_anim == anim_name:
		return
	_current_anim = anim_name
	animation_state_changed.emit(anim_name)
