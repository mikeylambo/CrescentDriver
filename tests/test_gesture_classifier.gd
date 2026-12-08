extends RefCounted

func _make_arc(start_ang: float, sweep: float, radius: float, steps: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(steps + 1):
		var a := start_ang + sweep * (float(i) / float(steps))
		pts.append(Vector2(cos(a) * radius, sin(a) * radius))
	return pts

func run(t) -> void:
	var script = load("res://scripts/combat/GestureClassifier.gd")
	t.assert_true(script != null, "GestureClassifier.gd must exist")
	if script == null:
		return
	var cfg = load("res://data/TuningConfig.tres")

	# 1. Straight flick -> line, cost 12
	var line_pts := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.35, 0.0), Vector2(0.85, 0.05)])
	var r_line: Dictionary = script.classify(line_pts, "hybrid", "high", true, cfg)
	t.assert_eq(r_line.get("type"), "line", "Straight flick classifies as line")
	t.assert_eq(r_line.get("cost"), 12, "Line costs 12 energy")

	# 2. CW partial sweep -> crescent (turn > 0), cost 16
	var cw_pts := _make_arc(-PI * 0.6, PI * 0.9, 0.85, 16)
	var r_cw: Dictionary = script.classify(cw_pts, "hybrid", "high", true, cfg)
	t.assert_eq(r_cw.get("type"), "crescent", "CW sweep classifies as crescent")
	t.assert_true(float(r_cw.get("turn", 0.0)) > 0.0, "CW crescent has positive turn")
	t.assert_eq(r_cw.get("cost"), 16, "Crescent costs 16 energy")

	# 3. CCW partial sweep -> reverse crescent (turn < 0), cost 16
	var ccw_pts := _make_arc(PI * 0.6, -PI * 0.9, 0.85, 16)
	var r_ccw: Dictionary = script.classify(ccw_pts, "hybrid", "high", true, cfg)
	t.assert_eq(r_ccw.get("type"), "crescent", "CCW sweep classifies as crescent")
	t.assert_true(float(r_ccw.get("turn", 0.0)) < 0.0, "CCW crescent has negative turn (returning)")
	t.assert_eq(r_ccw.get("cost"), 16, "Reverse crescent costs 16 energy")

	# 4. Full loop -> circle (Pulse Ring), cost 25
	var loop_pts := _make_arc(0.0, TAU * 0.95, 0.9, 28)
	var r_ring: Dictionary = script.classify(loop_pts, "hybrid", "high", true, cfg)
	t.assert_eq(r_ring.get("type"), "circle", "Full loop classifies as circle")
	t.assert_eq(r_ring.get("cost"), 25, "Pulse Ring costs 25 energy")

	# 5. Upward horizontal arc -> arch (Arc Bridge), cost 20
	# In pad space, Y negative is UP: left (0.92*PI) over top (1.5*PI) to right (2.08*PI)
	var arch_pts := _make_arc(PI * 0.92, PI * 1.16, 0.85, 16)
	var r_arch: Dictionary = script.classify(arch_pts, "hybrid", "high", true, cfg)
	t.assert_eq(r_arch.get("type"), "arch", "Top horizontal sweep classifies as arch")
	t.assert_eq(r_arch.get("cost"), 20, "Arc Bridge costs 20 energy")

	# 6. Raw open long stroke -> raw, scaled cost in [9, 60]
	var raw_pts := PackedVector2Array([
		Vector2(-0.8, 0.5), Vector2(-0.3, -0.4), Vector2(0.2, 0.6),
		Vector2(0.7, -0.5), Vector2(0.9, 0.4), Vector2(0.1, -0.7)
	])
	var r_raw: Dictionary = script.classify(raw_pts, "raw", "high", false, cfg)
	t.assert_eq(r_raw.get("type"), "raw", "Arbitrary open stroke in raw mode classifies as raw")
	t.assert_true(int(r_raw.get("cost", 0)) >= 9 and int(r_raw.get("cost", 0)) <= 60, "Raw cost in [9, 60]")
	t.assert_true(int(r_raw.get("cost", 0)) > 20, "Long raw stroke scales cost above 20")

	# 7. Review Focus #3: Upward arc in raw mode STILL yields arch; closed loop in raw mode yields circle
	var r_raw_arch: Dictionary = script.classify(arch_pts, "raw", "high", true, cfg)
	t.assert_eq(r_raw_arch.get("type"), "arch", "Raw mode preserves Arc Bridge traversal")
	var r_raw_ring: Dictionary = script.classify(loop_pts, "raw", "high", true, cfg)
	t.assert_eq(r_raw_ring.get("type"), "circle", "Raw mode preserves Pulse Ring loop")

	# 8. v0.5 parity: a fast flick that records a single stick sample still fires a line
	var one := PackedVector2Array([Vector2(0.0, -0.98)])
	var r_one: Dictionary = script.classify(one, "hybrid", "high", true, cfg)
	t.assert_eq(r_one.get("type"), "line", "Single-sample stick flick classifies as line")
	t.assert_true(Vector2(r_one.get("dir")).y < -0.9, "Single-sample flick aims where the stick points (up)")

	# 9. v0.5 parity: mouse strokes use path geometry (tangent turn), not sweep around the pad centre.
	# A mouse loop starts at the click point, so it only sweeps ~PI around (0,0).
	var mouse_loop := PackedVector2Array()
	for i in range(25):
		var a := -PI * 0.5 + TAU * 0.97 * float(i) / 24.0
		mouse_loop.append(Vector2(cos(a), sin(a)) * 0.6 + Vector2(0.0, 0.6))
	var r_ml: Dictionary = script.classify(mouse_loop, "hybrid", "high", false, cfg)
	t.assert_eq(r_ml.get("type"), "circle", "Mouse loop drawn from the click point classifies as circle")

	# 10. Stick: a 200-degree coherent sweep is a crescent, not a ring (only the sweep threshold makes rings)
	var big_arc := _make_arc(PI * 0.5, PI * 1.11, 0.95, 20)
	var r_big: Dictionary = script.classify(big_arc, "hybrid", "high", true, cfg)
	t.assert_eq(r_big.get("type"), "crescent", "200-degree stick sweep stays a crescent")
