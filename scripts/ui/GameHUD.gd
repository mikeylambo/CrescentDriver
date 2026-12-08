extends CanvasLayer

## Pillar 3 — Bespoke Kinetic Crescent Driver HUD.
## Features: styled Integrity/Energy bars, Air Boost thruster pips, color-coded Sibling Rule badge,
## lagging Boss HP chip-drain bar, live DMC-style Combat Rank badge, and auto-switching Controller/KB glyphs.

const KineticThemeScript = preload("res://scripts/ui/KineticTheme.gd")
const HudPanelsScript = preload("res://scripts/ui/HudPanels.gd")

@onready var hp_bar: ProgressBar = $Root/TopLeft/IntegrityBar
@onready var energy_bar: ProgressBar = $Root/TopLeft/EnergyBar
@onready var boost_label: Label = $Root/TopLeft/BoostPips
@onready var mode_label: Label = $Root/BottomLeft/ModeShapeLabel
@onready var boss_box: VBoxContainer = $Root/BottomCenter
@onready var boss_name_label: Label = $Root/BottomCenter/BossName
@onready var boss_bar: ProgressBar = $Root/BottomCenter/BossBar

var _current_rule: String = "standard"
var _last_status: String = "HYBRID MODE · Ready"
var _run_label: Label = null
var _glyph_label: Label = null
var _style_badge: Label = null
var _boss_lag_bar: ProgressBar = null
var _panels: Control = null
var bound_player: Node = null
var air_boosts_shown: int = 2

var style_points: float = 0.0
var style_rank: String = "C"

func _ready() -> void:
	var root := get_node_or_null("Root") as Control
	if root != null:
		root.theme = KineticThemeScript.build_theme()
	KineticThemeScript.style_progress_bar(hp_bar, Color(0.95, 0.24, 0.36), Color(1.0, 0.52, 0.60))
	KineticThemeScript.style_progress_bar(energy_bar, Color(0.18, 0.88, 1.0), Color(0.45, 0.96, 1.0))
	KineticThemeScript.style_progress_bar(boss_bar, Color(0.24, 0.58, 1.0), Color(0.45, 0.86, 1.0))

	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		_current_rule = str(gs.active_rule)
		if gs.has_signal("mode_changed"):
			gs.mode_changed.connect(_on_mode_changed)
		if gs.has_signal("rule_changed"):
			gs.rule_changed.connect(_on_rule_changed)
	var st := get_node_or_null("/root/SceneTransition")
	if st != null and st.has_signal("input_device_changed"):
		st.input_device_changed.connect(_on_device_changed)

	_ensure_extra_hud()
	_refresh_status_label()

func _ensure_extra_hud() -> void:
	var root := get_node_or_null("Root")
	if root == null:
		return
	if _run_label == null:
		_run_label = Label.new()
		_run_label.name = "RunMetricsLabel"
		_run_label.anchor_left = 1.0
		_run_label.anchor_right = 1.0
		_run_label.offset_left = -480.0
		_run_label.offset_top = 16.0
		_run_label.offset_right = -18.0
		_run_label.offset_bottom = 48.0
		_run_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_run_label.visible = false
		root.add_child(_run_label)

	if _style_badge == null:
		_style_badge = Label.new()
		_style_badge.name = "StyleRankBadge"
		_style_badge.anchor_left = 1.0
		_style_badge.anchor_right = 1.0
		_style_badge.offset_left = -260.0
		_style_badge.offset_top = 52.0
		_style_badge.offset_right = -18.0
		_style_badge.offset_bottom = 86.0
		_style_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_style_badge.modulate = Color(0.45, 0.92, 1.0)
		_style_badge.text = "STYLE · C"
		_style_badge.self_modulate.a = 0.0
		root.add_child(_style_badge)

	if _glyph_label == null:
		_glyph_label = Label.new()
		_glyph_label.name = "GlyphHintLabel"
		_glyph_label.anchor_top = 1.0
		_glyph_label.anchor_bottom = 1.0
		_glyph_label.anchor_right = 1.0
		_glyph_label.offset_left = 18.0
		_glyph_label.offset_top = -28.0
		_glyph_label.offset_right = -18.0
		_glyph_label.offset_bottom = -6.0
		_glyph_label.modulate = Color(0.76, 0.86, 0.98, 0.86)
		var st := get_node_or_null("/root/SceneTransition") if is_inside_tree() else null
		var dev := str(st.last_input_device) if st != null and "last_input_device" in st else "keyboard"
		_glyph_label.text = KineticThemeScript.get_glyph_hint(dev)
		root.add_child(_glyph_label)
		# The always-on strip is retired: first-time contextual prompts teach instead.
		_glyph_label.visible = false
		var prompts := preload("res://scripts/ui/ButtonPrompts.gd").new()
		prompts.name = "ButtonPrompts"
		prompts.hud = self
		root.add_child(prompts)

	if _panels == null:
		# Painted mockup panels replace the plain bars visually; the bars stay as the data model.
		_panels = HudPanelsScript.new()
		_panels.name = "HudPanels"
		_panels.hud = self
		root.add_child(_panels)
		var top_left := root.get_node_or_null("TopLeft") as CanvasItem
		if top_left != null:
			top_left.modulate.a = 0.0
		if boss_box != null:
			boss_box.modulate.a = 0.0
		# Rule badge, style rank and shape card replace these text readouts (text kept for tests/data).
		var bl := root.get_node_or_null("BottomLeft") as CanvasItem
		if bl != null:
			bl.modulate.a = 0.0

	if boss_box != null and boss_bar != null and _boss_lag_bar == null:
		_boss_lag_bar = ProgressBar.new()
		_boss_lag_bar.name = "BossLagBar"
		_boss_lag_bar.custom_minimum_size = Vector2(420, 8)
		_boss_lag_bar.show_percentage = false
		KineticThemeScript.style_progress_bar(_boss_lag_bar, Color(1.0, 0.72, 0.16), Color(0.20, 0.32, 0.52))
		boss_box.add_child(_boss_lag_bar)

func _process(delta: float) -> void:
	# Smooth boss HP chip-drain lag bar
	if _boss_lag_bar != null and boss_bar != null and boss_box != null and boss_box.visible:
		_boss_lag_bar.max_value = boss_bar.max_value
		if _boss_lag_bar.value > boss_bar.value:
			_boss_lag_bar.value = maxf(boss_bar.value, _boss_lag_bar.value - delta * maxf(28.0, float(boss_bar.max_value) * 0.25))
		else:
			_boss_lag_bar.value = boss_bar.value

	# Live Style Rank gentle decay
	if style_points > 0.0:
		style_points = maxf(0.0, style_points - delta * 6.5)
		_update_style_badge()

func add_style_points(pts: float) -> void:
	style_points = clampf(style_points + pts, 0.0, 120.0)
	_update_style_badge()

func _update_style_badge() -> void:
	var next_rank := "C"
	var col := Color(0.68, 0.82, 0.96)
	if style_points >= 92.0:
		next_rank = "CRESCENT"
		col = Color(1.0, 0.86, 0.28)
	elif style_points >= 68.0:
		next_rank = "S"
		col = Color(1.0, 0.68, 0.16)
	elif style_points >= 44.0:
		next_rank = "A"
		col = Color(0.28, 0.96, 1.0)
	elif style_points >= 22.0:
		next_rank = "B"
		col = Color(0.32, 0.90, 0.56)
	style_rank = next_rank
	if _style_badge != null:
		_style_badge.text = "STYLE · %s" % style_rank
		_style_badge.modulate = col

func _on_device_changed(dev: String) -> void:
	if _glyph_label != null:
		_glyph_label.text = KineticThemeScript.get_glyph_hint(dev)

func set_run_readout(text: String) -> void:
	_ensure_extra_hud()
	if _run_label == null:
		return
	_run_label.text = text
	_run_label.visible = (text != "")

func _refresh_status_label() -> void:
	if mode_label:
		var badge := KineticThemeScript.get_rule_shape_badge(_current_rule)
		mode_label.text = "[%s RULE: %s] · %s" % [badge, _current_rule.to_upper(), _last_status]
		mode_label.modulate = KineticThemeScript.get_rule_color(_current_rule).lightened(0.35)

func bind_player(player: Node) -> void:
	if player == null:
		return
	bound_player = player
	if player.has_signal("integrity_changed"):
		player.integrity_changed.connect(_on_hp)
	if player.has_signal("energy_changed"):
		player.energy_changed.connect(_on_energy)
	if player.has_signal("air_boosts_changed"):
		player.air_boosts_changed.connect(_on_boosts)
	if player.has_signal("cast_executed"):
		player.cast_executed.connect(_on_cast)
	if player.has_signal("cast_rejected"):
		player.cast_rejected.connect(_on_cast_rejected)
	if player.has_signal("parry_landed"):
		player.parry_landed.connect(func(_p: Vector3): add_style_points(34.0))
	_on_hp(int(player.get("integrity")) if "integrity" in player else 100)
	_on_energy(float(player.get("energy")) if "energy" in player else 100.0)
	_on_boosts(int(player.get("air_boosts")) if "air_boosts" in player else 2)

func show_boss(title: String, hp: int, max_hp: int) -> void:
	if boss_box == null:
		return
	var was_hidden := not boss_box.visible
	boss_box.visible = true
	boss_name_label.text = title
	boss_bar.max_value = max_hp
	boss_bar.value = hp
	if _boss_lag_bar != null:
		_boss_lag_bar.max_value = max_hp
		if was_hidden or hp > _boss_lag_bar.value:
			_boss_lag_bar.value = hp

## Sector cleared → pulsing "GO" chevrons at the right edge, where the exit is.
var _go_lbl: Label = null
var _go_tw: Tween = null

func show_go(on: bool) -> void:
	if _go_lbl == null:
		if not on:
			return
		_go_lbl = Label.new()
		_go_lbl.name = "GoPrompt"
		_go_lbl.text = "GO ›››"
		_go_lbl.add_theme_font_override("font", load("res://scripts/ui/HudPanels.gd").make_font(800, 88))
		_go_lbl.add_theme_font_size_override("font_size", 46)
		_go_lbl.add_theme_color_override("font_color", Color(1.0, 0.8, 0.25))
		_go_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.12))
		_go_lbl.add_theme_constant_override("outline_size", 10)
		_go_lbl.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		_go_lbl.offset_left = -220
		_go_lbl.offset_right = -36
		_go_lbl.offset_top = -40
		_go_lbl.offset_bottom = 20
		_go_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_go_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_go_lbl)
	if _go_tw != null:
		_go_tw.kill()
	_go_lbl.visible = on
	if on:
		_go_lbl.modulate.a = 1.0
		_go_tw = _go_lbl.create_tween().set_loops()
		_go_tw.tween_property(_go_lbl, "offset_left", -200.0, 0.35).set_trans(Tween.TRANS_SINE)
		_go_tw.tween_property(_go_lbl, "offset_left", -220.0, 0.35).set_trans(Tween.TRANS_SINE)

func hide_boss() -> void:
	if boss_box != null:
		boss_box.visible = false

func _on_hp(v: int) -> void:
	if hp_bar:
		hp_bar.value = v

func _on_energy(v: float) -> void:
	if energy_bar:
		energy_bar.value = v

func _on_boosts(count: int) -> void:
	air_boosts_shown = count
	if boost_label:
		boost_label.text = "THRUSTERS: " + ("◆ ".repeat(maxi(0, count)) + "◇ ".repeat(maxi(0, 2 - count))).strip_edges()

func _on_mode_changed(new_mode: String) -> void:
	_last_status = "%s MODE · Ready" % new_mode.to_upper()
	_refresh_status_label()

func _on_rule_changed(new_rule: String) -> void:
	_current_rule = new_rule
	add_style_points(8.0)
	_refresh_status_label()

func _on_cast_rejected(reason: String) -> void:
	if _panels != null:
		_panels.notify_rejected(reason)
	if reason == "insufficient_energy":
		_last_status = "LOW ENERGY · Timed Parry to refuel!"
		_refresh_status_label()

func _on_cast(shape_data: Dictionary, is_fresh: bool) -> void:
	if _panels != null:
		_panels.notify_cast(shape_data, is_fresh)
	var tag := "FRESH INK" if is_fresh else "QUICK"
	var mode_str := "RAW" if shape_data.get("is_raw", false) else "HYBRID"
	_last_status = "%s · %s (%s)" % [mode_str, str(shape_data.get("name", "Ready")), tag]
	add_style_points(20.0 if is_fresh else 7.0)
	_refresh_status_label()
