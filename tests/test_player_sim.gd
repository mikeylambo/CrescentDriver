extends RefCounted

func run(t) -> void:
	var player_script = load("res://scripts/player/PlayerController.gd")
	var construct_script = load("res://scripts/combat/EnergyConstruct.gd")
	var bridge_script = load("res://scripts/combat/ArcBridge.gd")
	t.assert_true(player_script != null, "PlayerController.gd must exist")
	t.assert_true(construct_script != null, "EnergyConstruct.gd must exist")
	t.assert_true(bridge_script != null, "ArcBridge.gd must exist")
	if player_script == null or construct_script == null or bridge_script == null:
		return

	var cfg = load("res://data/TuningConfig.tres")
	var p = player_script.new()
	p.cfg = cfg
	p.energy = 100.0
	p.air_boosts = 2

	# 1. Free 8-way boost: equal distance in cardinal and diagonal, 0 energy cost
	var start_energy: float = p.energy
	var ok_right: bool = p.start_boost(Vector2(1.0, 0.0), false)
	t.assert_true(ok_right, "Right air boost succeeds")
	t.assert_near(p.energy, start_energy, 0.001, "Boost costs 0 energy")
	var dist_right: float = p.boost_dir.length() * cfg.boost_speed * cfg.boost_time
	p.dash_timer = 0.0
	p.boost_cooldown = 0.0
	var ok_diag: bool = p.start_boost(Vector2(1.0, 1.0), false)
	t.assert_true(ok_diag, "Diagonal air boost succeeds")
	var dist_diag: float = p.boost_dir.length() * cfg.boost_speed * cfg.boost_time
	t.assert_near(dist_right, dist_diag, 0.01, "Cardinal and diagonal boosts travel equal distance (~1.425m)")

	# 2. 3rd air boost blocked until landing or aerial refresh
	p.dash_timer = 0.0
	p.boost_cooldown = 0.0
	var ok_third: bool = p.start_boost(Vector2(0.0, 1.0), false)
	t.assert_eq(ok_third, false, "3rd air boost blocked when air_boosts == 0")

	# Aerial refresh grants +1
	p.on_aerial_boost_refresh()
	t.assert_eq(p.air_boosts, 1, "Aerial refresh restores 1 air boost")

	# 3. Shield-boost preserves full boost speed
	p.ring_shield_timer = 1.5
	p.dash_timer = 0.0
	p.boost_cooldown = 0.0
	t.assert_true(p.start_boost(Vector2(1.0, 0.0), false), "Shield-boost succeeds")
	t.assert_near(p.velocity.x, cfg.boost_speed, 0.01, "Shield-boost preserves full boost_speed")

	# 4. Review Focus #3: Casting when energy < cost fails cleanly without mutating energy or locking draw state
	p.energy = 5.0
	p.is_drawing = true
	var pts := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.9, 0.0)])
	var res: Dictionary = p.try_cast_stroke(pts, "hybrid", true)
	t.assert_eq(res.get("cast"), false, "Insufficient energy rejects cast")
	t.assert_near(p.energy, 5.0, 0.001, "Rejected cast does not drain energy")
	t.assert_eq(p.is_drawing, false, "Rejected cast cleanly exits drawing state")

	# 5. Ricochet bounce on EnergyConstruct when unlocked
	var c = construct_script.new()
	c.setup({
		"type": "line",
		"pts": PackedVector2Array([Vector2(-0.35, 0.0), Vector2(0.35, 0.0)]),
		"dir": Vector2(1.0, 0.0),
		"damage": 38,
		"speed": 6.5,
		"is_fresh": true,
		"ricochet_bounces": 1,
	})
	t.assert_true(c.try_wall_bounce(Vector2(-1.0, 0.0)), "Line with ricochet_bounces=1 bounces once")
	t.assert_true(c.vel.x < 0.0, "Wall bounce reflects X velocity")
	t.assert_eq(c.try_wall_bounce(Vector2(1.0, 0.0)), false, "Second bounce returns false (1 bounce max)")

	p.free()
	c.free()
