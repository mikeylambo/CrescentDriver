extends RefCounted

## Phase 5 Gates: Deferred Minor Fixes, AudioManager, ParallaxBackdrop, HeroRig hot-swap, DialogueBanner, PauseMenu, SaveManager v3.

func run(r) -> void:
	_test_deferred_minors(r)
	_test_audio_manager(r)
	_test_parallax_and_hero_hotswap(r)
	_test_dialogue_pause_and_save_v3(r)

func _test_deferred_minors(r) -> void:
	# 1. Swarmlet slides away on parry stagger
	var sw = load("res://scripts/enemies/EnemySwarmlet.gd").new()
	sw.position = Vector3(1.0, 1.0, 0.0)
	sw.stagger_timer = 0.5
	sw.knockback_vx = 4.0
	sw._physics_process(0.1)
	r.assert_true(sw.position.x > 1.05, "Swarmlet slides away under knockback while staggered")
	sw.free()

	# 2. Bumper torus faces 2.5D side camera (rotated 90 deg around X)
	var bmp = load("res://scripts/enemies/EnemyBumper.gd").new()
	bmp._build_mesh()
	r.assert_true(bmp._ring_mesh != null, "Bumper builds shock ring mesh")
	if bmp._ring_mesh != null:
		r.assert_near(bmp._ring_mesh.rotation_degrees.x, 90.0, 0.5, "Bumper ring faces 2.5D camera")
	bmp.free()

	# 3. SkylightEngine duplicates sky material & DomeDeck fits 26 deg FOV
	var sky_scene: PackedScene = load("res://scenes/stages/SkylightEngine.tscn")
	var sky1: Node3D = sky_scene.instantiate()
	var sky2: Node3D = sky_scene.instantiate()
	var env1: WorldEnvironment = sky1.get_node("WorldEnvironment")
	var env2: WorldEnvironment = sky2.get_node("WorldEnvironment")
	sky1._ready()
	sky2._ready()
	r.assert_true(env1.environment != env2.environment, "SkylightEngine duplicates WorldEnvironment on _ready")
	sky1.free()
	sky2.free()

	# 4. DistrictStage creates side reflector walls for Districts 2-4
	var pend: Node3D = load("res://scenes/stages/PendulumWorks.tscn").instantiate()
	pend._ensure_reflector_walls()
	r.assert_true(pend.get_node_or_null("ReflectorLeft") != null and pend.get_node_or_null("ReflectorRight") != null, "DistrictStage spawns left & right reflector walls")
	pend.free()

	# 5. GameHUD persists active rule tag across casts
	var hud: CanvasLayer = load("res://scenes/ui/GameHUD.tscn").instantiate()
	hud.mode_label = hud.get_node("Root/BottomLeft/ModeShapeLabel")
	hud._on_rule_changed("ricochet")
	hud._on_cast({"name": "Slash Line", "is_raw": false}, true)
	r.assert_true("RICOCHET" in hud.mode_label.text, "GameHUD persistently shows active rule after cast")
	hud.free()

func _test_audio_manager(r) -> void:
	var am = load("res://scripts/autoload/AudioManager.gd").new()
	am._ready()
	for cue in ["boost", "cast_fresh", "cast_quick", "cast_raw", "parry", "guard_block", "radial_burst", "hit_light", "hit_heavy", "boss_phase", "victory", "dawn", "ambient_loop", "ko", "hurt", "shield_clank", "cast_reject", "draw_start"]:
		r.assert_true(am.has_cue(cue), "AudioManager synthesizes cue: " + cue)
	am.play_parry()
	r.assert_eq(am.last_sfx_played, "parry", "AudioManager.play_parry triggers parry cue")
	r.assert_true(am.duck_timer > 0.25, "AudioManager ducks music on parry")
	am.play_boss_phase_break()
	r.assert_eq(am.last_sfx_played, "boss_phase", "AudioManager plays boss_phase cue")
	am.free()

func _test_parallax_and_hero_hotswap(r) -> void:
	for tex in [
		"res://assets/textures/parallax/sunline_backdrop.png",
		"res://assets/textures/parallax/pendulum_backdrop.jpg",
		"res://assets/textures/parallax/canopy_backdrop.jpg",
		"res://assets/textures/parallax/keystone_backdrop.jpg",
		"res://assets/textures/parallax/skylight_backdrop.jpg",
	]:
		r.assert_true(FileAccess.file_exists(tex), "Parallax backdrop exists: " + tex)
	var pb = load("res://scripts/visual/ParallaxBackdrop.gd").new()
	pb._ready()
	pb.brighten_for_dawn()
	r.assert_true(pb._mat != null and (pb._mat.get_shader_parameter("tint") as Color).r > 0.9, "ParallaxBackdrop brightens cleanly for dawn")
	pb.free()

	var rig = load("res://scripts/visual/HeroRigSetup.gd").new()
	r.assert_eq(rig.try_load_meshy_model("res://assets/models/nonexistent_mesh.glb"), false, "HeroRigSetup gracefully falls back when Meshy .glb absent")
	r.assert_eq(rig.using_meshy_model, false, "HeroRigSetup keeps placeholder active when no Meshy .glb")
	rig.free()

func _test_dialogue_pause_and_save_v3(r) -> void:
	var dlg = load("res://scripts/ui/DialogueBanner.gd").new()
	dlg._ready()
	dlg.show_beat("kanon_intro", 2.0)
	r.assert_true(dlg.visible, "DialogueBanner becomes visible on show_beat")
	r.assert_eq(dlg._speaker_lbl.text, "KANON", "DialogueBanner renders speaker name")
	dlg._process(2.5)
	r.assert_eq(dlg.visible, false, "DialogueBanner auto-hides after duration")
	dlg.free()

	var pm = load("res://scripts/ui/PauseMenu.gd").new()
	pm._ready()
	r.assert_eq(pm.is_open, false, "PauseMenu starts closed")
	pm.free()

	var gs = load("res://scripts/autoload/GameState.gd").new()
	var sm = load("res://scripts/autoload/SaveManager.gd").new()
	gs.haptics_enabled = false
	gs.sfx_volume = 0.4
	gs.music_volume = 0.25
	gs.record_run_result("sunline", 62.5, 2450, "S", "time_attack")
	var p := "user://test_phase5_save_v3.json"
	r.assert_true(sm.save_state(gs, p), "SaveManager v3 saves cleanly")
	var gs2 = load("res://scripts/autoload/GameState.gd").new()
	r.assert_true(sm.load_state(gs2, p), "SaveManager v3 loads cleanly")
	r.assert_eq(gs2.haptics_enabled, false, "SaveManager v3 round-trips haptics_enabled")
	r.assert_near(gs2.sfx_volume, 0.4, 0.01, "SaveManager v3 round-trips sfx_volume")
	r.assert_near(gs2.music_volume, 0.25, 0.01, "SaveManager v3 round-trips music_volume")
	r.assert_near(float(gs2.best_times.get("time_attack:sunline", 0.0)), 62.5, 0.01, "SaveManager v3 round-trips best_times")
	r.assert_eq(int(gs2.best_style_scores.get("time_attack:sunline", 0)), 2450, "SaveManager v3 round-trips best_style_scores")
	r.assert_eq(str(gs2.best_ranks.get("time_attack:sunline", "")), "S", "SaveManager v3 round-trips best_ranks")
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	gs.free()
	gs2.free()
	sm.free()
