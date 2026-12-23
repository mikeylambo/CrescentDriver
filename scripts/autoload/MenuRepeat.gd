extends Node
## Holding the D-pad or left stick keeps moving through menus, like a held arrow key.
## Godot repeats held keys but not pad input. Does nothing unless a menu item has focus.

const DELAY_MS := 380     # before the first repeat, so a tap moves exactly one item
const INTERVAL_MS := 110
const STICK := 0.6
const DIRS := {
	"ui_up": [JOY_BUTTON_DPAD_UP, JOY_AXIS_LEFT_Y, -1.0], "ui_down": [JOY_BUTTON_DPAD_DOWN, JOY_AXIS_LEFT_Y, 1.0],
	"ui_left": [JOY_BUTTON_DPAD_LEFT, JOY_AXIS_LEFT_X, -1.0], "ui_right": [JOY_BUTTON_DPAD_RIGHT, JOY_AXIS_LEFT_X, 1.0],
}
const PADS := 4

var _held := ""
var _next_ms := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(_delta: float) -> void:
	var dir := _direction() if get_viewport().gui_get_focus_owner() != null else ""
	var now := Time.get_ticks_msec()   # real time: menus also open during slow motion
	if dir != _held:
		_held = dir
		_next_ms = now + DELAY_MS
	elif dir != "" and now >= _next_ms:
		_next_ms = now + INTERVAL_MS
		for down in [true, false]:
			var ev := InputEventAction.new()
			ev.action = dir
			ev.pressed = down
			get_viewport().push_input(ev)

func _direction() -> String:
	for dir in DIRS:
		var d: Array = DIRS[dir]
		for pad in PADS:
			if Input.is_joy_button_pressed(pad, d[0]) or Input.get_joy_axis(pad, d[1]) * d[2] > STICK:
				return dir
	return ""
