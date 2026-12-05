class_name GestureClassifier
extends RefCounted

## Unified Hybrid + Raw angular-sweep and geometry classifier.
## Input points are normalized in player-relative pad space [-1, 1] (Y negative = UP).

static func classify(
	points: PackedVector2Array,
	mode: String = "hybrid",
	assist: String = "high",
	is_stick: bool = true,
	cfg: Resource = null
) -> Dictionary:
	var line_cost: int = cfg.line_cost if cfg else 12
	var crescent_cost: int = cfg.crescent_cost if cfg else 16
	var bridge_cost: int = cfg.bridge_cost if cfg else 20
	var ring_cost: int = cfg.ring_cost if cfg else 25
	var raw_min: int = cfg.raw_cost_min if cfg else 9
	var raw_max: int = cfg.raw_cost_max if cfg else 60

	if points.size() < 2:
		return {"type": "none", "name": "Ready", "cost": 0, "pts": PackedVector2Array(), "length": 0.0, "turn": 0.0, "dir": Vector2.RIGHT, "is_raw": mode == "raw"}

	var path_len := 0.0
	var min_x := INF
	var max_x := -INF
	var min_y := INF
	var max_y := -INF
	var max_r := 0.0
	for i in range(points.size()):
		var q := points[i]
		min_x = minf(min_x, q.x)
		max_x = maxf(max_x, q.x)
		min_y = minf(min_y, q.y)
		max_y = maxf(max_y, q.y)
		max_r = maxf(max_r, q.length())
		if i > 0:
			path_len += q.distance_to(points[i - 1])

	if path_len < 0.13:
		return {"type": "none", "name": "Draw further", "cost": 0, "pts": PackedVector2Array(), "length": path_len, "turn": 0.0, "dir": Vector2.RIGHT, "is_raw": mode == "raw"}

	# Angular sweep around origin (stick/outer-ring analysis)
	var seq := PackedVector2Array()
	for q in points:
		if q.length() > 0.40:
			seq.append(q)
	if seq.size() < 2:
		seq = points

	var sweep := 0.0
	var travel := 0.0
	var angles: Array[float] = [atan2(seq[0].y, seq[0].x)]
	for i in range(1, seq.size()):
		var d := atan2(seq[i].y, seq[i].x) - atan2(seq[i - 1].y, seq[i - 1].x)
		d = atan2(sin(d), cos(d))
		if absf(d) > 2.0 or absf(d) < 0.035:
			d = 0.0
		sweep += d
		travel += absf(d)
		angles.append(angles[-1] + d)

	var abs_sweep := absf(sweep)
	var coherence := abs_sweep / maxf(0.01, travel)
	var sweep_sign := 1.0 if sweep >= 0.0 else -1.0

	var threshold := 1.15 if assist == "high" else (1.40 if assist == "mid" else 1.65)
	var loop_threshold := 4.65 if assist == "high" else (5.05 if assist == "mid" else 5.55)

	var span := maxf(max_x - min_x, max_y - min_y)
	var gap := points[0].distance_to(points[points.size() - 1])
	var ratio := gap / maxf(0.01, path_len)
	var center := Vector2((min_x + max_x) * 0.5, (min_y + max_y) * 0.5)

	# Detect canonical arch (top horizontal sweep) and full loop in BOTH Hybrid and Raw
	var a0 := seq[0]
	var a1 := seq[seq.size() - 1]
	var top_y := INF
	for q in seq:
		top_y = minf(top_y, q.y)

	var is_loop := (abs_sweep >= loop_threshold and coherence > 0.57) or (path_len > span * 2.1 and gap < span * 0.65 and abs_sweep > 3.35)
	var is_arch := (
		(abs_sweep > 1.85 and abs_sweep < 4.0 and coherence > 0.57 and a0.x * a1.x < -0.23 and absf(a0.y - a1.y) < 0.65 and top_y < minf(a0.y, a1.y) - 0.35)
		or (points.size() >= 4 and (max_x - min_x) > 0.5 and min_y < minf(points[0].y, points[points.size() - 1].y) - 0.2 and absf(points[0].y - points[points.size() - 1].y) < 0.52 and (max_x - min_x) > (max_y - min_y) * 0.85 and coherence > 0.55)
	)

	var scale := clampf(0.53 + span * 0.25, 0.55, 1.02)
	var raw_pts := PackedVector2Array()
	for q in points:
		raw_pts.append((q - center) * scale)

	var raw_cost := clampi(int(round(8.0 + path_len * 5.0)), raw_min, raw_max)
	var dir := (points[points.size() - 1] - points[0]).normalized()
	if dir.length_squared() < 0.001:
		dir = seq[seq.size() - 1].normalized()
	if dir.length_squared() < 0.001:
		dir = Vector2.RIGHT

	if mode == "raw":
		if is_loop:
			return {
				"type": "circle",
				"name": "Raw Pulse Ring",
				"cost": maxi(15, raw_cost),
				"pts": raw_pts,
				"length": path_len,
				"turn": sweep,
				"dir": dir,
				"is_raw": true,
			}
		if is_arch:
			return {
				"type": "arch",
				"name": "Raw Arc Bridge",
				"cost": bridge_cost,
				"pts": raw_pts,
				"length": path_len,
				"turn": sweep,
				"dir": dir,
				"is_raw": true,
			}
		return {
			"type": "raw",
			"name": "Raw Geometry",
			"cost": raw_cost,
			"pts": raw_pts,
			"length": path_len,
			"turn": sweep,
			"dir": dir,
			"is_raw": true,
		}

	# Hybrid mode
	if is_loop:
		return {
			"type": "circle",
			"name": "Pulse Ring",
			"cost": ring_cost,
			"pts": _smooth_arc(seq, angles, sweep_sign, TAU, max_r, assist, true),
			"length": travel if travel > 0.0 else path_len,
			"turn": sweep,
			"dir": dir,
			"is_raw": false,
		}

	if is_arch:
		return {
			"type": "arch",
			"name": "Arc Bridge",
			"cost": bridge_cost,
			"pts": _smooth_arc(seq, angles, sweep_sign, minf(abs_sweep, 4.2), max_r, assist, false),
			"length": travel if travel > 0.0 else path_len,
			"turn": sweep,
			"dir": dir,
			"is_raw": false,
		}

	if (is_stick and abs_sweep >= threshold and coherence > 0.57) or (not is_stick and (abs_sweep > 1.0 or ratio < 0.78)):
		var is_cw := sweep_sign > 0.0
		return {
			"type": "crescent",
			"name": "Clockwise Crescent" if is_cw else "Reverse Crescent",
			"cost": crescent_cost,
			"pts": _smooth_arc(seq, angles, sweep_sign, minf(abs_sweep, 4.2), max_r, assist, false) if is_stick else raw_pts,
			"length": travel if travel > 0.0 else path_len,
			"turn": sweep,
			"dir": dir,
			"is_raw": false,
		}

	var line_dir := seq[seq.size() - 1].normalized() if is_stick and seq[seq.size() - 1].length() > 0.1 else dir
	if line_dir.length_squared() < 0.001:
		line_dir = Vector2.RIGHT
	return {
		"type": "line",
		"name": "Piercing Line",
		"cost": line_cost,
		"pts": PackedVector2Array([-line_dir * 0.35, line_dir * 0.35]),
		"length": path_len,
		"turn": 0.0,
		"dir": line_dir,
		"is_raw": false,
	}

static func _smooth_arc(
	seq: PackedVector2Array,
	angles: Array[float],
	sweep_sign: float,
	extent: float,
	max_r: float,
	assist: String,
	closed: bool
) -> PackedVector2Array:
	var rad := clampf(0.48 + max_r * 0.28, 0.52, 0.76)
	var blend := 0.75 if assist == "high" else (0.50 if assist == "mid" else 0.20)
	if closed:
		blend = maxf(0.85, blend)
	var n := clampi(seq.size() * 2, 10, 48)
	var out := PackedVector2Array()
	for i in range(n + 1):
		var f := float(i) / float(n)
		var j := f * float(seq.size() - 1)
		var k := int(floor(j))
		var u := seq[k]
		var v := seq[mini(k + 1, seq.size() - 1)]
		var ang := angles[0] + sweep_sign * extent * f
		var interp := u.lerp(v, j - float(k))
		var ideal := Vector2(cos(ang), sin(ang))
		out.append(interp.lerp(ideal, blend) * rad)
	if closed and out.size() > 1:
		out[out.size() - 1] = out[0]
	else:
		var min_x := INF
		var max_x := -INF
		var min_y := INF
		var max_y := -INF
		for q in out:
			min_x = minf(min_x, q.x)
			max_x = maxf(max_x, q.x)
			min_y = minf(min_y, q.y)
			max_y = maxf(max_y, q.y)
		var mid := Vector2((min_x + max_x) * 0.5, (min_y + max_y) * 0.5)
		for i in range(out.size()):
			out[i] -= mid
	return out
