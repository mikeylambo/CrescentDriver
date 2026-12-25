extends Node

## Impact Juice Autoload: Real-time Hitstop, Camera Shake, Screen Flash, Kinetic Sparks & Floating Popups.
## Fully gated by GameState.reduce_flashes and GameState.reduce_shake accessibility settings.

const ImpactVFXScript = preload("res://scripts/visual/ImpactVFX.gd")
const FloatingTextScript = preload("res://scripts/visual/FloatingText.gd")

var _hitstop_end_usec: int = 0
var _hitstop_active: bool = false

var _shake_timer: float = 0.0
var _shake_duration: float = 0.0
var _shake_intensity: float = 0.0
var _shake_seed: int = 42

## Directional camera kick: an offset along the hit direction that springs back (reads as weight,
## where random shake reads as noise). Summed with shake.
var _kick := Vector2.ZERO
const KICK_DECAY := 18.0

var _flash_layer: CanvasLayer = null
var _flash_rect: ColorRect = null
var _flash_timer: float = 0.0
var _flash_duration: float = 0.0
var _flash_color: Color = Color.WHITE
var _flash_max_alpha: float = 0.0

var last_event: String = ""
var hitstop_count: int = 0
var shake_count: int = 0
var flash_count: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_flash_layer = CanvasLayer.new()
	_flash_layer.name = "JuiceFlashLayer"
	_flash_layer.layer = 18
	add_child(_flash_layer)
	_flash_rect = ColorRect.new()
	_flash_rect.name = "FlashRect"
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	_flash_rect.visible = false
	_flash_layer.add_child(_flash_rect)

func _exit_tree() -> void:
	if _hitstop_active:
		_set_hitstop(false)

func _set_hitstop(on: bool) -> void:
	_hitstop_active = on
	var tc := get_node_or_null("/root/TimeControl")
	if tc != null:
		tc.set_hitstop(on)

func _get_gs() -> Node:
	return get_node_or_null("/root/GameState") if is_inside_tree() else null

func _process(delta: float) -> void:
	# 1. Real-time wall-clock hitstop recovery (immune to time_scale & pause)
	if _hitstop_active:
		if Time.get_ticks_usec() >= _hitstop_end_usec:
			_set_hitstop(false)

	var real_dt := delta / maxf(0.05, Engine.time_scale)

	# 2. Camera shake + directional kick
	var shake_off := Vector2.ZERO
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - real_dt)
		if _shake_timer > 0.0:
			var falloff := _shake_timer / maxf(0.01, _shake_duration)
			_shake_seed = (_shake_seed * 1103515245 + 12345) & 0x7fffffff
			var rx := (float(_shake_seed & 0xFFFF) / 32767.5) - 1.0
			_shake_seed = (_shake_seed * 1103515245 + 12345) & 0x7fffffff
			var ry := (float(_shake_seed & 0xFFFF) / 32767.5) - 1.0
			shake_off = Vector2(rx, ry) * _shake_intensity * falloff
	_kick = _kick.lerp(Vector2.ZERO, clampf(real_dt * KICK_DECAY, 0.0, 1.0))
	if _kick.length() < 0.002:
		_kick = Vector2.ZERO
	var cam := get_viewport().get_camera_3d() if is_inside_tree() and get_viewport() != null else null
	if cam != null and (shake_off != Vector2.ZERO or _kick != Vector2.ZERO or cam.h_offset != 0.0 or cam.v_offset != 0.0):
		cam.h_offset = shake_off.x + _kick.x
		cam.v_offset = shake_off.y + _kick.y

	# 3. Screen flash decay
	if _flash_timer > 0.0 and _flash_rect != null:
		_flash_timer = maxf(0.0, _flash_timer - real_dt)
		if _flash_timer <= 0.0:
			_flash_rect.visible = false
			_flash_rect.color.a = 0.0
		else:
			var t := _flash_timer / maxf(0.01, _flash_duration)
			_flash_rect.color = Color(_flash_color.r, _flash_color.g, _flash_color.b, _flash_max_alpha * t)

func trigger_hitstop(duration_sec: float) -> void:
	var clamped := clampf(duration_sec, 0.015, 0.16)
	hitstop_count += 1
	var target_end := Time.get_ticks_usec() + int(clamped * 1000000.0)
	if target_end > _hitstop_end_usec:
		_hitstop_end_usec = target_end
	if is_inside_tree() and not get_tree().paused:
		_set_hitstop(true)

func trigger_shake(intensity: float, duration: float = 0.16) -> void:
	var gs := _get_gs()
	if gs != null and "reduce_shake" in gs and bool(gs.reduce_shake):
		intensity *= 0.20
		if intensity < 0.02:
			return
	shake_count += 1
	_shake_intensity = maxf(_shake_intensity, intensity)
	_shake_duration = maxf(0.05, duration)
	_shake_timer = maxf(_shake_timer, _shake_duration)

func trigger_kick(dir: Vector2, amount: float) -> void:
	var gs := _get_gs()
	if gs != null and "reduce_shake" in gs and bool(gs.reduce_shake):
		amount *= 0.25
	if dir.length_squared() < 0.0001:
		return
	_kick += dir.normalized() * amount

func trigger_flash(color: Color, alpha: float = 0.22, duration: float = 0.14) -> void:
	var gs := _get_gs()
	if gs != null and "reduce_flashes" in gs and bool(gs.reduce_flashes):
		return
	flash_count += 1
	_flash_color = color
	_flash_max_alpha = clampf(alpha, 0.0, 0.45)
	_flash_duration = maxf(0.04, duration)
	_flash_timer = _flash_duration
	if _flash_rect != null:
		_flash_rect.color = Color(color.r, color.g, color.b, _flash_max_alpha)
		_flash_rect.visible = true

func spawn_vfx(world_pos: Vector3, color: Color, max_scale: float = 1.6, duration: float = 0.30, shards: int = 8) -> void:
	if not is_inside_tree() or get_tree().current_scene == null:
		return
	var vfx: Node3D = ImpactVFXScript.new()
	get_tree().current_scene.add_child(vfx)
	vfx.global_position = Vector3(world_pos.x, world_pos.y, 0.15)
	vfx.setup(color, max_scale, duration, shards)

func spawn_callout(world_pos: Vector3, text_str: String, color: Color, scale_mult: float = 1.0) -> void:
	if not is_inside_tree() or get_tree().current_scene == null:
		return
	var lbl: Label3D = FloatingTextScript.new()
	get_tree().current_scene.add_child(lbl)
	lbl.global_position = Vector3(world_pos.x, world_pos.y + 0.55, 0.35)
	lbl.setup(text_str, color, scale_mult)

# --- High-level Semantic Juice Triggers ---

func on_boost(world_pos: Vector3) -> void:
	last_event = "boost"
	trigger_shake(0.06, 0.10)
	spawn_vfx(world_pos + Vector3(0.0, 0.42, 0.0), Color(0.28, 0.95, 1.0), 1.15, 0.22, 6)

## Hit-stop scales with weight: quick-cast < Fresh Ink / Raw < KO. Fresh Ink also kicks harder and
## throws more shards, so the craft bonus (+25% damage) is felt, not just read.
func on_impact(world_pos: Vector3, damage: int, is_fresh: bool, is_raw: bool = false, tag: String = "", hit_dir: Vector2 = Vector2.ZERO) -> void:
	last_event = "impact_fresh" if is_fresh else "impact_quick"
	var ko := tag.begins_with("KO")
	var heavy := is_fresh or is_raw
	var col := Color(1.0, 0.84, 0.22) if is_fresh else Color(0.32, 0.92, 1.0)
	if is_raw:
		col = Color(0.76, 0.48, 1.0)
	var stop := (0.055 if heavy else 0.032) + clampf(float(damage - 20) * 0.0008, 0.0, 0.02)
	if ko:
		stop += 0.03
		last_event = "impact_ko"
	trigger_hitstop(stop)
	trigger_shake(0.10 if heavy else 0.05, 0.12)
	trigger_kick(hit_dir, (0.10 if heavy else 0.05) + (0.06 if ko else 0.0))
	spawn_vfx(world_pos, col, 1.65 if is_fresh else 1.20, 0.28, 8 if is_fresh else 5)
	if ko:
		# KO finish: a white burst under the coloured one, so a kill reads as distinct from a hit.
		spawn_vfx(world_pos, Color(1, 1, 1), 2.4, 0.36, 12)
	var label_txt := "-%d%s" % [damage, (" FRESH!" if is_fresh else "")]
	if tag != "":
		label_txt = "%s  -%d" % [tag, damage]
	spawn_callout(world_pos, label_txt, col, (1.12 if is_fresh else 0.92) * (1.2 if ko else 1.0))

## Directional shield caught the hit: grey sparks, a short clank and a BLOCKED tag.
func on_block(world_pos: Vector3) -> void:
	last_event = "block"
	trigger_hitstop(0.02)
	trigger_shake(0.04, 0.08)
	spawn_vfx(world_pos, Color(0.78, 0.84, 0.95), 1.0, 0.2, 6)
	spawn_callout(world_pos, "BLOCKED", Color(0.78, 0.84, 0.95), 0.85)
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_shield_clank"):
		am.play_shield_clank()

func on_parry(world_pos: Vector3) -> void:
	last_event = "parry"
	trigger_hitstop(0.075)
	trigger_shake(0.20, 0.18)
	trigger_flash(Color(0.45, 0.96, 1.0), 0.24, 0.18)
	spawn_vfx(world_pos + Vector3(0.0, 0.48, 0.0), Color(1.0, 0.90, 0.35), 2.3, 0.36, 12)
	spawn_callout(world_pos + Vector3(0.0, 0.35, 0.0), "PARRY! +15", Color(1.0, 0.92, 0.38), 1.25)

func on_radial_burst(world_pos: Vector3) -> void:
	last_event = "radial_burst"
	trigger_shake(0.16, 0.16)
	spawn_vfx(world_pos + Vector3(0.0, 0.48, 0.0), Color(0.28, 0.95, 1.0), 2.6, 0.34, 12)

func on_player_hurt(world_pos: Vector3, amount: int) -> void:
	last_event = "player_hurt"
	trigger_hitstop(0.045)
	trigger_shake(0.22, 0.20)
	trigger_flash(Color(0.95, 0.18, 0.26), 0.26, 0.16)
	spawn_callout(world_pos + Vector3(0.0, 0.50, 0.0), "-%d" % amount, Color(1.0, 0.32, 0.36), 1.05)

func on_boss_phase_break(world_pos: Vector3, accent_color: Color = Color(1.0, 0.72, 0.15)) -> void:
	last_event = "boss_phase_break"
	trigger_hitstop(0.105)
	trigger_shake(0.30, 0.28)
	trigger_flash(accent_color, 0.28, 0.24)
	spawn_vfx(world_pos, accent_color, 3.0, 0.42, 14)
	spawn_callout(world_pos + Vector3(0.0, 0.60, 0.0), "PHASE 2!", accent_color, 1.35)

func on_dawn_break(world_pos: Vector3) -> void:
	last_event = "dawn_break"
	trigger_shake(0.22, 0.32)
	trigger_flash(Color(1.0, 0.94, 0.70), 0.38, 0.45)
	spawn_vfx(world_pos, Color(1.0, 0.88, 0.42), 3.6, 0.50, 16)
	spawn_callout(world_pos + Vector3(0.0, 0.50, 0.0), "DAWN RESTORED!", Color(1.0, 0.94, 0.58), 1.45)
