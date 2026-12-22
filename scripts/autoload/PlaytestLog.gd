extends Node
## Playtest telemetry. Listens to the player's existing signals (no gameplay code changes) and
## answers: how long until a deliberate cast, which strokes fail, where players get hurt.
## Saved to user://playtest/ on scene change / quit; Pause → "Copy Playtest Report" puts it on
## the clipboard (works in the web build, where user:// is hidden).

const Prompts := preload("res://scripts/ui/ButtonPrompts.gd")
const MAX_STROKES := 60
const REDRAW_WINDOW := 1.5  # a new draw this soon after a cast suggests the cast read wrong

const FRAME_BUDGET_MS := 17.5  # 60 FPS plus timer jitter
const PERF_WARMUP := 1.0       # skip scene load / shader compile
const SIM_BUDGET_MS := 2.0     # GDD §36 gameplay sim step

var session := {}
var _frame_ms := PackedFloat32Array()
var _sim_ms := PackedFloat32Array()
var _last_usec := 0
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
	_frame_ms.clear()
	_sim_ms.clear()
	_last_usec = 0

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

## Real frame times (hit-stop and slow-motion do not distort them). Paused or unfocused frames and
## browser tab switches are left out.
func _sample_frame() -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last_usec) / 1000.0
	var valid := _last_usec > 0 and ms < 500.0 and not get_tree().paused and _now() - _scene_t0 > PERF_WARMUP
	_last_usec = now
	if valid and _frame_ms.size() < 60 * 60 * 20:
		_frame_ms.append(ms)
		_sim_ms.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)

static func perf_stats(frames: PackedFloat32Array, sim: PackedFloat32Array) -> Dictionary:
	if frames.is_empty():
		return {}
	var s := frames.duplicate()
	s.sort()
	var total := 0.0
	var over := 0
	var hitches := 0
	for v in s:
		total += v
		over += 1 if v > FRAME_BUDGET_MS else 0
		hitches += 1 if v > 50.0 else 0
	var worst := maxi(1, s.size() / 100)
	var worst_total := 0.0
	for i in worst:
		worst_total += s[s.size() - 1 - i]
	var q := sim.duplicate()
	q.sort()
	return {
		"frames": s.size(), "fps_avg": snappedf(1000.0 * s.size() / total, 0.1),
		"fps_1pct_low": snappedf(1000.0 * worst / worst_total, 0.1),
		"over_budget_pct": snappedf(100.0 * over / s.size(), 0.1), "hitches": hitches,
		# The monitor holds the worst step of each second; the median of those ignores load spikes.
		"sim_ms_peak": snappedf(q[q.size() / 2], 0.01) if not q.is_empty() else 0.0,
	}

func _perf_line() -> String:
	var p := perf_stats(_frame_ms, _sim_ms)
	session["perf"] = p
	if p.is_empty():
		return "performance: not enough frames"
	var win := DisplayServer.window_get_size()
	p["screen"] = "%dx%d @ %d Hz" % [win.x, win.y, int(maxf(0.0, DisplayServer.screen_get_refresh_rate()))]
	p["gpu"] = RenderingServer.get_video_adapter_name()
	p["platform"] = OS.get_name()
	return "fps avg %.1f · 1%% low %.1f · frames over budget %.1f%% · hitches %d · worst sim step per second %.2f ms (budget %.0f)\n%s · %s · %s" % [
		p.fps_avg, p.fps_1pct_low, p.over_budget_pct, p.hitches, p.sim_ms_peak, SIM_BUDGET_MS, p.platform, p.screen, p.gpu]

func _process(_d: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	_sample_frame()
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
		_perf_line(),
	])

func report() -> String:
	session.seconds = snappedf(_now() - _scene_t0, 0.1)
	return summary() + "\n\n" + JSON.stringify(session)

func _flush() -> void:
	if session.is_empty() or (int(session.draws) == 0 and int(session.boosts) == 0):
		return
	session.seconds = snappedf(_now() - _scene_t0, 0.1)
	_perf_line()
	DirAccess.make_dir_recursive_absolute("user://playtest")
	var f := FileAccess.open("user://playtest/session_%s.json" % str(session.started).replace(":", "-"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(session, "  "))

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_flush()
