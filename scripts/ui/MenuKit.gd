extends RefCounted
## Shared front-end feel: drifting district-art backdrop with a readability scrim, left-docked
## menu column, staggered button entrance, focus slide + tick, press pulse + confirm sound.
## Usage: MenuKit.dress(self, "Center", "res://...backdrop.png")  (keeps the menu's node paths).

const HudPanels := preload("res://scripts/ui/HudPanels.gd")
const CYAN := Color(0.28, 0.94, 1.0)
const GOLD := Color(1.0, 0.78, 0.25)

static func _am(n: Node) -> Node:
	return n.get_node_or_null("/root/AudioManager") if n.is_inside_tree() else null

static func sfx(n: Node, cue: String) -> void:
	var am := _am(n)
	if am != null and am.has_method("play_sfx"):
		am.play_sfx(cue)

## Full-screen art with a slow Ken Burns drift and a left-side scrim. Returns the TextureRect.
static func add_backdrop(root: Control, tex_path: String) -> TextureRect:
	var old := root.get_node_or_null("Background")
	if old is CanvasItem:
		(old as CanvasItem).visible = false
	var tr := TextureRect.new()
	tr.name = "ArtBackdrop"
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.texture = load(tex_path) if ResourceLoader.exists(tex_path) else null
	tr.modulate = Color(0.86, 0.9, 0.98)
	root.add_child(tr)
	root.move_child(tr, 0)
	var scrim := TextureRect.new()
	scrim.name = "Scrim"
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := Gradient.new()
	g.set_color(0, Color(0.03, 0.06, 0.13, 0.92))
	g.set_color(1, Color(0.03, 0.06, 0.13, 0.0))
	g.add_point(0.55, Color(0.03, 0.06, 0.13, 0.55))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 4
	scrim.texture = gt
	scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scrim.stretch_mode = TextureRect.STRETCH_SCALE
	root.add_child(scrim)
	root.move_child(scrim, 1)
	if root.is_inside_tree():
		tr.pivot_offset = root.size * 0.5
		var tw := tr.create_tween().set_loops()
		tw.tween_property(tr, "scale", Vector2(1.06, 1.06), 14.0).set_trans(Tween.TRANS_SINE)
		tw.tween_property(tr, "scale", Vector2(1.0, 1.0), 14.0).set_trans(Tween.TRANS_SINE)
	return tr

## Crossfade a backdrop to new art (district previews).
static func swap_backdrop(tr: TextureRect, tex_path: String) -> void:
	if tr == null or not ResourceLoader.exists(tex_path):
		return
	var tex: Texture2D = load(tex_path)
	if tr.texture == tex:
		return
	var tw := tr.create_tween()
	tw.tween_property(tr, "self_modulate:a", 0.25, 0.10)
	tw.tween_callback(func(): tr.texture = tex)
	tw.tween_property(tr, "self_modulate:a", 1.0, 0.22)

## Docks the menu column left and wires every Button inside it for motion + sound.
static func dress_menu(root: Control, column_path: String = "Center", width_frac: float = 0.42) -> void:
	var col := root.get_node_or_null(column_path) as Control
	if col == null:
		return
	col.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	col.anchor_right = width_frac
	col.offset_left = 56
	col.offset_right = 0
	var i := 0
	for b in col.find_children("*", "Button", true, false):
		wire_button(b as Button, i)
		i += 1

static func wire_button(b: Button, index: int = 0) -> void:
	if b.has_meta("menukit"):
		return
	b.set_meta("menukit", true)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_entered.connect(func():
		sfx(b, "ui_move")
		_slide(b, 14.0))
	b.focus_exited.connect(func(): _slide(b, 0.0))
	b.mouse_entered.connect(func():
		if not b.disabled:
			b.grab_focus())
	b.pressed.connect(func():
		sfx(b, "ui_confirm")
		b.pivot_offset = b.size * 0.5
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2(1.04, 1.04), 0.05)
		tw.tween_property(b, "scale", Vector2.ONE, 0.12))
	# Staggered entrance: fade + slide in from the left.
	b.modulate.a = 0.0
	var tw2 := b.create_tween()
	tw2.tween_interval(0.05 + 0.045 * index)
	tw2.tween_property(b, "modulate:a", 1.0 if not b.disabled else 0.75, 0.18)

const _STATES := ["normal", "hover", "focus", "pressed", "disabled"]

## Gives the button its own copies of the theme's plates so its text can slide on focus.
static func _own_styles(b: Button) -> void:
	for st in _STATES:
		var base := b.get_theme_stylebox(st)
		if base is StyleBoxFlat:
			var sb := (base as StyleBoxFlat).duplicate() as StyleBoxFlat
			sb.set_meta("base_left", sb.content_margin_left)
			b.add_theme_stylebox_override(st, sb)

static func _set_slide(b: Button, v: float) -> void:
	for st in _STATES:
		var sb := b.get_theme_stylebox(st) as StyleBoxFlat
		if sb != null and sb.has_meta("base_left"):
			sb.content_margin_left = float(sb.get_meta("base_left")) + v
	b.set_meta("slide", v)

static func _slide(b: Button, px: float) -> void:
	if not b.has_theme_stylebox_override("focus"):
		_own_styles(b)
	b.create_tween().tween_method(func(v: float): _set_slide(b, v), float(b.get_meta("slide", 0.0)), px, 0.12) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

## Big display-face heading with a cyan underline that wipes in.
static func make_heading(text: String, size: int = 64, sub: String = "") -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = "Heading"
	box.add_theme_constant_override("separation", 2)
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", HudPanels.make_font(800, 88))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.12))
	l.add_theme_constant_override("outline_size", 10)
	box.add_child(l)
	var bar := ColorRect.new()
	bar.color = CYAN
	bar.custom_minimum_size = Vector2(0, 5)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_child(bar)
	bar.create_tween().tween_property(bar, "custom_minimum_size:x", size * 4.2, 0.45).set_delay(0.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if sub != "":
		var s := Label.new()
		s.text = sub
		s.add_theme_color_override("font_color", GOLD)
		s.add_theme_font_size_override("font_size", 18)
		box.add_child(s)
	return box
