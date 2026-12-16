extends SceneTree
## Synthetic stick-stroke benchmark for the shape recognizer.
## Feeds human-like right-stick motion (60 Hz) through the real PlayerController draw path
## (deadzone, smoothing, capture, classify) and prints a confusion matrix per assist level.
##   godot --headless --path . --script res://tools/feel/stroke_bench.gd -- [N per shape] [seed]

const SHAPES := ["line", "crescent", "arch", "circle"]
const DT := 1.0 / 60.0
const StrokeGen := preload("res://tools/feel/StrokeGen.gd")
var gen: RefCounted = null
var player: Node = null
var _result := ""

func _initialize() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var n := int(a[0]) if a.size() > 0 else 200
	gen = StrokeGen.new(int(a[1]) if a.size() > 1 else 7)
	player = load("res://scenes/player/CrescentPlayer.tscn").instantiate()
	root.add_child(player)
	player.set_physics_process(false)
	player.cast_executed.connect(func(shape, _f): _result = str(shape.get("type")))
	player.cast_rejected.connect(func(r): _result = "rejected:" + r)
	var gs = root.get_node_or_null("GameState")
	assert(gs != null, "GameState autoload missing: assist levels would not apply")
	for assist in ["high", "mid", "low"]:
		if gs != null:
			gs.assist = assist
			gs.infinite_energy = true
		var conf := {}
		var misses := {}
		for shape in SHAPES:
			conf[shape] = {}
			for i in n:
				var v: String = gen.variant(shape)
				var got := run_stroke(gen.make_stroke(shape, v))
				conf[shape][got] = int(conf[shape].get(got, 0)) + 1
				if got != shape:
					var key := "%s<-%s" % [got, v]
					misses[key] = int(misses.get(key, 0)) + 1
		_print(assist, conf, n, misses)
	quit()

func run_stroke(frames: Array) -> String:
	_result = "none"
	player.energy = 100.0
	for f in frames:
		player._handle_draw_input(DT, {"rt": f.rt, "rx": f.v.x, "ry": f.v.y})
	return _result

func _print(assist: String, conf: Dictionary, n: int, misses: Dictionary) -> void:
	print("\n=== assist: %s  (%d strokes per shape) ===" % [assist, n])
	var total_ok := 0
	for shape in SHAPES:
		var ok := int(conf[shape].get(shape, 0))
		total_ok += ok
		var parts := []
		for k in conf[shape]:
			if k != shape:
				parts.append("%s %d" % [k, conf[shape][k]])
		print("  %-9s %5.1f%%   misread as: %s" % [shape, 100.0 * ok / n, ", ".join(parts) if parts else "-"])
	print("  OVERALL   %5.1f%%" % (100.0 * total_ok / (n * SHAPES.size())))
	var keys: Array = misses.keys()
	keys.sort_custom(func(x, y): return misses[x] > misses[y])
	print("  top misreads (got<-variant): ", ", ".join(keys.slice(0, 8).map(func(k): return "%s %d" % [k, misses[k]])))
