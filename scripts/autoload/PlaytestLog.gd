extends Node
## Playtest telemetry. Listens to the player's existing signals (no gameplay code changes) and
## answers: how long until a deliberate cast, which strokes fail, where players get hurt.
## Saved to user://playtest/ on scene change / quit; Pause → "Copy Playtest Report" puts it on
## the clipboard (works in the web build, where user:// is hidden).

const Prompts := preload("res://scripts/ui/ButtonPrompts.gd")
const MAX_STROKES := 60
const REDRAW_WINDOW := 1.5  # drawing a different shape this soon suggests the last one read wrong

const FRAME_BUDGET_MS := 17.5  # 60 FPS plus timer jitter
const PERF_WARMUP := 1.0       # skip scene load / shader compile
const SAVE_DIR := "user://playtest"
const SHORT_RUN_S := 30.0
const SIM_BUDGET_MS := 2.0     # GDD §36 gameplay sim step

var session := {}
var _frame_ms := PackedFloat32Array()
var _sim_ms := PackedFloat32Array()
var _last_usec := 0
var _arena := {}        # arena number -> [frames, total ms]
var _slow_ms := 0.0    # real time spent in hit-stop / slow motion
var _freezes := 0      # gaps over 0.5 s (loading, or a tab switch)
var _worst_ms := 0.0
var _away_ms := 0.0   # gaps over AWAY_MS: the tab was in the background, not a freeze
const AWAY_MS := 3000.0
var _player: Node = null
var _scene_t0 := 0.0
var _draw_t0 := -1.0
var _last_cast_t := -100.0
var _last_cast_shape := ""
var _last_cast_fresh := false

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
		"strokes": [], "setups": {},
	}
	_scene_t0 = _now()
	_frame_ms.clear()
	_sim_ms.clear()
	_arena.clear()
	_slow_ms = 0.0
	_freezes = 0
	_worst_ms = 0.0
	_away_ms = 0.0
	_last_usec = 0

func _on_node_added(n: Node) -> void:
	if n.has_signal("cast_executed") and n.has_signal("player_defeated") and n != _player:
		_flush()
		_player = n
		_reset(str(get_tree().current_scene.scene_file_path) if get_tree().current_scene else "")
		n.cast_executed.connect(_on_cast)
		n.cast_rejected.connect(_on_rejected)
		n.boost_started.connect(func(_d): session.boosts += 1)
		if n.has_signal("focus_ended"):
			n.focus_ended.connect(_on_focus_ended)
		n.parry_landed.connect(func(_p): session.parries += 1)
		n.guard_blocked.connect(func(): session.guards += 1)
		n.player_defeated.connect(func(): session.defeats += 1)
		n.integrity_changed.connect(_on_hp)
		n.tree_exiting.connect(_flush)

## Numbers per drawing setup, so one run that switches schemes in Pause can still be compared.
func _setup() -> Dictionary:
	var gs := get_node_or_null("/root/GameState")
	var key := "classic"
	if gs != null and gs.draw_scheme != "classic":
		key = "%s %d%%" % [gs.draw_scheme, roundi(gs.focus_time_scale * 100.0)]
	return session.setups.get_or_add(key, {"casts": 0, "shapes": {}, "focus_uses": 0, "focus_s": 0.0, "invalid": 0,
		"unused": 0, "cancelled": 0, "refused": 0, "equipped": 0, "held_shot": 0, "timed_out": 0, "drawn_shots": 0, "hits_in_focus": 0, "drawn_by_arena": {}})

func _arena_name() -> String:
	var scene := get_tree().current_scene
	return str(int(scene.current_sector) + 1) if scene != null and "current_sector" in scene else "1"

func _on_focus_ended(how: String, result: String, seconds: float) -> void:
	var s := _setup()
	s.focus_uses += 1
	s.focus_s = snappedf(s.focus_s + seconds, 0.01)
	s[{"empty": "unused"}.get(result, result)] += 1
	if how == "timeout":
		s.timed_out += 1
	if how == "hit":
		s.hits_in_focus += 1
	if result == "equipped":
		_count_drawn(s)

func _count_drawn(s: Dictionary) -> void:
	var a := _arena_name()
	s.drawn_by_arena[a] = int(s.drawn_by_arena.get(a, 0)) + 1

static func _setup_line(key: String, s: Dictionary) -> String:
	var share := {}
	for k in s.shapes:
		share[k] = "%d%%" % roundi(100.0 * s.shapes[k] / maxf(1.0, s.casts))
	var line := "%s: casts %d · share by shape %s · drawn by arena %s" % [key, s.casts, JSON.stringify(share), JSON.stringify(s.drawn_by_arena)]
	if key != "classic":
		line += "\n   Focus uses %d · average %.2fs · equipped %d · shots per drawn shape %.1f · invalid %d · unused %d · cancelled %d · refused %d · hits during Focus %d · held shots %d · ran out of time %d" % [
			s.focus_uses, s.focus_s / maxf(1.0, s.focus_uses), s.equipped, s.drawn_shots / maxf(1.0, s.equipped),
			s.invalid, s.unused, s.cancelled, s.refused, s.hits_in_focus, s.get("held_shot", 0), s.get("timed_out", 0)]
	return line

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
	var running := _last_usec > 0 and not get_tree().paused and _now() - _scene_t0 > PERF_WARMUP
	var valid := running and ms < 500.0
	_last_usec = now
	if running and ms >= AWAY_MS:
		_away_ms += ms
	elif running:
		_worst_ms = maxf(_worst_ms, ms)
		_freezes += 1 if ms >= 500.0 else 0
	if valid and _frame_ms.size() < 60 * 60 * 20:
		_frame_ms.append(ms)
		_sim_ms.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		if Engine.time_scale < 0.99:
			_slow_ms += ms
		var scene := get_tree().current_scene
		if scene != null and "current_sector" in scene:
			var a: Array = _arena.get_or_add(str(int(scene.current_sector) + 1), [0, 0.0])
			a[0] += 1
			a[1] += ms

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

func _capture_perf() -> void:
	var p := perf_stats(_frame_ms, _sim_ms)
	session["perf"] = p
	if p.is_empty():
		return
	var win := DisplayServer.window_get_size()
	p["screen"] = "%dx%d @ %d Hz" % [win.x, win.y, int(maxf(0.0, DisplayServer.screen_get_refresh_rate()))]
	p["gpu"] = RenderingServer.get_video_adapter_name()
	p["platform"] = OS.get_name()
	p["freezes"] = _freezes
	p["worst_frame_ms"] = snappedf(_worst_ms, 1.0)
	p["away_s"] = snappedf(_away_ms / 1000.0, 0.1)
	p["slow_motion_s"] = snappedf(_slow_ms / 1000.0, 0.1)
	var arenas := {}
	for k in _arena:
		arenas[k] = snappedf(1000.0 * _arena[k][0] / maxf(0.001, _arena[k][1]), 0.1)
	p["arena_fps"] = arenas

static func _perf_line(p: Dictionary) -> String:
	if p.is_empty():
		return "performance: not enough frames"
	return "fps avg %.1f · 1%% low %.1f · frames over budget %.1f%% · hitches %d · worst sim step per second %.2f ms (budget %.0f)\nfps by arena %s · freezes %d · worst frame %d ms · away %.0f s · hit-stop and slow motion %.1f s\n%s · %s · %s" % [
		p.fps_avg, p.fps_1pct_low, p.over_budget_pct, p.hitches, p.sim_ms_peak, SIM_BUDGET_MS,
		JSON.stringify(p.get("arena_fps", {})), p.get("freezes", 0), p.get("worst_frame_ms", 0), p.get("away_s", 0.0), p.get("slow_motion_s", 0.0),
		p.platform, p.screen, p.gpu]

func _process(_d: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	_sample_frame()
	var drawing := bool(_player.get("is_drawing"))
	if drawing and _draw_t0 < 0.0:
		_draw_t0 = _now()
		session.draws += 1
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
	var setup := _setup()
	setup.casts += 1
	setup.shapes[kind] = int(setup.shapes.get(kind, 0)) + 1
	if bool(_player.uses_focus()):
		setup.drawn_shots += 1 if _player.equipped.is_drawn else 0
	elif is_fresh:
		_count_drawn(setup)
	if is_fresh and _last_cast_fresh and kind != _last_cast_shape and _now() - _last_cast_t < REDRAW_WINDOW:
		session.likely_misreads += 1
	_last_cast_fresh = is_fresh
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
	if not is_fresh:   # a repeat was not drawn: note it without copying the stroke again
		shape = shape.duplicate()
		shape.erase("drawn")
	_add_stroke(shape, ("cast:" if is_fresh else "repeat:") + kind)

func _on_rejected(reason: String) -> void:
	session.rejected[reason] = int(session.rejected.get(reason, 0)) + 1
	if reason == "no_focus":
		_setup().refused += 1
		return
	_add_stroke({}, "rejected:" + reason)

## Keep the stroke itself (normalized, ≤24 pts) so classifier misreads can be replayed offline.
func _add_stroke(shape: Dictionary, outcome: String) -> void:
	if session.strokes.size() >= MAX_STROKES:
		return
	var pts: PackedVector2Array = shape.get("drawn", PackedVector2Array())
	var out := []
	var step := maxi(1, pts.size() / 24)
	for i in range(0, pts.size(), step):
		out.append([snappedf(pts[i].x, 0.01), snappedf(pts[i].y, 0.01)])
	if not pts.is_empty() and (pts.size() - 1) % step != 0:   # always keep where it ended
		out.append([snappedf(pts[-1].x, 0.01), snappedf(pts[-1].y, 0.01)])
	var d: Vector2 = shape.get("dir", Vector2.RIGHT)
	session.strokes.append({"t": _t(), "outcome": outcome, "turn": snappedf(float(shape.get("turn", 0.0)), 0.01),
		"length": snappedf(float(shape.get("length", 0.0)), 0.01), "pts": out,
		"aim": roundi(rad_to_deg(atan2(-d.y, d.x)))})   # degrees, 0 right, 90 up

static func summary(s: Dictionary) -> String:
	var lines: Array = [
		"CRESCENT DRIVER PLAYTEST · %s · %s" % [str(s.scene).get_file().get_basename(), s.started],
		"time %.0fs · device %s" % [s.seconds, s.device],
		"first cast %.1fs · first Fresh Ink %.1fs" % [s.first_cast_s, s.first_fresh_cast_s],
		"draws %d · casts %d (fresh %d, quick %d) · cancels %d · likely misreads %d" % [s.draws, s.casts, s.fresh_casts, s.quick_casts, s.cancels, s.likely_misreads],
		"rejected %s · shapes %s" % [JSON.stringify(s.rejected), JSON.stringify(s.shapes)],
		"boosts %d · parries %d · guards %d · hits %d · defeats %d" % [s.boosts, s.parries, s.guards, s.hits_taken, s.defeats],
		_perf_line(s.get("perf", {})),
	]
	var setups: Dictionary = s.get("setups", {})
	for key in setups:
		lines.append(_setup_line(key, setups[key]))
	return "\n".join(lines)

## The run in progress. Just after a stage reload (e.g. Replay Stage) there is nothing in it yet, so
## the run you just finished is reported instead.
func report() -> String:
	session.seconds = snappedf(_now() - _scene_t0, 0.1)
	_capture_perf()
	var s := session
	if float(s.seconds) < SHORT_RUN_S:
		var prev := last_saved_run()
		if not prev.is_empty():
			s = prev
	return summary(s) + "\n\n" + JSON.stringify(s)

## Newest saved run that is long enough to say something.
static func last_saved_run(dir: String = SAVE_DIR) -> Dictionary:
	var names := DirAccess.get_files_at(dir)
	names.sort()
	names.reverse()   # file names start with the date
	for n in names:
		var d = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(n)))
		if d is Dictionary and d.has("strokes") and float(d.get("seconds", 0.0)) >= SHORT_RUN_S:
			return d
	return {}

func _flush() -> void:
	if session.is_empty() or (int(session.draws) == 0 and int(session.boosts) == 0):
		return
	session.seconds = snappedf(_now() - _scene_t0, 0.1)
	_capture_perf()
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var f := FileAccess.open(SAVE_DIR + "/session_%s.json" % str(session.started).replace(":", "-"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(session, "  "))

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_flush()
