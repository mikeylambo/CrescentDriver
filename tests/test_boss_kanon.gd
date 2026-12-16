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

	k.free()
	gs.free()
	_test_openings(t, boss_s, gs_s)

## Tuning pass: the fight must always offer a readable opening.
func _test_openings(t, boss_s, gs_s) -> void:
	var k = boss_s.new()
	k.game_state_override = gs_s.new()
	var my := Vector2(k.position.x, k.position.y)
	var front := my + Vector2(-1.0, 0.0)   # starts facing -x
	var back := my + Vector2(1.0, 0.0)
	var hp0: int = k.hp
	k.take_hit(10, front, 0.0, false)
	t.assert_eq(k.hp, hp0, "Kanon P1: mirror blocks a front hit")
	# Mirror lags: brief cross-over does not swing it.
	k._update_shield(0.2, 1.0)
	t.assert_eq(k.shield_dir_x, -1.0, "Kanon P1: mirror does not snap to a quick cross-up")
	k.take_hit(10, back, 0.0, false)
	t.assert_eq(k.hp, hp0 - 10, "Kanon P1: back hit lands during the mirror's turn delay")
	k._update_shield(0.3, 1.0)
	t.assert_eq(k.shield_dir_x, 1.0, "Kanon P1: mirror turns after holding the other side")
	# Volley -> vent window: front hit lands.
	k._fire_volley()
	t.assert_true(k.is_vulnerable_front(), "Kanon P1: vents after a volley")
	var hp1: int = k.hp
	k.take_hit(10, my + Vector2(1.0, 0.0), 0.0, false)
	t.assert_eq(k.hp, hp1 - 10, "Kanon P1: front hit lands while venting")
	k._update_shield(k.VENT_TIME + 0.01, 1.0)
	t.assert_true(not k.is_vulnerable_front(), "Kanon P1: mirror comes back after the vent")
	t.assert_true(k.WINDUP_P1 >= 0.45 and k.WINDUP_P2 >= 0.35, "Kanon volleys have a readable wind-up")
	t.assert_true(k.DIVE_TELL >= 0.5 and k.DIVE_RECOVER >= 0.8, "Kanon dive: readable tell and a real punish window")
	k.free()
