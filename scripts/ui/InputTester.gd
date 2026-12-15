extends PanelContainer
## Live controller diagnostics (Pause → Controller Test). Shows each pad's name/GUID/mapping,
## both sticks against the game's deadzone, triggers, held buttons, and — the cable question —
## how many times the pad disconnected this session and how long ago.

const STICK_R := 54.0
var _log: Array[String] = []
var _disconnects := {}
var _last_drop := {}
var _info: Label = null
var _plot: Control = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	custom_minimum_size = Vector2(500, 420)
	var vb := VBoxContainer.new()
	add_child(vb)
	var h := Label.new()
	h.text = "CONTROLLER TEST  ·  press anything; Back closes"
	h.add_theme_color_override("font_color", Color(1.0, 0.84, 0.34))
	vb.add_child(h)
	_plot = Control.new()
	_plot.custom_minimum_size = Vector2(480, 150)
	_plot.draw.connect(_draw_plot)
	vb.add_child(_plot)
	_info = Label.new()
	_info.add_theme_font_size_override("font_size", 14)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size = Vector2(480, 0)
	vb.add_child(_info)
	Input.joy_connection_changed.connect(_on_joy)

func _on_joy(device: int, connected: bool) -> void:
	if not connected:
		_disconnects[device] = int(_disconnects.get(device, 0)) + 1
		_last_drop[device] = Time.get_ticks_msec()
	_log.push_front("%s pad %d  (%s)" % ["CONNECTED" if connected else "DISCONNECTED", device, Time.get_time_string_from_system()])
	_log.resize(mini(_log.size(), 4))

func _deadzone() -> float:
	var gs := get_node_or_null("/root/GameState")
	return float(gs.get("deadzone")) if gs != null and gs.get("deadzone") != null else 0.3

func _process(_d: float) -> void:
	if not is_visible_in_tree():
		return
	var pads := Input.get_connected_joypads()
	var lines: Array[String] = []
	if pads.is_empty():
		lines.append("No controller detected. Check the cable/USB port; on PC close Steam Input or DS4Windows duplicates.")
	for d in pads:
		var held: Array[String] = []
		for b in 21:
			if Input.is_joy_button_pressed(d, b):
				held.append(str(b))
		var drops := int(_disconnects.get(d, 0))
		var ago := ""
		if _last_drop.has(d):
			ago = " (last %ds ago)" % int((Time.get_ticks_msec() - int(_last_drop[d])) / 1000)
		lines.append("Pad %d: %s%s" % [d, Input.get_joy_name(d), "" if Input.is_joy_known(d) else "  [NO MAPPING]"])
		lines.append("  disconnects this session: %d%s   buttons held: %s" % [drops, ago, ", ".join(held) if held.size() else "-"])
		lines.append("  L2 %.2f  R2 %.2f   rest drift L %.2f R %.2f (deadzone %.2f)" % [
			Input.get_joy_axis(d, JOY_AXIS_TRIGGER_LEFT), Input.get_joy_axis(d, JOY_AXIS_TRIGGER_RIGHT),
			_stick(d, 0).length(), _stick(d, 1).length(), _deadzone()])
	if pads.size() > 1:
		lines.append("More than one pad: a wrapper (Steam/DS4Windows) may be doubling inputs.")
	lines.append_array(_log)
	_info.text = "\n".join(lines)
	_plot.queue_redraw()

func _stick(d: int, which: int) -> Vector2:
	if which == 0:
		return Vector2(Input.get_joy_axis(d, JOY_AXIS_LEFT_X), Input.get_joy_axis(d, JOY_AXIS_LEFT_Y))
	return Vector2(Input.get_joy_axis(d, JOY_AXIS_RIGHT_X), Input.get_joy_axis(d, JOY_AXIS_RIGHT_Y))

func _draw_plot() -> void:
	var pads := Input.get_connected_joypads()
	var d: int = pads[0] if pads.size() > 0 else -1
	for i in 2:
		var c := Vector2(90 + i * 190, 75)
		_plot.draw_circle(c, STICK_R, Color(0.06, 0.12, 0.22))
		_plot.draw_arc(c, STICK_R, 0, TAU, 48, Color(0.3, 0.5, 0.8), 2)
		_plot.draw_arc(c, STICK_R * _deadzone(), 0, TAU, 32, Color(1, 0.4, 0.4, 0.8), 1.5)
		if d >= 0:
			var v := _stick(d, i)
			_plot.draw_line(c, c + v * STICK_R, Color(0.3, 0.95, 1.0), 2)
			_plot.draw_circle(c + v * STICK_R, 6, Color(0.3, 0.95, 1.0) if v.length() > _deadzone() else Color(1, 0.4, 0.4))
		_plot.draw_string(get_theme_default_font(), c + Vector2(-20, STICK_R + 16), ["LEFT", "RIGHT"][i], HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	for i in 2:
		var x := 410.0 + i * 30
		var v := Input.get_joy_axis(d, [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT][i]) if d >= 0 else 0.0
		_plot.draw_rect(Rect2(x, 20, 18, 110), Color(0.06, 0.12, 0.22))
		_plot.draw_rect(Rect2(x, 130 - 110 * v, 18, 110 * v), Color(1, 0.78, 0.25))
		_plot.draw_string(get_theme_default_font(), Vector2(x - 2, 146), ["L2", "R2"][i], HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
