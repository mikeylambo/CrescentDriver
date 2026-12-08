extends CanvasLayer

## Sibling story dialogue banner shown at Boss Deck entry & reconciliation.
## Built from the HUD production art (player panel frame) with the speaker's portrait,
## a slanted name tag in their colour and a typewriter line. Never takes input.
## Motion: drops + scales in, portrait pops, text types on, gentle fade out.
## Zero AI-buzzwords; reflects each sibling's virtue arc.

const HudPanelsScript = preload("res://scripts/ui/HudPanels.gd")
const FRAME_PATH := "res://assets/textures/ui/hud-production/player-panel-frame.png"
const TAG_PATH := "res://assets/textures/ui/hud-production/label-tag.png"
const SIZE := Vector2(640, 146.7)   # player-panel-frame 960x220 at 2/3
const TYPE_CPS := 55.0

var _panel: Control = null
var _speaker_lbl: Label = null
var _line_lbl: Label = null
var _timer: float = 0.0
var _shown: float = 0.0
var _age: float = 0.0
var _font: Font = null
var _frame: Texture2D = null
var _tag: Texture2D = null

const SIBLING_LINES := {
	"kanon_intro": ["KANON", "Every rail has a straight line, Crescent. Show me your form — not guesswork."],
	"kanon_clear": ["KANON", "...Clean angle. Discipline isn't a cage when you know how to bend the light. Take Ricochet."],
	"zippora_intro": ["ZIPPORA", "Two steps behind again! If you hesitate for half a beat, you're already outpaced."],
	"zippora_clear": ["ZIPPORA", "You actually caught my wake... Maybe steady rhythm beats frantic speed. Take Afterimage."],
	"hector_intro": ["HECTOR", "Nothing crosses these terraces without my leave. Holding fast keeps Meridian standing!"],
	"hector_clear": ["HECTOR", "I built walls when I should have built bridges. Share the strength — take Split."],
	"tyra_intro": ["TYRA", "I carried Keystone alone because no one else would. Let's see if your foundation holds."],
	"tyra_clear": ["TYRA", "We were never meant to hold the roof up alone. Build with me — take Construct Overdrive."],
	"skylight_intro": ["CRESCENT", "All four rings are spinning out of phase. Fresh Ink and Raw arcs — let's bring the dawn back."],
	"skylight_clear": ["ALL SIBLINGS", "Four colors, one skyline. Dawn breaks over Meridian!"],
}

## Speaker → [portrait path, uv centre, uv radius, accent colour]
const SPEAKERS := {
	"CRESCENT": ["res://assets/ui/crescent_portrait.png", Vector2(0.51, 0.415), 0.375, Color(1.0, 0.32, 0.36)],
	"KANON": ["res://assets/ui/kanon_portrait.png", Vector2(0.52, 0.47), 0.40, Color(0.25, 0.62, 1.0)],
	"ZIPPORA": ["res://assets/ui/zippora_portrait.png", Vector2(0.58, 0.44), 0.40, Color(1.0, 0.72, 0.12)],
	"HECTOR": ["res://assets/ui/hector_portrait.png", Vector2(0.58, 0.44), 0.40, Color(0.12, 0.86, 0.56)],
	"TYRA": ["res://assets/ui/tyra_portrait.png", Vector2(0.58, 0.50), 0.40, Color(0.68, 0.40, 1.0)],
}
var _portraits := {}

func _ready() -> void:
	layer = 12
	_build_ui()
	visible = false

func _build_ui() -> void:
	if _panel != null:
		return
	_font = HudPanelsScript.make_font(700, 92)
	if ResourceLoader.exists(FRAME_PATH):
		_frame = load(FRAME_PATH)
	if ResourceLoader.exists(TAG_PATH):
		_tag = load(TAG_PATH)
	_panel = Control.new()
	_panel.name = "BannerPanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.draw.connect(_draw_banner)
	add_child(_panel)
	# Labels hold the current line as data (and for tests); the banner paints its own text.
	_speaker_lbl = Label.new()
	_speaker_lbl.name = "Speaker"
	_speaker_lbl.visible = false
	_line_lbl = Label.new()
	_line_lbl.name = "Line"
	_line_lbl.visible = false
	_panel.add_child(_speaker_lbl)
	_panel.add_child(_line_lbl)

func show_beat(beat_id: String, duration: float = 4.2) -> void:
	if not SIBLING_LINES.has(beat_id):
		return
	var entry: Array = SIBLING_LINES[beat_id]
	show_custom(str(entry[0]), str(entry[1]), duration)

func show_custom(speaker: String, text: String, duration: float = 4.2) -> void:
	if _panel == null:
		_build_ui()
	_speaker_lbl.text = speaker
	_line_lbl.text = text
	_timer = duration
	_age = 0.0
	_shown = 0.0
	visible = true

func _process(delta: float) -> void:
	if not visible:
		return
	_age += delta
	_shown = minf(float(_line_lbl.text.length()), _shown + delta * TYPE_CPS)
	_timer -= delta
	if _timer <= 0.0:
		visible = false
	if _panel != null:
		_panel.queue_redraw()

func _portrait(speaker: String) -> Array:
	var key := speaker if SPEAKERS.has(speaker) else "CRESCENT"
	var spec: Array = SPEAKERS[key]
	if not _portraits.has(key) and ResourceLoader.exists(spec[0]):
		_portraits[key] = load(spec[0])
	return [_portraits.get(key), spec[1], spec[2], spec[3]]

func _draw_banner() -> void:
	var vp := _panel.get_viewport_rect().size
	var p := _panel
	var intro := ease(clampf(_age * 4.0, 0.0, 1.0), -2.2)
	var fade := clampf(_timer * 3.0, 0.0, 1.0)
	var s := lerpf(0.86, 1.0, intro)
	var size := SIZE * s
	var o := Vector2((vp.x - size.x) * 0.5 + 60.0, 124.0 - (1.0 - intro) * 30.0)
	var mod := Color(1, 1, 1, fade * intro)
	p.draw_set_transform(o, 0.0, Vector2(s, s))
	if _frame != null:
		p.draw_texture_rect(_frame, Rect2(Vector2.ZERO, SIZE), false, mod)
	var spk := _speaker_lbl.text
	var pd := _portrait(spk)
	var accent: Color = pd[3]
	# Portrait in the frame's aperture (centre 129,110 r66 at source → ×2/3)
	var pc := Vector2(86, 73.3)
	var pop := 1.0 + 0.18 * (1.0 - ease(clampf(_age * 5.0 - 0.3, 0.0, 1.0), -2.0))
	var pr := 43.0 * pop
	if pd[0] != null:
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		for i in 48:
			var a := TAU * i / 48.0
			var d := Vector2(cos(a), sin(a))
			pts.append(pc + d * pr)
			uvs.append(pd[1] + d * float(pd[2]))
		p.draw_colored_polygon(pts, mod, uvs, pd[0])
	p.draw_arc(pc, pr + 1.5, 0, TAU, 48, Color(accent.r, accent.g, accent.b, mod.a), 3.0, true)
	# Name tag
	if _tag != null:
		p.draw_texture_rect(_tag, Rect2(Vector2(150, 14), Vector2(172, 48) * 0.72), false, Color(accent.r, accent.g, accent.b, mod.a).lerp(Color(1, 1, 1, mod.a), 0.15))
	p.draw_string(_font, Vector2(166, 40), spk, HORIZONTAL_ALIGNMENT_LEFT, 110, 19, Color(0.02, 0.04, 0.09, mod.a))
	# Typewriter line
	var txt := _line_lbl.text.substr(0, int(_shown))
	p.draw_multiline_string(_font, Vector2(152, 74), txt, HORIZONTAL_ALIGNMENT_LEFT, 440.0, 17, 3, Color(0.95, 0.97, 1.0, mod.a), TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND)
	# Blinking cursor while typing
	if _shown < float(_line_lbl.text.length()) and int(_age * 8.0) % 2 == 0:
		p.draw_rect(Rect2(Vector2(586, 120), Vector2(10, 3)), Color(accent.r, accent.g, accent.b, mod.a))
	p.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
