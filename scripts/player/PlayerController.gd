extends CharacterBody3D

## Planar Z=0 Kinetic Controller for Crescent (v0.5+ feel + Fresh Ink + Parry + Mouse/DS4 Drawing).

const GestureClassifierScript = preload("res://scripts/combat/GestureClassifier.gd")
const CombatResolverScript = preload("res://scripts/combat/CombatResolver.gd")
const EnergyConstructScript = preload("res://scripts/combat/EnergyConstruct.gd")
const ArcBridgeScript = preload("res://scripts/combat/ArcBridge.gd")
const KineticConstructScript = preload("res://scripts/combat/KineticConstruct.gd")
const FocusDrawScript = preload("res://scripts/player/FocusDraw.gd")
const EquippedShapeScript = preload("res://scripts/combat/EquippedShape.gd")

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
## Focus schemes only.
signal focus_started
signal focus_ended(how: String, result: String, seconds: float)   # result: equipped / held_shot / invalid / empty / cancelled
signal shape_equipped(shape: RefCounted)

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
var boost_buffer_timer: float = 0.0
var drop_timer: float = 0.0
var guard_held: bool = false
## Out of Integrity: no input and no more hits until reset_for_sector().
var defeated: bool = false
## Colour of the ink being drawn: cyan, gold once a shape reads, violet in Raw.
var ink_color := Color(0.28, 0.95, 1.0)
var guard_elapsed: float = 9.0
var ring_shield_timer: float = 0.0
var regen_lock_timer: float = 0.0
var hurt_timer: float = 0.0
var flinch_timer: float = 0.0   # hit animation: no boosting, casting or guarding until it ends
var _mouse_release_waiting := false
var _guard_through_hit := false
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
var _smoothed_valid: bool = false
var _stick_active: bool = false
var _rt_engaged: bool = false

## Focus schemes (experiment): input, the shape he holds, and where he points it.
var focus := FocusDrawScript.new()
var equipped := EquippedShapeScript.new()
var aim := Vector2.RIGHT   # pad space
var aiming := false        # a stick or cursor is pointing; otherwise shots go the way he faces

## v0.5 parity: per-frame gamepad snapshot in prototype screen space (y down).
## Set by deterministic harness tests (tests/feel); null = read the real Input singleton.
var input_override = null
var _prev_pad: Dictionary = {}
var _oneway_ex: Dictionary = {} # instance_id -> PhysicsBody3D currently excepted (pass-through)
var _drop_from_y: float = -INF
var _post_move_vy: float = NAN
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

## v0.5 one-way rule: a Layer-2 platform is solid only when the feet were at/above its top
## at the start of the step while not rising (prototype: `vy >= 0 && oldY+37 <= y+3`). It never
## blocks from the side or below, and the platform being dropped through is ignored for drop_through_time.
static func is_oneway_solid(feet_y: float, top_y: float, drop_t: float = 0.0, drop_from_y: float = -INF, vy: float = 0.0) -> bool:
	if drop_t > 0.0 and absf(top_y - drop_from_y) < 0.25:
		return false
	if vy > 0.0:
		return feet_y >= top_y
	return feet_y >= top_y - 0.03

static func oneway_surface_y(body: Node3D, x: float) -> float:
	var top := -INF
	for child in body.get_children():
		var cs := child as CollisionShape3D
		if cs == null or cs.disabled or cs.shape == null:
			continue
		var xf: Transform3D = cs.global_transform
		if cs.shape is BoxShape3D:
			var half: float = (cs.shape as BoxShape3D).size.y * 0.5
			var n: Vector3 = xf.basis.y.normalized()
			if n.y < 0.0:
				n = -n
			var c: Vector3 = xf * Vector3(0.0, half if xf.basis.y.y >= 0.0 else -half, 0.0)
			top = maxf(top, c.y - n.x * (x - c.x) / maxf(0.2, n.y))
		else:
			var aabb: AABB = xf * cs.shape.get_debug_mesh().get_aabb()
			top = maxf(top, aabb.end.y)
	return top

func _update_oneway_platforms(delta: float) -> void:
	if not is_inside_tree() or get_world_3d() == null:
		return
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.4 + absf(velocity.x * delta) * 2.0, 2.4 + absf(velocity.y * delta) * 2.0, 1.0)
	q.shape = box
	q.transform = Transform3D(Basis(), global_position + Vector3(0.0, 0.46, 0.0))
	q.collision_mask = 2
	q.exclude = [get_rid()]
	var hits := get_world_3d().direct_space_state.intersect_shape(q, 24)
	var seen := {}
	var feet := global_position.y
	for h in hits:
		var body = h.get("collider")
		if not (body is PhysicsBody3D) or (body.collision_layer & 1) != 0:
			continue
		var id: int = body.get_instance_id()
		seen[id] = true
		var solid := is_oneway_solid(feet, oneway_surface_y(body, global_position.x), drop_timer, _drop_from_y, velocity.y)
		if solid and _oneway_ex.has(id):
			remove_collision_exception_with(body)
			_oneway_ex.erase(id)
		elif not solid and not _oneway_ex.has(id):
			add_collision_exception_with(body)
			_oneway_ex[id] = body
	for id in _oneway_ex.keys():
		if not seen.has(id):
			var b = _oneway_ex[id]
			if is_instance_valid(b):
				remove_collision_exception_with(b)
			_oneway_ex.erase(id)

func _standing_on_oneway() -> bool:
	for i in range(get_slide_collision_count()):
		var sc := get_slide_collision(i)
		if sc != null and sc.get_normal().y > 0.5:
			var col = sc.get_collider()
			if col is CollisionObject3D and (col.collision_layer & 2) != 0 and (col.collision_layer & 1) == 0:
				return true
	return false

## Reads one frame of input in v0.5 gamepad terms: raw stick values (no deadzone rescale),
## keyboard as digital fallback, RT as an analog value for prototype hysteresis.
func _read_pad() -> Dictionary:
	if input_override != null:
		var o: Dictionary = input_override
		return {
			"lx": float(o.get("lx", 0.0)), "ly": float(o.get("ly", 0.0)), "kx": 0.0, "ky": 0.0,
			"jump": bool(o.get("lb", false)), "boost": bool(o.get("rb", false)),
			"guard": bool(o.get("lt", false)), "rt": float(o.get("rt", 0.0)),
			"rx": float(o.get("rx", 0.0)), "ry": float(o.get("ry", 0.0)), "cancel": bool(o.get("b", false)),
			"jump_tap": false, "boost_tap": false, "cancel_tap": false, "rs": bool(o.get("rs", false)), "fire_key": false,
		}
	var joy := -1
	var pads := Input.get_connected_joypads()
	if pads.size() > 0:
		joy = pads[0]
	var rt := Input.get_joy_axis(joy, JOY_AXIS_TRIGGER_RIGHT) if joy >= 0 else 0.0
	var focusing := uses_focus()
	# In Focus schemes the draw key only fires: drawing by hand is on the mouse there.
	var fire_key := focusing and rt < 0.1 and Input.is_action_just_pressed("draw_trigger")
	if Input.is_action_pressed("draw_trigger") and not focusing:
		rt = maxf(rt, Input.get_action_raw_strength("draw_trigger"))
	return {
		"lx": Input.get_joy_axis(joy, JOY_AXIS_LEFT_X) if joy >= 0 else 0.0,
		"ly": Input.get_joy_axis(joy, JOY_AXIS_LEFT_Y) if joy >= 0 else 0.0,
		"kx": Input.get_axis("move_left", "move_right"),
		"ky": Input.get_axis("move_up", "move_down"),
		"jump": Input.is_action_pressed("jump") or (focusing and joy >= 0 and Input.is_joy_button_pressed(joy, JOY_BUTTON_LEFT_SHOULDER) and _get_gs().l1_jumps()),
		"boost": Input.is_action_pressed("boost"),
		"guard": Input.is_action_pressed("guard"),
		"rt": rt,
		"rx": Input.get_joy_axis(joy, JOY_AXIS_RIGHT_X) if joy >= 0 else 0.0,
		"ry": Input.get_joy_axis(joy, JOY_AXIS_RIGHT_Y) if joy >= 0 else 0.0,
		"cancel": Input.is_action_pressed("cancel_draw"),
		"jump_tap": Input.is_action_just_pressed("jump"),
		"boost_tap": Input.is_action_just_pressed("boost"),
		"cancel_tap": Input.is_action_just_pressed("cancel_draw"),
		"rs": joy >= 0 and Input.is_joy_button_pressed(joy, JOY_BUTTON_RIGHT_STICK),
		"fire_key": fire_key,
	}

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
	var q := Vector2(clampf(norm_pt.x, -2.0, 2.0), clampf(norm_pt.y, -2.0, 2.0))
	if stroke_points.is_empty() or q.distance_to(stroke_points[stroke_points.size() - 1]) > 0.035:
		if stroke_points.size() < 200:
			stroke_points.append(q)
		else:
			stroke_points[199] = q
	_update_draw_preview()

func end_mouse_draw(mode_override: String = "") -> Dictionary:
	is_mouse_drawing = false
	_mouse_release_waiting = false
	var gs := _get_gs()
	var mode: String = mode_override if mode_override != "" else (gs.mode if gs else "hybrid")
	var res: Dictionary
	if stroke_points.size() >= 2 and _stroke_length(stroke_points) >= 0.13:
		res = try_cast_stroke(stroke_points, mode, true, false)
	else:
		is_drawing = false
		stroke_points.clear()
		res = quick_cast()
	_update_draw_preview()
	return res

static func _stroke_length(pts: PackedVector2Array) -> float:
	var l := 0.0
	for i in range(1, pts.size()):
		l += pts[i].distance_to(pts[i - 1])
	return l

func cancel_active_draw(ease_out: float = 0.0) -> void:
	_close_focus("cancel", ease_out)
	is_drawing = false
	is_mouse_drawing = false
	_mouse_release_waiting = false
	_draw_canceled = true
	stroke_points.clear()
	_update_draw_preview()

func _unhandled_input(event: InputEvent) -> void:
	if defeated:
		return
	if event.is_action_pressed("cancel_draw") and is_drawing:
		cancel_active_draw(cfg.focus_ease_out)
		if is_inside_tree() and get_viewport() != null:
			get_viewport().set_input_as_handled()
		return
	if uses_focus():
		_focus_mouse(event)
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_mouse_anchor = event.position
				if flinch_timer <= 0.0:
					begin_mouse_draw(Vector2.ZERO)
			elif is_mouse_drawing:
				if flinch_timer > 0.0:
					_mouse_release_waiting = true
				else:
					end_mouse_draw()
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and is_drawing:
			cancel_active_draw()
	elif event is InputEventMouseMotion and is_mouse_drawing:
		var rel: Vector2 = (event.position - _mouse_anchor) / 110.0
		update_mouse_draw(rel)

func start_boost(input_dir: Vector2, on_ground: bool) -> bool:
	if boost_cooldown > 0.0 or dash_timer > 0.0 or flinch_timer > 0.0:
		return false
	# Raising the guard means standing firm. Only the Pulse Ring lets him boost shielded.
	if guard_held and ring_shield_timer <= 0.0:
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

func _end_boost() -> void:
	dash_timer = 0.0
	velocity.y = 0.0
	carry_vx = boost_dir.x * cfg.boost_speed
	carry_timer = cfg.carry_time

func apply_external_knockback(vx: float, vy: float, duration: float = 0.22) -> void:
	carry_vx = vx
	carry_timer = maxf(carry_timer, duration)
	velocity.x = vx
	velocity.y = vy

func on_aerial_boost_refresh() -> void:
	air_boosts = CombatResolverScript.apply_air_boost_refresh(air_boosts, cfg.air_boost_max)
	air_boosts_changed.emit(air_boosts)

func _reject_sound() -> void:
	var am := _get_audio()
	if am != null and am.has_method("play_cast_reject"):
		am.play_cast_reject()

func try_cast_stroke(points: PackedVector2Array, mode: String, is_fresh: bool, is_stick: bool = true) -> Dictionary:
	var gs := _get_gs()
	var assist_lvl: String = gs.assist if gs else "high"
	var shape: Dictionary = GestureClassifierScript.classify(points, mode, assist_lvl, is_stick, cfg)
	shape["drawn"] = points.duplicate()   # the stroke as the hand made it, for the playtest report
	if shape.get("dir") == Vector2.ZERO:   # a balanced Raw shape has no side of its own
		shape["dir"] = Vector2(facing, 0.0)
	is_drawing = false
	stroke_points.clear()
	_update_draw_preview()
	if shape.get("type", "none") == "none":
		_reject_sound()
		cast_rejected.emit("short_stroke")
		return {"cast": false, "reason": "short_stroke"}
	return _release_shape(shape, is_fresh, true)

## Pays for a shape and sends it out. A shot he cannot afford changes nothing.
func _release_shape(shape: Dictionary, is_fresh: bool, remember: bool) -> Dictionary:
	var gs := _get_gs()
	var cost: int = int(shape.get("cost", 0))
	var inf_en: bool = gs.infinite_energy if gs else false
	if not inf_en and energy < float(cost):
		_reject_sound()
		cast_rejected.emit("insufficient_energy")
		return {"cast": false, "reason": "insufficient_energy"}
	if not inf_en:
		energy = maxf(0.0, energy - float(cost))
		energy_changed.emit(energy)
	if remember:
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
			if is_fresh and jm_rb != null and jm_rb.has_method("on_radial_burst"):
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
	return _release_shape(shape, false, false)

# ------------------------------------------------------------------ Focus schemes (experiment)
# Three separate steps: input draws a shape, _equip keeps it, fire_equipped sends it along an aim.

func uses_focus() -> bool:
	var gs := _get_gs()
	return gs != null and "draw_scheme" in gs and gs.draw_scheme != "classic"

func _exit_tree() -> void:
	_close_focus("cancel", 0.0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_close_focus("cancel", 0.0)

## Reads aim, drawing and firing for one frame.
func _handle_focus_input(delta: float, pad: Dictionary, cancel_pressed: bool) -> void:
	focus.recharge(delta)
	var gs := _get_gs()
	var dz: float = gs.deadzone
	var stick := Vector2(float(pad.rx), float(pad.ry))
	_read_aim(stick, dz)
	if focus.active and cancel_pressed:
		cancel_active_draw(cfg.focus_ease_out)
	# Nothing opens or fires while he flinches. A shot let go meanwhile leaves as he recovers.
	if flinch_timer > 0.0:
		return
	var full_speed: bool = gs.focus_time_scale >= 1.0
	match focus.step(gs.draw_scheme, pad, 1.0 / Engine.physics_ticks_per_second, _can_focus(), dz,
			not stroke_points.is_empty(), 0.0 if full_speed else cfg.focus_max_time):
		"open":
			_open_focus(stick, false)
		"refused":
			_refuse_focus()
		"fire":
			fire_equipped(aim)
		"finish":
			if _close_focus("finish", cfg.focus_ease_out) == "held_shot":
				_read_aim(stick, dz)
				fire_equipped(aim)
		"timeout":
			if _close_focus("timeout", cfg.focus_ease_out) == "empty" and gs.draw_scheme == "focus_hold":
				focus.shot_on_release()
		"rest":
			if _read_stroke().get("type", "none") != "none":
				_close_focus("finish", cfg.focus_ease_out)
			else:   # a speck is not a stroke: keep drawing
				stroke_points.clear()
				_update_draw_preview()
	if pad.fire_key and not focus.active:
		fire_equipped(aim)
	if focus.active and not focus.by_mouse and not focus.stick_waits(stick, dz):
		_sample_stick(stick, dz)

## A raised guard means defending, so Focus does not open under it.
func _can_focus() -> bool:
	return not guard_held and (focus.charged or _get_gs().focus_time_scale >= 1.0)

func _refuse_focus() -> void:
	_reject_sound()
	cast_rejected.emit("no_focus")

func _open_focus(stick: Vector2, mouse: bool) -> void:
	var gs := _get_gs()
	var slowed: bool = gs.focus_time_scale < 1.0
	focus.open(stick, gs.deadzone, mouse, cfg.focus_recharge if slowed else 0.0)
	if mouse:
		begin_mouse_draw(Vector2.ZERO)
	is_drawing = true
	_draw_canceled = false
	_smoothed_valid = false
	_stick_active = false
	if not mouse:
		stroke_points.clear()
	var tc := get_node_or_null("/root/TimeControl")
	if slowed and tc != null:
		tc.slow(self, gs.focus_time_scale, cfg.focus_ease_in, cfg.focus_max_time + 0.25)
	var am := _get_audio()
	if am != null:
		am.play_focus_open()
	_set_anim("Spell_Simple_Enter")
	_update_draw_preview()
	focus_started.emit()

func _read_stroke() -> Dictionary:
	var gs := _get_gs()
	return GestureClassifierScript.classify(stroke_points, gs.mode, gs.assist, not is_mouse_drawing, cfg)

## Ends Focus and gives time back. Unless it was cancelled, a readable stroke becomes the new shape;
## anything else leaves the old one in his hand. Never fires; the result says "held_shot" when hold R2
## was let go with nothing drawn, which its caller answers with a shot.
func _close_focus(how: String, ease_out: float) -> String:
	if focus == null or not focus.active:
		return ""
	var result := "cancelled"
	var shape := {}
	if how != "cancel":
		shape = _read_stroke()
		result = "equipped" if shape.get("type", "none") != "none" else ("empty" if stroke_points.is_empty() else "invalid")
		if result == "empty" and how == "finish" and not focus.by_mouse and _get_gs().draw_scheme == "focus_hold":
			result = "held_shot"
			if focus.elapsed < cfg.focus_refund_time:   # barely opened: it was meant as a shot
				focus.refill()
	var drawn := stroke_points.duplicate()
	focus.close()
	is_drawing = false
	is_mouse_drawing = false
	_draw_canceled = how == "cancel"
	stroke_points.clear()
	var tc := get_node_or_null("/root/TimeControl") if is_inside_tree() else null
	if tc != null:
		tc.release(self, ease_out)
	if result == "equipped":
		_equip(EquippedShapeScript.from_drawing(shape, drawn, facing))
	elif result != "held_shot" and how in ["finish", "timeout"]:
		_reject_sound()
	_update_draw_preview()
	focus_ended.emit(how, result, focus.elapsed)
	return result

func _equip(shape: RefCounted) -> void:
	equipped = shape
	var am := _get_audio()
	if am != null:
		am.play_focus_equip()
	shape_equipped.emit(shape)

## Sends the equipped shape along `toward` (pad space). It stays equipped; Fresh Ink goes with the
## first shot that really leaves.
func fire_equipped(toward: Vector2) -> Dictionary:
	if defeated or flinch_timer > 0.0:
		return {"cast": false, "reason": "flinch"}
	var fresh: bool = equipped.fresh_loaded
	var res := _release_shape(equipped.aimed(toward, facing), fresh, true)
	if res.cast:
		equipped.fresh_loaded = false
	return res

func _read_aim(stick: Vector2, dz: float) -> void:
	aiming = false
	aim = Vector2(facing, 0.0)
	if focus.active:
		pass
	elif stick.length() > dz:
		aim = stick.normalized()
		aiming = true
	elif input_override == null and _on_mouse():
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			var off := get_viewport().get_mouse_position() - cam.unproject_position(global_position + Vector3(0.0, 0.70, 0.0))
			if off.length() > 12.0:
				aim = off.normalized()
				aiming = true
	_show_aim()

func _on_mouse() -> bool:
	var st := get_node_or_null("/root/SceneTransition")
	return st != null and str(st.last_input_device) == "keyboard"

func _show_aim() -> void:
	var on: bool = aiming and not defeated and equipped.type in EquippedShapeScript.AIMED
	_place_aim_arrow(self, "FocusAim", on, Vector2(aim.x, -aim.y), Vector3(0.0, 0.70, 0.2), 1.15,
		Color(1.0, 0.84, 0.26) if equipped.fresh_loaded else Color(0.28, 0.95, 1.0))

func _focus_mouse(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed and not focus.active:
			fire_equipped(aim)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			if event.pressed and not focus.active and flinch_timer <= 0.0:
				if _can_focus():
					_mouse_anchor = event.position
					_open_focus(Vector2.ZERO, true)
				else:
					_refuse_focus()
			elif not event.pressed and focus.active and focus.by_mouse:
				_close_focus("finish", cfg.focus_ease_out)
	elif event is InputEventMouseMotion and focus.active and focus.by_mouse:
		update_mouse_draw((event.position - _mouse_anchor) / 110.0)

func receive_hit(hit_kind: String, damage: int, attacker: Node = null) -> Dictionary:
	if defeated:
		return {"outcome": "invuln", "energy_delta": 0.0, "reflect": false, "stagger_attacker": false}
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
		focus.refill()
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
	if hurt_timer > 0.0 or defeated:
		return
	var gs := _get_gs()
	var dmg_mult: float = gs.get_damage_taken_mult() if gs != null and gs.has_method("get_damage_taken_mult") else 1.0
	var scaled_dmg: int = maxi(1, int(round(float(amount) * dmg_mult)))
	_close_focus("hit", 0.0)
	hurt_timer = cfg.hurt_invuln
	flinch_timer = cfg.flinch_time
	guard_held = false
	if dash_timer > 0.0:   # a hit knocks him out of his boost
		dash_timer = 0.0
		carry_timer = 0.0
		velocity.x = 0.0
	integrity = clampi(integrity - scaled_dmg, 0, 100)
	integrity_changed.emit(integrity)
	var am_h := _get_audio()
	if am_h != null and am_h.has_method("play_hurt"):
		am_h.play_hurt()
	var jm_h := _get_juice()
	if jm_h != null and jm_h.has_method("on_player_hurt"):
		jm_h.on_player_hurt(global_position if is_inside_tree() else position, scaled_dmg)
	_set_anim("Hit_Knockback")
	if integrity <= 0:
		_fall_defeated()

func _fall_defeated() -> void:
	if defeated:
		return
	defeated = true
	cancel_active_draw()
	pending_echoes.clear()
	guard_held = false
	dash_timer = 0.0
	carry_timer = 0.0
	velocity.x = 0.0
	_set_anim("Death_A")
	player_defeated.emit()

func apply_pit_fall() -> void:
	_close_focus("hit", 0.0)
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
		_fall_defeated()

func reset_for_sector(spawn_pos: Vector3) -> void:
	var target := Vector3(spawn_pos.x, spawn_pos.y, 0.0)
	if is_inside_tree():
		global_position = target
	else:
		position = target
	_close_focus("cancel", 0.0)
	focus.refill()
	safe_ledge_pos = target
	velocity = Vector3.ZERO
	defeated = false
	integrity = 100
	energy = cfg.max_energy
	air_boosts = cfg.air_boost_max
	dash_timer = 0.0
	boost_cooldown = 0.0
	carry_timer = 0.0
	ring_shield_timer = 0.0
	hurt_timer = 0.0
	flinch_timer = 0.0
	_mouse_release_waiting = false
	melee_contact_cooldown = 0.0
	is_drawing = false
	is_mouse_drawing = false
	boost_buffer_timer = 0.0
	_rt_engaged = false
	_draw_canceled = false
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
	flinch_timer = maxf(0.0, flinch_timer - delta)
	melee_contact_cooldown = maxf(0.0, melee_contact_cooldown - delta)
	drop_timer = maxf(0.0, drop_timer - delta)

	if defeated:
		if aiming:
			aiming = false
			_show_aim()
		_prev_pad = _read_pad()
		velocity = Vector3(0.0, maxf(-cfg.max_fall_speed, velocity.y - cfg.gravity * delta), 0.0)
		move_and_slide()
		return

	var pad := _read_pad()
	var prev := _prev_pad
	_prev_pad = pad
	var jump_pressed: bool = (pad.jump and not prev.get("jump", false)) or pad.jump_tap
	var jump_released: bool = prev.get("jump", false) and not pad.jump
	var boost_pressed: bool = (pad.boost and not prev.get("boost", false)) or pad.boost_tap
	var cancel_pressed: bool = (pad.cancel and not prev.get("cancel", false)) or pad.cancel_tap

	if pad.guard and not prev.get("guard", false):
		_close_focus("guard", 0.0)   # full speed first, then the parry window opens
	var was_guard := guard_held
	# A guard pressed mid-boost comes up when the boost ends, unless the Pulse Ring is active.
	guard_held = bool(pad.guard) and flinch_timer <= 0.0 and (dash_timer <= 0.0 or ring_shield_timer > 0.0)
	if flinch_timer > 0.0:
		_guard_through_hit = bool(pad.guard)
	elif not pad.guard:
		_guard_through_hit = false
	var shield_vis := get_node_or_null("ShieldVisual")
	if shield_vis != null:
		shield_vis.visible = ring_shield_timer > 0.0 or guard_held
	if guard_held and not was_guard:
		# Holding the button through a hit raises a plain guard after it, never a free parry.
		guard_elapsed = cfg.parry_window if _guard_through_hit else 0.0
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

	if input_override == null:
		if Input.is_action_just_pressed("toggle_mode"):
			var gs := _get_gs()
			if gs:
				_switch_mode(gs)
		if Input.is_action_just_pressed("rule_next"):
			var gs := _get_gs()
			if gs:
				_switch_rule(gs, 1)
		elif Input.is_action_just_pressed("rule_prev"):
			var gs := _get_gs()
			if gs:
				_switch_rule(gs, -1)

	_process_pending_echoes(delta)
	if uses_focus():
		_handle_focus_input(delta, pad, cancel_pressed)
	else:
		_handle_draw_input(delta, pad, cancel_pressed)

	# v0.5 moveDirection(): raw stick when past 0.28, else keyboard (digital).
	var stick := Vector2(pad.lx, pad.ly)
	var dir_screen: Vector2 = stick if stick.length() > 0.28 else Vector2(pad.kx, pad.ky)
	# v0.5 walk: raw stick X when |x| > 0.18 (no deadzone rescale), else keyboard.
	var move_x: float = pad.lx if absf(pad.lx) > 0.18 else pad.kx

	# A press just before the boost is ready still counts, aimed wherever the stick is when it fires.
	boost_buffer_timer = cfg.boost_buffer if boost_pressed else maxf(0.0, boost_buffer_timer - delta)
	if boost_buffer_timer > 0.0 and start_boost(Vector2(dir_screen.x, -dir_screen.y), is_on_floor()):
		boost_buffer_timer = 0.0

	if jump_pressed:
		if dir_screen.y > 0.55:
			# v0.5: down + jump drops through a one-way platform; on solid ground it does nothing.
			if is_on_floor() and _standing_on_oneway():
				drop_timer = cfg.drop_through_time
				_drop_from_y = global_position.y
				velocity.y = -1.1
				global_position.y -= 0.08
				jump_buffer_timer = 0.0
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

	if dash_timer > 0.0:
		var powered := minf(delta, dash_timer)
		dash_timer = maxf(0.0, dash_timer - delta)
		velocity = Vector3(boost_dir.x * cfg.boost_speed, boost_dir.y * cfg.boost_speed, 0.0)
		if dash_timer <= 0.0:
			_end_boost()
			# v0.5 splits the final frame: boost for the powered part, then carry (k=1, full
			# speed) + gravity for the remainder, which also counts against the carry timer.
			var rem := delta - powered
			carry_timer = maxf(0.0, carry_timer - rem)
			velocity.x = boost_dir.x * cfg.boost_speed
			var g_rem: float = -cfg.gravity * rem
			velocity.y = (boost_dir.y * cfg.boost_speed * powered + g_rem * rem) / delta
			_post_move_vy = g_rem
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
		elif jump_released and velocity.y > 0.0:
			velocity.y *= cfg.jump_cut_mult

		velocity.y = maxf(-cfg.max_fall_speed, velocity.y - cfg.gravity * delta)

	collision_mask = 3
	velocity.z = 0.0
	_update_oneway_platforms(delta)
	move_and_slide()
	global_position.z = 0.0
	if not is_nan(_post_move_vy):
		if velocity.y != 0.0 or not is_on_floor():
			velocity.y = _post_move_vy
		_post_move_vy = NAN
	# v0.5: a downward boost ends on touchdown and an upward boost ends at a ceiling;
	# the remaining momentum becomes the normal carry.
	if dash_timer > 0.0 and ((boost_dir.y < 0.0 and is_on_floor()) or (boost_dir.y > 0.0 and is_on_ceiling())):
		_end_boost()
	_update_locomotion_anim(move_x)

func _assist_level() -> String:
	var gs := _get_gs()
	return gs.assist if gs else "high"

func _add_stick_point(q: Vector2) -> void:
	q = Vector2(clampf(q.x, -1.0, 1.0), clampf(q.y, -1.0, 1.0))
	if stroke_points.is_empty() or q.distance_to(stroke_points[stroke_points.size() - 1]) > 0.035:
		if stroke_points.size() < 200:
			stroke_points.append(q)
		else:
			stroke_points[199] = q
		_update_draw_preview()

## v0.5 input(): RT hysteresis (engage > 0.48, hold > 0.22), assist-weighted stick smoothing that
## restarts whenever the stick recentres, a centre point when the stick returns to neutral,
## any recorded sample casts on release, and an empty short tap quick-casts.
func _handle_draw_input(delta: float, pad: Dictionary = {}, cancel_pressed: bool = false) -> void:
	# While he flinches the ink is kept but nothing fires. Letting go early casts as he recovers.
	if flinch_timer > 0.0 and not cancel_pressed:
		return
	if is_mouse_drawing:
		if _mouse_release_waiting:
			end_mouse_draw()
		return
	if pad.is_empty():
		pad = _read_pad()
	var gs := _get_gs()
	var dz: float = gs.deadzone if gs else 0.30
	var mode: String = gs.mode if gs else "hybrid"
	var trigger: float = float(pad.get("rt", 0.0))
	var held: bool = trigger > 0.22 if _rt_engaged else trigger > 0.48
	if held and not _rt_engaged:
		_rt_engaged = true
		is_drawing = true
		_draw_canceled = false
		var am_d := _get_audio()
		if am_d != null and am_d.has_method("play_draw_start"):
			am_d.play_draw_start()
		stroke_points.clear()
		_rt_held_time = 0.0
		_smoothed_valid = false
		_stick_active = false
		_set_anim("Spell_Simple_Enter")
		_update_draw_preview()
	if held and not _draw_canceled:
		_rt_held_time += delta
		_sample_stick(Vector2(float(pad.get("rx", 0.0)), float(pad.get("ry", 0.0))), dz)
	if cancel_pressed and _rt_engaged:
		stroke_points.clear()
		_draw_canceled = true
		is_drawing = false
		_update_draw_preview()
	if not held and _rt_engaged:
		_rt_engaged = false
		if not _draw_canceled:
			if not stroke_points.is_empty():
				try_cast_stroke(stroke_points, mode, true, true)
			elif _rt_held_time < 0.32:
				quick_cast()
		is_drawing = false
		_draw_canceled = false
		_smoothed_valid = false
		stroke_points.clear()
		_update_draw_preview()

func _sample_stick(s: Vector2, dz: float) -> void:
	var m := s.length()
	_stick_active = (m > dz * 0.75) if _stick_active else (m > dz)
	if _stick_active:
		var r := clampf((m - dz) / maxf(0.05, 1.0 - dz), 0.0, 1.0)
		var q := s.normalized() * r
		var assist := _assist_level()
		var mix := 0.64 if assist == "high" else (0.78 if assist == "mid" else 1.0)
		if r > 0.09:
			if not _smoothed_valid or _smoothed_stick.distance_to(q) > 0.95:
				_smoothed_stick = q
				_smoothed_valid = true
			else:
				_smoothed_stick += (q - _smoothed_stick) * mix
			if stroke_points.is_empty() or _smoothed_stick.distance_to(stroke_points[stroke_points.size() - 1]) > 0.045:
				_add_stick_point(_smoothed_stick)
	else:
		if not stroke_points.is_empty() and stroke_points[stroke_points.size() - 1].length() > 0.15:
			_add_stick_point(Vector2.ZERO)
		_smoothed_valid = false

func _switch_mode(gs: Node) -> void:
	var before: String = gs.mode
	var am := _get_audio()
	if gs.toggle_mode() != before and am != null and am.has_method("play_mode_switch"):
		am.play_mode_switch(gs.mode)

func _switch_rule(gs: Node, dir: int) -> void:
	var before: String = gs.active_rule
	var am := _get_audio()
	if gs.cycle_rule(dir) != before and am != null and am.has_method("play_rule_switch"):
		am.play_rule_switch(gs.active_rule)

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
		shape_lbl.position = Vector3(0.0, 1.66, 0.25)
		shape_lbl.visible = false
		add_child(shape_lbl)
	if preview == null:
		return
	if not is_drawing or stroke_points.is_empty():
		if is_drawing:
			ink_color = Color(0.28, 0.95, 1.0)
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

	ink_color = ribbon_col
	# Drawn ink (GDD: white core, coloured outer glow) with a pen tip on the newest point.
	var core := preview.get_node_or_null("Core") as MeshInstance3D
	if core == null:
		core = MeshInstance3D.new()
		core.name = "Core"
		core.material_override = _ink_material()
		core.material_override.albedo_color = Color(1.0, 1.0, 0.97)
		core.material_override.emission = Color(1.0, 1.0, 0.97)
		preview.add_child(core)
		preview.material_override = _ink_material()
	var mat := preview.material_override as StandardMaterial3D
	mat.albedo_color = ribbon_col
	mat.emission = ribbon_col
	mat.emission_energy_multiplier = (2.4 if ready_fresh else 1.6) * (1.5 if focus.active else 1.0)
	var pts := _preview_points()
	preview.mesh = _ink_ribbon(pts, (0.075 if ready_fresh else 0.058) * (1.25 if focus.active else 1.0), 0.115, 0.14)
	core.mesh = _ink_ribbon(pts, 0.026, 0.055, 0.16)
	_update_aim_arrow(preview, shape_info if stype == "raw" else {}, ribbon_col)

	if shape_lbl != null:
		if ready_fresh:
			var badge := "✦ " if is_raw_mode else ("◆ " if stype == "line" else ("◗ " if stype == "crescent" else ("◎ " if stype == "circle" else "⌒ ")))
			shape_lbl.text = "%s%s · FRESH" % [badge, str(shape_info.get("name", stype)).to_upper()]
			shape_lbl.modulate = ribbon_col
			shape_lbl.visible = true
		else:
			shape_lbl.visible = false

## Raw only: a small arrow ahead of the ink showing where the shape will fly.
func _update_aim_arrow(preview: MeshInstance3D, shape: Dictionary, col: Color) -> void:
	var d: Vector2 = shape.get("dir", Vector2.ZERO)
	if d == Vector2.ZERO:
		d = Vector2(facing, 0.0)
	# Just past the ink. In Focus the shape is aimed later, so there is nothing to show yet.
	_place_aim_arrow(preview, "Aim", not shape.is_empty() and not focus.active, Vector2(d.x, -d.y), Vector3(facing * 0.80, 0.70, 0.2), 0.90, col)

func _place_aim_arrow(parent: Node3D, arrow_name: String, on: bool, out: Vector2, origin: Vector3, reach: float, col: Color) -> void:
	var arrow := parent.get_node_or_null(arrow_name) as MeshInstance3D
	if arrow == null:
		if not on:
			return
		arrow = MeshInstance3D.new()
		arrow.name = arrow_name
		arrow.material_override = _ink_material()
		var im := ImmediateMesh.new()
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for v in [Vector2(0.20, 0), Vector2(-0.10, 0.15), Vector2(-0.03, 0), Vector2(0.20, 0), Vector2(-0.03, 0), Vector2(-0.10, -0.15)]:
			im.surface_add_vertex(Vector3(v.x, v.y, 0))
		im.surface_end()
		arrow.mesh = im
		parent.add_child(arrow)
	arrow.visible = on
	if not on:
		return
	arrow.position = origin + Vector3(out.x, out.y, 0.0) * reach
	arrow.rotation.z = out.angle()
	(arrow.material_override as StandardMaterial3D).albedo_color = col.lightened(0.45)
	(arrow.material_override as StandardMaterial3D).emission = col.lightened(0.45)

## Both sides visible: a ribbon's facing flips with the stroke direction.
func _ink_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	return m

## Stroke in player space, beside Crescent. The stick draws around its own centre; a mouse stroke
## starts at zero, so it is centred on what has been drawn. Always kept above his feet.
func _preview_points() -> PackedVector2Array:
	const SIZE := 0.62
	var lo := stroke_points[0]
	var hi := lo
	for q in stroke_points:
		lo = lo.min(q)
		hi = hi.max(q)
	var mid := (lo + hi) * 0.5 if is_mouse_drawing else Vector2.ZERO
	var base_y := maxf(0.62, 0.16 + (hi.y - mid.y) * SIZE)
	var out := PackedVector2Array()
	for q in stroke_points:
		out.append(Vector2(facing * 0.80 + (q.x - mid.x) * SIZE, base_y - (q.y - mid.y) * SIZE))
	return out

func _ink_ribbon(pts: PackedVector2Array, half_width: float, tip: float, z: float) -> ImmediateMesh:
	var im := ImmediateMesh.new()
	var n := pts.size()
	if n >= 2:
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var tangent := Vector2.RIGHT
		for i in n:
			var d := pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]
			if d.length_squared() > 0.000001:
				tangent = d.normalized()
			# Thin where the stroke began, full width at the pen.
			var w := half_width * lerpf(0.45, 1.0, minf(1.0, 3.0 * float(i) / float(n - 1)))
			var perp := Vector2(-tangent.y, tangent.x) * w
			im.surface_add_vertex(Vector3(pts[i].x + perp.x, pts[i].y + perp.y, z))
			im.surface_add_vertex(Vector3(pts[i].x - perp.x, pts[i].y - perp.y, z))
		im.surface_end()
	var c := pts[n - 1]
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 10:
		var a0 := TAU * k / 10.0
		var a1 := TAU * (k + 1) / 10.0
		im.surface_add_vertex(Vector3(c.x, c.y, z + 0.01))
		im.surface_add_vertex(Vector3(c.x + cos(a0) * tip, c.y + sin(a0) * tip, z + 0.01))
		im.surface_add_vertex(Vector3(c.x + cos(a1) * tip, c.y + sin(a1) * tip, z + 0.01))
	im.surface_end()
	return im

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
	# Classic: Afterimage and Split need Fresh Ink. Focus schemes: every shot, behind a tuning flag.
	var rules_apply: bool = is_fresh or (uses_focus() and cfg.focus_rules_on_repeats)
	var use_afterimage: bool = (gs != null and bool(gs.afterimage_unlocked) and active_rule == "afterimage" and rules_apply)
	var use_split: bool = (gs != null and bool(gs.split_unlocked) and active_rule == "split" and rules_apply)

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
		bridge.hit_enemy.connect(_on_construct_hit_enemy)
		bridge.rise(CombatResolverScript.calc_attack_damage(float(cfg.bridge_damage), is_fresh, cfg), is_fresh, global_position.y)
		_set_anim("Spell_Simple_Shoot")
		return

	var c := EnergyConstructScript.new()
	var returning: bool = shape.get("returning", stype == "crescent" and float(shape.get("turn", 0.0)) < 0.0)
	var aimed: bool = shape.get("aimed", false)   # Focus schemes: any angle, crescents included
	var base_dmg := float(cfg.line_damage)
	match stype:
		"crescent":
			base_dmg = float(cfg.return_damage if returning else cfg.crescent_damage)
		"circle":
			base_dmg = float(cfg.ring_damage)
			if shape.get("is_raw", false):   # a Raw ring's price follows its size, so its power does too
				base_dmg *= clampf(float(shape.get("cost", cfg.ring_cost)) / float(cfg.ring_cost), 0.68, 1.35)
		"raw":
			base_dmg = cfg.raw_damage_base + float(shape.get("cost", 15)) * cfg.raw_damage_per_energy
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

	var d: Vector2 = shape.get("dir", Vector2(facing, 0.0)) if stype in ["line", "raw"] or aimed else Vector2(facing, 0.0)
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
		"speed": cfg.line_speed if stype == "line" or shape.get("straight", false) else cfg.crescent_speed,
		"damage": final_dmg,
		"is_fresh": is_fresh,
		"returning": returning,
		"preserve_dir_y": aimed,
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
		echo_params["rule_tag"] = "afterimage"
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
		_set_anim("Run")
	else:
		_set_anim("Idle_A")

func _set_anim(anim_name: String) -> void:
	if _current_anim == anim_name:
		return
	_current_anim = anim_name
	animation_state_changed.emit(anim_name)
