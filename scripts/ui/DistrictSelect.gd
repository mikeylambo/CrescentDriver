extends Control

const KineticThemeScript = preload("res://scripts/ui/KineticTheme.gd")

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
	$Center/VBox/BackBtn.pressed.connect(func(): _go("res://scenes/ui/TitleScreen.tscn"))
	focus_default()

func focus_default() -> void:
	var btn := get_node_or_null("Center/VBox/SunlineBtn") as Button
	if btn != null and btn.is_inside_tree():
		btn.grab_focus()

func _refresh_status() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	$Center/VBox/SunlineBtn.text = "01 · Sunline Skyway (Kanon · Electric Blue)" + (" ✓" if gs.ricochet_unlocked else "")
	$Center/VBox/PendulumBtn.text = "02 · Pendulum Works (Zippora · Amber Gold)" + (" ✓" if gs.afterimage_unlocked else "")
	$Center/VBox/CanopyBtn.text = "03 · Canopy Terraces (Hector · Vivid Emerald)" + (" ✓" if gs.split_unlocked else "")
	$Center/VBox/KeystoneBtn.text = "04 · Keystone Heights (Tyra · Royal Violet)" + (" ✓" if gs.construct_overdrive_unlocked else "")
	$Center/VBox/FinaleBtn.disabled = not gs.all_siblings_reconciled()
	$Center/VBox/FinaleBtn.text = "05 · THE SKYLIGHT ENGINE (Finale)" if gs.all_siblings_reconciled() else "05 · The Skylight Engine (Reconcile all 4 Siblings)"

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
