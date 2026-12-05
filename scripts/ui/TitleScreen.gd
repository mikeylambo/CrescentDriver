extends Control

func _ready() -> void:
	var gs = get_node_or_null("/root/GameState")
	var sm = get_node_or_null("/root/SaveManager")
	if gs != null and sm != null:
		sm.load_state(gs)
	$Center/VBox/PlayBtn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/ui/DistrictSelect.tscn"))
	var modes_btn := get_node_or_null("Center/VBox/ModesBtn") as Button
	if modes_btn != null:
		modes_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/ui/ModesHub.tscn"))
	$Center/VBox/LabBtn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/stages/BenchmarkRoom.tscn"))
	$Center/VBox/QuitBtn.pressed.connect(func(): get_tree().quit())
	focus_default()

func focus_default() -> void:
	var btn := get_node_or_null("Center/VBox/PlayBtn") as Button
	if btn != null and btn.is_inside_tree():
		btn.grab_focus()
