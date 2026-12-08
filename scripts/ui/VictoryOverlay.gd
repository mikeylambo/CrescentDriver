extends CanvasLayer

const KineticThemeScript = preload("res://scripts/ui/KineticTheme.gd")

var replay_scene_path: String = "res://scenes/stages/SunlineSkyway.tscn"

func _go(path: String) -> void:
	var st := get_node_or_null("/root/SceneTransition")
	if st != null and st.has_method("change_scene"):
		st.change_scene(path)
	else:
		get_tree().change_scene_to_file(path)

func _ready() -> void:
	var center := get_node_or_null("Center") as Control
	if center != null:
		center.theme = KineticThemeScript.build_theme()
	$Center/Panel/VBox/ReplayBtn.pressed.connect(func(): _go(replay_scene_path))
	$Center/Panel/VBox/LabBtn.pressed.connect(func(): _go("res://scenes/stages/BenchmarkRoom.tscn"))
	$Center/Panel/VBox/TitleBtn.pressed.connect(func():
		var gs := get_node_or_null("/root/GameState")
		var target := "res://scenes/ui/ModesHub.tscn" if (gs != null and "run_mode" in gs and str(gs.run_mode) != "story") else "res://scenes/ui/DistrictSelect.tscn"
		_go(target)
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
	var lab := get_node_or_null("Center/Panel/VBox/LabBtn") as Button
	if lab != null:
		var rule := "Ricochet"
		for r in ["Afterimage", "Split", "Construct Overdrive"]:
			if unlock_note.to_upper().contains(r.to_upper() + " UNLOCKED"):
				rule = r
		lab.text = "Test %s in Driver Lab" % rule
	var tbtn := get_node_or_null("Center/Panel/VBox/TitleBtn") as Button
	if tbtn != null:
		tbtn.text = "District Select"

func focus_default() -> void:
	var btn := get_node_or_null("Center/Panel/VBox/ReplayBtn") as Button
	if btn != null and btn.is_inside_tree():
		btn.grab_focus()
