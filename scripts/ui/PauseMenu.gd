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
var _contrast_chk: CheckButton = null
var _ghost_chk: CheckButton = null
var _controls_box: VBoxContainer = null
const PromptsScript = preload("res://scripts/ui/ButtonPrompts.gd")
const CONTROL_ROWS := [["move_right", "Move"], ["jump", "Jump"], ["boost", "Boost (8-way, free)"], ["draw_trigger", "Draw a shape"], ["cancel_draw", "Cancel drawing"], ["guard", "Tap: Parry · Hold: Guard"], ["rule_prev", "Previous rule"], ["rule_next", "Next rule"], ["construct_modifier", "Overdrive"], ["toggle_mode", "Hybrid / Raw mode"]]
## Rows that replace "Draw a shape" in the Focus schemes.
const FOCUS_ROWS := [["focus_aim", "Aim"], ["focus_fire", "Fire the equipped shape"], ["focus_draw", "Slow time and draw"], ["cancel_draw", "Cancel, keep old shape"]]
const SCHEME_NAMES := {"classic": "CLASSIC", "focus_hold": "FOCUS: HOLD %s", "focus_click": "FOCUS: CLICK %s"}
var _scheme_btn: Button = null
var _focus_speed_btn: Button = null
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

var _pad_notice: Label = null
var _pad_in_use := 0
var _lost_pad := false

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_build_pad_notice()
	visible = false
	Input.joy_connection_changed.connect(_on_joy_connection)

func _build_pad_notice() -> void:
	_pad_notice = Label.new()
	_pad_notice.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_pad_notice.offset_top = 14.0
	_pad_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pad_notice.add_theme_font_size_override("font_size", 24)
	_pad_notice.add_theme_color_override("font_color", Color(1.0, 0.84, 0.34))
	_pad_notice.add_theme_color_override("font_outline_color", Color(0.03, 0.06, 0.13))
	_pad_notice.add_theme_constant_override("outline_size", 8)
	_pad_notice.visible = false
	add_child(_pad_notice)

## The controller being played with dropped out: pause at once and say so.
func _on_joy_connection(device: int, connected: bool) -> void:
	if connected:
		if _lost_pad:
			_lost_pad = false
			_pad_notice.text = "CONTROLLER RECONNECTED"
		return
	if device != _pad_in_use or PromptsScript.device() == "keyboard":
		return
	if not is_open:
		if _pause_blocked():
			return
		open_menu()
	_lost_pad = true
	_pad_notice.text = "CONTROLLER DISCONNECTED  ·  reconnect it, or carry on with the keyboard"
	_pad_notice.visible = true

## A results or Game Over screen is already holding the game.
func _pause_blocked() -> bool:
	var parent := get_parent()
	if parent == null:
		return false
	var vic := parent.get_node_or_null("VictoryOverlay") as CanvasLayer
	return (vic != null and vic.visible) or parent.get_node_or_null("GameOver") != null

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.4):
		_pad_in_use = event.device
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
	if btn < 0:  # default lives on the left trigger axis
		return "L2" if PromptsScript.device() == "playstation" else "LT"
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

	if is_open and _remap_panel != null and _remap_panel.visible and _rebinding_action == "" and _pad_rebinding == "":
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
			MenuKit.sfx(self, "ui_back")
			_close_remap()
			get_viewport().set_input_as_handled()
		return

	if is_open and _tester != null and _tester.visible:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
			MenuKit.sfx(self, "ui_back")
			_close_tester()
			get_viewport().set_input_as_handled()
		return

	var is_esc: bool = (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE)
	if event.is_action_pressed("pause") or is_esc or (is_open and event.is_action_pressed("ui_cancel")):
		if not is_open:
			var parent := get_parent()
			if parent != null:
				if _pause_blocked():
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
	if _remap_panel != null:
		_remap_panel.visible = false
	_rebinding_action = ""
	_pad_notice.visible = false
	_lost_pad = false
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
	center.theme = _compact_theme()
	add_child(center)

	# Wide 3-column panel: everything fits on a 1280x720 screen, no scrolling.
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(1180, 0)
	center.add_child(_panel)
	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	_panel.add_child(root_vb)
	root_vb.add_child(MenuKit.make_heading("PAUSED", 40))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 18)
	root_vb.add_child(cols)
	var game := _column(cols, "GAME")
	var opts := _column(cols, "OPTIONS")
	var ctrl := _column(cols, "CONTROLS")

	_resume_btn = _btn(game, "Resume", close_menu)
	_btn(game, "Retry Arena", _on_retry_arena).name = "RetryArenaBtn"
	_btn(game, "Restart Stage", _on_restart)
	_btn(game, "Return to Hub", _on_hub)
	_gap(game)
	_diff_btn = _btn(game, "", _on_cycle_difficulty)
	_mode_btn = _btn(game, "", _on_toggle_mode)
	_assist_btn = _btn(game, "", _on_cycle_assist)
	_deadzone_btn = _btn(game, "", _on_cycle_deadzone)
	_sfx_btn = _btn(game, "", _on_cycle_sfx)
	_music_btn = _btn(game, "", _on_cycle_music)

	_flashes_chk = _chk(opts, "Reduce Flashes", "reduce_flashes")
	_shake_chk = _chk(opts, "Reduce Camera Shake", "reduce_shake")
	_haptics_chk = _chk(opts, "Controller Haptics", "haptics_enabled")
	_calm_chk = _chk(opts, "Calm Backdrop", "calm_backdrop")
	_cb_chk = _chk(opts, "Colorblind Warning Shapes", "colorblind_shapes")
	_contrast_chk = _chk(opts, "High-Contrast Enemies", "high_contrast")
	_ghost_chk = _chk(opts, "Time Attack Ghost", "show_ghost")
	_inf_energy_chk = _chk(opts, "Infinite Energy (Assist)", "infinite_energy")
	_gap(opts)
	_scheme_btn = _btn(opts, "", _on_cycle_scheme)
	_scheme_btn.name = "DrawSchemeBtn"
	_focus_speed_btn = _btn(opts, "", _on_cycle_focus_speed)
	_focus_speed_btn.name = "FocusSpeedBtn"
	_gap(opts)
	_btn(opts, "Controller Test", _open_tester).name = "ControllerTestBtn"
	var report_btn := _btn(opts, "Copy Playtest Report", func(): pass)
	report_btn.name = "CopyReportBtn"
	report_btn.pressed.connect(func():
		var pl := get_node_or_null("/root/PlaytestLog")
		if pl != null:
			DisplayServer.clipboard_set(pl.report())
			report_btn.text = "Copied! Paste it to the dev")

	_controls_box = VBoxContainer.new()
	_controls_box.add_theme_constant_override("separation", 1)
	ctrl.add_child(_controls_box)
	_gap(ctrl)
	_btn(ctrl, "Remap Controls", _open_remap).name = "RemapBtn"
	_btn(ctrl, "Replay Button Prompts", _on_replay_prompts)

	_build_remap_page(center)
	_tester = InputTesterScript.new()
	_tester.visible = false
	center.add_child(_tester)

	var i := 0
	for b in _panel.find_children("*", "Button", true, false):
		if not (b is CheckButton):
			MenuKit.wire_button(b as Button, i)
			i += 1

## Pause menu packs three columns; slightly tighter plates and text than the front-end menus.
func _compact_theme() -> Theme:
	var th := KineticThemeScript.build_theme()
	th.default_font_size = 15
	for cls in ["Button", "CheckButton"]:
		for st in ["normal", "hover", "focus", "pressed", "disabled"]:
			var sb := th.get_stylebox(st, cls)
			if sb is StyleBoxFlat:
				var c := (sb as StyleBoxFlat).duplicate() as StyleBoxFlat
				c.content_margin_top = 6
				c.content_margin_bottom = 6
				th.set_stylebox(st, cls, c)
	# A switched-on toggle keeps the normal plate (the switch + cyan text show "on"); gold stays focus-only.
	th.set_stylebox("pressed", "CheckButton", th.get_stylebox("normal", "CheckButton"))
	th.set_stylebox("hover_pressed", "CheckButton", th.get_stylebox("hover", "CheckButton"))
	return th

## A titled column; side margins keep the slanted plates' overhang inside it.
func _column(parent: Container, title: String) -> VBoxContainer:
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override("margin_left", 10)
	m.add_theme_constant_override("margin_right", 10)
	parent.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	m.add_child(v)
	var l := Label.new()
	l.text = title
	l.add_theme_color_override("font_color", MenuKit.GOLD)
	v.add_child(l)
	return v

func _btn(parent: Container, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _chk(parent: Container, text: String, prop: String) -> CheckButton:
	var c := CheckButton.new()
	c.text = text
	c.toggled.connect(func(v: bool): _set_gs_prop(prop, v))
	parent.add_child(c)
	return c

func _gap(parent: Container) -> void:
	var g := Control.new()
	g.custom_minimum_size.y = 8
	parent.add_child(g)

## Remap page: controller and keyboard bindings side by side, opened from Controls.
var _remap_panel: PanelContainer = null
var _remap_back: Button = null

func _build_remap_page(center: Container) -> void:
	_remap_panel = PanelContainer.new()
	_remap_panel.custom_minimum_size = Vector2(900, 0)
	_remap_panel.visible = false
	center.add_child(_remap_panel)
	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	_remap_panel.add_child(root_vb)
	root_vb.add_child(MenuKit.make_heading("REMAP", 40))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 18)
	root_vb.add_child(cols)
	var pad := _column(cols, "CONTROLLER  (select, then press a button)")
	var kb := _column(cols, "KEYBOARD  (select, then press a key)")
	for action_name in PAD_LABELS:
		var pact := str(action_name)
		_pad_btns[pact] = _btn(pad, "", func(): _start_pad_rebind(pact))
	_btn(pad, "Reset Controller to Defaults", func():
		var gs := get_node_or_null("/root/GameState")
		if gs != null and gs.has_method("reset_padbinds"):
			gs.reset_padbinds()
			_persist()
		_sync_from_state())
	for action_name in ["jump", "boost", "guard", "draw_trigger", "construct_modifier"]:
		var act := str(action_name)
		_rebind_btns[act] = _btn(kb, "", func(): _start_rebind(act))
	_btn(kb, "Reset Keyboard to Defaults", _on_reset_keybinds)
	var note := Label.new()
	note.text = "Fixed: move (left stick), draw (R2 + right stick), pause (Options / Start)."
	note.add_theme_color_override("font_color", Color(0.6, 0.72, 0.9))
	note.add_theme_font_size_override("font_size", 13)
	kb.add_child(note)
	_remap_back = _btn(root_vb, "Back", _close_remap)
	_remap_back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_remap_back.custom_minimum_size.x = 200
	var i := 0
	for b in _remap_panel.find_children("*", "Button", true, false):
		MenuKit.wire_button(b as Button, i)
		i += 1

func _open_remap() -> void:
	_panel.visible = false
	_remap_panel.visible = true
	_sync_from_state()
	var first: Button = _pad_btns.get("jump")
	if first != null:
		first.grab_focus()

func _close_remap() -> void:
	_pad_rebinding = ""
	_rebinding_action = ""
	_remap_panel.visible = false
	_panel.visible = true
	var rb := _panel.find_child("RemapBtn", true, false) as Button
	if rb != null:
		rb.grab_focus()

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
	for row in control_rows():
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 4)
		var icons := HBoxContainer.new()
		icons.custom_minimum_size = Vector2(120, 26)
		icons.alignment = BoxContainer.ALIGNMENT_END
		for g in PromptsScript.glyphs_for(str(row[0]), dev):
			var p := PromptsScript.ICON_DIR + g + ".png"
			if not ResourceLoader.exists(p):
				continue
			var tr := TextureRect.new()
			tr.texture = load(p)
			tr.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.custom_minimum_size = Vector2(0, 26)
			icons.add_child(tr)
		hb.add_child(icons)
		var lb := Label.new()
		lb.text = "  " + str(row[1])
		hb.add_child(lb)
		_controls_box.add_child(hb)

func control_rows() -> Array:
	var gs := get_node_or_null("/root/GameState")
	if gs == null or gs.active_scheme() == "classic":
		return CONTROL_ROWS
	var rows := []
	for row in CONTROL_ROWS:
		if row[0] == "draw_trigger":
			rows.append_array(FOCUS_ROWS)
		elif row[0] != "cancel_draw":
			rows.append(row)
	return rows

func _on_cycle_scheme() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		var order: Array = gs.DRAW_SCHEMES
		gs.draw_scheme = order[(order.find(gs.draw_scheme) + 1) % order.size()]
		_persist()
		_sync_from_state()

func _on_cycle_focus_speed() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		var order: Array = gs.FOCUS_SPEEDS
		var at := 0
		for i in order.size():
			if is_equal_approx(order[i], gs.focus_time_scale):
				at = i
		gs.focus_time_scale = order[(at + 1) % order.size()]
		_persist()
		_sync_from_state()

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
	if _contrast_chk != null and "high_contrast" in gs:
		_contrast_chk.set_pressed_no_signal(bool(gs.high_contrast))
	if _ghost_chk != null and "show_ghost" in gs:
		_ghost_chk.set_pressed_no_signal(bool(gs.show_ghost))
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
	if _scheme_btn != null:
		var ps := PromptsScript.device() == "playstation"
		var nm: String = SCHEME_NAMES[gs.draw_scheme]
		if "%s" in nm:
			nm = nm % ({"focus_hold": "R2", "focus_click": "R3"} if ps else {"focus_hold": "RT", "focus_click": "RS"})[gs.draw_scheme]
		if gs.active_scheme() != gs.draw_scheme:
			nm = "CLASSIC IN TIME ATTACK"
		_scheme_btn.text = "Drawing   ‹ %s ›" % nm
		_focus_speed_btn.text = "Focus Speed   ‹ %d%% ›" % roundi(gs.focus_time_scale * 100.0)
		_focus_speed_btn.disabled = gs.active_scheme() == "classic"
	if _sfx_btn != null:
		_sfx_btn.text = "SFX   ‹ %d%% ›" % int(round(float(gs.sfx_volume) * 100.0))
	if _music_btn != null:
		_music_btn.text = "Music   ‹ %d%% ›" % int(round(float(gs.music_volume) * 100.0))

	for pact in _pad_btns.keys():
		var pbtn: Button = _pad_btns[pact]
		if _pad_rebinding == pact:
			pbtn.text = "%s   ‹ press a button ›" % PAD_LABELS[pact]
		else:
			var idx: int = gs.pad_button_for(pact) if gs.has_method("pad_button_for") else -1
			pbtn.text = "%s   ‹ %s ›" % [PAD_LABELS[pact], pad_button_name(idx)]
	var labels := {"jump": "Jump", "boost": "Boost", "guard": "Guard/Parry", "draw_trigger": "Draw", "construct_modifier": "Overdrive"}
	for act in _rebind_btns.keys():
		var btn: Button = _rebind_btns[act]
		if _rebinding_action == act:
			btn.text = "%s   ‹ press a key ›" % labels.get(act, act)
		else:
			var code: int = int(gs.custom_keybinds.get(act, gs.DEFAULT_KEYBINDS.get(act, 0))) if "custom_keybinds" in gs else 0
			var kname := OS.get_keycode_string(code) if code > 0 else "DEFAULT"
			btn.text = "%s   ‹ %s ›" % [labels.get(act, act), kname]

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
