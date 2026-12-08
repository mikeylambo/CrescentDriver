extends RefCounted

func run(t) -> void:
	var boss_s = load("res://scripts/boss/BossKanon.gd")
	var gs_s = load("res://scripts/autoload/GameState.gd")
	t.assert_true(boss_s != null, "BossKanon.gd must exist")
	if boss_s == null:
		return

	var gs = gs_s.new()
	var k = boss_s.new()
	k.game_state_override = gs
	t.assert_eq(k.phase, 1, "Kanon starts in Phase 1")
	t.assert_eq(k.hp, k.max_hp, "Kanon starts at full HP")

	# Phase 1 -> Phase 2 transition at <= 50% HP
	k.take_hit(k.max_hp / 2, Vector2(k.position.x + 1.0, 0.0), 0.0, true)
	t.assert_eq(k.phase, 2, "Kanon enters Phase 2 at <= 50% HP")

	# Review Focus #5: reset_encounter restores full HP and Phase 1 cleanly
	k.reset_encounter()
	t.assert_eq(k.phase, 1, "reset_encounter restores Phase 1")
	t.assert_eq(k.hp, k.max_hp, "reset_encounter restores full HP")

	# Defeating Kanon unlocks Ricochet in GameState
	var killed: bool = k.take_hit(9999, Vector2(k.position.x + 1.0, 0.0), 0.0, true)
	t.assert_eq(killed, true, "Lethal hit defeats Kanon")
	t.assert_eq(gs.ricochet_unlocked, true, "Defeating Kanon unlocks Ricochet")

	k.reset_encounter()
	gs.ricochet_unlocked = false
	k.award_ricochet = false
	k.take_hit(9999, Vector2.ZERO, 0.0, true)
	t.assert_eq(gs.ricochet_unlocked, false, "Practice Kanon clears without unlocking Ricochet")

	k.free()
	gs.free()
