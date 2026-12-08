extends Control

## Pillar 3 & 9 — Kinetic Title Screen with 3 Save Slots, Difficulty display, and smooth SceneTransition wipes.

const KineticThemeScript = preload("res://scripts/ui/KineticTheme.gd")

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
	$Center/VBox/PracticeBtn.pressed.connect(func(): _go("res://scenes/stages/SunrailPractice.tscn"))
	$Center/VBox/PendulumPracticeBtn.pressed.connect(func(): _go("res://scenes/stages/PendulumPractice.tscn"))
	if OS.has_feature("web"):
		$Center/VBox/QuitBtn.hide()
	var modes_btn := get_node_or_null("Center/VBox/ModesBtn") as Button
	if modes_btn != null:
		modes_btn.pressed.connect(func(): _go("res://scenes/ui/ModesHub.tscn"))
	$Center/VBox/LabBtn.pressed.connect(func(): _go("res://scenes/stages/BenchmarkRoom.tscn"))
	$Center/VBox/QuitBtn.pressed.connect(func(): get_tree().quit())

	_build_save_slot_bar()
	focus_default()

func _build_save_slot_bar() -> void:
	var vbox := get_node_or_null("Center/VBox") as VBoxContainer
	if vbox == null:
		return
	var header := Label.new()
	header.text = "SAVE SLOTS (Select Active Profile)"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.modulate = Color(0.45, 0.92, 1.0)
	vbox.add_child(header)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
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
	_clear_slot_btn.text = "Reset Active Save Slot"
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
		var star := "ACTIVE · " if slot_idx == active_s else ""
		var summary := "EMPTY"
		if sm != null and sm.has_method("get_slot_summary"):
			var info: Dictionary = sm.get_slot_summary(slot_idx)
			if bool(info.get("exists", false)):
				var sibs := int(info.get("siblings", 0))
				var diff := str(info.get("difficulty", "standard")).to_upper()
				summary = "%d/4 · %s" % [sibs, diff]
		_slot_buttons[i].text = "%sSLOT %d (%s)" % [star, slot_idx, summary]

func focus_default() -> void:
	var btn := get_node_or_null("Center/VBox/PlayBtn") as Button
	if btn != null and btn.is_inside_tree():
		btn.grab_focus()
