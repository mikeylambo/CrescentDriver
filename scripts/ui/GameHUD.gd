extends CanvasLayer

## Pillar 3 — Bespoke Kinetic Crescent Driver HUD.
## Features: styled Integrity/Energy bars, Air Boost thruster pips, color-coded Sibling Rule badge,
## lagging Boss HP chip-drain bar, live DMC-style Combat Rank badge, and auto-switching Controller/KB glyphs.

const KineticThemeScript = preload("res://scripts/ui/KineticTheme.gd")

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
var _air_rings: Control
var _air_charges := 2
var _rule_badge: Label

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
	if boost_label != null:
		boost_label.text = "AIR"
		_air_rings = Control.new()
		_air_rings.position = Vector2(37, 0)
		_air_rings.mouse_filter = Control.MOUSE_FILTER_IGNORE
		boost_label.add_child(_air_rings)
		_air_rings.draw.connect(_draw_air_rings)
	_build_gameplay_hud()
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
		mode_label.text = _last_status
	if _rule_badge:
		_rule_badge.text = _current_rule.to_upper()
		_rule_badge.modulate = KineticThemeScript.get_rule_color(_current_rule).lightened(0.38)

func bind_player(player: Node) -> void:
	if player == null:
		return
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
	_air_charges = clampi(count, 0, 2)
	if _air_rings != null:
		_air_rings.queue_redraw()

func _build_gameplay_hud() -> void:
	var left := $Root/TopLeft as Control
	left.position = Vector2(141, 37)
	for index in range(2):
		var meter := Label.new()
		meter.position = Vector2(111, 37 + 22 * index)
		meter.text = "HP" if index == 0 else "EN"
		meter.add_theme_font_size_override("font_size", 12)
		$Root.add_child(meter)
	var portrait := TextureRect.new()
	portrait.position = Vector2(22, 17)
	portrait.size = Vector2(76, 76)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var portrait_path := "res://assets/textures/ui/crescent-portrait.webp"
	if ResourceLoader.exists(portrait_path):
		portrait.texture = load(portrait_path)
	$Root.add_child(portrait)

	var title := Label.new()
	title.position = Vector2(111, 13)
	title.text = "CRESCENT DRIVER"
	title.add_theme_font_size_override("font_size", 17)
	$Root.add_child(title)

	var rule_panel := PanelContainer.new()
	rule_panel.anchor_left = 1.0
	rule_panel.anchor_right = 1.0
	rule_panel.offset_left = -158
	rule_panel.offset_right = -18
	rule_panel.offset_top = 12
	rule_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule_panel.add_theme_stylebox_override("panel", KineticThemeScript.make_box(
		Color("#0b1932"), Color("#4681ad"), 1, 5, 10, 4))
	_rule_badge = Label.new()
	_rule_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rule_badge.add_theme_font_size_override("font_size", 14)
	rule_panel.add_child(_rule_badge)
	$Root.add_child(rule_panel)
	_run_label.offset_top = 44
	_run_label.offset_bottom = 66
	_style_badge.offset_top = 68
	_style_badge.offset_bottom = 90
	KineticThemeScript.style_progress_bar(hp_bar, Color("#a5e833"), Color("#526e25"))
	KineticThemeScript.style_progress_bar(energy_bar, Color("#1be5fa"), Color("#388297"))
	var bezel := Control.new()
	bezel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Root.add_child(bezel)
	$Root.move_child(bezel, 0)
	bezel.draw.connect(func():
		var points := PackedVector2Array([Vector2(21, 9), Vector2(410, 9), Vector2(427, 25),
			Vector2(410, 105), Vector2(21, 105), Vector2(8, 91), Vector2(8, 24)])
		bezel.draw_colored_polygon(points, Color(0.03, 0.08, 0.18, 0.95))
		points.append(points[0])
		bezel.draw_polyline(points, Color("#69e8ff"), 2.0, true))
	for bar in [hp_bar, energy_bar]:
		var dividers := Control.new()
		dividers.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.add_child(dividers)
		dividers.draw.connect(func():
			for segment in range(1, 10):
				var x: float = bar.size.x * float(segment) / 10.0
				dividers.draw_line(Vector2(x + 2, 2), Vector2(x - 2, bar.size.y - 2), Color(0.04, 0.09, 0.18, 0.80), 1.5, true))
		bar.resized.connect(dividers.queue_redraw)
	if _air_rings != null:
		_air_rings.queue_redraw()

func _draw_air_rings() -> void:
	for i in range(2):
		var center := Vector2(9 + 20 * i, 11)
		var color := Color(1.0, 0.76, 0.24) if i < _air_charges else Color(0.48, 0.53, 0.62)
		_air_rings.draw_polyline(PackedVector2Array([center + Vector2(-4, -5), center + Vector2(2, 0),
			center + Vector2(-4, 5)]), color, 2.8, true)

func _on_mode_changed(new_mode: String) -> void:
	_last_status = "%s MODE · Ready" % new_mode.to_upper()
	_refresh_status_label()

func _on_rule_changed(new_rule: String) -> void:
	_current_rule = new_rule
	add_style_points(8.0)
	_refresh_status_label()

func _on_cast_rejected(reason: String) -> void:
	if reason == "insufficient_energy":
		_last_status = "LOW ENERGY · Timed Parry to refuel!"
		_refresh_status_label()

func _on_cast(shape_data: Dictionary, is_fresh: bool) -> void:
	var tag := "FRESH INK" if is_fresh else "QUICK"
	var mode_str := "RAW" if shape_data.get("is_raw", false) else "HYBRID"
	_last_status = "%s · %s (%s)" % [mode_str, str(shape_data.get("name", "Ready")), tag]
	add_style_points(20.0 if is_fresh else 7.0)
	_refresh_status_label()
