class_name GestureClassifier
extends RefCounted

## v0.5-faithful gesture classifier.
## Input points are normalized pad space (Y negative = UP), stick strokes within [-1, 1].
##
## Two analyzers, exactly as in docs/prototypes/crescent-driver-v0.5.html:
##   - _analyze_stick (prototype analyzeStick): angular sweep of the right stick around the
##     pad centre. Used for every Hybrid stick stroke. Never rejects a stroke with samples,
##     so a fast flick that only records one sample still fires a line.
##   - _analyze_geometry (prototype analyze): tangent-turn path geometry. Used for mouse
##     strokes (which start at the click point, so sweep-around-centre is meaningless) and
##     for Raw mode, where the drawn path itself becomes the weapon.
## Design deltas vs v0.5 kept on purpose (GDD): fixed per-shape costs in Hybrid, Raw mode keeps
## Arc Bridge, no figure-eight.

static func _costs(cfg: Resource) -> Dictionary:
	return {
		"line": cfg.line_cost if cfg else 12,
		"crescent": cfg.crescent_cost if cfg else 16,
		"arch": cfg.bridge_cost if cfg else 20,
		"circle": cfg.ring_cost if cfg else 25,
		"raw_min": cfg.raw_cost_min if cfg else 9,
		"raw_max": cfg.raw_cost_max if cfg else 60,
	}

static func _none(name: String, mode: String, length: float = 0.0) -> Dictionary:
	return {"type": "none", "name": name, "cost": 0, "pts": PackedVector2Array(), "length": length, "turn": 0.0, "dir": Vector2.RIGHT, "is_raw": mode == "raw"}

static func classify(
	points: PackedVector2Array,
	mode: String = "hybrid",
	assist: String = "high",
	is_stick: bool = true,
	cfg: Resource = null
) -> Dictionary:
	var costs := _costs(cfg)
	if points.is_empty():
		return _none("Ready", mode)

	if is_stick:
		points = _strip_snapback(points)
	if mode != "raw":
		if is_stick:
			return _analyze_stick(points, assist, costs)
		return _analyze_geometry(points, costs, false)

	# Raw mode: trim a stick stroke to its outer arc (v0.5), then use path geometry.
	var s := points
	if is_stick:
		s = _trim_stick_for_raw(points)
	var g := _analyze_geometry(s, costs, true)
	if g.get("type") == "none":
		return g
	var hint: Dictionary = _analyze_stick(points, assist, costs) if is_stick else g
	if g.get("type") == "circle" or hint.get("type") == "circle":
		g["type"] = "circle"
		g["name"] = "Raw Pulse Ring"
		g["cost"] = maxi(15, int(g.get("cost", 15)))
	elif g.get("type") == "arch" or hint.get("type") == "arch":
		g["type"] = "arch"
		g["name"] = "Raw Arc Bridge"
		g["cost"] = costs.arch
	else:
		g["straight"] = g.get("type") == "line"   # flies as fast as a Hybrid line
		g["type"] = "raw"
		g["name"] = "Raw Geometry"
		g["dir"] = _raw_aim(s, g["dir"], g["straight"])
	g["is_raw"] = true
	return g

## Letting go of the stick a moment before the trigger springs it back through the centre, and often
## past it. That is not drawing: drop a quick tail after the last point near the rim.
static func _strip_snapback(s: PackedVector2Array) -> PackedVector2Array:
	const QUICK := 5   # samples; anything slower was drawn on purpose
	var rim := 0.0
	for q in s:
		rim = maxf(rim, q.length())
	var last := s.size() - 1
	while last > 0 and s[last].length() < rim * 0.6:
		last -= 1
	var out := s
	if s.size() - 1 - last <= QUICK:
		out = s.slice(0, last + 1)
	# A flick can be caught already at the rim: give the stroke back its start at the centre.
	if out[0].length() > 0.3:
		for q in out:
			if q.distance_to(out[0]) > 0.5:
				return out
		out.insert(0, Vector2.ZERO)
	return out

## A Raw shape flies toward the part of the pad it was drawn on: up-right on the pad, up-right in
## the world. A straight stroke across the centre flies along itself. Anything else balanced around
## the centre has no side of its own (zero): the player sends it the way Crescent faces.
static func _raw_aim(s: PackedVector2Array, along: Vector2, straight: bool) -> Vector2:
	var sum := Vector2.ZERO
	var length := 0.0
	for i in range(1, s.size()):
		var step := s[i].distance_to(s[i - 1])   # weigh by distance: a resting stick must not pull the aim
		sum += (s[i] + s[i - 1]) * 0.5 * step
		length += step
	var middle := sum / maxf(0.001, length)
	var aim := middle.normalized()
	if middle.length() < 0.2:
		if not straight:
			return Vector2.ZERO
		aim = along
	if absf(aim.y) < 0.17:   # within ~10 degrees of level: fly level
		aim = Vector2(1.0 if aim.x >= 0.0 else -1.0, 0.0)
	return aim

## Prototype analyzeStick().
static func _analyze_stick(s: PackedVector2Array, assist: String, costs: Dictionary) -> Dictionary:
	var threshold := 1.15 if assist == "high" else (1.40 if assist == "mid" else 1.65)
	var loop_threshold := 4.65 if assist == "high" else (5.05 if assist == "mid" else 5.55)
	var seq := PackedVector2Array()
	for q in s:
		if q.length() > 0.40:
			seq.append(q)
	if seq.is_empty():
		seq = s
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
	var max_r := 0.0
	for q in s:
		max_r = maxf(max_r, q.length())
	var sign := 1.0 if sweep >= 0.0 else -1.0
	var dir := seq[seq.size() - 1].normalized()
	if dir.length_squared() < 0.001:
		dir = Vector2.RIGHT
	var length := travel if travel > 0.0 else max_r

	if abs_sweep >= threshold and coherence > 0.57:
		var a := seq[0]
		var b := seq[seq.size() - 1]
		var top := INF
		for q in seq:
			top = minf(top, q.y)
		var type := "crescent"
		var name := "Clockwise Crescent" if sign > 0.0 else "Reverse Crescent"
		if abs_sweep >= loop_threshold:
			type = "circle"
			name = "Pulse Ring"
		# Endpoint sides by direction, not raw x: the first/last samples are often caught while the
		# thumb is still easing out/in (radius ~0.45), which made full-width arcs read as crescents.
		# Identical to v0.5 for full-deflection strokes.
		elif abs_sweep > 1.85 and abs_sweep < 4.0 and a.normalized().x * b.normalized().x < -0.23 and absf(a.y - b.y) < 0.65 and top < minf(a.y, b.y) - 0.35:
			type = "arch"
			name = "Arc Bridge"
		var extent := TAU if type == "circle" else minf(abs_sweep, 4.2)
		return {
			"type": type, "name": name, "cost": costs[type],
			"pts": _smooth_arc(seq, angles, sign, extent, max_r, assist, type == "circle"),
			"length": length, "turn": sweep, "dir": dir, "is_raw": false,
		}
	return {
		"type": "line", "name": "Piercing Line", "cost": costs.line,
		"pts": PackedVector2Array([-dir * 0.35, dir * 0.35]),
		"length": length, "turn": sweep, "dir": dir, "is_raw": false,
	}

## Prototype analyze() stick pre-pass used in Raw mode: keep only the outer arc.
static func _trim_stick_for_raw(s: PackedVector2Array) -> PackedVector2Array:
	var first := -1
	var last := -1
	var outer := PackedVector2Array()
	for i in range(s.size()):
		if s[i].length() > 0.52:
			outer.append(s[i])
			if first < 0:
				first = i
			last = i
	var out := s
	if outer.size() >= 4:
		var arc := 0.0
		for i in range(1, outer.size()):
			arc += outer[i].distance_to(outer[i - 1])
		if arc > 1.2 and outer[0].distance_to(outer[outer.size() - 1]) / arc < 0.78:
			out = s.slice(first, last + 1)
	if out.size() == 1:
		out = PackedVector2Array([Vector2.ZERO, out[0]])
	return out

## Prototype analyze(): tangent-turn geometry of the drawn path.
static func _analyze_geometry(s: PackedVector2Array, costs: Dictionary, raw: bool) -> Dictionary:
	var mode := "raw" if raw else "hybrid"
	if s.size() < 2:
		return _none("Ready", mode)
	var length := 0.0
	var turn := 0.0
	var positive := 0.0
	var negative := 0.0
	var min_x := INF
	var max_x := -INF
	var min_y := INF
	var max_y := -INF
	for i in range(s.size()):
		var q := s[i]
		min_x = minf(min_x, q.x)
		max_x = maxf(max_x, q.x)
		min_y = minf(min_y, q.y)
		max_y = maxf(max_y, q.y)
		if i > 0:
			length += q.distance_to(s[i - 1])
		if i > 1:
			var b := s[i - 1]
			var d := s[i - 2]
			var u := atan2(b.y - d.y, b.x - d.x)
			var v := atan2(q.y - b.y, q.x - b.x)
			var delta := atan2(sin(v - u), cos(v - u))
			if absf(delta) < 2.65:
				turn += delta
				if delta > 0.0:
					positive += delta
				else:
					negative -= delta
	if length < 0.13:
		return _none("Draw further", mode, length)
	var span := maxf(max_x - min_x, max_y - min_y)
	var gap := s[0].distance_to(s[s.size() - 1])
	var ratio := gap / maxf(0.01, length)
	var center := Vector2((max_x + min_x) * 0.5, (max_y + min_y) * 0.5)
	var type := "crescent"
	var name := "Clockwise Crescent" if turn > 0.0 else "Reverse Crescent"
	if ratio > 0.78:
		type = "line"
		name = "Piercing Line"
	elif length > span * 2.1 and gap < span * 0.65 and absf(turn) > 3.35:
		type = "circle"
		name = "Pulse Ring"
	elif s.size() >= 4 and max_x - min_x > 0.5 and min_y < minf(s[0].y, s[s.size() - 1].y) - 0.2 \
			and absf(s[0].y - s[s.size() - 1].y) < 0.52 and max_x - min_x > (max_y - min_y) * 0.85:
		type = "arch"
		name = "Arc Bridge"
	var scale := clampf(0.53 + span * 0.25, 0.55, 1.02)
	var pts := PackedVector2Array()
	for q in s:
		pts.append((q - center) * scale)
	var dir := (s[s.size() - 1] - s[0]).normalized()
	if dir.length_squared() < 0.001:
		dir = Vector2.RIGHT
	var cost: int = costs[type]
	if raw:
		cost = clampi(int(round(8.0 + length * 5.0)), costs.raw_min, costs.raw_max)
	return {"type": type, "name": name, "cost": cost, "pts": pts, "length": length, "turn": turn, "dir": dir, "is_raw": raw}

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
