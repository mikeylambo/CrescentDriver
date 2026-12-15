extends Control

## Phase 6 — Replayability Modes Hub: Time Attack, Style Trials, Boss Rush, Challenge Rooms.

const RunMetricsScript = preload("res://scripts/combat/RunMetrics.gd")
const KineticThemeScript = preload("res://scripts/ui/KineticTheme.gd")
const MenuKit := preload("res://scripts/ui/MenuKit.gd")

var selected_mode: String = "time_attack" # "time_attack" | "style_trial"

func _go(path: String) -> void:
	var st := get_node_or_null("/root/SceneTransition")
	if st != null and st.has_method("change_scene"):
		st.change_scene(path)
	else:
		get_tree().change_scene_to_file(path)

func _ready() -> void:
	theme = KineticThemeScript.build_theme()
	$Center/VBox/ModeRow/TimeAttackTab.pressed.connect(func(): _set_tab("time_attack"))
	$Center/VBox/ModeRow/StyleTrialTab.pressed.connect(func(): _set_tab("style_trial"))
	$Center/VBox/SunlineBtn.pressed.connect(func(): _launch_district("res://scenes/stages/SunlineSkyway.tscn"))
	$Center/VBox/PendulumBtn.pressed.connect(func(): _launch_district("res://scenes/stages/PendulumWorks.tscn"))
	$Center/VBox/CanopyBtn.pressed.connect(func(): _launch_district("res://scenes/stages/CanopyTerraces.tscn"))
	$Center/VBox/KeystoneBtn.pressed.connect(func(): _launch_district("res://scenes/stages/KeystoneHeights.tscn"))
	$Center/VBox/BossRushBtn.pressed.connect(_launch_boss_rush)
	$Center/VBox/ChallengeBtn.pressed.connect(_launch_challenges)
	$Center/VBox/BackBtn.pressed.connect(func():
		MenuKit.sfx(self, "ui_back")
		_go("res://scenes/ui/TitleScreen.tscn"))
	_refresh_labels()
	if is_inside_tree():
		_dress()
	focus_default()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		MenuKit.sfx(self, "ui_back")
		_go("res://scenes/ui/TitleScreen.tscn")
		get_viewport().set_input_as_handled()

func _dress() -> void:
	var bg := get_node_or_null("BG") as CanvasItem
	if bg != null:
		bg.visible = false
	MenuKit.add_backdrop(self, "res://assets/textures/parallax/keystone_backdrop.jpg")
	var vbox := $Center/VBox as VBoxContainer
	vbox.custom_minimum_size.x = 520
	$Center/VBox/Heading.visible = false
	var head := MenuKit.make_heading("MASTERY MODES", 48)
	vbox.add_child(head)
	vbox.move_child(head, 0)
	$Center/VBox/ModeSubtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	($Center/VBox/ModeRow as HBoxContainer).alignment = BoxContainer.ALIGNMENT_BEGIN
	$Center/VBox/ModeSubtitle.add_theme_color_override("font_color", MenuKit.GOLD)
	$Center/VBox/BackBtn.text = "BACK"
	MenuKit.dress_menu(self, "Center", 0.58)

func focus_default() -> void:
	var btn := get_node_or_null("Center/VBox/SunlineBtn") as Button
	if btn != null and btn.is_inside_tree():
		btn.grab_focus()

func _set_tab(m: String) -> void:
	selected_mode = m
	_refresh_labels()

func _format_record(mode_key: String, stage_key: String) -> String:
	var gs := get_node_or_null("/root/GameState") if is_inside_tree() else null
	if gs == null:
		return ""
	var rec_key := "%s:%s" % [mode_key, stage_key]
	var parts: Array[String] = []
	if gs.best_times.has(rec_key):
		parts.append("Best %s" % RunMetricsScript.format_time(float(gs.best_times[rec_key])))
	if gs.best_style_scores.has(rec_key):
		parts.append("%d pts" % int(gs.best_style_scores[rec_key]))
	if gs.best_ranks.has(rec_key):
		parts.append("Rank %s" % str(gs.best_ranks[rec_key]))
	return (" · " + " | ".join(parts)) if parts.size() > 0 else ""

func _refresh_labels() -> void:
	var mode_tag := "TIME ATTACK" if selected_mode == "time_attack" else "STYLE TRIAL"
	$Center/VBox/ModeSubtitle.text = "%s  ·  PICK A DISTRICT OR GAUNTLET" % mode_tag
	for pair in [["TimeAttackTab", "time_attack", "TIME ATTACK"], ["StyleTrialTab", "style_trial", "STYLE TRIAL"]]:
		var tab := get_node_or_null("Center/VBox/ModeRow/" + pair[0]) as Button
		if tab != null:
			tab.text = pair[2]
			tab.toggle_mode = true
			tab.set_pressed_no_signal(selected_mode == pair[1])
	$Center/VBox/SunlineBtn.text = "01  SUNLINE SKYWAY%s" % [_format_record(selected_mode, "sunline")]
	$Center/VBox/PendulumBtn.text = "02  PENDULUM WORKS%s" % [_format_record(selected_mode, "pendulum")]
	$Center/VBox/CanopyBtn.text = "03  CANOPY TERRACES%s" % [_format_record(selected_mode, "canopy")]
	$Center/VBox/KeystoneBtn.text = "04  KEYSTONE HEIGHTS%s" % [_format_record(selected_mode, "keystone")]
	$Center/VBox/BossRushBtn.text = "BOSS RUSH  ·  ALL FOUR SIBLINGS%s" % _format_record("boss_rush", "boss_rush")
	$Center/VBox/ChallengeBtn.text = "CHALLENGE ROOMS  ·  THREE TRIALS%s" % _format_record("challenge", "challenge_rooms")

func _launch_district(scene_path: String) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.run_mode = selected_mode
	_go(scene_path)

func _launch_boss_rush() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.run_mode = "boss_rush"
	_go("res://scenes/stages/BossRush.tscn")

func _launch_challenges() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.run_mode = "challenge"
	_go("res://scenes/stages/ChallengeRooms.tscn")
