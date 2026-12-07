extends CanvasLayer

## Live Pause & Accessibility Menu (Esc / Start).
## Persists accessibility & audio preferences immediately via SaveManager.

var restart_scene_path: String = ""
var is_open: bool = false

var _panel: PanelContainer = null
var _resume_btn: Button = null
var _flashes_chk: CheckButton = null
var _shake_chk: CheckButton = null
var _haptics_chk: CheckButton = null
var _inf_energy_chk: CheckButton = null
var _mode_btn: Button = null
var _sfx_btn: Button = null
var _music_btn: Button = null

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	visible = false

func _unhandled_input(event: InputEvent) -> void:
	var is_esc: bool = (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE)
	if event.is_action_pressed("pause") or is_esc:
		if not is_open:
			var parent := get_parent()
			if parent != null:
				var vic := parent.get_node_or_null("VictoryOverlay") as CanvasLayer
				if vic != null and vic.visible:
					return
				var p := parent.get_node_or_null("CrescentPlayer")
				if is_esc and p != null and "is_drawing" in p and bool(p.is_drawing):
					return
		toggle_pause()
		if is_inside_tree() and get_viewport() != null:
			get_viewport().set_input_as_handled()

func toggle_pause() -> void:
	if is_open:
		close_menu()
	else:
		open_menu()

func open_menu() -> void:
	var parent := get_parent()
	if parent != null:
		var p := parent.get_node_or_null("CrescentPlayer")
		if p != null and p.has_method("cancel_active_draw"):
			p.cancel_active_draw()
	is_open = true
	visible = true
	_sync_from_state()
	if is_inside_tree():
		get_tree().paused = true
	if _resume_btn != null and _resume_btn.is_inside_tree():
		_resume_btn.grab_focus()

func close_menu() -> void:
	is_open = false
	visible = false
	if is_inside_tree():
		get_tree().paused = false

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.06, 0.12, 0.72)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(440, 420)
	center.add_child(_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_panel.add_child(vb)

	var heading := Label.new()
	heading.text = "PAUSED · ACCESSIBILITY & AUDIO"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(heading)

	_resume_btn = Button.new()
	_resume_btn.text = "Resume"
	_resume_btn.pressed.connect(close_menu)
	vb.add_child(_resume_btn)

	var restart_btn := Button.new()
	restart_btn.text = "Restart Stage"
	restart_btn.pressed.connect(_on_restart)
	vb.add_child(restart_btn)

	_mode_btn = Button.new()
	_mode_btn.pressed.connect(_on_toggle_mode)
	vb.add_child(_mode_btn)

	_flashes_chk = CheckButton.new()
	_flashes_chk.text = "Reduce Flashes"
	_flashes_chk.toggled.connect(func(v: bool): _set_gs_prop("reduce_flashes", v))
	vb.add_child(_flashes_chk)

	_shake_chk = CheckButton.new()
	_shake_chk.text = "Reduce Camera Shake"
	_shake_chk.toggled.connect(func(v: bool): _set_gs_prop("reduce_shake", v))
	vb.add_child(_shake_chk)

	_haptics_chk = CheckButton.new()
	_haptics_chk.text = "Controller Haptics"
	_haptics_chk.toggled.connect(func(v: bool): _set_gs_prop("haptics_enabled", v))
	vb.add_child(_haptics_chk)

	_inf_energy_chk = CheckButton.new()
	_inf_energy_chk.text = "Assist: Infinite Energy"
	_inf_energy_chk.toggled.connect(func(v: bool): _set_gs_prop("infinite_energy", v))
	vb.add_child(_inf_energy_chk)

	_sfx_btn = Button.new()
	_sfx_btn.pressed.connect(_on_cycle_sfx)
	vb.add_child(_sfx_btn)

	_music_btn = Button.new()
	_music_btn.pressed.connect(_on_cycle_music)
	vb.add_child(_music_btn)

	var hub_btn := Button.new()
	hub_btn.text = "Return to District Select"
	hub_btn.pressed.connect(_on_hub)
	vb.add_child(hub_btn)

func _sync_from_state() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	if _flashes_chk != null:
		_flashes_chk.set_pressed_no_signal(bool(gs.reduce_flashes))
	if _shake_chk != null:
		_shake_chk.set_pressed_no_signal(bool(gs.reduce_shake))
	if _haptics_chk != null:
		_haptics_chk.set_pressed_no_signal(bool(gs.haptics_enabled))
	if _inf_energy_chk != null:
		_inf_energy_chk.set_pressed_no_signal(bool(gs.infinite_energy))
	if _mode_btn != null:
		_mode_btn.text = "Input Mode: %s (Click to Toggle)" % str(gs.mode).to_upper()
	if _sfx_btn != null:
		_sfx_btn.text = "SFX Volume: %d%%" % int(round(float(gs.sfx_volume) * 100.0))
	if _music_btn != null:
		_music_btn.text = "Music Volume: %d%%" % int(round(float(gs.music_volume) * 100.0))

func _set_gs_prop(prop: String, val: Variant) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	gs.set(prop, val)
	_persist()

func _on_toggle_mode() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.toggle_mode()
		_persist()
		_sync_from_state()

func _on_cycle_sfx() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	var steps: Array[float] = [0.0, 0.4, 0.8, 1.0]
	var cur := float(gs.sfx_volume)
	var next_v := 0.8
	for i in range(steps.size()):
		if absf(cur - steps[i]) < 0.08:
			next_v = steps[(i + 1) % steps.size()]
			break
	gs.sfx_volume = next_v
	_persist()
	_sync_from_state()

func _on_cycle_music() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	var steps: Array[float] = [0.0, 0.25, 0.45, 0.75]
	var cur := float(gs.music_volume)
	var next_v := 0.45
	for i in range(steps.size()):
		if absf(cur - steps[i]) < 0.08:
			next_v = steps[(i + 1) % steps.size()]
			break
	gs.music_volume = next_v
	_persist()
	_sync_from_state()

func _persist() -> void:
	var gs := get_node_or_null("/root/GameState")
	var sm := get_node_or_null("/root/SaveManager")
	if gs != null and sm != null:
		sm.save_state(gs)
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("_apply_volumes"):
		am._apply_volumes()

func _on_restart() -> void:
	close_menu()
	if restart_scene_path != "" and is_inside_tree():
		get_tree().change_scene_to_file(restart_scene_path)
	elif is_inside_tree():
		get_tree().reload_current_scene()

func _on_hub() -> void:
	close_menu()
	if is_inside_tree():
		var gs := get_node_or_null("/root/GameState")
		var target := "res://scenes/ui/ModesHub.tscn" if (gs != null and "run_mode" in gs and str(gs.run_mode) != "story") else "res://scenes/ui/DistrictSelect.tscn"
		get_tree().change_scene_to_file(target)
