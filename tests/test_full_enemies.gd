extends RefCounted

func run(t) -> void:
	var sw_s = load("res://scripts/enemies/EnemySwarmlet.gd")
	var te_s = load("res://scripts/enemies/EnemyTether.gd")
	var bu_s = load("res://scripts/enemies/EnemyBumper.gd")
	var dr_s = load("res://scripts/enemies/EnemyDrafter.gd")
	t.assert_true(sw_s != null and te_s != null and bu_s != null and dr_s != null, "All 4 full-game enemy scripts exist")
	if sw_s == null or te_s == null or bu_s == null or dr_s == null:
		return

	# Swarmlet: fast aerial cluster unit, low HP (ideal for Pulse Ring / Split)
	var sw = sw_s.new()
	t.assert_true(sw.is_aerial, "Swarmlet is aerial")
	t.assert_true(sw.max_hp <= 45, "Swarmlet has low swarm HP")

	# Tether: projects lane-restricting beam that deactivates when struck
	var te = te_s.new()
	t.assert_true(te.beam_active, "Tether starts with active energy beam")
	te.take_hit(20, Vector2.ZERO, 0.0, false)
	t.assert_eq(te.beam_active, false, "Hitting Tether disrupts its beam")

	# Bumper: periodic knockback pulse with >= 0.50s telegraph
	var bu = bu_s.new()
	t.assert_true(bu.telegraph_time >= 0.50, "Bumper pulse telegraph >= 0.50s")
	t.assert_true(bu.pulse_radius >= 1.5, "Bumper has meaningful knockback pulse radius")

	# Drafter: spawns temporary violet hardlight barrier tagged transient_entities
	var dr = dr_s.new()
	t.assert_true(dr.has_method("create_barrier_node"), "Drafter exposes create_barrier_node()")
	var wall = dr.create_barrier_node()
	t.assert_true(wall != null and wall.is_in_group("transient_entities"), "Drafter barrier tags transient_entities")
	wall.free()

	sw.free()
	te.free()
	bu.free()
	dr.free()
