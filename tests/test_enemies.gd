extends RefCounted

func run(t) -> void:
	var base_s = load("res://scripts/enemies/EnemyBase.gd")
	var chaser_s = load("res://scripts/enemies/EnemyChaser.gd")
	var shield_s = load("res://scripts/enemies/EnemyShieldbearer.gd")
	var glider_s = load("res://scripts/enemies/EnemyGlider.gd")
	var lancer_s = load("res://scripts/enemies/EnemyLancer.gd")
	t.assert_true(base_s != null and chaser_s != null and shield_s != null and glider_s != null and lancer_s != null, "All 4 enemy scripts + EnemyBase exist")
	if base_s == null or shield_s == null or lancer_s == null or chaser_s == null or glider_s == null:
		return

	# Shieldbearer: front hit blocked, back hit & radial hit deal full damage
	var sb = shield_s.new()
	sb.position = Vector3(5.0, 0.0, 0.0)
	sb.shield_dir_x = -1.0
	var hp_start: int = sb.hp
	sb.take_hit(30, Vector2(4.2, 0.0), 0.0, false)
	t.assert_eq(sb.hp, hp_start, "Shieldbearer blocks front-side impact")
	sb.take_hit(30, Vector2(5.8, 0.0), 0.0, false)
	t.assert_eq(sb.hp, hp_start - 30, "Shieldbearer takes full damage from behind shield")
	sb.take_hit(30, Vector2(4.2, 0.0), 0.0, true)
	t.assert_eq(sb.hp, hp_start - 60, "Radial burst bypasses directional shield")

	# Chaser: takes damage and returns killed=true on lethal hit
	var ch = chaser_s.new()
	var killed: bool = ch.take_hit(999, Vector2.ZERO, 1.0, false)
	t.assert_eq(killed, true, "Lethal hit on Chaser returns killed=true")
	t.assert_eq(ch.hp, 0, "Chaser HP clamps to 0")

	# Lancer: telegraph windup >= 0.45s
	var ln = lancer_s.new()
	t.assert_true(ln.telegraph_time >= 0.45, "Lancer volley telegraph >= 0.45s")

	# Glider: aerial unit
	var gl = glider_s.new()
	t.assert_true(gl.is_aerial, "Glider flagged as aerial")

	sb.free()
	ch.free()
	ln.free()
	gl.free()
