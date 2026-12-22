extends RefCounted
## Unlock data, save round-trip, Collection + Credits screens, high contrast, performance report.

const Unlocks := preload("res://data/Unlocks.gd")

func run(t) -> void:
	t.assert_eq(Unlocks.total_shards(), 12, "unlocks: 12 Prism Shards")
	t.assert_true(Unlocks.is_shard_id("canopy:2") and not Unlocks.is_shard_id("canopy:3") and not Unlocks.is_shard_id("x:0") and not Unlocks.is_shard_id("canopy"), "unlocks: shard ids validated")
	for g in Unlocks.GALLERY:
		for suffix in ["", "_thumb"]:
			t.assert_true(ResourceLoader.exists("res://assets/gallery/%s%s.jpg" % [g["id"], suffix]), "gallery art exists: %s%s" % [g["id"], suffix])
		t.assert_true(g["need"].is_empty() or Unlocks.art_hint(g) != "", "gallery piece says how to unlock it: " + g["id"])
	t.assert_true(Unlocks.unlocked_at(3).has("NEW SUIT · NIGHT RUN"), "third shard unlocks a suit")

	var GS = load("res://scripts/autoload/GameState.gd")
	var sm = load("res://scripts/autoload/SaveManager.gd").new()
	var a = GS.new()
	for id in ["sunline:0", "pendulum:1", "keystone:2"]:
		a.collect_shard(id)
	t.assert_eq(a.collect_shard("sunline:0").size(), 0, "a shard counts once")
	a.collect_shard("bogus:9")
	t.assert_eq(a.shard_count(), 3, "unknown shards are ignored")
	t.assert_eq(a.shard_count("pendulum"), 1, "shards counted per district")
	a.active_suit = "night_run"
	a.high_contrast = true
	a.show_ghost = false
	var path := "user://test_collection.json"
	sm.save_state(a, path)
	var b = GS.new()
	sm.load_state(b, path)
	t.assert_eq(b.shard_count(), 3, "save: shards round-trip")
	t.assert_eq(b.active_suit, "night_run", "save: suit round-trips")
	t.assert_true(b.high_contrast and not b.show_ghost, "save: new toggles round-trip")
	a.active_suit = "first_light"
	sm.save_state(a, path)
	sm.load_state(b, path)
	t.assert_eq(b.active_suit, "original", "save: a suit that is not unlocked falls back")
	b.reset_progress_for_new_game()
	t.assert_eq(b.shard_count(), 0, "new game clears shards")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string('{"version": 4, "ricochet_unlocked": true}')
	f.close()
	t.assert_true(sm.load_state(b, path) and b.show_ghost and not b.high_contrast and b.shard_count() == 0, "older saves load with defaults")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

	var gs = t.root.get_node("GameState")
	var col = load("res://scenes/ui/Collection.tscn").instantiate()
	t.root.add_child(col)
	col._wear("first_light")
	t.assert_eq(gs.active_suit, "original", "collection: a locked suit cannot be worn")
	col.view_art(1)
	t.assert_true(not col._viewer.visible, "collection: locked art stays hidden")
	col.view_art(0)
	t.assert_true(col._viewer.visible, "collection: free art opens")
	col.close_viewer()
	col.queue_free()

	var cr = load("res://scenes/ui/CreditsScene.tscn").instantiate()
	t.root.add_child(cr)
	var lic: String = cr.license_text()
	t.assert_true(lic.contains("Permission is hereby granted") and lic.contains("SIL OPEN FONT LICENSE"), "credits carry the Godot and Saira licenses")
	cr.queue_free()

	# High contrast adds a shell pass on enemies and removes it again, without touching the hit flash slot.
	var e = load("res://scripts/enemies/EnemyChaser.gd").new()
	t.root.add_child(e)
	var mi: MeshInstance3D = e.find_children("*", "MeshInstance3D", true, false)[0]
	gs.high_contrast = true
	t.assert_true(mi.material_override.next_pass != null and mi.material_overlay == null, "high contrast outlines live enemies")
	gs.high_contrast = false
	t.assert_true(mi.material_override.next_pass == null, "high contrast switches off cleanly")
	e.queue_free()

	var PL = load("res://scripts/autoload/PlaytestLog.gd")
	var fr := PackedFloat32Array()
	for i in 198:
		fr.append(16.0)
	fr.append_array(PackedFloat32Array([64.0, 64.0]))
	var p: Dictionary = PL.perf_stats(fr, PackedFloat32Array([1.0, 1.0, 1.0]))
	t.assert_near(p.fps_1pct_low, 15.6, 0.05, "perf: 1% low")
	t.assert_near(p.over_budget_pct, 1.0, 0.01, "perf: share of frames over budget")
	t.assert_eq(p.hitches, 2, "perf: hitches counted")
	t.assert_true(PL.perf_stats(PackedFloat32Array(), PackedFloat32Array()).is_empty(), "perf: no frames, no numbers")
	# A report copied right after a stage reload must show the finished run, including ones saved by older builds.
	var dir := "user://test_playtest"
	DirAccess.make_dir_recursive_absolute(dir)
	var old := {"scene": "res://x/SunlineSkyway.tscn", "started": "2026-01-01T10:00:00", "device": "keyboard", "seconds": 109.4, "first_cast_s": 3.0,
		"first_fresh_cast_s": 3.0, "draws": 40, "casts": 38, "fresh_casts": 30, "quick_casts": 8, "cancels": 0, "likely_misreads": 1, "rejected": {}, "shapes": {},
		"boosts": 9, "parries": 1, "guards": 0, "hits_taken": 2, "defeats": 0, "strokes": [], "perf": {"fps_avg": 31.0, "fps_1pct_low": 12.0, "over_budget_pct": 90.0,
		"hitches": 7, "sim_ms_peak": 1.0, "platform": "Web", "screen": "1x1", "gpu": "x"}}
	for pair in [["2026-01-01T10-00-00", old], ["2026-01-01T10-02-00", old.merged({"seconds": 4.0}, true)]]:
		var sf := FileAccess.open("%s/session_%s.json" % [dir, pair[0]], FileAccess.WRITE)
		sf.store_string(JSON.stringify(pair[1]))
		sf.close()
	var got: Dictionary = PL.last_saved_run(dir)
	t.assert_near(got.get("seconds", 0.0), 109.4, 0.01, "report recovers the finished run, not the short reload")
	t.assert_true(PL.summary(got).contains("fps avg 31.0"), "report reads runs saved by the previous build")
	for n in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(n))
	DirAccess.remove_absolute(dir)
	a.free()
	b.free()
	sm.free()
