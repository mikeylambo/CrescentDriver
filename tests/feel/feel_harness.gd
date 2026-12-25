extends SceneTree

## v0.5 feel-parity harness. Replays the scripted gamepad scenarios from scenarios.json
## through the real CrescentPlayer scene and writes per-frame traces to user://feel_out.json,
## so they can be diffed against the browser prototype's traces (proto_out.json).
## Run: godot --headless --path . --fixed-fps 60 --script res://tests/feel/feel_harness.gd
## Exits 1 if any scenario drifts more than TOL metres from the prototype or casts a different shape.
## Regenerate the goldens with tools/feel (node) after an intentional v0.5 reference change.

const TOL := 0.01

const PLAYER_SCENE := "res://scenes/player/CrescentPlayer.tscn"

var _scenarios: Dictionary = {}
var _names: Array = []
var _idx := -1
var _frame := 0
var _world: Node3D = null
var _player: CharacterBody3D = null
var _trace: Array = []
var _casts: Array = []
var _out: Dictionary = {}
var _use_override := true
var _driver: Node = null
var _recorder: Node = null

class Hook extends Node:
	var cb: Callable
	func _physics_process(_d: float) -> void:
		cb.call()

func _initialize() -> void:
	var f := FileAccess.open("res://tests/feel/scenarios.json", FileAccess.READ)
	_scenarios = JSON.parse_string(f.get_as_text())
	_names = _scenarios.keys()
	var only := OS.get_environment("FEEL_ONLY")
	if only != "":
		_names = _names.filter(func(n): return n in only.split(","))
	root.get_node("GameState").set_deferred("draw_scheme", "classic")   # v0.5 parity is Classic's
	_next.call_deferred()

func _build_world() -> void:
	if _world != null:
		_world.queue_free()
	_world = Node3D.new()
	root.add_child(_world)
	# Floor top at y=0, deliberately split into two boxes with a seam at x=2.6 so any
	# edge-snagging of the player's collider shows up as a trace divergence.
	_add_box(Vector3(-5.0, -0.5, 0.0), Vector3(15.2, 1.0, 2.0), 1)
	_add_box(Vector3(10.1, -0.5, 0.0), Vector3(15.0, 1.0, 2.0), 1)
	_add_box(Vector3(3.95, 1.02 - 0.06, 0.0), Vector3(1.20, 0.12, 1.0), 2) # v0.5 platform 335..455 @370
	_add_box(Vector3(8.23, 1.30 - 0.06, 0.0), Vector3(1.74, 0.12, 1.0), 2) # v0.5 platform 736..910 @342

func _add_box(pos: Vector3, size: Vector3, layer: int) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	_world.add_child(b)
	b.position = pos

func _next() -> void:
	if _idx >= 0:
		_out[_names[_idx]] = {"trace": _trace, "casts": _casts}
	_idx += 1
	if _idx >= _names.size():
		var out := FileAccess.open("user://feel_out.json", FileAccess.WRITE)
		out.store_string(JSON.stringify(_out))
		out.close()
		print("FEEL_OUT ", ProjectSettings.globalize_path("user://feel_out.json"))
		_release_all()
		quit(_compare())
		return
	_build_world()
	_trace = []
	_casts = []
	_frame = 0
	_player = load(PLAYER_SCENE).instantiate()
	_world.add_child(_player)
	_use_override = "input_override" in _player
	var sc: Dictionary = _scenarios[_names[_idx]]
	var st: Dictionary = sc.get("start", {"x": 1.9, "feet": 0.0})
	_player.global_position = Vector3(float(st["x"]), float(st["feet"]) + 0.001, 0.0)
	_player.cast_executed.connect(func(shape: Dictionary, _fresh: bool):
		_casts.append({"frame": _frame, "type": str(shape.get("type")), "cost": int(shape.get("cost", 0))}))
	_driver = Hook.new()
	_driver.process_physics_priority = -1000
	_driver.cb = _drive
	_world.add_child(_driver)
	_recorder = Hook.new()
	_recorder.process_physics_priority = 1000
	_recorder.cb = _record
	_world.add_child(_recorder)

func _drive() -> void:
	var frames: Array = _scenarios[_names[_idx]]["frames"]
	if _frame >= frames.size():
		return
	var fr: Dictionary = frames[_frame]
	if _use_override:
		_player.input_override = fr
	else:
		_press("move_right", maxf(0.0, fr["lx"]))
		_press("move_left", maxf(0.0, -fr["lx"]))
		_press("move_down", maxf(0.0, fr["ly"]))
		_press("move_up", maxf(0.0, -fr["ly"]))
		_press("jump", 1.0 if fr["lb"] else 0.0)
		_press("boost", 1.0 if fr["rb"] else 0.0)
		_press("draw_trigger", fr["rt"])

func _press(action: String, v: float) -> void:
	# Mimic Godot's deadzone-rescaled action strength for analog actions.
	var dz := InputMap.action_get_deadzone(action)
	if v >= dz:
		Input.action_press(action, clampf((v - dz) / (1.0 - dz), 0.0, 1.0) if v < 1.0 else 1.0)
	else:
		Input.action_release(action)

func _release_all() -> void:
	for a in ["move_right", "move_left", "move_down", "move_up", "jump", "boost", "draw_trigger"]:
		Input.action_release(a)

func _record() -> void:
	var frames: Array = _scenarios[_names[_idx]]["frames"]
	if _frame >= frames.size():
		return
	_trace.append({
		"x": snappedf(_player.global_position.x, 0.0001),
		"feet": snappedf(_player.global_position.y, 0.0001),
		"vx": snappedf(_player.velocity.x, 0.001),
		"vy": snappedf(_player.velocity.y, 0.001),
		"on": _player.is_on_floor(),
		"boosts": _player.air_boosts,
		"dash": _player.dash_timer > 0.0,
	})
	_frame += 1
	if _frame >= frames.size():
		_release_all()
		_next.call_deferred()

func _casts_sig(casts: Array) -> String:
	var parts: PackedStringArray = []
	for c in casts:
		parts.append("%s@%d" % [c["type"], int(c["frame"])])
	return " ".join(parts)

func _compare() -> int:
	var golden = JSON.parse_string(FileAccess.open("res://tests/feel/proto_out.json", FileAccess.READ).get_as_text())
	var failed := 0
	print("=== v0.5 FEEL PARITY (tolerance %.3f m) ===" % TOL)
	for n in _out.keys():
		if not golden.has(n):
			continue
		var p: Array = golden[n]["trace"]
		var g: Array = _out[n]["trace"]
		var worst := 0.0
		var at := -1
		for i in range(mini(p.size(), g.size())):
			var d := maxf(absf(float(p[i]["x"]) - float(g[i]["x"])), absf(float(p[i]["feet"]) - float(g[i]["feet"])))
			if d > worst:
				worst = d
				at = i
		var pc := _casts_sig(golden[n]["casts"])
		var gc := _casts_sig(_out[n]["casts"])
		var ok := worst <= TOL and pc == gc
		if not ok:
			failed += 1
		print("%s %-24s drift %.4f m @%d  casts proto[%s] godot[%s]" % ["ok  " if ok else "FAIL", n, worst, at, pc, gc])
	print("=== FEEL SUMMARY: %d scenarios, %d failed ===" % [_out.size(), failed])
	return 0 if failed == 0 else 1
