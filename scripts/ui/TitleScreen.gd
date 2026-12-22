extends Control

## Pillar 3 & 9 — Kinetic Title Screen with 3 Save Slots, Difficulty display, and smooth SceneTransition wipes.

const KineticThemeScript = preload("res://scripts/ui/KineticTheme.gd")
const MenuKit := preload("res://scripts/ui/MenuKit.gd")
const HeroRig := preload("res://scripts/visual/HeroRigSetup.gd")

var _slot_buttons: Array[Button] = []
var _clear_slot_btn: Button = null

func _go(path: String) -> void:
	var st := get_node_or_null("/root/SceneTransition")
	if st != null and st.has_method("change_scene"):
		st.change_scene(path)
	else:
		get_tree().change_scene_to_file(path)

func _ready() -> void:
	theme = KineticThemeScript.build_theme()
	var gs = get_node_or_null("/root/GameState")
	var sm = get_node_or_null("/root/SaveManager")
	if gs != null and sm != null:
		sm.load_slot(gs, int(gs.active_slot))
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		if am.has_method("_apply_volumes"):
			am._apply_volumes()
		if am.has_method("start_ambient_music"):
			am.start_ambient_music()

	$Center/VBox/PlayBtn.pressed.connect(func(): _go("res://scenes/ui/DistrictSelect.tscn"))
	var modes_btn := get_node_or_null("Center/VBox/ModesBtn") as Button
	if modes_btn != null:
		modes_btn.pressed.connect(func(): _go("res://scenes/ui/ModesHub.tscn"))
	$Center/VBox/LabBtn.pressed.connect(func(): _go("res://scenes/stages/BenchmarkRoom.tscn"))
	$Center/VBox/QuitBtn.pressed.connect(func(): get_tree().quit())

	_build_save_slot_bar()
	_dress()
	focus_default()

func _dress() -> void:
	MenuKit.add_backdrop(self, "res://assets/textures/parallax/sunline_backdrop.png")
	var vbox := $Center/VBox as VBoxContainer
	vbox.custom_minimum_size.x = 420
	for n in ["Title", "Tagline"]:
		var l := vbox.get_node_or_null(n) as Control
		if l != null:
			l.visible = false
	var head := MenuKit.make_heading("CRESCENT DRIVER", 60, "DRAW THE ATTACK. MASTER THE MOMENTUM.")
	vbox.add_child(head)
	vbox.move_child(head, 0)
	var gap := Control.new()
	gap.custom_minimum_size.y = 18
	vbox.add_child(gap)
	vbox.move_child(gap, 1)
	$Center/VBox/PlayBtn.text = "STORY  ·  DISTRICTS"
	var modes_btn := get_node_or_null("Center/VBox/ModesBtn") as Button
	if modes_btn != null:
		modes_btn.text = "MASTERY MODES"
	$Center/VBox/LabBtn.text = "DRIVER LAB"
	$Center/VBox/QuitBtn.text = "QUIT"
	# Two-up rows keep the menu inside 720p now that it has six entries.
	_pair(vbox, $Center/VBox/LabBtn, _extra_btn("COLLECTION", "res://scenes/ui/Collection.tscn"))
	_pair(vbox, _extra_btn("CREDITS", "res://scenes/ui/CreditsScene.tscn"), $Center/VBox/QuitBtn)
	MenuKit.dress_menu(self, "Center", 0.46)
	_add_hero_showcase()

func _extra_btn(text: String, path: String) -> Button:
	var b := Button.new()
	b.name = text.capitalize() + "Btn"
	b.text = text
	b.pressed.connect(func(): _go(path))
	return b

func _pair(vbox: VBoxContainer, a: Button, b: Button) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	vbox.add_child(row)
	vbox.move_child(row, (a if a.get_parent() == vbox else b).get_index())
	for btn in [a, b]:
		if btn.get_parent() != null:
			btn.get_parent().remove_child(btn)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(btn)

## Crescent idling on the right, lit like gameplay, so the title shows the real character.
func _add_hero_showcase() -> void:
	var svc := SubViewportContainer.new()
	svc.name = "HeroShowcase"
	svc.stretch = true
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.anchor_left = 0.48
	add_child(svc)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	svc.add_child(vp)
	var cam := Camera3D.new()
	cam.position = Vector3(0.05, 0.58, 2.85)
	cam.fov = 32
	vp.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	vp.add_child(sun)
	var rig := Node3D.new()
	rig.set_script(HeroRig)
	rig.rotation_degrees.y = -35.0
	vp.add_child(rig)
	rig.call_deferred("play_anim", "Idle_A")

func _build_save_slot_bar() -> void:
	var vbox := get_node_or_null("Center/VBox") as VBoxContainer
	if vbox == null:
		return
	var header := Label.new()
	header.text = "PROFILE"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	header.modulate = Color(0.45, 0.92, 1.0)
	vbox.add_child(header)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.add_theme_constant_override("separation", 8)
	vbox.add_child(row)

	for s in range(1, 4):
		var b := Button.new()
		b.name = "SlotBtn%d" % s
		var slot_idx := s
		b.pressed.connect(func(): _select_slot(slot_idx))
		row.add_child(b)
		_slot_buttons.append(b)

	_clear_slot_btn = Button.new()
	_clear_slot_btn.name = "ClearSlotBtn"
	_clear_slot_btn.text = "RESET ACTIVE PROFILE"
	_clear_slot_btn.pressed.connect(_on_clear_active_slot)
	vbox.add_child(_clear_slot_btn)
	_refresh_slot_labels()

func _select_slot(slot_idx: int) -> void:
	var gs = get_node_or_null("/root/GameState")
	var sm = get_node_or_null("/root/SaveManager")
	if gs != null and sm != null:
		sm.load_slot(gs, slot_idx)
	_refresh_slot_labels()

func _on_clear_active_slot() -> void:
	var gs = get_node_or_null("/root/GameState")
	var sm = get_node_or_null("/root/SaveManager")
	if gs != null and sm != null:
		sm.delete_slot(int(gs.active_slot))
		gs.reset_progress_for_new_game()
	_refresh_slot_labels()

func _refresh_slot_labels() -> void:
	var gs = get_node_or_null("/root/GameState")
	var sm = get_node_or_null("/root/SaveManager")
	var active_s: int = int(gs.active_slot) if gs != null and "active_slot" in gs else 1
	for i in range(_slot_buttons.size()):
		var slot_idx := i + 1
		var star := "★ " if slot_idx == active_s else ""
		var summary := "EMPTY"
		if sm != null and sm.has_method("get_slot_summary"):
			var info: Dictionary = sm.get_slot_summary(slot_idx)
			if bool(info.get("exists", false)):
				var sibs := int(info.get("siblings", 0))
				var diff := str(info.get("difficulty", "standard")).to_upper()
				summary = "%d/4 · %s" % [sibs, diff]
		_slot_buttons[i].text = "%s%d · %s" % [star, slot_idx, summary]

func focus_default() -> void:
	var btn := get_node_or_null("Center/VBox/PlayBtn") as Button
	if btn != null and btn.is_inside_tree():
		btn.grab_focus()
