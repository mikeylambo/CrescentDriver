extends Node
## The one place that sets Engine.time_scale. Anything that wants slow motion asks here and lets go
## when it is done. Hit-stop wins while it lasts, then time returns to whatever is still asked for.
## Seconds here are real ones: Godot keeps 60 physics steps per real second at any time scale and only
## shrinks each step's delta, so counting steps is counting real time.

const HITSTOP_SCALE := 0.06

var _asks: Dictionary = {}   # asker's instance id -> {who, scale, left}
var _level := 1.0            # speed without hit-stop
var _rate := 0.0
var _hitstop := false

static func real_step() -> float:
	return 1.0 / float(Engine.physics_ticks_per_second)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _exit_tree() -> void:
	Engine.time_scale = 1.0

## Slow time to `scale`. The slowest ask wins. It ends by itself after `longest` real seconds, or when
## the asker is paused or gone, so nothing can leave the game slowed.
func slow(who: Node, scale: float, ease_in: float, longest: float) -> void:
	_asks[who.get_instance_id()] = {"who": who, "scale": clampf(scale, 0.05, 1.0), "left": longest}
	_head_for_target(ease_in)

func release(who: Node, ease_out: float = 0.0) -> void:
	if _asks.erase(who.get_instance_id()) or ease_out <= 0.0:
		_head_for_target(ease_out)

func set_hitstop(on: bool) -> void:
	_hitstop = on
	_apply()

func _target() -> float:
	var t := 1.0
	for id in _asks:
		t = minf(t, float(_asks[id]["scale"]))
	return t

func _head_for_target(seconds: float) -> void:
	if seconds <= 0.0:
		_level = _target()
	else:
		_rate = absf(_target() - _level) / seconds
	_apply()

func _apply() -> void:
	Engine.time_scale = HITSTOP_SCALE if _hitstop else _level

func _physics_process(_delta: float) -> void:
	for id in _asks.keys():
		var ask: Dictionary = _asks[id]
		ask["left"] = float(ask["left"]) - real_step()
		var who = ask["who"]
		if ask["left"] <= 0.0 or not is_instance_valid(who) or not who.is_inside_tree() or not who.can_process():
			_asks.erase(id)
			_head_for_target(0.0)
	if _level != _target():
		_level = move_toward(_level, _target(), _rate * real_step())
		_apply()
