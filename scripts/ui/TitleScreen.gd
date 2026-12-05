extends Control

func _ready() -> void:
	var gs = get_node_or_null("/root/GameState")
	var sm = get_node_or_null("/root/SaveManager")
	if gs != null and sm != null:
		sm.load_state(gs)
	$Center/VBox/PlayBtn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/stages/SunlineSkyway.tscn"))
	$Center/VBox/LabBtn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/stages/BenchmarkRoom.tscn"))
	$Center/VBox/QuitBtn.pressed.connect(func(): get_tree().quit())
