extends CanvasLayer

func _ready() -> void:
	$Center/Panel/VBox/ReplayBtn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/stages/SunlineSkyway.tscn"))
	$Center/Panel/VBox/LabBtn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/stages/BenchmarkRoom.tscn"))
	$Center/Panel/VBox/TitleBtn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/ui/TitleScreen.tscn"))
	if visible:
		focus_default()

func focus_default() -> void:
	var btn := get_node_or_null("Center/Panel/VBox/ReplayBtn") as Button
	if btn != null and btn.is_inside_tree():
		btn.grab_focus()
