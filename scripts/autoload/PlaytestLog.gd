extends Node
## Playtest telemetry. Listens to the player's existing signals (no gameplay code changes) and
## answers: how long until a deliberate cast, which strokes fail, where players get hurt.
## Saved to user://playtest/ on scene change / quit; Pause → "Copy Playtest Report" puts it on
## the clipboard (works in the web build, where user:// is hidden).

const Prompts := preload("res://scripts/ui/ButtonPrompts.gd")
const MAX_STROKES := 60
const REDRAW_WINDOW := 1.5  # a new draw this soon after a cast suggests the cast read wrong

var session := {}
var _player: Node = null
var _scene_t0 := 0.0
var _draw_t0 := -1.0
var _last_cast_t := -100.0
var _last_cast_shape := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)
	_reset("boot")

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

func _reset(scene_name: String) -> void:
	session = {
		"version": 1, "scene": scene_name, "started": Time.get_datetime_string_from_system(),
		"device": "", "seconds": 0.0,
		"first_cast_s": -1.0, "first_fresh_cast_s": -1.0,
		"draws": 0, "casts": 0, "fresh_casts": 0, "quick_casts": 0, "cancels": 0,
		"rejected": {}, "shapes": {}, "likely_misreads": 0, "draw_time_total": 0.0,
		"boosts": 0, "parries": 0, "guards": 0, "hits_taken": 0, "defeats": 0,
		"strokes": [],
	}
	_scene_t0 = _now()

func _on_node_added(n: Node) -> void:
	if n.has_signal("cast_executed") and n.has_signal("player_defeated") and n != _player:
		_flush()
		_player = n
		_reset(str(get_tree().current_scene.scene_file_path) if get_tree().current_scene else "")
		n.cast_executed.connect(_on_cast)
		n.cast_rejected.connect(_on_rejected)
		n.boost_started.connect(func(_d): session.boosts += 1)
		n.parry_landed.connect(func(_p): session.parries += 1)
		n.guard_blocked.connect(func(): session.guards += 1)
		n.player_defeated.connect(func(): session.defeats += 1)
		n.integrity_changed.connect(_on_hp)
		n.tree_exiting.connect(_flush)

var _last_hp := -1
func _on_hp(hp: int) -> void:
	if _last_hp >= 0 and hp < _last_hp:
		session.hits_taken += 1
	_last_hp = hp

func _process(_d: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var drawing := bool(_player.get("is_drawing"))
	if drawing and _draw_t0 < 0.0:
		_draw_t0 = _now()
		session.draws += 1
		if _now() - _last_cast_t < REDRAW_WINDOW:
			session.likely_misreads += 1
	elif not drawing and _draw_t0 >= 0.0:
		session.draw_time_total += _now() - _draw_t0
		if bool(_player.get("_draw_canceled")):
			session.cancels += 1
		_draw_t0 = -1.0
	session.device = Prompts.device()

func _t() -> float:
	return snappedf(_now() - _scene_t0, 0.01)

func _on_cast(shape: Dictionary, is_fresh: bool) -> void:
	var kind := str(shape.get("type", "?"))
	session.casts += 1
	session.shapes[kind] = int(session.shapes.get(kind, 0)) + 1
	if is_fresh:
		session.fresh_casts += 1
		if session.first_fresh_cast_s < 0.0:
			session.first_fresh_cast_s = _t()
	else:
		session.quick_casts += 1
	if session.first_cast_s < 0.0:
		session.first_cast_s = _t()
	_last_cast_t = _now()
	_last_cast_shape = kind
	_add_stroke(shape, "cast:" + kind)

func _on_rejected(reason: String) -> void:
	session.rejected[reason] = int(session.rejected.get(reason, 0)) + 1
	_add_stroke({}, "rejected:" + reason)

## Keep the stroke itself (normalized, ≤24 pts) so classifier misreads can be replayed offline.
func _add_stroke(shape: Dictionary, outcome: String) -> void:
	if session.strokes.size() >= MAX_STROKES:
		return
	var pts: PackedVector2Array = shape.get("pts", PackedVector2Array())
	var out := []
	var step := maxi(1, pts.size() / 24)
	for i in range(0, pts.size(), step):
		out.append([snappedf(pts[i].x, 0.01), snappedf(pts[i].y, 0.01)])
	session.strokes.append({"t": _t(), "outcome": outcome, "turn": snappedf(float(shape.get("turn", 0.0)), 0.01),
		"length": snappedf(float(shape.get("length", 0.0)), 0.01), "pts": out})

func summary() -> String:
	var s := session
	return "\n".join([
		"CRESCENT DRIVER PLAYTEST · %s · %s" % [s.scene.get_file().get_basename(), s.started],
		"time %.0fs · device %s" % [_now() - _scene_t0, s.device],
		"first cast %.1fs · first Fresh Ink %.1fs" % [s.first_cast_s, s.first_fresh_cast_s],
		"draws %d · casts %d (fresh %d, quick %d) · cancels %d · likely misreads %d" % [s.draws, s.casts, s.fresh_casts, s.quick_casts, s.cancels, s.likely_misreads],
		"rejected %s · shapes %s" % [JSON.stringify(s.rejected), JSON.stringify(s.shapes)],
		"boosts %d · parries %d · guards %d · hits %d · defeats %d" % [s.boosts, s.parries, s.guards, s.hits_taken, s.defeats],
	])

func report() -> String:
	session.seconds = snappedf(_now() - _scene_t0, 0.1)
	return summary() + "\n\n" + JSON.stringify(session)

func _flush() -> void:
	if session.is_empty() or (int(session.draws) == 0 and int(session.boosts) == 0):
		return
	session.seconds = snappedf(_now() - _scene_t0, 0.1)
	DirAccess.make_dir_recursive_absolute("user://playtest")
	var f := FileAccess.open("user://playtest/session_%s.json" % str(session.started).replace(":", "-"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(session, "  "))

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_flush()
