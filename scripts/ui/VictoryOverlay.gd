extends CanvasLayer

var replay_scene_path: String = "res://scenes/stages/SunlineSkyway.tscn"

func _ready() -> void:
	$Center/Panel/VBox/ReplayBtn.pressed.connect(func(): get_tree().change_scene_to_file(replay_scene_path))
	$Center/Panel/VBox/LabBtn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/stages/BenchmarkRoom.tscn"))
	$Center/Panel/VBox/TitleBtn.pressed.connect(func():
		var gs := get_node_or_null("/root/GameState")
		var target := "res://scenes/ui/ModesHub.tscn" if (gs != null and "run_mode" in gs and str(gs.run_mode) != "story") else "res://scenes/ui/DistrictSelect.tscn"
		get_tree().change_scene_to_file(target)
	)
	if visible:
		focus_default()

func configure(heading: String, unlock_note: String, replay_scene: String) -> void:
	replay_scene_path = replay_scene
	var h := get_node_or_null("Center/Panel/VBox/Heading") as Label
	if h != null:
		h.text = heading
	var note := get_node_or_null("Center/Panel/VBox/UnlockNote") as Label
	if note != null:
		note.text = unlock_note
	var rbtn := get_node_or_null("Center/Panel/VBox/ReplayBtn") as Button
	if rbtn != null:
		rbtn.text = "Replay Stage"
	var tbtn := get_node_or_null("Center/Panel/VBox/TitleBtn") as Button
	if tbtn != null:
		tbtn.text = "District Select"

func focus_default() -> void:
	var btn := get_node_or_null("Center/Panel/VBox/ReplayBtn") as Button
	if btn != null and btn.is_inside_tree():
		btn.grab_focus()
