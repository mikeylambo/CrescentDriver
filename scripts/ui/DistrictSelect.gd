extends Control

const KineticThemeScript = preload("res://scripts/ui/KineticTheme.gd")
const MenuKit := preload("res://scripts/ui/MenuKit.gd")
const PX := "res://assets/textures/parallax/"
## Button -> [backdrop, sibling, portrait, accent, district name]
const PREVIEW := {
	"SunlineBtn": [PX + "sunline_backdrop.png", "KANON", "res://assets/ui/kanon_portrait.png", Color(0.0, 0.62, 1.0), "SUNLINE SKYWAY"],
	"PendulumBtn": [PX + "pendulum_backdrop.jpg", "ZIPPORA", "res://assets/ui/zippora_portrait.png", Color(1.0, 0.68, 0.1), "PENDULUM WORKS"],
	"CanopyBtn": [PX + "canopy_backdrop.jpg", "HECTOR", "res://assets/ui/hector_portrait.png", Color(0.1, 0.86, 0.52), "CANOPY TERRACES"],
	"KeystoneBtn": [PX + "keystone_backdrop.jpg", "TYRA", "res://assets/ui/tyra_portrait.png", Color(0.62, 0.38, 1.0), "KEYSTONE HEIGHTS"],
	"FinaleBtn": [PX + "skylight_backdrop.jpg", "THE SKYLIGHT ENGINE", "", Color(1.0, 0.85, 0.45), "FINALE"],
}

var _backdrop: TextureRect = null
var _portrait: TextureRect = null
var _card: PanelContainer = null
var _card_style: StyleBoxFlat = null
var _card_x := 0.0
var _name_lbl: Label = null
var _district_lbl: Label = null

func _go(path: String) -> void:
	var st := get_node_or_null("/root/SceneTransition")
	if st != null and st.has_method("change_scene"):
		st.change_scene(path)
	else:
		get_tree().change_scene_to_file(path)

func _ready() -> void:
	theme = KineticThemeScript.build_theme()
	_refresh_status()
	$Center/VBox/SunlineBtn.pressed.connect(func(): _open_story("res://scenes/stages/SunlineSkyway.tscn"))
	$Center/VBox/PendulumBtn.pressed.connect(func(): _open_story("res://scenes/stages/PendulumWorks.tscn"))
	$Center/VBox/CanopyBtn.pressed.connect(func(): _open_story("res://scenes/stages/CanopyTerraces.tscn"))
	$Center/VBox/KeystoneBtn.pressed.connect(func(): _open_story("res://scenes/stages/KeystoneHeights.tscn"))
	$Center/VBox/FinaleBtn.pressed.connect(func(): _open_story("res://scenes/stages/SkylightEngine.tscn"))
	$Center/VBox/UnlockBtn.pressed.connect(_on_unlock_all)
	$Center/VBox/BackBtn.pressed.connect(func():
		MenuKit.sfx(self, "ui_back")
		_go("res://scenes/ui/TitleScreen.tscn"))
	_dress()
	focus_default()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		MenuKit.sfx(self, "ui_back")
		_go("res://scenes/ui/TitleScreen.tscn")
		get_viewport().set_input_as_handled()

func _dress() -> void:
	_backdrop = MenuKit.add_backdrop(self, PREVIEW["SunlineBtn"][0])
	var vbox := $Center/VBox as VBoxContainer
	vbox.custom_minimum_size.x = 440
	var old := vbox.get_child(0) as Label
	if old != null:
		old.visible = false
	var head := MenuKit.make_heading("DISTRICTS", 48, "CHOOSE A SIBLING TO FACE")
	vbox.add_child(head)
	vbox.move_child(head, 0)
	_card = PanelContainer.new()
	_card.name = "SiblingCard"
	_card.size = Vector2(400, 400)
	_card.position = Vector2(size.x * 0.76 - 200, size.y * 0.47 - 200)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_style = StyleBoxFlat.new()
	_card_style.bg_color = Color(0.03, 0.07, 0.15)
	_card_style.set_border_width_all(5)
	_card_style.border_width_left = 12
	_card_style.shadow_color = Color(0, 0, 0, 0.45)
	_card_style.shadow_size = 18
	_card_style.content_margin_left = 14
	_card_style.content_margin_right = 7
	_card_style.content_margin_top = 7
	_card_style.content_margin_bottom = 7
	_card.add_theme_stylebox_override("panel", _card_style)
	add_child(_card)
	_portrait = TextureRect.new()
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.flip_h = true  # face toward the menu
	_card.add_child(_portrait)
	_name_lbl = Label.new()
	_name_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_name_lbl.anchor_left = 0.52
	_name_lbl.offset_top = -108
	_name_lbl.offset_bottom = -60
	_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_lbl.add_theme_font_override("font", MenuKit.HudPanels.make_font(800, 88))
	_name_lbl.add_theme_font_size_override("font_size", 44)
	_name_lbl.add_theme_constant_override("outline_size", 10)
	_name_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.12))
	add_child(_name_lbl)
	_district_lbl = Label.new()
	_district_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_district_lbl.anchor_left = 0.52
	_district_lbl.offset_top = -60
	_district_lbl.offset_bottom = -30
	_district_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_district_lbl.add_theme_font_size_override("font_size", 18)
	add_child(_district_lbl)
	$Center/VBox/UnlockBtn.text = "LAB: UNLOCK ALL RULES + FINALE"
	$Center/VBox/UnlockBtn.visible = OS.is_debug_build()  # dev shortcut; hidden from playtesters
	$Center/VBox/BackBtn.text = "BACK"
	MenuKit.dress_menu(self, "Center", 0.48)
	for key in PREVIEW:
		var b := vbox.get_node_or_null(key) as Button
		if b != null:
			b.focus_entered.connect(_preview.bind(key))
	_preview("SunlineBtn")

func _preview(key: String) -> void:
	var p: Array = PREVIEW[key]
	MenuKit.swap_backdrop(_backdrop, p[0])
	var tex: Texture2D = load(p[2]) if p[2] != "" else null
	_portrait.texture = tex
	_portrait.visible = tex != null
	_card_style.border_color = p[3]
	if _card_x == 0.0:
		_card_x = _card.position.x
	_card.modulate = Color(1, 1, 1, 0)
	_card.position.x = _card_x + 40
	var tw := _card.create_tween().set_parallel()
	tw.tween_property(_card, "modulate:a", 1.0, 0.2)
	tw.tween_property(_card, "position:x", _card_x, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_name_lbl.text = p[1]
	_name_lbl.add_theme_color_override("font_color", p[3])
	_district_lbl.text = p[4]

func focus_default() -> void:
	var btn := get_node_or_null("Center/VBox/SunlineBtn") as Button
	if btn != null and btn.is_inside_tree():
		btn.grab_focus()

func _refresh_status() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	$Center/VBox/SunlineBtn.text = "01  SUNLINE SKYWAY" + ("   ✓ RECONCILED" if gs.ricochet_unlocked else "")
	$Center/VBox/PendulumBtn.text = "02  PENDULUM WORKS" + ("   ✓ RECONCILED" if gs.afterimage_unlocked else "")
	$Center/VBox/CanopyBtn.text = "03  CANOPY TERRACES" + ("   ✓ RECONCILED" if gs.split_unlocked else "")
	$Center/VBox/KeystoneBtn.text = "04  KEYSTONE HEIGHTS" + ("   ✓ RECONCILED" if gs.construct_overdrive_unlocked else "")
	for pair in [["SunlineBtn", "sunline"], ["PendulumBtn", "pendulum"], ["CanopyBtn", "canopy"], ["KeystoneBtn", "keystone"]]:
		get_node("Center/VBox/" + pair[0]).text += "   ◆ %d/%d" % [gs.shard_count(pair[1]), gs.UnlocksScript.SHARDS[pair[1]].size()]
	$Center/VBox/FinaleBtn.disabled = not gs.all_siblings_reconciled()
	$Center/VBox/FinaleBtn.text = "05  THE SKYLIGHT ENGINE" if gs.all_siblings_reconciled() else "05  LOCKED · RECONCILE ALL FOUR"

func _open_story(scene_path: String) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.run_mode = "story"
	_go(scene_path)

func _on_unlock_all() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.unlock_all_for_lab()
		_refresh_status()
