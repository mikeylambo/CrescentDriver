extends SceneTree

## Smoke test for the EXPORTED package (the run_gates suites only run the source project).
## Loads every stage from the .pck and checks Crescent's rig made it through export.
## CI: godot --headless --main-pack build/web/index.pck --script res://scripts/debug/ExportSmoke.gd
## Exits 1 on any failure. Catches export-only breakage such as the binary scene conversion
## dropping HeroRig (nodes a stage adds under the instanced player).

const STAGES := [
	"res://scenes/stages/SunlineSkyway.tscn",
	"res://scenes/stages/PendulumWorks.tscn",
	"res://scenes/stages/CanopyTerraces.tscn",
	"res://scenes/stages/KeystoneHeights.tscn",
	"res://scenes/stages/SkylightEngine.tscn",
	"res://scenes/stages/BossRush.tscn",
	"res://scenes/stages/ChallengeRooms.tscn",
	"res://scenes/stages/BenchmarkRoom.tscn",
]

var _i := -1
var _frames := 0
var _stage: Node = null
var _failed := 0

func _initialize() -> void:
	_next.call_deferred()

func _next() -> void:
	if _stage != null:
		_stage.queue_free()
		_stage = null
	_i += 1
	_frames = 0
	if _i >= STAGES.size():
		print("=== EXPORT SMOKE: %d stages, %d failed ===" % [STAGES.size(), _failed])
		quit(0 if _failed == 0 else 1)
		return
	var packed = load(STAGES[_i])
	if packed == null:
		_fail("could not load")
		_next.call_deferred()
		return
	_stage = packed.instantiate()
	root.add_child(_stage)

func _process(_d: float) -> bool:
	if _stage == null:
		return false
	_frames += 1
	if _frames == 10:
		var rig := _find_rig(_stage)
		if rig == null:
			_fail("Crescent's HeroRig is missing from the player")
		elif not bool(rig.get("using_meshy_model")):
			_fail("HeroRig fell back to the placeholder (Crescent_rigged.glb did not load)")
		else:
			print("ok   ", STAGES[_i])
		_next.call_deferred()
	return false

func _find_rig(n: Node) -> Node:
	for p in n.get_tree().get_nodes_in_group("player"):
		var r = p.get_node_or_null("VisualRoot/HeroRig")
		if r != null:
			return r
	return null

func _fail(why: String) -> void:
	_failed += 1
	print("FAIL ", STAGES[_i], ": ", why)
