extends Control

## Mockup-faithful player + boss panels (docs/refs/art-pack/14a, 14b), drawn in code so they stay
## crisp at any resolution. GameHUD keeps its ProgressBars as the data model; this node only paints.
## Clarity rules: dark slanted plates, bright flat segments, one accent per stat, no gradients on data.

const PORTRAIT_PATH := "res://assets/ui/crescent_portrait.png"
const SEGMENTS := 10
const SLANT := 14.0

const NAVY := Color(0.04, 0.08, 0.17, 0.94)
const NAVY_EDGE := Color(0.10, 0.20, 0.36, 1.0)
const CYAN := Color(0.22, 0.90, 1.0)
const LIME := Color(0.55, 0.95, 0.12)
const GOLD := Color(1.0, 0.72, 0.12)
const PEARL := Color(0.95, 0.96, 0.99)
const EMPTY := Color(0.10, 0.16, 0.28)
const INK := Color(0.02, 0.04, 0.09)

var hud: Node = null
var portrait: Texture2D = null
var title_text := "CRESCENT DRIVER"
var _font: Font = null
var _boss_shown := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if ResourceLoader.exists(PORTRAIT_PATH):
		portrait = load(PORTRAIT_PATH)
	var fv := FontVariation.new()
	fv.base_font = ThemeDB.fallback_font
	fv.variation_embolden = 0.9
	fv.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.22, 1), Vector2.ZERO)  # italic slant
	_font = fv

func _process(_dt: float) -> void:
	queue_redraw()

func _ratio(bar: Range) -> float:
	if bar == null or bar.max_value <= bar.min_value:
		return 0.0
	return clampf((bar.value - bar.min_value) / (bar.max_value - bar.min_value), 0.0, 1.0)

func _slanted(x: float, y: float, w: float, h: float, slant: float = SLANT) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x + slant, y), Vector2(x + w + slant, y), Vector2(x + w, y + h), Vector2(x, y + h)])

func _plate(pts: PackedVector2Array, fill: Color, edge: Color, width: float = 2.0) -> void:
	draw_colored_polygon(pts, fill)
	var loop := pts.duplicate()
	loop.append(pts[0])
	draw_polyline(loop, edge, width, true)

func _text(pos: Vector2, s: String, size: int, col: Color, outline: bool = true) -> void:
	if outline:
		draw_string_outline(_font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, INK)
	draw_string(_font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _segments(x: float, y: float, w: float, h: float, ratio: float, col: Color) -> void:
	_plate(_slanted(x - 3, y - 3, w + 6, h + 6, 8.0), INK, NAVY_EDGE, 1.5)
	var gap := 4.0
	var sw := (w - gap * (SEGMENTS - 1)) / SEGMENTS
	var lit := int(ceil(ratio * SEGMENTS - 0.001))
	for i in SEGMENTS:
		var sx := x + i * (sw + gap)
		var c := col if i < lit else EMPTY
		draw_colored_polygon(_slanted(sx, y, sw, h, 6.0), c)
		if i < lit:
			draw_colored_polygon(_slanted(sx + 2, y + 2, sw - 4, 3, 6.0), c.lightened(0.45))

func _tag(x: float, y: float, w: float, h: float, s: String) -> void:
	draw_colored_polygon(_slanted(x, y, w, h, 10.0), PEARL)
	_text(Vector2(x + 14, y + h - 5), s, 13, INK, false)

func _draw() -> void:
	if hud == null:
		return
	_draw_player_panel(Vector2(16, 14))
	var boss_box: Control = hud.get("boss_box")
	if boss_box != null and boss_box.visible:
		_draw_boss_bar()

func _draw_player_panel(o: Vector2) -> void:
	var w := 470.0
	var h := 104.0
	# Outer cyan frame + navy plate (chamfered like the mockup)
	var frame := PackedVector2Array([o + Vector2(18, 0), o + Vector2(w, 0), o + Vector2(w - 18, h), o + Vector2(0, h), o + Vector2(0, 30)])
	_plate(frame, NAVY, CYAN, 3.0)
	# Portrait well
	var pc := o + Vector2(52, 52)
	draw_circle(pc, 44, Color(0.07, 0.14, 0.28))
	if portrait != null:
		var src := Rect2(Vector2(150, 20), Vector2(980, 980))  # face crop of the 1254² bust
		draw_texture_rect_region(portrait, Rect2(pc - Vector2(46, 46), Vector2(92, 92)), src)
	draw_arc(pc, 45, 0, TAU, 48, CYAN, 3.0, true)
	# Title
	_text(o + Vector2(112, 30), title_text, 22, PEARL)
	# Stats
	var ratio_hp := _ratio(hud.get("hp_bar"))
	var ratio_en := _ratio(hud.get("energy_bar"))
	_tag(o.x + 108, o.y + 42, 104, 20, "INTEGRITY")
	_segments(o.x + 222, o.y + 44, 168, 16, ratio_hp, LIME if ratio_hp > 0.3 else Color(1.0, 0.30, 0.30))
	_tag(o.x + 100, o.y + 70, 104, 20, "ENERGY")
	_segments(o.x + 214, o.y + 72, 168, 16, ratio_en, CYAN)
	# AIR rings
	_text(o + Vector2(404, 46), "AIR", 18, PEARL)
	var boosts := int(hud.get("air_boosts_shown"))
	for i in 2:
		var c := o + Vector2(410 + i * 26, 74)
		draw_arc(c, 10, 0, TAU, 32, GOLD if i < boosts else EMPTY.lightened(0.2), 4.0, true)
		if i < boosts:
			draw_arc(c, 6, 0, TAU, 24, GOLD.lightened(0.5), 1.5, true)

func _draw_boss_bar() -> void:
	var vw := get_viewport_rect().size.x
	var vh := get_viewport_rect().size.y
	var bar: Range = hud.get("boss_bar")
	var r := _ratio(bar)
	_boss_shown = lerpf(_boss_shown, r, 0.08) if _boss_shown > r else r
	var lag: Range = hud.get("_boss_lag_bar")
	var lag_r := _ratio(lag) if lag != null else r
	var x := vw * 0.16
	var w := vw * 0.68
	var y := vh - 92.0
	var h := 22.0
	_plate(_slanted(x - 6, y - 6, w + 12, h + 12, 16.0), NAVY, PEARL, 2.0)
	draw_colored_polygon(_slanted(x, y, w, h, 12.0), EMPTY)
	if lag_r > r:
		draw_colored_polygon(_slanted(x, y, w * lag_r, h, 12.0), PEARL)
	if r > 0.0:
		draw_colored_polygon(_slanted(x, y, w * r, h, 12.0), GOLD)
		draw_colored_polygon(_slanted(x + 2, y + 3, w * r - 4, 4, 12.0), GOLD.lightened(0.5))
	# Name tag overlapping the bar's left end
	var name_label: Label = hud.get("boss_name_label")
	var title := name_label.text.split(" — ")[0] if name_label != null else "BOSS"
	var tw := 40.0 + title.length() * 15.0
	_plate(_slanted(x - 20, y - 12, tw, h + 24, 16.0), NAVY, PEARL, 2.0)
	_text(Vector2(x - 2, y + h + 3), title, 24, PEARL)
