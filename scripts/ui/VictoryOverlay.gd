extends CanvasLayer

func _ready() -> void:
	$Center/Panel/VBox/ReplayBtn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/stages/SunlineSkyway.tscn"))
	$Center/Panel/VBox/LabBtn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/stages/BenchmarkRoom.tscn"))
	$Center/Panel/VBox/TitleBtn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/ui/TitleScreen.tscn"))
