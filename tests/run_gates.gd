extends SceneTree

var _passed := 0
var _failed := 0

func _initialize() -> void:
	# One frame first so in-tree suites (e.g. boss attacks) can add nodes to a live root.
	await process_frame
	print("=== CRESCENT DRIVER GATES ===")
	_run_task1_tests()
	_run_suite_file("res://tests/test_gesture_classifier.gd")
	_run_suite_file("res://tests/test_combat_resolver.gd")
	_run_suite_file("res://tests/test_player_sim.gd")
	_run_suite_file("res://tests/test_benchmark_room.gd")
	_run_suite_file("res://tests/test_enemies.gd")
	_run_suite_file("res://tests/test_boss_kanon.gd")
	_run_suite_file("res://tests/test_e2e_smoke.gd")
	_run_suite_file("res://tests/test_review_fixes.gd")
	_run_suite_file("res://tests/test_phase3_depth.gd")
	_run_suite_file("res://tests/test_full_enemies.gd")
	_run_suite_file("res://tests/test_sibling_bosses.gd")
	_run_suite_file("res://tests/test_boss_attacks.gd")
	_run_suite_file("res://tests/test_campaign_flow.gd")
	_run_suite_file("res://tests/test_phase34_review_fixes.gd")
	_run_suite_file("res://tests/test_phase5_presentation.gd")
	_run_suite_file("res://tests/test_phase6_replay_soak.gd")
	_run_suite_file("res://tests/test_phase56_review_fixes.gd")
	_run_suite_file("res://tests/test_impact_juice.gd")
	_run_suite_file("res://tests/test_capcom_pillars_349.gd")
	_run_suite_file("res://tests/test_hero_anim.gd")
	_run_suite_file("res://tests/test_playtest_log.gd")
	_run_suite_file("res://tests/test_pad_remap.gd")
	_run_suite_file("res://tests/test_stroke_recognition.gd")
	_run_suite_file("res://tests/test_collection.gd")
	print("=== SUMMARY: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

func assert_true(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: " + msg)

func assert_eq(a, b, msg: String) -> void:
	if a == b:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: %s (got %s, expected %s)" % [msg, str(a), str(b)])

func assert_near(a: float, b: float, eps: float, msg: String) -> void:
	if absf(a - b) <= eps:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: %s (got %.4f, expected %.4f ± %.4f)" % [msg, a, b, eps])

func _run_suite_file(path: String) -> void:
	if not ResourceLoader.exists(path):
		return
	var script: Script = load(path)
	if script == null:
		assert_true(false, "Failed to load test suite: " + path)
		return
	var suite = script.new()
	if suite.has_method("run"):
		print("-- Running %s" % path)
		suite.run(self)
	else:
		assert_true(false, "Suite missing run(runner): " + path)

func _run_task1_tests() -> void:
	print("-- Running Task 1: TuningConfig & SaveManager")
	var cfg = load("res://data/TuningConfig.tres")
	assert_true(cfg != null, "TuningConfig.tres must load")
	if cfg != null:
		assert_near(cfg.run_speed, 2.90, 0.001, "run_speed matches v0.5 (2.90 m/s)")
		assert_near(cfg.jump_velocity, 5.60, 0.001, "jump_velocity matches v0.5 (5.60 m/s)")
		assert_near(cfg.gravity, 14.50, 0.001, "gravity matches v0.5 (14.50 m/s^2)")
		assert_near(cfg.boost_speed, 7.50, 0.001, "boost_speed matches v0.5 (7.50 m/s)")
		assert_near(cfg.boost_time, 0.19, 0.001, "boost_time matches v0.5 (0.19s)")
		assert_near(cfg.boost_cooldown, 0.36, 0.001, "boost_cooldown matches v0.5 (0.36s)")
		assert_eq(cfg.air_boost_max, 2, "air_boost_max == 2")
		assert_near(cfg.boost_iframes, 0.12, 0.001, "boost_iframes == 0.12s")
		assert_near(cfg.parry_window, 0.22, 0.001, "parry_window == 0.22s")
		assert_near(cfg.parry_energy_gain, 15.0, 0.001, "parry_energy_gain == 15")
		assert_near(cfg.fresh_ink_mult, 1.25, 0.001, "fresh_ink_mult == 1.25")
		assert_near(cfg.repeat_mult, 1.0, 0.001, "repeat_mult == 1.0")
	var sm_script = load("res://scripts/autoload/SaveManager.gd")
	var gs_script = load("res://scripts/autoload/GameState.gd")
	assert_true(sm_script != null and gs_script != null, "SaveManager & GameState scripts exist")
	if sm_script != null and gs_script != null:
		var gs = gs_script.new()
		var sm = sm_script.new()
		var test_path := "user://test_gate_save.json"
		gs.ricochet_unlocked = true
		gs.deadzone = 0.35
		gs.assist = "mid"
		assert_true(sm.save_state(gs, test_path), "SaveManager.save_state returns true")
		var gs2 = gs_script.new()
		assert_true(sm.load_state(gs2, test_path), "SaveManager.load_state returns true")
		assert_eq(gs2.ricochet_unlocked, true, "SaveManager round-trips ricochet_unlocked")
		assert_near(gs2.deadzone, 0.35, 0.001, "SaveManager round-trips deadzone")
		assert_eq(gs2.assist, "mid", "SaveManager round-trips assist")
		if FileAccess.file_exists(test_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))
		gs.free()
		gs2.free()
		sm.free()
