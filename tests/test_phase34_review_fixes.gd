extends RefCounted

## Regression tests reproducing Critical #1-#2 and Important #3-#8 from Phases 3-4 Review.

func run(t) -> void:
	var vic_s = load("res://scenes/ui/VictoryOverlay.tscn")
	var player_s = load("res://scripts/player/PlayerController.gd")
	var kc_s = load("res://scripts/combat/KineticConstruct.gd")
	var construct_s = load("res://scripts/combat/EnergyConstruct.gd")
	var zip_s = load("res://scripts/boss/BossZippora.gd")
	var hec_s = load("res://scripts/boss/BossHector.gd")
	var tyr_s = load("res://scripts/boss/BossTyra.gd")
	var bumper_s = load("res://scripts/enemies/EnemyBumper.gd")
	var sky_s = load("res://scenes/stages/SkylightEngine.tscn")

	# #1: VictoryOverlay supports dynamic configure(heading, note, replay_scene_path)
	var vic = vic_s.instantiate()
	t.assert_true(vic.has_method("configure"), "VictoryOverlay exposes configure(heading, note, replay_scene)")
	if vic.has_method("configure"):
		vic.configure("PENDULUM WORKS CLEAR", "ZIPPORA RECONCILED · AFTERIMAGE UNLOCKED", "res://scenes/stages/PendulumWorks.tscn")
		t.assert_eq(vic.replay_scene_path, "res://scenes/stages/PendulumWorks.tscn", "VictoryOverlay stores dynamic replay_scene_path")
		t.assert_eq(vic.get_node("Center/Panel/VBox/Heading").text, "PENDULUM WORKS CLEAR", "VictoryOverlay updates Heading dynamically")
	vic.free()

	# #2: Sibling bosses actively apply PatternTracker adaptation in Phase 2 (non-inert)
	var z = zip_s.new()
	t.assert_true(z.has_method("get_adapted_interval"), "BossZippora applies adaptation to attack cadence/spatial behavior")
	if z.has_method("get_adapted_interval"):
		z.phase = 2
		z.adaptation = "balanced"
		var base_int: float = z.get_adapted_interval()
		z.adaptation = "shorter_openings"
		t.assert_true(z.get_adapted_interval() < base_int, "BossZippora shorter_openings adaptation tightens Phase 2 cadence")
	z.free()

	# #3: KineticConstruct boost_ramp sets player carry_vx & carry_timer so horizontal launch persists
	var p = player_s.new()
	var ramp = kc_s.new()
	ramp.setup("boost_ramp", 1.0, 5.0)
	ramp.apply_to_player(p)
	t.assert_true(p.carry_timer > 0.0 and p.carry_vx > 5.0, "boost_ramp sets carry_vx & carry_timer so PlayerController preserves horizontal launch")
	ramp.free()

	# #4: EnergyConstruct Split preserves vertical fan-out (vel.y != 0) on crescent/raw children
	var c = construct_s.new()
	c.setup({
		"type": "crescent",
		"pts": PackedVector2Array([Vector2(-0.4, -0.2), Vector2(0.0, 0.3), Vector2(0.4, 0.2)]),
		"dir": Vector2(1.0, 0.0),
		"damage": 32,
		"speed": 4.3,
		"is_fresh": true,
		"split_enabled": true,
	})
	var specs: Array = c.build_split_children()
	var child0 = construct_s.new()
	child0.setup(specs[0])
	t.assert_true(absf(child0.vel.y) > 0.5, "Split crescent child fans out vertically (vel.y != 0)")
	child0.free()
	c.free()

	# #5: PlayerController exposes is_floor_safe_collider(node) & applies guard_blocked signal
	t.assert_true(p.has_signal("guard_blocked"), "PlayerController emits guard_blocked for PatternTracker")
	t.assert_true(p.has_method("apply_external_knockback"), "PlayerController exposes apply_external_knockback(vx, vy, duration)")
	p.free()

	# #6: BossHector & BossTyra expose contact check and BossHector spawns Phase 2 Tether buoys
	var h = hec_s.new()
	t.assert_true(h.has_method("spawn_phase2_tethers"), "BossHector exposes spawn_phase2_tethers()")
	h.free()
	var ty = tyr_s.new()
	t.assert_true(ty.has_method("check_melee_contact"), "BossTyra exposes check_melee_contact()")
	ty.free()

	# #7: SkylightEngine rejects non-offensive arch casts for ring stabilization & resets hazard timer on defeat
	var sky = sky_s.instantiate()
	sky._on_player_cast({"type": "arch", "is_raw": false, "cost": 20}, true)
	t.assert_eq(sky.rings_stabilized, 0, "ArcBridge does NOT stabilize Skylight Engine rings")
	sky.stabilize_next_ring(true)
	sky._on_player_defeated()
	t.assert_eq(sky.rings_stabilized, 0, "Skylight Engine defeat resets rings_stabilized to 0")
	sky.free()

	# #8: EnemyBumper exposes should_knockback_player(outcome) skipping invuln/cooldown/ring_absorb/parry/iframe
	var bu = bumper_s.new()
	t.assert_true(bu.has_method("should_knockback_player"), "EnemyBumper exposes should_knockback_player(outcome)")
	if bu.has_method("should_knockback_player"):
		t.assert_eq(bu.should_knockback_player("invuln"), false, "Bumper does not launch invuln player")
		t.assert_eq(bu.should_knockback_player("ring_absorb"), false, "Bumper does not launch ring_absorb player")
		t.assert_eq(bu.should_knockback_player("damage"), true, "Bumper launches damaged player")
	bu.free()
