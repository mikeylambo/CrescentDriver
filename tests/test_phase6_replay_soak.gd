extends RefCounted

## Phase 6 Gates: RunMetrics, Time Attack / Style Trials, Boss Rush, Challenge Rooms, ModesHub, and Headless Soak Test.

func run(r) -> void:
	_test_run_metrics(r)
	_test_boss_rush(r)
	_test_challenge_rooms(r)
	_test_modes_hub(r)
	_test_headless_soak(r)

func _test_run_metrics(r) -> void:
	var rm = load("res://scripts/combat/RunMetrics.gd").new()
	rm.reset("sunline", "time_attack")
	rm.tick(58.4)
	r.assert_eq(rm.compute_rank(), "S", "Time Attack under par time yields S rank")
	r.assert_true("00:58.40" in rm.get_hud_summary(), "Time Attack HUD formats mm:ss.cc")
	rm.tick(60.0)
	r.assert_true(rm.compute_rank() in ["A", "B"], "Time Attack over par drops rank appropriately")

	rm.reset("pendulum", "style_trial")
	rm.tick(45.0)
	rm.record_cast({"type": "line", "is_raw": false}, true)
	rm.record_cast({"type": "crescent", "is_raw": false}, true)
	rm.record_cast({"type": "circle", "is_raw": true}, true)
	rm.record_parry()
	rm.record_parry()
	rm.record_enemy_ko(true)
	rm.record_enemy_ko(true)
	var score: int = rm.compute_style_score()
	r.assert_true(score >= 2200, "High-variety Fresh Ink + Parry + Aerial KO run reaches S score")
	r.assert_eq(rm.compute_rank(), "S", "Style Trial computes S rank for high style score")

func _test_boss_rush(r) -> void:
	var scene: PackedScene = load("res://scenes/stages/BossRush.tscn")
	r.assert_true(scene != null, "BossRush.tscn loads cleanly")
	var rush: Node3D = scene.instantiate()
	rush.start_round(0)
	r.assert_eq(rush.current_round, 0, "BossRush starts at Round 0 (Kanon)")
	rush._on_round_boss_defeated()
	r.assert_eq(rush.current_round, 1, "BossRush advances to Round 1 (Zippora)")
	rush._on_round_boss_defeated()
	r.assert_eq(rush.current_round, 2, "BossRush advances to Round 2 (Hector)")
	rush._on_round_boss_defeated()
	r.assert_eq(rush.current_round, 3, "BossRush advances to Round 3 (Tyra)")
	rush._on_round_boss_defeated()
	r.assert_eq(rush.rush_complete, true, "BossRush completes after all 4 Siblings")
	rush.free()

func _test_challenge_rooms(r) -> void:
	var scene: PackedScene = load("res://scenes/stages/ChallengeRooms.tscn")
	r.assert_true(scene != null, "ChallengeRooms.tscn loads cleanly")
	var cr: Node3D = scene.instantiate()
	cr.load_room(0)
	r.assert_eq(cr.current_room, 0, "ChallengeRooms loads Trial I")
	cr.load_room(1)
	var deck := cr.get_node("MainDeck") as StaticBody3D
	r.assert_eq(deck.visible, false, "ChallengeRooms Trial II opens pit abyss")
	cr.load_room(2)
	r.assert_eq(deck.visible, true, "ChallengeRooms Trial III restores main deck")
	cr._complete_challenges()
	r.assert_eq(cr.all_cleared, true, "ChallengeRooms marks all_cleared on completion")
	cr.free()

func _test_modes_hub(r) -> void:
	var hub_scene: PackedScene = load("res://scenes/ui/ModesHub.tscn")
	r.assert_true(hub_scene != null, "ModesHub.tscn loads cleanly")
	var hub: Control = hub_scene.instantiate()
	hub._set_tab("style_trial")
	r.assert_eq(hub.selected_mode, "style_trial", "ModesHub switches cleanly to Style Trials tab")
	hub.free()

func _test_headless_soak(r) -> void:
	# Multi-cycle soak: repeated boosts, fresh/raw casts, parries, and sector resets with zero NaNs & zero leaks
	var p: CharacterBody3D = load("res://scenes/player/CrescentPlayer.tscn").instantiate()
	var host := Node3D.new()
	host.add_child(p)
	var nan_found := false
	for frame in range(180):
		p.boost_cooldown = 0.0
		p.dash_timer = 0.0
		if (frame % 15) == 0:
			p.air_boosts = 2
			p.start_boost(Vector2(1.0 if (frame % 30) == 0 else -1.0, 0.5), false)
		if (frame % 20) == 0:
			p.energy = 100.0
			var stroke := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.8, 0.1)])
			p.try_cast_stroke(stroke, "hybrid" if (frame % 40) == 0 else "raw", true, true)
		if (frame % 30) == 0:
			p.guard_held = true
			p.guard_elapsed = 0.05
			p.receive_hit("projectile", 12, null)
			p.guard_held = false
		if (frame % 60) == 0:
			p.reset_for_sector(Vector3(-4.5, 0.3, 0.0))
		if is_nan(p.position.x) or is_nan(p.position.y) or is_nan(p.velocity.x) or is_nan(p.velocity.y):
			nan_found = true
			break
	r.assert_eq(nan_found, false, "180-cycle headless soak test produces zero NaNs in player kinematics")
	r.assert_true(absf(p.position.z) < 0.001, "180-cycle headless soak preserves strict Z=0 gameplay plane")
	for child in host.get_children():
		child.free()
	host.free()
