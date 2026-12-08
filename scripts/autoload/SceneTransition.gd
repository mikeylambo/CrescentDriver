extends Node

## Pillar 3 — Kinetic Diagonal Curtain Scene Transition + WebGL 2 Shader Pre-Warmer + Input Device Tracker.

signal input_device_changed(device_type: String)

const TOON_SHADER := preload("res://scripts/visual/ToonShader.gdshader")

var is_transitioning: bool = false
var last_input_device: String = "keyboard" # "keyboard" | "playstation" | "xbox"
var shaders_prewarmed: bool = false

var _layer: CanvasLayer = null
var _curtain: ColorRect = null
var _stripe: ColorRect = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer = CanvasLayer.new()
	_layer.name = "KineticTransitionLayer"
	_layer.layer = 30
	add_child(_layer)

	_curtain = ColorRect.new()
	_curtain.name = "Curtain"
	_curtain.color = Color(0.04, 0.08, 0.16, 1.0)
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.visible = false
	_layer.add_child(_curtain)

	_stripe = ColorRect.new()
	_stripe.name = "AccentStripe"
	_stripe.color = Color(0.24, 0.92, 1.0, 0.95)
	_stripe.custom_minimum_size = Vector2(18, 720)
	_stripe.anchor_top = 0.0
	_stripe.anchor_bottom = 1.0
	_stripe.offset_left = 0.0
	_stripe.offset_right = 18.0
	_stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.add_child(_stripe)

	prewarm_shaders()

func prewarm_shaders() -> void:
	if shaders_prewarmed:
		return
	# Pre-instantiate ToonShader & StandardMaterial3D once at boot to avoid first-cast WebGL 2 compile stutter
	var mat := ShaderMaterial.new()
	mat.shader = TOON_SHADER
	mat.set_shader_parameter("albedo_color", Color.WHITE)
	var std := StandardMaterial3D.new()
	std.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	std.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shaders_prewarmed = true

func _input(event: InputEvent) -> void:
	var next_dev := last_input_device
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.35):
		var jname := Input.get_joy_name(event.device).to_lower()
		if "sony" in jname or "dualshock" in jname or "dualsense" in jname or "ps4" in jname or "ps5" in jname or "wireless controller" in jname:
			next_dev = "playstation"
		else:
			next_dev = "xbox"
	elif event is InputEventKey or event is InputEventMouseButton:
		next_dev = "keyboard"
	if next_dev != last_input_device:
		last_input_device = next_dev
		input_device_changed.emit(next_dev)

func change_scene(scene_path: String) -> void:
	if not is_inside_tree() or scene_path == "":
		return
	if is_transitioning:
		return
	var gs := get_node_or_null("/root/GameState")
	if gs != null and "reduce_flashes" in gs and bool(gs.reduce_flashes):
		get_tree().change_scene_to_file(scene_path)
		return
	is_transitioning = true
	_run_wipe(scene_path)

func _run_wipe(scene_path: String) -> void:
	if _curtain == null or not is_inside_tree():
		is_transitioning = false
		return
	var vp_w := get_viewport().get_visible_rect().size.x
	if vp_w <= 10.0:
		vp_w = 1280.0
	_curtain.visible = true
	_curtain.position.x = -vp_w
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_curtain, "position:x", 0.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tw.finished
	if is_inside_tree():
		get_tree().paused = false
		get_tree().change_scene_to_file(scene_path)
	var tw2 := create_tween()
	tw2.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw2.tween_property(_curtain, "position:x", vp_w + 24.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw2.finished
	if is_instance_valid(_curtain):
		_curtain.visible = false
		_curtain.position.x = 0.0
	is_transitioning = false
