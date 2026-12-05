extends RefCounted

func run(t) -> void:
	var gs_s = load("res://scripts/autoload/GameState.gd")
	var sm_s = load("res://scripts/autoload/SaveManager.gd")
	var kc_s = load("res://scripts/combat/KineticConstruct.gd")
	var construct_s = load("res://scripts/combat/EnergyConstruct.gd")
	var player_s = load("res://scripts/player/PlayerController.gd")

	t.assert_true(kc_s != null, "KineticConstruct.gd must exist")
	if kc_s == null:
		return

	# 1. GameState & SaveManager support all 4 sibling unlocks + active_rule cycling
	var gs = gs_s.new()
	t.assert_true("afterimage_unlocked" in gs, "GameState has afterimage_unlocked")
	t.assert_true("split_unlocked" in gs, "GameState has split_unlocked")
	t.assert_true("construct_overdrive_unlocked" in gs, "GameState has construct_overdrive_unlocked")
	t.assert_true(gs.has_method("cycle_rule"), "GameState exposes cycle_rule(dir)")
	t.assert_true(gs.has_method("all_siblings_reconciled"), "GameState exposes all_siblings_reconciled()")

	gs.ricochet_unlocked = true
	gs.afterimage_unlocked = true
	gs.split_unlocked = true
	gs.construct_overdrive_unlocked = true
	t.assert_eq(gs.all_siblings_reconciled(), true, "all_siblings_reconciled returns true when all 4 unlocked")

	gs.active_rule = "standard"
	gs.cycle_rule(1)
	t.assert_eq(gs.active_rule, "ricochet", "cycle_rule advances standard -> ricochet")
	gs.cycle_rule(1)
	t.assert_eq(gs.active_rule, "afterimage", "cycle_rule advances ricochet -> afterimage")
	gs.cycle_rule(1)
	t.assert_eq(gs.active_rule, "split", "cycle_rule advances afterimage -> split")

	var sm = sm_s.new()
	var test_path := "user://test_phase3_save.json"
	sm.save_state(gs, test_path)
	var gs2 = gs_s.new()
	sm.load_state(gs2, test_path)
	t.assert_eq(gs2.afterimage_unlocked, true, "SaveManager round-trips afterimage_unlocked")
	t.assert_eq(gs2.split_unlocked, true, "SaveManager round-trips split_unlocked")
	t.assert_eq(gs2.construct_overdrive_unlocked, true, "SaveManager round-trips construct_overdrive_unlocked")
	if FileAccess.file_exists(test_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))

	# 2. Construct Overdrive: Line -> platform, Crescent -> boost_ramp, Circle -> bounce_pad
	var ramp = kc_s.new()
	ramp.setup("boost_ramp", 1.0, 5.0)
	t.assert_true(ramp.is_in_group("temporary_platforms"), "KineticConstruct tags temporary_platforms (safe_ledge protection)")
	t.assert_true(ramp.is_in_group("transient_entities"), "KineticConstruct tags transient_entities")
	t.assert_eq(ramp.kind, "boost_ramp", "KineticConstruct stores boost_ramp kind")

	var pad = kc_s.new()
	pad.setup("bounce_pad", 1.0, 5.0)
	var p = player_s.new()
	p.air_boosts = 0
	pad.apply_to_player(p)
	t.assert_true(p.velocity.y > 5.0, "Bounce pad launches player strongly upward")
	t.assert_eq(p.air_boosts, 2, "Bounce pad refreshes air boosts")

	# 3. EnergyConstruct Split produces 3 children and deactivates parent cleanly (no double-hit)
	var c = construct_s.new()
	c.setup({
		"type": "line",
		"pts": PackedVector2Array([Vector2(-0.35, 0.0), Vector2(0.35, 0.0)]),
		"dir": Vector2(1.0, 0.0),
		"damage": 40,
		"speed": 6.5,
		"is_fresh": true,
		"split_enabled": true,
	})
	var specs: Array = c.build_split_children()
	t.assert_eq(specs.size(), 3, "Split generates 3 child construct specs")
	t.assert_eq(c.has_split, true, "Parent marks has_split = true")
	t.assert_near(c.life, 0.0, 0.001, "Parent sets life = 0 immediately on split (no double-hit)")

	# 4. Afterimage echo queue clears cleanly on reset_for_sector
	t.assert_true("pending_echoes" in p, "PlayerController tracks pending_echoes for Afterimage")
	if "pending_echoes" in p:
		p.pending_echoes.append({"timer": 0.8, "shape": {}})
		p.reset_for_sector(Vector3.ZERO)
		t.assert_eq(p.pending_echoes.size(), 0, "reset_for_sector clears pending_echoes (no carryover)")

	ramp.free()
	pad.free()
	c.free()
	p.free()
	gs.free()
	gs2.free()
	sm.free()
