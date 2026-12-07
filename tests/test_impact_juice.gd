extends RefCounted

## Impact Juice & Final Polish Gates (JuiceManager, ImpactVFX, FloatingText, BenchmarkRoom PauseMenu, SaveManager null-safety).

func run(r) -> void:
	# 1. JuiceManager hitstop, shake, flash, and accessibility gating
	var jm = load("res://scripts/autoload/JuiceManager.gd").new()
	jm._ready()
	jm.on_parry(Vector3.ZERO)
	r.assert_eq(jm.last_event, "parry", "JuiceManager records parry event")
	r.assert_true(jm.hitstop_count >= 1, "JuiceManager triggers hitstop on parry")
	r.assert_true(jm.shake_count >= 1, "JuiceManager triggers shake on parry")
	r.assert_true(jm.flash_count >= 1, "JuiceManager triggers flash on parry")
	jm.on_boss_phase_break(Vector3(3.0, 1.5, 0.0), Color(0.0, 0.55, 1.0))
	r.assert_eq(jm.last_event, "boss_phase_break", "JuiceManager records boss phase break")
	jm.on_dawn_break(Vector3(2.2, 2.6, 0.0))
	r.assert_eq(jm.last_event, "dawn_break", "JuiceManager records dawn break")
	jm.free()

	# 2. ImpactVFX builds ring + shards cleanly and tags transient_entities
	var vfx: Node3D = load("res://scripts/visual/ImpactVFX.gd").new()
	vfx.setup(Color(0.28, 0.95, 1.0), 1.8, 0.30, 8)
	r.assert_true(vfx.is_in_group("transient_entities"), "ImpactVFX tagged transient_entities")
	r.assert_eq(vfx._shards.size(), 8, "ImpactVFX creates requested shard count")
	vfx._process(0.15)
	r.assert_true(vfx._ring.scale.x > 0.5, "ImpactVFX expands shock ring over time")
	vfx.free()

	# 3. FloatingText pops upward and tags transient_entities
	var ft: Label3D = load("res://scripts/visual/FloatingText.gd").new()
	ft.setup("PARRY! +15", Color(1.0, 0.92, 0.38), 1.2)
	r.assert_true(ft.is_in_group("transient_entities"), "FloatingText tagged transient_entities")
	r.assert_eq(ft.text, "PARRY! +15", "FloatingText renders callout text")
	ft._process(0.15)
	r.assert_true(ft.position.y > 0.1, "FloatingText rises upward over time")
	ft.free()

	# 4. SaveManager null-safety against hand-edited JSON null values
	var sm = load("res://scripts/autoload/SaveManager.gd").new()
	var gs = load("res://scripts/autoload/GameState.gd").new()
	var null_path := "user://test_null_json_save.json"
	var f := FileAccess.open(null_path, FileAccess.WRITE)
	f.store_string('{"deadzone": null, "sfx_volume": null, "music_volume": null, "best_times": null}')
	f.close()
	r.assert_true(sm.load_state(gs, null_path), "SaveManager loads JSON with explicit null fields without crashing")
	r.assert_near(gs.deadzone, 0.30, 0.01, "SaveManager falls back to default deadzone on null")
	r.assert_near(gs.sfx_volume, 0.80, 0.01, "SaveManager falls back to default sfx_volume on null")
	r.assert_eq(typeof(gs.best_times), TYPE_DICTIONARY, "SaveManager resets best_times to empty dict on null")
	if FileAccess.file_exists(null_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(null_path))
	gs.free()
	sm.free()
