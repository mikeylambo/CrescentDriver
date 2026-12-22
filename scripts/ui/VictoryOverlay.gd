extends CanvasLayer

const KineticThemeScript = preload("res://scripts/ui/KineticTheme.gd")
const MenuKit := preload("res://scripts/ui/MenuKit.gd")

var _stats_row: HBoxContainer = null

var _second_target := "res://scenes/stages/BenchmarkRoom.tscn"
var replay_scene_path: String = "res://scenes/stages/SunlineSkyway.tscn"

func _go(path: String) -> void:
	var st := get_node_or_null("/root/SceneTransition")
	if st != null and st.has_method("change_scene"):
		st.change_scene(path)
	else:
		get_tree().change_scene_to_file(path)

func _ready() -> void:
	var center := get_node_or_null("Center") as Control
	if center != null:
		center.theme = KineticThemeScript.build_theme()
	$Center/Panel/VBox/ReplayBtn.pressed.connect(func(): _go(replay_scene_path))
	$Center/Panel/VBox/LabBtn.pressed.connect(func(): _go(_second_target))
	$Center/Panel/VBox/TitleBtn.pressed.connect(func():
		var gs := get_node_or_null("/root/GameState")
		var target := "res://scenes/ui/ModesHub.tscn" if (gs != null and "run_mode" in gs and str(gs.run_mode) != "story") else "res://scenes/ui/DistrictSelect.tscn"
		_go(target)
	)
	_dress()
	visibility_changed.connect(_on_shown)
	if visible:
		focus_default()

func _dress() -> void:
	var panel := get_node_or_null("Center/Panel") as PanelContainer
	if panel == null:
		return
	panel.custom_minimum_size = Vector2(560, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.07, 0.15, 0.96)
	sb.border_color = MenuKit.GOLD
	sb.set_border_width_all(3)
	sb.border_width_left = 12
	sb.skew = Vector2(0.06, 0)
	sb.content_margin_left = 34
	sb.content_margin_right = 30
	sb.content_margin_top = 24
	sb.content_margin_bottom = 26
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 24
	panel.add_theme_stylebox_override("panel", sb)
	var vb := $Center/Panel/VBox as VBoxContainer
	vb.add_theme_constant_override("separation", 10)
	var h := $Center/Panel/VBox/Heading as Label
	h.add_theme_font_override("font", MenuKit.HudPanels.make_font(800, 88))
	h.add_theme_font_size_override("font_size", 40)
	h.add_theme_color_override("font_color", MenuKit.GOLD)
	h.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.12))
	h.add_theme_constant_override("outline_size", 8)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var note := $Center/Panel/VBox/UnlockNote as Label
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	note.add_theme_color_override("font_color", MenuKit.CYAN)
	_stats_row = HBoxContainer.new()
	_stats_row.name = "Stats"
	_stats_row.add_theme_constant_override("separation", 10)
	vb.add_child(_stats_row)
	vb.move_child(_stats_row, note.get_index() + 1)
	for b in vb.get_children():
		if b is Button:
			MenuKit.wire_button(b as Button, b.get_index())

## Pop in, then count the stat tiles up one by one.
func _on_shown() -> void:
	if not visible:
		return
	var panel := get_node_or_null("Center/Panel") as Control
	if panel == null or not panel.is_inside_tree():
		return
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2(0.9, 0.9)
	panel.modulate.a = 0.0
	var tw := panel.create_tween().set_parallel()
	tw.tween_property(panel, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "modulate:a", 1.0, 0.15)
	if _stats_row != null:
		var i := 0
		for tile in _stats_row.get_children():
			(tile as Control).modulate.a = 0.0
			var tt := (tile as Control).create_tween()
			tt.tween_interval(0.25 + 0.12 * i)
			tt.tween_property(tile, "modulate:a", 1.0, 0.15)
			tt.tween_callback(func(): MenuKit.sfx(self, "ui_move"))
			i += 1

func _stat_tile(label: String, value: String, gold: bool) -> Control:
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.12, 0.24)
	sb.border_color = MenuKit.GOLD if gold else Color(0.22, 0.44, 0.72)
	sb.set_border_width_all(2)
	sb.skew = Vector2(0.18, 0)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 8
	pc.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	pc.add_child(v)
	var l := Label.new()
	l.text = label
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color(0.6, 0.72, 0.9))
	v.add_child(l)
	var val := Label.new()
	val.text = value
	val.add_theme_font_override("font", MenuKit.HudPanels.make_font(800, 88))
	val.add_theme_font_size_override("font_size", 30)
	val.add_theme_color_override("font_color", MenuKit.GOLD if gold else Color(0.97, 0.98, 1.0))
	v.add_child(val)
	return pc

func configure(heading: String, unlock_note: String, replay_scene: String) -> void:
	replay_scene_path = replay_scene
	var h := get_node_or_null("Center/Panel/VBox/Heading") as Label
	if h != null:
		h.text = heading
	# The note arrives as "STORY · STORY · TIME · N PTS · RANK X": story stays a line, stats become tiles.
	var story: Array[String] = []
	var stats: Array = []
	for part in unlock_note.split("·"):
		var ptxt := part.strip_edges()
		if ptxt.ends_with("PTS"):
			stats.append(["SCORE", ptxt.trim_suffix("PTS").strip_edges(), false])
		elif ptxt.begins_with("RANK"):
			stats.append(["RANK", ptxt.trim_prefix("RANK").strip_edges(), true])
		elif ptxt.contains(":") and ptxt.replace(":", "").replace(".", "").is_valid_int():
			stats.append(["TIME", ptxt, false])
		elif ptxt != "":
			story.append(ptxt)
	var note := get_node_or_null("Center/Panel/VBox/UnlockNote") as Label
	if note != null:
		note.text = "  ·  ".join(story)
	if _stats_row != null:
		for c in _stats_row.get_children():
			c.queue_free()
		for st in stats:
			_stats_row.add_child(_stat_tile(st[0], st[1], st[2]))
		_stats_row.visible = not stats.is_empty()
	var rbtn := get_node_or_null("Center/Panel/VBox/ReplayBtn") as Button
	if rbtn != null:
		rbtn.text = "REPLAY STAGE"
	var lab := get_node_or_null("Center/Panel/VBox/LabBtn") as Button
	if lab != null:
		var rule := "Ricochet"
		for r in ["Afterimage", "Split", "Construct Overdrive"]:
			if unlock_note.to_upper().contains(r.to_upper() + " UNLOCKED"):
				rule = r
		lab.text = "TRY %s IN THE LAB" % rule.to_upper()
		_second_target = "res://scenes/stages/BenchmarkRoom.tscn"
		if replay_scene.ends_with("SkylightEngine.tscn"):
			lab.text = "CREDITS"
			_second_target = "res://scenes/ui/CreditsScene.tscn"
	var tbtn := get_node_or_null("Center/Panel/VBox/TitleBtn") as Button
	if tbtn != null:
		tbtn.text = "DISTRICT SELECT"

func focus_default() -> void:
	var btn := get_node_or_null("Center/Panel/VBox/ReplayBtn") as Button
	if btn != null and btn.is_inside_tree():
		btn.grab_focus()
