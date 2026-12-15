extends CanvasLayer

## Pillar 3 & 9 — Bespoke Kinetic Pause, Accessibility, Difficulty & Key Remapping Menu (Esc / Start).
## Persists all settings immediately to the active Save Slot via SaveManager.

const KineticThemeScript = preload("res://scripts/ui/KineticTheme.gd")
const MenuKit := preload("res://scripts/ui/MenuKit.gd")
const InputTesterScript := preload("res://scripts/ui/InputTester.gd")
var _tester: PanelContainer = null

var restart_scene_path: String = ""
var is_open: bool = false
var _rebinding_action: String = ""

var _panel: PanelContainer = null
var _resume_btn: Button = null
var _flashes_chk: CheckButton = null
var _shake_chk: CheckButton = null
var _haptics_chk: CheckButton = null
var _cb_chk: CheckButton = null
var _calm_chk: CheckButton = null
var _controls_box: VBoxContainer = null
const PromptsScript = preload("res://scripts/ui/ButtonPrompts.gd")
const CONTROL_ROWS := [["move_right", "Move"], ["jump", "Jump"], ["boost", "Boost (8-way, free)"], ["draw_trigger", "Draw a shape"], ["cancel_draw", "Cancel drawing"], ["guard", "Tap: Parry · Hold: Guard"], ["rule_prev", "Previous rule"], ["rule_next", "Next rule"], ["construct_modifier", "Overdrive"], ["toggle_mode", "Hybrid / Raw mode"]]
var _inf_energy_chk: CheckButton = null
var _mode_btn: Button = null
var _diff_btn: Button = null
var _assist_btn: Button = null
var _deadzone_btn: Button = null
var _sfx_btn: Button = null
var _music_btn: Button = null
var _rebind_btns: Dictionary = {}
var _pad_btns: Dictionary = {}
var _pad_rebinding: String = ""
const PAD_LABELS := {"jump": "Jump", "boost": "Boost", "guard": "Parry / Guard", "cancel_draw": "Cancel drawing",
	"construct_modifier": "Overdrive", "rule_prev": "Previous rule", "rule_next": "Next rule", "toggle_mode": "Hybrid / Raw"}
const PS_NAMES := {0: "Cross", 1: "Circle", 2: "Square", 3: "Triangle", 4: "Share", 5: "PS", 6: "Options", 7: "L3", 8: "R3",
	9: "L1", 10: "R1", 11: "D-Pad Up", 12: "D-Pad Down", 13: "D-Pad Left", 14: "D-Pad Right", 15: "Touchpad"}
const XB_NAMES := {0: "A", 1: "B", 2: "X", 3: "Y", 4: "View", 5: "Guide", 6: "Menu", 7: "LS", 8: "RS",
	9: "LB", 10: "RB", 11: "D-Pad Up", 12: "D-Pad Down", 13: "D-Pad Left", 14: "D-Pad Right", 15: "Share"}

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	visible = false

func _input(event: InputEvent) -> void:
	# Pad rebinding grabs the next face/shoulder/d-pad press before the menu can act on it.
	if not is_open or _pad_rebinding == "":
		return
	if event is InputEventJoypadButton and event.pressed:
		var btn := (event as InputEventJoypadButton).button_index
		if btn != JOY_BUTTON_START:  # Start/Options stays pause; pressing it cancels
			var gs := get_node_or_null("/root/GameState")
			if gs != null and gs.has_method("rebind_action_pad"):
				gs.rebind_action_pad(_pad_rebinding, btn)
				_persist()
		var done := _pad_rebinding
		_pad_rebinding = ""
		_sync_from_state()
		get_viewport().set_input_as_handled()
		if _pad_btns.has(done):
			(_pad_btns[done] as Button).call_deferred("grab_focus")
	elif event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		_pad_rebinding = ""
		_sync_from_state()
		get_viewport().set_input_as_handled()

func _start_pad_rebind(action_name: String) -> void:
	_pad_rebinding = action_name
	_sync_from_state()

func pad_button_name(btn: int) -> String:
	if btn < 0:
		return "Trigger"
	var names: Dictionary = PS_NAMES if PromptsScript.device() == "playstation" else XB_NAMES
	return str(names.get(btn, "Button %d" % btn))

func _unhandled_input(event: InputEvent) -> void:
	# Capture key press while live-rebinding an action
	if is_open and _rebinding_action != "" and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode != KEY_ESCAPE:
			var gs := get_node_or_null("/root/GameState")
			if gs != null and gs.has_method("rebind_action_key"):
				gs.rebind_action_key(_rebinding_action, event.keycode)
				_persist()
		_rebinding_action = ""
		_sync_from_state()
		if is_inside_tree() and get_viewport() != null:
			get_viewport().set_input_as_handled()
		return

	if is_open and _tester != null and _tester.visible:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
			MenuKit.sfx(self, "ui_back")
			_close_tester()
			get_viewport().set_input_as_handled()
		return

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
	_rebinding_action = ""
	is_open = true
	visible = true
	_sync_from_state()
	if is_inside_tree():
		get_tree().paused = true
	if _resume_btn != null and _resume_btn.is_inside_tree():
		_resume_btn.grab_focus()
	if _panel != null and _panel.is_inside_tree():
		MenuKit.sfx(self, "ui_confirm")
		_panel.pivot_offset = _panel.size * 0.5
		_panel.scale = Vector2(0.94, 0.94)
		_panel.modulate.a = 0.0
		var tw := _panel.create_tween().set_parallel()
		tw.tween_property(_panel, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_panel, "modulate:a", 1.0, 0.10)

func close_menu() -> void:
	_pad_rebinding = ""
	if is_open:
		MenuKit.sfx(self, "ui_back")
	if _tester != null:
		_tester.visible = false
		_panel.visible = true
	_rebinding_action = ""
	is_open = false
	visible = false
	if is_inside_tree():
		get_tree().paused = false

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.05, 0.11, 0.78)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.theme = KineticThemeScript.build_theme()
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(540, 580)
	center.add_child(_panel)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(500, 540)
	_panel.add_child(scroll)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 6)
	scroll.add_child(vb)

	vb.add_child(MenuKit.make_heading("PAUSED", 44))

	var top_row := GridContainer.new()  # 2x2: Resume / Retry Arena / Restart Stage / Return to Hub
	top_row.columns = 2
	top_row.add_theme_constant_override("h_separation", 8)
	top_row.add_theme_constant_override("v_separation", 6)
	vb.add_child(top_row)

	_resume_btn = Button.new()
	_resume_btn.text = "Resume"
	_resume_btn.pressed.connect(close_menu)
	_resume_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(_resume_btn)

	var retry_btn := Button.new()
	retry_btn.name = "RetryArenaBtn"
	retry_btn.text = "Retry Arena"
	retry_btn.pressed.connect(_on_retry_arena)
	retry_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(retry_btn)

	var restart_btn := Button.new()
	restart_btn.text = "Restart Stage"
	restart_btn.pressed.connect(_on_restart)
	restart_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(restart_btn)

	var hub_btn := Button.new()
	hub_btn.text = "Return to Hub"
	hub_btn.pressed.connect(_on_hub)
	hub_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(hub_btn)

	_diff_btn = Button.new()
	_diff_btn.pressed.connect(_on_cycle_difficulty)
	vb.add_child(_diff_btn)

	_mode_btn = Button.new()
	_mode_btn.pressed.connect(_on_toggle_mode)
	vb.add_child(_mode_btn)

	_assist_btn = Button.new()
	_assist_btn.pressed.connect(_on_cycle_assist)
	vb.add_child(_assist_btn)

	_deadzone_btn = Button.new()
	_deadzone_btn.pressed.connect(_on_cycle_deadzone)
	vb.add_child(_deadzone_btn)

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

	_calm_chk = CheckButton.new()
	_calm_chk.text = "Calm Backdrop"
	_calm_chk.toggled.connect(func(v: bool): _set_gs_prop("calm_backdrop", v))
	vb.add_child(_calm_chk)

	_cb_chk = CheckButton.new()
	_cb_chk.text = "Colorblind Warning Shapes"
	_cb_chk.toggled.connect(func(v: bool): _set_gs_prop("colorblind_shapes", v))
	vb.add_child(_cb_chk)

	_inf_energy_chk = CheckButton.new()
	_inf_energy_chk.text = "Infinite Energy (Assist)"
	_inf_energy_chk.toggled.connect(func(v: bool): _set_gs_prop("infinite_energy", v))
	vb.add_child(_inf_energy_chk)

	var audio_row := HBoxContainer.new()
	audio_row.alignment = BoxContainer.ALIGNMENT_CENTER
	audio_row.add_theme_constant_override("separation", 8)
	vb.add_child(audio_row)

	_sfx_btn = Button.new()
	_sfx_btn.pressed.connect(_on_cycle_sfx)
	audio_row.add_child(_sfx_btn)

	_music_btn = Button.new()
	_music_btn.pressed.connect(_on_cycle_music)
	audio_row.add_child(_music_btn)

	var ctl_lbl := Label.new()
	ctl_lbl.text = "CONTROLS"
	ctl_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ctl_lbl.modulate = Color(1.0, 0.84, 0.34)
	vb.add_child(ctl_lbl)
	_controls_box = VBoxContainer.new()
	_controls_box.add_theme_constant_override("separation", 2)
	vb.add_child(_controls_box)

	var replay := Button.new()
	replay.text = "Replay Button Prompts"
	replay.pressed.connect(_on_replay_prompts)
	vb.add_child(replay)

	var kb_lbl := Label.new()
	kb_lbl.text = "KEYBOARD REMAPPING (select, then press a key)"
	kb_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kb_lbl.modulate = Color(1.0, 0.84, 0.34)
	vb.add_child(kb_lbl)

	for action_name in ["jump", "boost", "guard", "draw_trigger", "construct_modifier"]:
		var b := Button.new()
		var act := str(action_name)
		b.pressed.connect(func(): _start_rebind(act))
		vb.add_child(b)
		_rebind_btns[act] = b

	var reset_kb := Button.new()
	reset_kb.text = "Reset Keybinds to Defaults"
	reset_kb.pressed.connect(_on_reset_keybinds)
	vb.add_child(reset_kb)

	var pad_lbl := Label.new()
	pad_lbl.text = "CONTROLLER REMAPPING (select, then press a button)"
	vb.add_child(pad_lbl)
	for action_name in PAD_LABELS:
		var pb := Button.new()
		var pact := str(action_name)
		pb.pressed.connect(func(): _start_pad_rebind(pact))
		vb.add_child(pb)
		_pad_btns[pact] = pb
	var reset_pad := Button.new()
	reset_pad.text = "Reset Controller to Defaults"
	reset_pad.pressed.connect(func():
		var gs := get_node_or_null("/root/GameState")
		if gs != null and gs.has_method("reset_padbinds"):
			gs.reset_padbinds()
			_persist()
		_sync_from_state())
	vb.add_child(reset_pad)

	var test_btn := Button.new()
	test_btn.name = "ControllerTestBtn"
	test_btn.text = "Controller Test (sticks, buttons, disconnects)"
	test_btn.pressed.connect(_open_tester)
	vb.add_child(test_btn)
	vb.move_child(test_btn, replay.get_index() + 1)

	var report_btn := Button.new()
	report_btn.name = "CopyReportBtn"
	report_btn.text = "Copy Playtest Report"
	report_btn.pressed.connect(func():
		var pl := get_node_or_null("/root/PlaytestLog")
		if pl != null:
			DisplayServer.clipboard_set(pl.report())
			report_btn.text = "Copied! Paste it to the dev")
	vb.add_child(report_btn)
	vb.move_child(report_btn, test_btn.get_index() + 1)

	_tester = InputTesterScript.new()
	_tester.visible = false
	center.add_child(_tester)

	var i := 0
	for b in vb.find_children("*", "BaseButton", true, false):
		if b is Button and not (b is CheckButton):
			MenuKit.wire_button(b as Button, i)
		i += 1
	for l in vb.get_children():
		if l is Label:
			(l as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			(l as Label).add_theme_color_override("font_color", MenuKit.GOLD)

func _open_tester() -> void:
	_panel.visible = false
	_tester.visible = true

func _close_tester() -> void:
	_tester.visible = false
	_panel.visible = true
	if _resume_btn != null:
		_resume_btn.grab_focus()

## Icon rows for the current device, read from the live InputMap (rebinds included).
func _rebuild_controls() -> void:
	if _controls_box == null:
		return
	for c in _controls_box.get_children():
		c.queue_free()
	var dev := PromptsScript.device()
	for row in CONTROL_ROWS:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 4)
		var icons := HBoxContainer.new()
		icons.custom_minimum_size = Vector2(150, 30)
		icons.alignment = BoxContainer.ALIGNMENT_END
		for g in PromptsScript.glyphs_for(str(row[0]), dev):
			var p := PromptsScript.ICON_DIR + g + ".png"
			if not ResourceLoader.exists(p):
				continue
			var tr := TextureRect.new()
			tr.texture = load(p)
			tr.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.custom_minimum_size = Vector2(0, 30)
			icons.add_child(tr)
		hb.add_child(icons)
		var lb := Label.new()
		lb.text = "  " + str(row[1])
		hb.add_child(lb)
		_controls_box.add_child(hb)

func _on_replay_prompts() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and "taught" in gs:
		gs.taught = {}
		_persist()

func _start_rebind(action_name: String) -> void:
	_rebinding_action = action_name
	_sync_from_state()

func _on_reset_keybinds() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("reset_keybinds"):
		gs.reset_keybinds()
		_persist()
	_rebinding_action = ""
	_sync_from_state()

func _sync_from_state() -> void:
	_rebuild_controls()
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	if _flashes_chk != null:
		_flashes_chk.set_pressed_no_signal(bool(gs.reduce_flashes))
	if _shake_chk != null:
		_shake_chk.set_pressed_no_signal(bool(gs.reduce_shake))
	if _haptics_chk != null:
		_haptics_chk.set_pressed_no_signal(bool(gs.haptics_enabled))
	if _cb_chk != null and "colorblind_shapes" in gs:
		_cb_chk.set_pressed_no_signal(bool(gs.colorblind_shapes))
	if _calm_chk != null and "calm_backdrop" in gs:
		_calm_chk.set_pressed_no_signal(bool(gs.calm_backdrop))
	if _inf_energy_chk != null:
		_inf_energy_chk.set_pressed_no_signal(bool(gs.infinite_energy))
	if _diff_btn != null and "difficulty" in gs:
		_diff_btn.text = "Difficulty   ‹ %s ›" % str(gs.difficulty).to_upper()
	if _mode_btn != null:
		_mode_btn.text = "Draw Mode   ‹ %s ›" % str(gs.mode).to_upper()
	if _assist_btn != null:
		_assist_btn.text = "Shape Assist   ‹ %s ›" % str(gs.assist).to_upper()
	if _deadzone_btn != null:
		_deadzone_btn.text = "Stick Deadzone   ‹ %.2f ›" % float(gs.deadzone)
	if _sfx_btn != null:
		_sfx_btn.text = "SFX   ‹ %d%% ›" % int(round(float(gs.sfx_volume) * 100.0))
	if _music_btn != null:
		_music_btn.text = "Music   ‹ %d%% ›" % int(round(float(gs.music_volume) * 100.0))

	for pact in _pad_btns.keys():
		var pbtn: Button = _pad_btns[pact]
		if _pad_rebinding == pact:
			pbtn.text = "%s: [PRESS A BUTTON · OPTIONS/START CANCELS]" % PAD_LABELS[pact]
		else:
			var idx: int = gs.pad_button_for(pact) if gs.has_method("pad_button_for") else -1
			pbtn.text = "%s: [%s]" % [PAD_LABELS[pact], pad_button_name(idx)]
	var labels := {"jump": "Jump", "boost": "Boost", "guard": "Guard/Parry", "draw_trigger": "Draw", "construct_modifier": "Overdrive"}
	for act in _rebind_btns.keys():
		var btn: Button = _rebind_btns[act]
		if _rebinding_action == act:
			btn.text = "%s: [PRESS ANY KEY · ESC TO CANCEL]" % labels.get(act, act)
		else:
			var code: int = int(gs.custom_keybinds.get(act, gs.DEFAULT_KEYBINDS.get(act, 0))) if "custom_keybinds" in gs else 0
			var kname := OS.get_keycode_string(code) if code > 0 else "DEFAULT"
			btn.text = "%s Key: [%s]" % [labels.get(act, act), kname]

func _set_gs_prop(prop: String, val: Variant) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	gs.set(prop, val)
	_persist()

func _on_cycle_difficulty() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null or not gs.has_method("set_difficulty"):
		return
	var order: Array[String] = ["story", "standard", "driven", "raw_master"]
	var idx := order.find(str(gs.difficulty))
	gs.set_difficulty(order[(idx + 1) % order.size()])
	_persist()
	_sync_from_state()

func _on_toggle_mode() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.toggle_mode()
		_persist()
		_sync_from_state()

func _on_cycle_assist() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	var order: Array[String] = ["high", "mid", "low"]
	var idx := order.find(str(gs.assist))
	gs.assist = order[(idx + 1) % order.size()]
	_persist()
	_sync_from_state()

func _on_cycle_deadzone() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	var steps: Array[float] = [0.15, 0.22, 0.30, 0.38, 0.48]
	var next_v := 0.30
	for i in range(steps.size()):
		if absf(float(gs.deadzone) - steps[i]) < 0.04:
			next_v = steps[(i + 1) % steps.size()]
			break
	gs.deadzone = next_v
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
		sm.save_slot(gs)
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("_apply_volumes"):
		am._apply_volumes()

## Instant: reloads only the current arena/sector in place (no scene load, no wipe).
func _on_retry_arena() -> void:
	var stage := get_parent()
	if stage != null and stage.has_method("load_sector") and "current_sector" in stage:
		close_menu()
		stage.load_sector(int(stage.current_sector))
	else:
		_on_restart()

func _on_restart() -> void:
	close_menu()
	var st := get_node_or_null("/root/SceneTransition")
	if restart_scene_path != "" and st != null and st.has_method("change_scene"):
		st.change_scene(restart_scene_path)
	elif restart_scene_path != "" and is_inside_tree():
		get_tree().change_scene_to_file(restart_scene_path)
	elif is_inside_tree():
		get_tree().reload_current_scene()

func _on_hub() -> void:
	close_menu()
	if is_inside_tree():
		var gs := get_node_or_null("/root/GameState")
		var target := "res://scenes/ui/ModesHub.tscn" if (gs != null and "run_mode" in gs and str(gs.run_mode) != "story") else "res://scenes/ui/DistrictSelect.tscn"
		var st := get_node_or_null("/root/SceneTransition")
		if st != null and st.has_method("change_scene"):
			st.change_scene(target)
		else:
			get_tree().change_scene_to_file(target)
