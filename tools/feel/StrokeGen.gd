extends RefCounted
## Human-like right-stick strokes (60 Hz frames of {rt, v}) for recognizer benchmarks.

const DT := 1.0 / 60.0
var rng := RandomNumberGenerator.new()

func _init(seed_value: int = 7) -> void:
	rng.seed = seed_value

func variant(shape: String) -> String:
	var opts: Array = {"line": ["clean", "release_held", "wobble", "slow_ramp"],
		"crescent": ["clean", "fast", "slow", "small_radius", "return_center"],
		"arch": ["clean", "fast", "tilted", "return_center"],
		"circle": ["clean", "fast", "under", "over", "small_radius"]}[shape]
	return opts[rng.randi() % opts.size()]

## One stroke = list of {rt, v} frames: RT pressed, stick motion, RT released.
func make_stroke(shape: String, variant: String) -> Array:
	var out := []
	for i in 2:
		out.append({"rt": 1.0, "v": Vector2.ZERO})
	var r0 := rng.randf_range(0.85, 1.0) if variant != "small_radius" else rng.randf_range(0.6, 0.78)
	var wob := 0.04 if variant != "wobble" else 0.1
	match shape:
		"line":
			var ang := (rng.randi() % 8) * PI / 4.0 + deg_to_rad(rng.randf_range(-10, 10))
			var ramp := 2 if variant != "slow_ramp" else 6
			var hold := rng.randi_range(2, 8)
			for i in ramp:
				out.append({"rt": 1.0, "v": Vector2.from_angle(ang) * r0 * float(i + 1) / ramp})
			for i in hold:
				var a2 := ang + deg_to_rad(rng.randfn(0, 4 if variant != "wobble" else 12))
				out.append({"rt": 1.0, "v": Vector2.from_angle(a2) * (r0 + rng.randfn(0, wob))})
			if variant != "release_held":
				out.append({"rt": 1.0, "v": Vector2.from_angle(ang) * 0.3})
				out.append({"rt": 1.0, "v": Vector2.ZERO})
		_:
			var sweep: float
			var start: float
			var dirn := 1.0 if rng.randf() < 0.5 else -1.0
			match shape:
				"crescent":
					sweep = rng.randf_range(1.7, 3.4)
					start = rng.randf_range(0, TAU)
					# keep away from the arch band (left->over the top->right), which is a different shape
					if absf(wrapf(start - PI, -PI, PI)) < 0.5 or absf(wrapf(start, -PI, PI)) < 0.5:
						start += PI / 2.0
				"arch":
					sweep = PI + rng.randf_range(-0.3, 0.3)
					start = PI + rng.randf_range(-0.2, 0.2) if variant != "tilted" else PI + rng.randf_range(-0.45, 0.45)
					dirn = 1.0  # from left over the top (y up = -) to right
					if rng.randf() < 0.5:
						start = 0.0 + rng.randf_range(-0.2, 0.2)
						dirn = -1.0
				"circle":
					sweep = TAU + rng.randf_range(-0.2, 0.3)
					if variant == "under":
						sweep = rng.randf_range(5.0, 5.9)
					elif variant == "over":
						sweep = rng.randf_range(6.8, 7.6)
					start = rng.randf_range(0, TAU)
			var speed := rng.randf_range(7.0, 12.0)  # rad/s
			if variant == "fast":
				speed = rng.randf_range(14.0, 22.0)
			elif variant == "slow":
				speed = rng.randf_range(4.0, 6.0)
			var frames := maxi(3, int(ceil(sweep / (speed * DT))))
			for i in 3:  # thumb pushes out from centre
				out.append({"rt": 1.0, "v": Vector2.from_angle(start) * r0 * float(i + 1) / 3.0})
			for i in frames + 1:
				var t := float(i) / frames
				var e := t * t * (3.0 - 2.0 * t) * 0.35 + t * 0.65  # uneven speed
				var ang2 := start + dirn * sweep * e + rng.randfn(0, 0.05)
				out.append({"rt": 1.0, "v": Vector2.from_angle(ang2) * clampf(r0 + rng.randfn(0, wob), 0.3, 1.0)})
			if variant == "return_center" or rng.randf() < 0.3:
				var last: Vector2 = out[-1].v
				out.append({"rt": 1.0, "v": last * 0.4})
				out.append({"rt": 1.0, "v": Vector2.ZERO})
	out.append({"rt": 0.0, "v": Vector2.ZERO})
	return out

