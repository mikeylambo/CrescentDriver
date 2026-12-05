extends RefCounted

func run(t) -> void:
	var rig_script = load("res://scripts/visual/HeroRigSetup.gd")
	var shader = load("res://scripts/visual/ToonShader.gdshader")
	var hud_scene = load("res://scenes/ui/GameHUD.tscn")
	var room_scene = load("res://scenes/stages/BenchmarkRoom.tscn")
	t.assert_true(rig_script != null, "HeroRigSetup.gd must exist")
	t.assert_true(shader != null, "ToonShader.gdshader must exist")
	t.assert_true(hud_scene != null, "GameHUD.tscn must exist")
	t.assert_true(room_scene != null, "BenchmarkRoom.tscn must exist")
	if rig_script == null or hud_scene == null or room_scene == null:
		return

	# Review Focus #4: Verify root-motion stripping on _RM clips
	var anim := Animation.new()
	var tr := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(tr, NodePath("Skeleton3D:mixamorigHips"))
	anim.position_track_insert_key(tr, 0.0, Vector3(0.0, 1.0, 0.0))
	anim.position_track_insert_key(tr, 0.5, Vector3(2.5, 1.0, 0.0))
	var stripped: bool = rig_script.strip_root_motion(anim, "Shield_Dash_RM")
	t.assert_true(stripped, "strip_root_motion strips hips XZ translation on _RM clips")
	t.assert_near(anim.position_track_interpolate(tr, 0.5).x, 0.0, 0.001, "Stripped _RM clip keeps X=0 (no collider drift)")

	# Verify BenchmarkRoom instantiates with CrescentPlayer, Camera3D, and GameHUD
	var room = room_scene.instantiate()
	t.assert_true(room != null, "BenchmarkRoom instantiates")
	t.assert_true(room.get_node_or_null("CrescentPlayer") != null, "BenchmarkRoom contains CrescentPlayer")
	t.assert_true(room.get_node_or_null("Camera3D") != null, "BenchmarkRoom contains Camera3D")
	t.assert_true(room.get_node_or_null("GameHUD") != null, "BenchmarkRoom contains GameHUD")
	room.free()
