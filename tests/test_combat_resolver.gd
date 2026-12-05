extends RefCounted

func run(t) -> void:
	var script = load("res://scripts/combat/CombatResolver.gd")
	t.assert_true(script != null, "CombatResolver.gd must exist")
	if script == null:
		return
	var cfg = load("res://data/TuningConfig.tres")

	# Review Focus #1: Active Pulse Ring + held LT Guard -> ring_absorb, 0 energy spent
	var r_ring: Dictionary = script.resolve_incoming_hit("projectile", true, true, 0.50, false, 50.0, cfg)
	t.assert_eq(r_ring.get("outcome"), "ring_absorb", "Pulse Ring absorbs ahead of held LT Guard")
	t.assert_near(float(r_ring.get("energy_delta", -99.0)), 0.0, 0.001, "Pulse Ring absorb costs 0 energy")

	# Timed Parry on projectile (< 0.22s) -> parry, +15 energy, reflect = true
	var r_parry_p: Dictionary = script.resolve_incoming_hit("projectile", false, true, 0.10, false, 40.0, cfg)
	t.assert_eq(r_parry_p.get("outcome"), "parry", "Timed LT tap parries projectile")
	t.assert_near(float(r_parry_p.get("energy_delta", 0.0)), 15.0, 0.001, "Parry restores +15 energy")
	t.assert_eq(r_parry_p.get("reflect"), true, "Projectile parry sets reflect = true")

	# Timed Parry on melee contact (< 0.22s) -> parry, +15 energy, stagger_attacker = true
	var r_parry_m: Dictionary = script.resolve_incoming_hit("melee", false, true, 0.15, false, 40.0, cfg)
	t.assert_eq(r_parry_m.get("outcome"), "parry", "Timed LT tap parries melee contact")
	t.assert_near(float(r_parry_m.get("energy_delta", 0.0)), 15.0, 0.001, "Melee parry restores +15 energy")
	t.assert_eq(r_parry_m.get("stagger_attacker"), true, "Melee parry staggers attacker")

	# Sustained Guard (>= 0.22s) without ring -> guard_block, -8 energy
	var r_guard: Dictionary = script.resolve_incoming_hit("projectile", false, true, 0.45, false, 40.0, cfg)
	t.assert_eq(r_guard.get("outcome"), "guard_block", "Sustained Guard blocks cleanly")
	t.assert_near(float(r_guard.get("energy_delta", 0.0)), -8.0, 0.001, "Sustained Guard costs 8 energy")

	# Sustained Guard with insufficient energy -> guard_break
	var r_break: Dictionary = script.resolve_incoming_hit("projectile", false, true, 0.45, false, 4.0, cfg)
	t.assert_eq(r_break.get("outcome"), "guard_break", "Guard with < 8 energy breaks")

	# Boost i-frames -> iframe, 0 damage
	var r_iframe: Dictionary = script.resolve_incoming_hit("projectile", false, false, 9.0, true, 50.0, cfg)
	t.assert_eq(r_iframe.get("outcome"), "iframe", "Boost i-frames evade hit")

	# Fresh Ink (1.25x) vs Quick-Cast Repeat (1.0x)
	t.assert_eq(script.calc_attack_damage(32.0, true, cfg), 40, "Fresh Ink grants +25% damage (32 -> 40)")
	t.assert_eq(script.calc_attack_damage(32.0, false, cfg), 32, "Quick-Cast Repeat keeps 100% damage (32)")

	# Review Focus #2: Directional shield checks actual impact side, never velocity
	var enemy_pos := Vector2(5.0, 0.0)
	t.assert_eq(script.is_blocked_by_directional_shield(Vector2(4.2, 0.0), enemy_pos, -1.0), true, "Front impact on left-facing shield is blocked")
	t.assert_eq(script.is_blocked_by_directional_shield(Vector2(5.8, 0.0), enemy_pos, -1.0), false, "Back impact behind left-facing shield bypasses shield")
	t.assert_eq(script.is_blocked_by_directional_shield(Vector2(5.8, 0.0), enemy_pos, 1.0), true, "Front impact on right-facing shield is blocked")

	# Aerial boost refresh caps at max
	t.assert_eq(script.apply_air_boost_refresh(0, 2), 1, "Aerial refresh 0 -> 1")
	t.assert_eq(script.apply_air_boost_refresh(1, 2), 2, "Aerial refresh 1 -> 2")
	t.assert_eq(script.apply_air_boost_refresh(2, 2), 2, "Aerial refresh caps at 2")
