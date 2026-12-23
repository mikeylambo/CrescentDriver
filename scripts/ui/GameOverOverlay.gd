extends CanvasLayer
## Shown when Crescent runs out of Integrity: he falls, the stage freezes, then one press retries.

const KineticThemeScript = preload("res://scripts/ui/KineticTheme.gd")
const MenuKit := preload("res://scripts/ui/MenuKit.gd")
const CORAL := Color(1.0, 0.38, 0.40)
const FALL_TIME := 1.25     # let the fall read before the menu

var _retry := Callable()
var _timed_run := false
var retry_btn: Button = null

## `retry` puts the stage back in play. `timed_run` modes restart from the top instead of the arena.
static func open(stage: Node, retry: Callable, timed_run: bool) -> void:
	if not stage.is_inside_tree():
		retry.call()   # bare instance (unit tests): nothing to show
		return
	if stage.get_node_or_null("GameOver") != null:
		return
	var o: CanvasLayer = load("res://scripts/ui/GameOverOverlay.gd").new()
	o.name = "GameOver"
	o._retry = retry
	o._timed_run = timed_run
	stage.add_child(o)

func _ready() -> void:
	layer = 18
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	# Shots and constructs still in flight cannot finish a fight that is already lost.
	for n in get_tree().get_nodes_in_group("transient_entities"):
		n.queue_free()
	await get_tree().create_timer(FALL_TIME, false, false, true).timeout
	if not is_inside_tree():
		return
	_build()
	visible = true
	get_tree().paused = true
	retry_btn.grab_focus()

func _exit_tree() -> void:
	if visible:
		get_tree().paused = false

func _build() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.04, 0.10, 0.62)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.theme = KineticThemeScript.build_theme()
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(480, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.07, 0.15, 0.96)
	sb.border_color = CORAL
	sb.set_border_width_all(3)
	sb.border_width_left = 12
	sb.skew = Vector2(0.06, 0)
	sb.content_margin_left = 34
	sb.content_margin_right = 30
	sb.content_margin_top = 24
	sb.content_margin_bottom = 26
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)
	var h := Label.new()
	h.text = "GAME OVER"
	h.add_theme_font_override("font", MenuKit.HudPanels.make_font(800, 88))
	h.add_theme_font_size_override("font_size", 52)
	h.add_theme_color_override("font_color", CORAL)
	h.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.12))
	h.add_theme_constant_override("outline_size", 8)
	vb.add_child(h)
	retry_btn = _button(vb, "RESTART RUN" if _timed_run else "RETRY THIS ARENA", _on_retry)
	_button(vb, "LEAVE FOR MODES" if _timed_run else "DISTRICT SELECT", _on_leave)
	center.modulate.a = 0.0
	center.create_tween().tween_property(center, "modulate:a", 1.0, 0.15)

func _button(vb: VBoxContainer, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 48)
	vb.add_child(b)
	MenuKit.wire_button(b, vb.get_child_count())
	b.pressed.connect(action)
	return b

func _on_retry() -> void:
	get_tree().paused = false
	visible = false
	name = "GameOverDone"
	queue_free()
	_retry.call()

func _on_leave() -> void:
	get_tree().paused = false
	var path := "res://scenes/ui/ModesHub.tscn" if _timed_run else "res://scenes/ui/DistrictSelect.tscn"
	var st := get_node_or_null("/root/SceneTransition")
	if st != null:
		st.change_scene(path)
	else:
		get_tree().change_scene_to_file(path)
