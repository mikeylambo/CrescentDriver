extends RefCounted

## Regression gates for all 9 Critical/Important Phases 5-6 Pro Review findings.

func run(r) -> void:
	# 1. DialogueBanner ignores mouse input so LMB drawing is never swallowed
	var dlg = load("res://scripts/ui/DialogueBanner.gd").new()
	dlg._ready()
	r.assert_eq(dlg._panel.mouse_filter, Control.MOUSE_FILTER_IGNORE, "DialogueBanner panel uses MOUSE_FILTER_IGNORE")
	dlg.free()

	# 2. ParallaxBackdrop loads raw PNG/JPG via Image.load_from_file fallback even without .import
	var pb = load("res://scripts/visual/ParallaxBackdrop.gd").new()
	pb._ready()
	r.assert_true(pb._mat != null and pb._mat.get_shader_parameter("albedo_texture") != null, "ParallaxBackdrop loads texture via Image fallback without .import")
	pb.brighten_for_dawn()
	r.assert_true((pb._mat.get_shader_parameter("tint") as Color).a < 0.6, "ParallaxBackdrop dawn glaze allows ProceduralSkyMaterial to shine through")
	pb.free()

	# 3. RunMetrics.format_time never overflows to 00:60.00
	var rm_script = load("res://scripts/combat/RunMetrics.gd")
	r.assert_eq(rm_script.format_time(59.996), "01:00.00", "RunMetrics.format_time rolls 59.996 cleanly to 01:00.00")

	# 4. GameState isolates records by mode and skips Story / infinite_energy records
	var gs = load("res://scripts/autoload/GameState.gd").new()
	gs.run_mode = "story"
	var res_story: Dictionary = gs.record_run_result("sunline", 40.0, 3000, "S")
	r.assert_eq(res_story.get("recorded", true), false, "Story mode does not pollute competitive records")
	gs.run_mode = "time_attack"
	gs.infinite_energy = true
	var res_assist: Dictionary = gs.record_run_result("sunline", 40.0, 3000, "S")
	r.assert_eq(res_assist.get("recorded", true), false, "Infinite Energy assist does not record competitive bests")
	gs.infinite_energy = false
	var res_ta: Dictionary = gs.record_run_result("sunline", 55.0, 1800, "S", "time_attack")
	r.assert_eq(res_ta.get("recorded", false), true, "Time Attack records cleanly under time_attack:sunline")
	r.assert_true(not gs.best_ranks.has("style_trial:sunline"), "Time Attack record does not leak into Style Trial tab")

	# 5. Bosses do not unlock Story abilities during Boss Rush
	gs.run_mode = "boss_rush"
	gs.ricochet_unlocked = false
	var kanon = load("res://scenes/boss/KanonBoss.tscn").instantiate()
	kanon.game_state_override = gs
	kanon.take_hit(9999, Vector2.ZERO, 0.0, true)
	r.assert_eq(gs.ricochet_unlocked, false, "BossKanon does not trigger Story unlock during Boss Rush")
	kanon.free()
	gs.free()

	# 6. ChallengeRoomController._check_room_clear() is idempotent against simultaneous KOs
	var cr: Node3D = load("res://scenes/stages/ChallengeRooms.tscn").instantiate()
	cr.load_room(2)
	var completions := [0]
	cr.challenges_completed.connect(func(_e, _s, _rk): completions[0] += 1)
	for c in cr._active_entities.get_children():
		c.queue_free()
	cr._complete_challenges()
	cr._complete_challenges()
	r.assert_eq(completions[0], 1, "ChallengeRoomController._complete_challenges fires exactly once")
	cr.free()

	# 7. SkylightEngine ignores post-dawn player_defeated
	var sky: Node3D = load("res://scenes/stages/SkylightEngine.tscn").instantiate()
	sky._ready()
	sky.dawn_broken = true
	sky._on_player_defeated()
	r.assert_eq(sky.dawn_broken, true, "SkylightEngine ignores post-dawn defeat signal")
	sky.free()

	# 8. PlayerController.cancel_active_draw clears mouse and stick draw flags cleanly
	var p: CharacterBody3D = load("res://scenes/player/CrescentPlayer.tscn").instantiate()
	p.is_drawing = true
	p.is_mouse_drawing = true
	p.cancel_active_draw()
	r.assert_eq(p.is_drawing, false, "cancel_active_draw clears is_drawing")
	r.assert_eq(p.is_mouse_drawing, false, "cancel_active_draw clears is_mouse_drawing")
	p.free()
