extends RefCounted

## Pillar 3 — Bespoke Kinetic UI Theme & Style Factory for Crescent Driver.
## Twilight-slate panels, beveled cyan/electric-blue frames, warm gold focus highlights,
## color-coded Sibling Rule badges, and dynamic Controller/Keyboard glyph helpers.

const BG_PANEL := Color(0.055, 0.095, 0.175, 0.92)
const BG_BTN := Color(0.09, 0.16, 0.29, 0.96)
const BG_BTN_HOVER := Color(0.14, 0.26, 0.46, 1.0)
const BG_BTN_PRESS := Color(0.06, 0.12, 0.22, 1.0)
const BORDER_CYAN := Color(0.20, 0.90, 1.0, 0.92)
const BORDER_GOLD := Color(1.0, 0.74, 0.18, 1.0)
const BORDER_SUBTLE := Color(0.22, 0.44, 0.72, 0.75)

static func make_box(bg: Color, border: Color, border_w: int = 2, corner_r: int = 6, pad_h: int = 14, pad_v: int = 9) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(corner_r)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb

static func build_theme() -> Theme:
	var th := Theme.new()
	th.default_font_size = 16
	th.default_font = load("res://scripts/ui/HudPanels.gd").make_font(700, 92)

	# Panels
	th.set_stylebox("panel", "PanelContainer", make_box(BG_PANEL, BORDER_CYAN, 2, 8, 18, 14))
	th.set_stylebox("panel", "Panel", make_box(BG_PANEL, BORDER_CYAN, 2, 8, 14, 10))

	# Buttons & CheckButtons
	var btn_norm := make_box(BG_BTN, BORDER_SUBTLE, 2, 6, 16, 10)
	var btn_hover := make_box(BG_BTN_HOVER, BORDER_CYAN, 2, 6, 16, 10)
	var btn_focus := make_box(BG_BTN_HOVER, BORDER_GOLD, 3, 6, 16, 10)
	var btn_press := make_box(BG_BTN_PRESS, BORDER_GOLD, 2, 6, 16, 10)
	var btn_dis := make_box(Color(0.07, 0.10, 0.16, 0.65), Color(0.20, 0.25, 0.34, 0.50), 1, 6, 16, 10)

	# Slanted plates echo the HUD's parallelogram panels; focus = gold edge.
	for sb in [btn_norm, btn_hover, btn_focus, btn_press, btn_dis]:
		sb.skew = Vector2(0.22, 0.0)
		sb.set_corner_radius_all(2)
		sb.content_margin_left += 6
		sb.content_margin_right += 6
	btn_focus.border_width_left = 8
	btn_focus.bg_color = Color(0.12, 0.24, 0.44, 1.0)

	for cls in ["Button", "CheckButton"]:
		th.set_stylebox("normal", cls, btn_norm)
		th.set_stylebox("hover", cls, btn_hover)
		th.set_stylebox("focus", cls, btn_focus)
		th.set_stylebox("pressed", cls, btn_press)
		th.set_stylebox("disabled", cls, btn_dis)
		th.set_color("font_color", cls, Color(0.94, 0.97, 1.0))
		th.set_color("font_hover_color", cls, Color(1.0, 1.0, 1.0))
		th.set_color("font_focus_color", cls, Color(1.0, 0.92, 0.58))
		th.set_color("font_pressed_color", cls, Color(0.45, 0.96, 1.0))
		th.set_color("font_disabled_color", cls, Color(0.50, 0.56, 0.68))

	# Labels
	th.set_color("font_color", "Label", Color(0.93, 0.96, 1.0))
	th.set_color("font_shadow_color", "Label", Color(0.02, 0.04, 0.08, 0.85))
	th.set_constant("shadow_offset_x", "Label", 1)
	th.set_constant("shadow_offset_y", "Label", 1)

	# Default ProgressBar
	th.set_stylebox("background", "ProgressBar", make_box(Color(0.04, 0.07, 0.14, 0.92), BORDER_SUBTLE, 2, 4, 2, 2))
	th.set_stylebox("fill", "ProgressBar", make_box(BORDER_CYAN, Color(0.75, 0.98, 1.0), 1, 3, 0, 0))
	return th

static func style_progress_bar(bar: ProgressBar, fill_col: Color, border_col: Color = BORDER_SUBTLE) -> void:
	if bar == null:
		return
	bar.add_theme_stylebox_override("background", make_box(Color(0.04, 0.07, 0.14, 0.94), border_col, 2, 4, 2, 2))
	bar.add_theme_stylebox_override("fill", make_box(fill_col, fill_col.lightened(0.35), 1, 3, 0, 0))

static func get_rule_color(rule_name: String) -> Color:
	match rule_name.to_lower():
		"ricochet":
			return Color(0.0, 0.55, 1.0)
		"afterimage":
			return Color(1.0, 0.65, 0.08)
		"split":
			return Color(0.08, 0.86, 0.52)
		"overdrive", "construct_overdrive":
			return Color(0.58, 0.32, 1.0)
		_:
			return Color(0.28, 0.94, 1.0)

static func get_rule_shape_badge(rule_name: String) -> String:
	match rule_name.to_lower():
		"ricochet":
			return "◆"
		"afterimage":
			return "◎"
		"split":
			return "▲"
		"overdrive", "construct_overdrive":
			return "■"
		_:
			return "●"

static func get_glyph_hint(device_type: String) -> String:
	match device_type:
		"playstation":
			return "[R2 + RS] Draw · [R1] Boost · [L2] Parry/Guard · [D-Pad ◄►] Rule · [△] Overdrive · [OPTIONS] Pause"
		"xbox":
			return "[RT + RS] Draw · [RB] Boost · [LT] Parry/Guard · [D-Pad ◄►] Rule · [Y] Overdrive · [MENU] Pause"
		_:
			return "[LMB Drag / E] Draw · [Shift] Boost · [Q] Parry/Guard · [1/2] Rule · [F] Overdrive · [Esc] Pause"
