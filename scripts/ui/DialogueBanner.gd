extends CanvasLayer

## Non-intrusive sibling story dialogue banner shown at Boss Deck entry & reconciliation.
## Zero AI-buzzwords; reflects each sibling's virtue arc.

var _panel: PanelContainer = null
var _speaker_lbl: Label = null
var _line_lbl: Label = null
var _timer: float = 0.0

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

func _ready() -> void:
	layer = 12
	_build_ui()
	visible = false

func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.anchor_left = 0.40
	_panel.anchor_right = 0.76
	_panel.anchor_top = 0.03
	_panel.anchor_bottom = 0.17
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speaker_lbl = Label.new()
	_speaker_lbl.name = "Speaker"
	_speaker_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speaker_lbl.modulate = Color(0.45, 0.92, 1.0)
	vb.add_child(_speaker_lbl)
	_line_lbl = Label.new()
	_line_lbl.name = "Line"
	_line_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_line_lbl)
	_panel.add_child(vb)
	add_child(_panel)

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
	visible = true

func _process(delta: float) -> void:
	if not visible:
		return
	_timer -= delta
	if _timer <= 0.0:
		visible = false
