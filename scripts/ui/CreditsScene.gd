extends Control
## Credits (Title → Credits, and after the Skylight Engine). Edit SECTIONS to add names.
## The licence page is required reading material: Godot (MIT) and the Saira font (OFL) both ask for
## their notices to ship with the game.

const KineticThemeScript = preload("res://scripts/ui/KineticTheme.gd")
const MenuKit := preload("res://scripts/ui/MenuKit.gd")
const FONT_LICENSE := "res://assets/fonts/Saira-OFL.txt"

const SECTIONS := [
	["CREATED AND DIRECTED BY", ["mikeylambo"]],
	["PROGRAMMING", ["mikeylambo, with Claude Code"]],
	["CHARACTER MODELS", ["Generated with Meshy"]],
	["CHARACTER ANIMATION", ["Mixamo"]],
	["TYPEFACE", ["Saira, by The Saira Project Authors (Omnibus-Type)"]],
	["ENGINE", ["Godot Engine, by Juan Linietsky, Ariel Manzur and contributors"]],
	["THANK YOU", ["For playing."]],
]

var _credits: Control = null
var _licenses: RichTextLabel = null
var _licenses_btn: Button = null

func _go(path: String) -> void:
	var st := get_node_or_null("/root/SceneTransition")
	if st != null and st.has_method("change_scene"):
		st.change_scene(path)
	else:
		get_tree().change_scene_to_file(path)

func _ready() -> void:
	theme = KineticThemeScript.build_theme()
	MenuKit.add_backdrop(self, "res://assets/textures/parallax/skylight_backdrop.jpg")
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.05, 0.11, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var vb := VBoxContainer.new()
	vb.name = "VBox"
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 107
	vb.offset_right = -107
	vb.offset_top = 40
	vb.offset_bottom = -36
	vb.add_theme_constant_override("separation", 14)
	add_child(vb)
	vb.add_child(MenuKit.make_heading("CREDITS", 48))

	_credits = VBoxContainer.new()
	_credits.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_credits.add_theme_constant_override("separation", 1)
	vb.add_child(_credits)
	for sec in SECTIONS:
		_credits.add_child(_label(sec[0], 15, MenuKit.CYAN))
		for line in sec[1]:
			_credits.add_child(_label(line, 22, Color(0.97, 0.98, 1.0)))
		var gap := Control.new()
		gap.custom_minimum_size.y = 8
		_credits.add_child(gap)

	_licenses = RichTextLabel.new()
	_licenses.name = "Licenses"
	_licenses.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_licenses.focus_mode = Control.FOCUS_NONE
	_licenses.add_theme_font_size_override("normal_font_size", 15)
	_licenses.visible = false
	vb.add_child(_licenses)

	var row := HBoxContainer.new()
	row.name = "Row"
	row.add_theme_constant_override("separation", 14)
	vb.add_child(row)
	var back := Button.new()
	back.name = "BackBtn"
	back.text = "BACK"
	back.pressed.connect(_back)
	row.add_child(back)
	_licenses_btn = Button.new()
	_licenses_btn.name = "LicensesBtn"
	_licenses_btn.text = "SOFTWARE LICENSES"
	_licenses_btn.pressed.connect(_toggle_licenses)
	row.add_child(_licenses_btn)
	for b in [back, _licenses_btn]:
		b.custom_minimum_size.x = 260
		MenuKit.wire_button(b)
	back.grab_focus()

func _label(text: String, size_px: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	return l

static func license_text() -> String:
	var out := "GODOT ENGINE\n\nThis game uses Godot Engine, available under the following license:\n\n" + Engine.get_license_text()
	out += "\n\n\nSAIRA TYPEFACE\n\n" + FileAccess.get_file_as_string(FONT_LICENSE)
	out += "\n\n\nTHIRD-PARTY COMPONENTS IN GODOT ENGINE\n"
	for c in Engine.get_copyright_info():
		out += "\n" + str(c["name"])
		for part in c["parts"]:
			out += "\n    © " + "\n    © ".join(PackedStringArray(part["copyright"])) + "\n    License: " + str(part["license"])
	var info := Engine.get_license_info()
	for k in info:
		out += "\n\n\n%s\n\n%s" % [str(k), str(info[k])]
	return out

func _toggle_licenses() -> void:
	var show_lic := not _licenses.visible
	if show_lic and _licenses.text == "":
		_licenses.text = license_text()
	_licenses.visible = show_lic
	_credits.visible = not show_lic
	_licenses_btn.text = "CREDITS" if show_lic else "SOFTWARE LICENSES"

func _back() -> void:
	MenuKit.sfx(self, "ui_back")
	_go("res://scenes/ui/TitleScreen.tscn")

func _process(delta: float) -> void:
	if _licenses.visible:  # stick / D-pad / arrows scroll the long page
		_licenses.get_v_scroll_bar().value += Input.get_axis("ui_up", "ui_down") * 900.0 * delta

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _licenses.visible:
			_toggle_licenses()
		else:
			_back()
		get_viewport().set_input_as_handled()
