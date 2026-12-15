extends RefCounted
## PlaytestLog records casts, first-cast timing, rejections and strokes from player signals.

func run(t) -> void:
	var pl = t.root.get_node_or_null("PlaytestLog")
	if pl == null:
		pl = load("res://scripts/autoload/PlaytestLog.gd").new()
		t.root.add_child(pl)
	var p = load("res://scenes/player/CrescentPlayer.tscn").instantiate()
	t.root.add_child(p)
	t.assert_true(pl.get("_player") == p, "playtest log: binds to the spawned player")
	var pts := PackedVector2Array([Vector2(0, 0), Vector2(0.5, 0), Vector2(1, 0)])
	p.cast_executed.emit({"type": "line", "pts": pts, "length": 1.0}, true)
	p.cast_executed.emit({"type": "circle"}, false)
	p.cast_rejected.emit("short_stroke")
	var s: Dictionary = pl.session
	t.assert_eq(int(s.casts), 2, "playtest log: counts casts")
	t.assert_eq(int(s.fresh_casts), 1, "playtest log: counts Fresh Ink casts")
	t.assert_true(float(s.first_fresh_cast_s) >= 0.0, "playtest log: time to first Fresh Ink recorded")
	t.assert_eq(int(s.rejected.get("short_stroke", 0)), 1, "playtest log: counts rejections by reason")
	t.assert_eq(s.strokes.size(), 3, "playtest log: keeps strokes for offline classifier review")
	t.assert_true(pl.report().contains("CRESCENT DRIVER PLAYTEST"), "playtest log: report has readable summary")
	p.queue_free()
