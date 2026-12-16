extends RefCounted
## Synthetic human-like stick strokes through the real draw path (tools/feel/StrokeGen.gd).
## Guards recognition rates on the default assist; regression: full-width arcs read as crescents
## when the first/last samples were caught mid-ramp (2026-12-16).

const MIN_RATE := {"line": 0.97, "crescent": 0.92, "arch": 0.95, "circle": 0.97}

func run(t) -> void:
	var gen = load("res://tools/feel/StrokeGen.gd").new(21)
	var p = load("res://scenes/player/CrescentPlayer.tscn").instantiate()
	t.root.add_child(p)
	p.set_physics_process(false)
	var gs = t.root.get_node_or_null("GameState")
	var old_assist = gs.assist if gs != null else "high"
	if gs != null:
		gs.assist = "high"
	var got := [""]
	p.cast_executed.connect(func(shape, _f): got[0] = str(shape.get("type")))
	for shape in MIN_RATE:
		var ok := 0
		var n := 60
		for i in n:
			got[0] = "none"
			p.energy = 100.0
			for f in gen.make_stroke(shape, gen.variant(shape)):
				p._handle_draw_input(1.0 / 60.0, {"rt": f.rt, "rx": f.v.x, "ry": f.v.y})
			if got[0] == shape:
				ok += 1
		var rate := float(ok) / n
		t.assert_true(rate >= MIN_RATE[shape], "stroke recognition: %s %.0f%% (min %.0f%%)" % [shape, rate * 100.0, MIN_RATE[shape] * 100.0])
	if gs != null:
		gs.assist = old_assist
	p.queue_free()
