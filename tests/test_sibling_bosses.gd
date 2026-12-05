extends RefCounted

func run(t) -> void:
	var pt_s = load("res://scripts/boss/PatternTracker.gd")
	var zip_s = load("res://scripts/boss/BossZippora.gd")
	var hec_s = load("res://scripts/boss/BossHector.gd")
	var tyr_s = load("res://scripts/boss/BossTyra.gd")
	var gs_s = load("res://scripts/autoload/GameState.gd")
	t.assert_true(pt_s != null and zip_s != null and hec_s != null and tyr_s != null, "PatternTracker + 3 Sibling Boss scripts exist")
	if pt_s == null or zip_s == null or hec_s == null or tyr_s == null:
		return

	# PatternTracker: deterministic between-phase spatial adaptation (never damage multipliers)
	var pt = pt_s.new()
	for _i in range(6):
		pt.record_cast("line", 12)
	t.assert_eq(pt.recommend_adaptation(), "deploy_barriers", "Heavy line spam -> deploy_barriers")
	pt.reset()
	for _i in range(6):
		pt.record_air_boost()
	t.assert_eq(pt.recommend_adaptation(), "aerial_sweep", "Heavy air boost -> aerial_sweep")
	pt.reset()
	for _i in range(6):
		pt.record_guard_block()
	t.assert_eq(pt.recommend_adaptation(), "delayed_feint", "Excessive guarding -> delayed_feint")

	# BossZippora (Amber Gold -> unlocks afterimage_unlocked)
	var gs = gs_s.new()
	var z = zip_s.new()
	z.game_state_override = gs
	t.assert_eq(z.phase, 1, "Zippora starts Phase 1")
	z.take_hit(z.max_hp / 2, Vector2.ZERO, 0.0, true)
	t.assert_eq(z.phase, 2, "Zippora enters Phase 2 at <= 50% HP")
	z.take_hit(9999, Vector2.ZERO, 0.0, true)
	t.assert_eq(gs.afterimage_unlocked, true, "Defeating Zippora unlocks Afterimage")

	# BossHector (Vivid Emerald -> unlocks split_unlocked)
	var h = hec_s.new()
	h.game_state_override = gs
	h.take_hit(h.max_hp / 2, Vector2.ZERO, 0.0, true)
	t.assert_eq(h.phase, 2, "Hector enters Phase 2 at <= 50% HP")
	h.take_hit(9999, Vector2.ZERO, 0.0, true)
	t.assert_eq(gs.split_unlocked, true, "Defeating Hector unlocks Split")

	# BossTyra (Royal Violet -> unlocks construct_overdrive_unlocked)
	var ty = tyr_s.new()
	ty.game_state_override = gs
	ty.take_hit(ty.max_hp / 2, Vector2.ZERO, 0.0, true)
	t.assert_eq(ty.phase, 2, "Tyra enters Phase 2 at <= 50% HP")
	ty.take_hit(9999, Vector2.ZERO, 0.0, true)
	t.assert_eq(gs.construct_overdrive_unlocked, true, "Defeating Tyra unlocks Construct Overdrive")

	z.free()
	h.free()
	ty.free()
	gs.free()
