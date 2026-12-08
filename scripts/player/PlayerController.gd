extends CharacterBody3D

## Planar Z=0 Kinetic Controller for Crescent (v0.5+ feel + Fresh Ink + Parry + Mouse/DS4 Drawing).

const GestureClassifierScript = preload("res://scripts/combat/GestureClassifier.gd")
const CombatResolverScript = preload("res://scripts/combat/CombatResolver.gd")
const EnergyConstructScript = preload("res://scripts/combat/EnergyConstruct.gd")
const ArcBridgeScript = preload("res://scripts/combat/ArcBridge.gd")
const KineticConstructScript = preload("res://scripts/combat/KineticConstruct.gd")

signal cast_executed(shape_data: Dictionary, is_fresh: bool)
signal cast_rejected(reason: String)
signal guard_blocked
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
var melee_contact_cooldown: float = 0.0

var is_drawing: bool = false
var is_mouse_drawing: bool = false
var stroke_points: PackedVector2Array = PackedVector2Array()
var last_cast_shape: Dictionary = {}
var last_cast_facing: float = 1.0
var safe_ledge_pos: Vector3 = Vector3.ZERO
var pending_echoes: Array[Dictionary] = []
var _rt_held_time: float = 0.0
var _draw_canceled: bool = false
var _smoothed_stick: Vector2 = Vector2.ZERO
var _stick_active: bool = false
var _draw_trigger_held := false
var _mouse_anchor: Vector2 = Vector2.ZERO
var _current_anim: String = ""

func _ready() -> void:
	add_to_group("player")
	safe_ledge_pos = global_position
	integrity_changed.emit(integrity)
	energy_changed.emit(energy)
	air_boosts_changed.emit(air_boosts)
	var rig := get_node_or_null("VisualRoot/HeroRig")
	if rig != null and rig.has_method("play_anim"):
		animation_state_changed.connect(rig.play_anim)

func _get_audio() -> Node:
	return get_node_or_null("/root/AudioManager") if is_inside_tree() else null

func _get_juice() -> Node:
	return get_node_or_null("/root/JuiceManager") if is_inside_tree() else null

func _get_gs() -> Node:
	return get_node_or_null("/root/GameState") if is_inside_tree() else null

func has_boost_iframes() -> bool:
	if cfg == null:
		return false
	return dash_timer > (cfg.boost_time - cfg.boost_iframes)

func compute_collision_mask(vy: float, drop_t: float) -> int:
	if drop_t > 0.0 or vy > 0.05:
		return 1 # Pass upward / drop through Layer-2 one-way platforms
	return 3

func update_safe_ledge(floor_collider: Object) -> void:
	if floor_collider != null and floor_collider is Node and floor_collider.is_in_group("temporary_platforms"):
		return
	safe_ledge_pos = global_position if is_inside_tree() else position

func get_construct_spawn_origin(dir: Vector2) -> Vector3:
	var base_pos := global_position if is_inside_tree() else position
	var torso := base_pos + Vector3(0.0, 0.46, 0.0)
	var offset := Vector3(dir.x * 0.55, -dir.y * 0.40, 0.0)
	var out := torso + offset
	out.y = maxf(base_pos.y + 0.18, out.y)
	out.z = 0.0
	return out

func begin_mouse_draw(norm_pt: Vector2) -> void:
	is_drawing = true
	is_mouse_drawing = true
	stroke_points.clear()
	stroke_points.append(Vector2(clampf(norm_pt.x, -1.0, 1.0), clampf(norm_pt.y, -1.0, 1.0)))
	_set_anim("Spell_Simple_Enter")
	_update_draw_preview()

func update_mouse_draw(norm_pt: Vector2) -> void:
	if not is_mouse_drawing:
		return
	var q := Vector2(clampf(norm_pt.x, -1.0, 1.0), clampf(norm_pt.y, -1.0, 1.0))
	if stroke_points.is_empty() or q.distance_to(stroke_points[stroke_points.size() - 1]) > 0.035:
		if stroke_points.size() < 200:
			stroke_points.append(q)
	_update_draw_preview()

func end_mouse_draw(mode_override: String = "") -> Dictionary:
	is_mouse_drawing = false
	var gs := _get_gs()
	var mode: String = mode_override if mode_override != "" else (gs.mode if gs else "hybrid")
	var res: Dictionary
	if stroke_points.size() >= 2:
		res = try_cast_stroke(stroke_points, mode, true, false)
	else:
		is_drawing = false
		stroke_points.clear()
		res = quick_cast()
	_update_draw_preview()
	return res

func cancel_active_draw() -> void:
	is_drawing = false
	is_mouse_drawing = false
	_draw_canceled = true
	stroke_points.clear()
	_update_draw_preview()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cancel_draw") and is_drawing:
		cancel_active_draw()
		if is_inside_tree() and get_viewport() != null:
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_mouse_anchor = event.position
				begin_mouse_draw(Vector2.ZERO)
			elif is_mouse_drawing:
				end_mouse_draw()
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and is_drawing:
			cancel_active_draw()
	elif event is InputEventMouseMotion and is_mouse_drawing:
		var rel: Vector2 = (event.position - _mouse_anchor) / 110.0
		update_mouse_draw(rel)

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
	var am := _get_audio()
	if am != null and am.has_method("play_boost"):
		am.play_boost()
	var jm := _get_juice()
	if jm != null and jm.has_method("on_boost"):
		jm.on_boost(global_position if is_inside_tree() else position)
	_set_anim("Shield_Dash_RM" if ring_shield_timer > 0.0 else "Flying_Forward_Super")
	return true

func apply_external_knockback(vx: float, vy: float, duration: float = 0.22) -> void:
	carry_vx = vx
	carry_timer = maxf(carry_timer, duration)
	velocity.x = vx
	velocity.y = vy

func on_aerial_boost_refresh() -> void:
	air_boosts = CombatResolverScript.apply_air_boost_refresh(air_boosts, cfg.air_boost_max)
	air_boosts_changed.emit(air_boosts)

func try_cast_stroke(points: PackedVector2Array, mode: String, is_fresh: bool, is_stick: bool = true) -> Dictionary:
	var gs := _get_gs()
	var assist_lvl: String = gs.assist if gs else "high"
	var shape: Dictionary = GestureClassifierScript.classify(points, mode, assist_lvl, is_stick, cfg)
	is_drawing = false
	stroke_points.clear()
	_update_draw_preview()
	if shape.get("type", "none") == "none":
		cast_rejected.emit("short_stroke")
		return {"cast": false, "reason": "short_stroke"}
	var cost: int = int(shape.get("cost", 0))
	var inf_en: bool = gs.infinite_energy if gs else false
	if not inf_en and energy < float(cost):
		cast_rejected.emit("insufficient_energy")
		return {"cast": false, "reason": "insufficient_energy"}
	if not inf_en:
		energy = maxf(0.0, energy - float(cost))
		energy_changed.emit(energy)
	last_cast_shape = shape.duplicate(true)
	last_cast_facing = facing
	if gs:
		gs.record_cast(str(shape.get("type")), is_fresh)
	_spawn_construct(shape, is_fresh)
	var am := _get_audio()
	if am != null:
		if str(shape.get("type", "")) == "circle" and am.has_method("play_radial_burst"):
			am.play_radial_burst()
			var jm_rb := _get_juice()
			if jm_rb != null and jm_rb.has_method("on_radial_burst"):
				jm_rb.on_radial_burst(global_position if is_inside_tree() else position)
		elif am.has_method("play_cast"):
			am.play_cast(is_fresh, bool(shape.get("is_raw", false)))
	cast_executed.emit(shape, is_fresh)
	return {"cast": true, "shape": shape, "is_fresh": is_fresh}

func quick_cast() -> Dictionary:
	var gs := _get_gs()
	var mode: String = gs.mode if gs else "hybrid"
	if last_cast_shape.is_empty():
		var fallback := PackedVector2Array([Vector2(0.0, 0.0), Vector2(facing * 0.85, 0.0)])
		return try_cast_stroke(fallback, mode, false, true)
	var shape := last_cast_shape.duplicate(true)
	if last_cast_facing != facing and shape.get("type", "") in ["line", "crescent", "raw"]:
		var d: Vector2 = shape.get("dir", Vector2.RIGHT)
		shape["dir"] = Vector2(-d.x, d.y)
		var flipped := PackedVector2Array()
		for q in shape.get("pts", PackedVector2Array()):
			flipped.append(Vector2(-q.x, q.y))
		shape["pts"] = flipped
	var cost: int = int(shape.get("cost", 12))
	var inf_en: bool = gs.infinite_energy if gs else false
	if not inf_en and energy < float(cost):
		cast_rejected.emit("insufficient_energy")
		return {"cast": false, "reason": "insufficient_energy"}
	if not inf_en:
		energy = maxf(0.0, energy - float(cost))
		energy_changed.emit(energy)
	if gs:
		gs.record_cast(str(shape.get("type")), false)
	_spawn_construct(shape, false)
	var am := _get_audio()
	if am != null:
		if str(shape.get("type", "")) == "circle" and am.has_method("play_radial_burst"):
			am.play_radial_burst()
		elif am.has_method("play_cast"):
			am.play_cast(false, bool(shape.get("is_raw", false)))
	cast_executed.emit(shape, false)
	return {"cast": true, "shape": shape, "is_fresh": false}

func receive_hit(hit_kind: String, damage: int, attacker: Node = null) -> Dictionary:
	if hit_kind == "melee" and melee_contact_cooldown > 0.0:
		return {"outcome": "cooldown", "energy_delta": 0.0, "reflect": false, "stagger_attacker": false}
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
	if hit_kind == "melee" and outcome in ["parry", "ring_absorb", "guard_block"]:
		melee_contact_cooldown = 0.35
	if outcome == "parry":
		var gs := _get_gs()
		if gs:
			gs.parries_landed += 1
		parry_landed.emit(global_position if is_inside_tree() else position)
		var am_p := _get_audio()
		if am_p != null and am_p.has_method("play_parry"):
			am_p.play_parry()
		var jm_p := _get_juice()
		if jm_p != null and jm_p.has_method("on_parry"):
			jm_p.on_parry(global_position if is_inside_tree() else position)
		_set_anim("Defend")
		if res.get("stagger_attacker", false) and attacker != null and attacker.has_method("on_parried"):
			attacker.on_parried(global_position if is_inside_tree() else position)
	elif outcome == "guard_block":
		regen_lock_timer = cfg.guard_regen_lock
		guard_blocked.emit()
		var am_g := _get_audio()
		if am_g != null and am_g.has_method("play_guard_block"):
			am_g.play_guard_block()
	elif outcome == "guard_break" or outcome == "damage":
		if outcome == "guard_break":
			regen_lock_timer = 1.0
		apply_damage(damage)
	return res

func apply_damage(amount: int) -> void:
	if hurt_timer > 0.0:
		return
	var gs := _get_gs()
	var dmg_mult: float = gs.get_damage_taken_mult() if gs != null and gs.has_method("get_damage_taken_mult") else 1.0
	var scaled_dmg: int = maxi(1, int(round(float(amount) * dmg_mult)))
	hurt_timer = cfg.hurt_invuln
	integrity = clampi(integrity - scaled_dmg, 0, 100)
	integrity_changed.emit(integrity)
	var am_h := _get_audio()
	if am_h != null and am_h.has_method("play_hit"):
		am_h.play_hit(scaled_dmg >= 15)
	var jm_h := _get_juice()
	if jm_h != null and jm_h.has_method("on_player_hurt"):
		jm_h.on_player_hurt(global_position if is_inside_tree() else position, scaled_dmg)
	_set_anim("Hit_Knockback")
	if integrity <= 0:
		_set_anim("Death_A")
		player_defeated.emit()

func apply_pit_fall() -> void:
	hurt_timer = 0.0
	integrity = clampi(integrity - cfg.pit_damage, 0, 100)
	integrity_changed.emit(integrity)
	var am_pit := _get_audio()
	if am_pit != null and am_pit.has_method("play_hit"):
		am_pit.play_hit(true)
	velocity = Vector3.ZERO
	dash_timer = 0.0
	carry_timer = 0.0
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
	melee_contact_cooldown = 0.0
	is_drawing = false
	is_mouse_drawing = false
	stroke_points.clear()
	pending_echoes.clear()
	_update_draw_preview()
	integrity_changed.emit(integrity)
	energy_changed.emit(energy)
	air_boosts_changed.emit(air_boosts)

func _physics_process(delta: float) -> void:
	boost_cooldown = maxf(0.0, boost_cooldown - delta)
	ring_shield_timer = maxf(0.0, ring_shield_timer - delta)
	regen_lock_timer = maxf(0.0, regen_lock_timer - delta)
	hurt_timer = maxf(0.0, hurt_timer - delta)
	melee_contact_cooldown = maxf(0.0, melee_contact_cooldown - delta)
	drop_timer = maxf(0.0, drop_timer - delta)

	var shield_vis := get_node_or_null("ShieldVisual")
	if shield_vis != null:
		shield_vis.visible = ring_shield_timer > 0.0 or guard_held

	var was_guard := guard_held
	guard_held = Input.is_action_pressed("guard")
	if guard_held and not was_guard:
		guard_elapsed = 0.0
	elif guard_held:
		guard_elapsed += delta
	else:
		guard_elapsed = 9.0

	if regen_lock_timer <= 0.0:
		var rate: float = float(cfg.guard_regen_rate if guard_held else cfg.regen_rate)
		var prev_e := energy
		energy = minf(cfg.max_energy, energy + rate * delta)
		if absf(energy - prev_e) > 0.01:
			energy_changed.emit(energy)

	if Input.is_action_just_pressed("toggle_mode"):
		var gs := _get_gs()
		if gs:
			gs.toggle_mode()

	if Input.is_action_just_pressed("rule_next"):
		var gs := _get_gs()
		if gs:
			gs.cycle_rule(1)
	elif Input.is_action_just_pressed("rule_prev"):
		var gs := _get_gs()
		if gs:
			gs.cycle_rule(-1)

	_process_pending_echoes(delta)
	_handle_draw_input(delta)

	var move_x := Input.get_axis("move_left", "move_right")
	var move_y := Input.get_axis("move_down", "move_up")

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
		var floor_col: Object = null
		for i in range(get_slide_collision_count()):
			var sc := get_slide_collision(i)
			if sc != null and sc.get_normal().y > 0.5:
				floor_col = sc.get_collider()
				break
		if floor_col != null:
			update_safe_ledge(floor_col)
	else:
		coyote_timer = maxf(0.0, coyote_timer - delta)

	var boost_ended := false
	var exit_vertical_speed := 0.0
	if dash_timer > 0.0:
		var powered_time := minf(dash_timer, delta)
		dash_timer = maxf(0.0, dash_timer - delta)
		velocity = Vector3(boost_dir.x * cfg.boost_speed, boost_dir.y * cfg.boost_speed, 0.0)
		boost_ended = dash_timer <= 0.0
		if boost_ended:
			var coast_time := delta - powered_time
			exit_vertical_speed = -cfg.gravity * coast_time
			# Average powered travel and the remaining coast over the fixed tick.
			velocity.y = (velocity.y * powered_time + exit_vertical_speed * coast_time) / delta
			carry_vx = velocity.x
			carry_timer = maxf(0.0, cfg.carry_time - coast_time)
	else:
		if absf(move_x) > 0.1:
			facing = signf(move_x)
		var target_vx: float = move_x * float(cfg.guard_walk_speed if guard_held else cfg.run_speed)
		if carry_timer > 0.0:
			var k: float = carry_timer / float(cfg.carry_time)
			velocity.x = carry_vx * k + (move_x * float(cfg.run_speed)) * (1.0 - k)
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

	collision_mask = compute_collision_mask(velocity.y, drop_timer)
	velocity.z = 0.0
	move_and_slide()
	if dash_timer > 0.0 and ((boost_dir.y < 0.0 and is_on_floor()) or (boost_dir.y > 0.0 and is_on_ceiling())):
		dash_timer = 0.0
		boost_ended = true
		carry_vx = boost_dir.x * cfg.boost_speed
		carry_timer = cfg.carry_time
	if boost_ended:
		velocity.y = 0.0 if is_on_floor() else exit_vertical_speed
		if is_on_floor():
			air_boosts = cfg.air_boost_max
			air_boosts_changed.emit(air_boosts)
	global_position.z = 0.0
	_update_locomotion_anim(move_x)

func _handle_draw_input(delta: float) -> void:
	if is_mouse_drawing:
		return
	var gs := _get_gs()
	var dz: float = gs.deadzone if gs else 0.30
	var mode: String = gs.mode if gs else "hybrid"
	var release_threshold := 0.22 if _draw_trigger_held else 0.48
	var rt_down := Input.get_action_raw_strength("draw_trigger") > release_threshold
	_draw_trigger_held = rt_down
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
			_update_draw_preview()
			return
		var joy_id := 0
		var pads := Input.get_connected_joypads()
		if pads.size() > 0:
			joy_id = pads[0]
		var rx := Input.get_joy_axis(joy_id, JOY_AXIS_RIGHT_X)
		var ry := Input.get_joy_axis(joy_id, JOY_AXIS_RIGHT_Y)
		var mag := Vector2(rx, ry).length()
		_stick_active = (mag > dz * 0.75) if _stick_active else (mag > dz)
		if _stick_active:
			var r := clampf((mag - dz) / maxf(0.05, 1.0 - dz), 0.0, 1.0)
			var q := Vector2(rx, ry).normalized() * r
			if r > 0.09:
				var assist: String = gs.assist if gs else "high"
				var blend := 0.64 if assist == "high" else (0.78 if assist == "mid" else 1.0)
				if _smoothed_stick == Vector2.ZERO or _smoothed_stick.distance_to(q) > 0.95:
					_smoothed_stick = q
				else:
					_smoothed_stick = _smoothed_stick.lerp(q, blend)
				if stroke_points.is_empty() or _smoothed_stick.distance_to(stroke_points[stroke_points.size() - 1]) > 0.045:
					if stroke_points.size() < 200:
						stroke_points.append(_smoothed_stick)
						_update_draw_preview()
		else:
			if not stroke_points.is_empty() and stroke_points[-1].length() > 0.15 and stroke_points.size() < 200:
				stroke_points.append(Vector2.ZERO)
				_update_draw_preview()
			_smoothed_stick = Vector2.ZERO
	if not rt_down:
		if is_drawing:
			if stroke_points.size() >= 2:
				try_cast_stroke(stroke_points, mode, true, true)
			elif stroke_points.is_empty() and _rt_held_time < 0.32:
				is_drawing = false
				quick_cast()
			else:
				is_drawing = false
			is_drawing = false
			stroke_points.clear()
			_update_draw_preview()
		_draw_canceled = false

func _update_draw_preview() -> void:
	var preview := get_node_or_null("DrawPreview") as MeshInstance3D
	var shape_lbl := get_node_or_null("ShapePreviewLabel") as Label3D
	if shape_lbl == null and is_inside_tree():
		shape_lbl = Label3D.new()
		shape_lbl.name = "ShapePreviewLabel"
		shape_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		shape_lbl.no_depth_test = true
		shape_lbl.font_size = 34
		shape_lbl.pixel_size = 0.0075
		shape_lbl.outline_size = 8
		shape_lbl.outline_modulate = Color(0.03, 0.06, 0.14, 0.95)
		shape_lbl.position = Vector3(0.0, 1.48, 0.25)
		shape_lbl.visible = false
		add_child(shape_lbl)
	if preview == null:
		return
	if not is_drawing or stroke_points.size() < 2:
		preview.visible = false
		if shape_lbl != null:
			shape_lbl.visible = false
		return
	preview.visible = true

	# Live shape-lock preview & Fresh Ink / Raw color shift
	var gs := _get_gs()
	var mode_str: String = gs.mode if gs else "hybrid"
	var assist_lvl: String = gs.assist if gs else "high"
	var shape_info: Dictionary = GestureClassifierScript.classify(stroke_points, mode_str, assist_lvl, not is_mouse_drawing, cfg)
	var stype: String = str(shape_info.get("type", "none"))
	var is_raw_mode: bool = (mode_str == "raw" or bool(shape_info.get("is_raw", false)))
	var ready_fresh: bool = (stype != "none")
	var ribbon_col := Color(0.66, 0.38, 1.0) if is_raw_mode else (Color(1.0, 0.84, 0.26) if ready_fresh else Color(0.28, 0.95, 1.0))

	var mat := preview.material_override as StandardMaterial3D
	if mat == null:
		mat = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.emission_enabled = true
		preview.material_override = mat
	mat.albedo_color = ribbon_col
	mat.emission = ribbon_col
	mat.emission_energy_multiplier = 2.4 if ready_fresh else 1.6

	# Tapered glowing 3D calligraphy ribbon
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := stroke_points.size()
	for i in range(n):
		var q := stroke_points[i]
		var cur := Vector2(facing * 0.65 + q.x * 0.65, 0.55 - q.y * 0.65)
		var tan := Vector2.RIGHT
		if i + 1 < n:
			var qn := stroke_points[i + 1]
			var nxt := Vector2(facing * 0.65 + qn.x * 0.65, 0.55 - qn.y * 0.65)
			if nxt.distance_to(cur) > 0.0001:
				tan = (nxt - cur).normalized()
		elif i > 0:
			var qp := stroke_points[i - 1]
			var prv := Vector2(facing * 0.65 + qp.x * 0.65, 0.55 - qp.y * 0.65)
			if cur.distance_to(prv) > 0.0001:
				tan = (cur - prv).normalized()
		var t_ratio := float(i) / float(maxi(1, n - 1))
		var taper := sin(t_ratio * PI)
		var half_w := lerpf(0.015, 0.055 if ready_fresh else 0.038, taper)
		var perp := Vector2(-tan.y, tan.x) * half_w
		im.surface_add_vertex(Vector3(cur.x + perp.x, cur.y + perp.y, 0.14))
		im.surface_add_vertex(Vector3(cur.x - perp.x, cur.y - perp.y, 0.14))
	im.surface_end()
	preview.mesh = im

	if shape_lbl != null:
		if ready_fresh:
			var badge := "✦ " if is_raw_mode else ("◆ " if stype == "line" else ("◗ " if stype == "crescent" else ("◎ " if stype == "circle" else "⌒ ")))
			shape_lbl.text = "%s%s · FRESH" % [badge, str(shape_info.get("name", stype)).to_upper()]
			shape_lbl.modulate = ribbon_col
			shape_lbl.visible = true
		else:
			shape_lbl.visible = false

func _process_pending_echoes(delta: float) -> void:
	if pending_echoes.is_empty():
		return
	var keep: Array[Dictionary] = []
	for e in pending_echoes:
		e["timer"] = float(e.get("timer", 0.0)) - delta
		if float(e["timer"]) <= 0.0:
			_spawn_echo_construct(e)
		else:
			keep.append(e)
	pending_echoes = keep

func _spawn_echo_construct(echo: Dictionary) -> void:
	if not is_inside_tree() or get_parent() == null:
		return
	var c := EnergyConstructScript.new()
	c.setup(echo.get("params", {}))
	get_parent().add_child(c)
	c.global_position = echo.get("origin", global_position)
	c.hit_enemy.connect(_on_construct_hit_enemy)

func _spawn_construct(shape: Dictionary, is_fresh: bool) -> void:
	if not is_inside_tree() or get_parent() == null:
		return
	var stype: String = str(shape.get("type", "line"))
	var gs := _get_gs()
	var active_rule: String = gs.active_rule if gs else "standard"
	var ricochet := 1 if (gs and gs.ricochet_unlocked and (active_rule == "ricochet" or active_rule == "standard") and stype in ["line", "crescent"]) else 0
	var use_afterimage: bool = (gs != null and bool(gs.afterimage_unlocked) and active_rule == "afterimage" and is_fresh)
	var use_split: bool = (gs != null and bool(gs.split_unlocked) and active_rule == "split" and is_fresh)

	# Construct Overdrive (Tyra reward): hold construct_modifier to materialize physical terrain
	if gs != null and gs.construct_overdrive_unlocked and Input.is_action_pressed("construct_modifier"):
		var kc := KineticConstructScript.new()
		var k_kind := "bounce_pad" if stype == "circle" else ("boost_ramp" if stype == "crescent" else "platform")
		kc.setup(k_kind, facing, cfg.bridge_duration)
		get_parent().add_child(kc)
		kc.global_position = Vector3(global_position.x + facing * 1.15, global_position.y + 0.75, 0.0)
		_set_anim("Spell_Simple_Shoot")
		return

	if stype == "arch":
		var bridge := ArcBridgeScript.new()
		bridge.setup(1.6, cfg.bridge_duration)
		get_parent().add_child(bridge)
		bridge.global_position = Vector3(global_position.x + facing * 1.15, global_position.y + 0.95, 0.0)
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
		c.global_position = global_position + Vector3(0.0, 0.46, 0.0)
		c.hit_enemy.connect(_on_construct_hit_enemy)
		_set_anim("Power_Burst")
		return

	var d: Vector2 = shape.get("dir", Vector2(facing, 0.0)) if stype == "line" else Vector2(facing, 0.0)
	var accent := Color(0.68, 0.98, 1.0) if is_fresh else Color(0.39, 0.90, 0.96)
	if use_afterimage:
		accent = Color(1.0, 0.72, 0.22)
	elif use_split:
		accent = Color(0.18, 0.92, 0.56)
	var spawn_origin := get_construct_spawn_origin(d)
	var params := {
		"type": stype,
		"pts": shape.get("pts", PackedVector2Array()),
		"dir": d,
		"speed": cfg.line_speed if stype == "line" else cfg.crescent_speed,
		"damage": final_dmg,
		"is_fresh": is_fresh,
		"returning": stype == "crescent" and float(shape.get("turn", 0.0)) < 0.0,
		"ricochet_bounces": ricochet,
		"split_enabled": use_split,
		"accent_color": accent,
		"owner_player": self,
	}
	c.setup(params)
	get_parent().add_child(c)
	c.global_position = spawn_origin
	c.hit_enemy.connect(_on_construct_hit_enemy)
	if use_afterimage:
		var echo_params := params.duplicate(true)
		echo_params["damage"] = maxi(10, int(round(float(final_dmg) * 0.75)))
		echo_params["is_fresh"] = false
		echo_params["accent_color"] = Color(1.0, 0.62, 0.0)
		pending_echoes.append({"timer": 0.80, "origin": spawn_origin, "params": echo_params})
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
