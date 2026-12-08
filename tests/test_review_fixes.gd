extends RefCounted

## Regression tests reproducing Critical #1-#6 and Important #7-#11 from Final Review.

func run(t) -> void:
	var player_s = load("res://scripts/player/PlayerController.gd")
	var construct_s = load("res://scripts/combat/EnergyConstruct.gd")
	var bridge_s = load("res://scripts/combat/ArcBridge.gd")
	var rig_s = load("res://scripts/visual/HeroRigSetup.gd")
	var kanon_s = load("res://scripts/boss/BossKanon.gd")
	var chaser_s = load("res://scripts/enemies/EnemyChaser.gd")
	var bench_scene = load("res://scenes/stages/BenchmarkRoom.tscn")
	var stage_scene = load("res://scenes/stages/SunlineSkyway.tscn")
	var title_scene = load("res://scenes/ui/TitleScreen.tscn")
	var victory_scene = load("res://scenes/ui/VictoryOverlay.tscn")

	# #1: Mouse drawing API exists and records normalized pad-space points
	var p = player_s.new()
	t.assert_true(p.has_method("begin_mouse_draw"), "PlayerController supports mouse drawing (begin_mouse_draw)")
	t.assert_true(p.has_method("update_mouse_draw"), "PlayerController supports mouse drawing (update_mouse_draw)")
	t.assert_true(p.has_method("end_mouse_draw"), "PlayerController supports mouse drawing (end_mouse_draw)")
	if p.has_method("begin_mouse_draw"):
		p.begin_mouse_draw(Vector2(0.0, 0.0))
		p.update_mouse_draw(Vector2(0.4, 0.0))
		p.update_mouse_draw(Vector2(0.85, 0.0))
		t.assert_true(p.stroke_points.size() >= 2, "Mouse draw populates stroke_points")
		var mr: Dictionary = p.end_mouse_draw("hybrid")
		t.assert_eq(mr.get("cast"), true, "Mouse draw casts cleanly on release")

	# #2: One-way upward pass-through mask & safe_ledge_pos ignores ArcBridge
	t.assert_true(p.has_method("is_oneway_solid"), "PlayerController exposes the v0.5 one-way platform rule")
	if p.has_method("is_oneway_solid"):
		t.assert_eq(p.is_oneway_solid(0.5, 1.02, 0.0, -INF, 3.0), false, "Rising from below passes up through a one-way platform")
		t.assert_eq(p.is_oneway_solid(0.99, 1.02, 0.0, -INF, 1.0), false, "Rising with feet just under the top is not caught by the landing tolerance")
		t.assert_eq(p.is_oneway_solid(0.7, 1.02, 0.0, -INF, 0.0), false, "Level boost at body height passes through the platform side")
		t.assert_eq(p.is_oneway_solid(1.03, 1.02, 0.0, -INF, -2.0), true, "Falling with feet above the top lands")
		t.assert_eq(p.is_oneway_solid(1.02, 1.02, 0.2, 1.02, 0.0), false, "Platform being dropped through is ignored")
		t.assert_eq(p.is_oneway_solid(1.30, 1.30, 0.2, 1.02, -1.0), true, "Drop-through only ignores the platform you dropped from")
	var b = bridge_s.new()
	b.setup(1.6, 5.0)
	t.assert_true(b.is_in_group("temporary_platforms"), "ArcBridge tags itself in temporary_platforms group")
	p.safe_ledge_pos = Vector3(-4.0, 0.25, 0.0)
	p.position = Vector3(2.0, 2.0, 0.0)
	if p.has_method("update_safe_ledge"):
		p.update_safe_ledge(b)
		t.assert_near(p.safe_ledge_pos.x, -4.0, 0.01, "Standing on ArcBridge must NOT overwrite safe_ledge_pos")
	p.carry_timer = 0.15
	p.apply_pit_fall()
	t.assert_near(p.carry_timer, 0.0, 0.001, "apply_pit_fall clears carry_timer")
	b.free()

	# #3: Construct spawn Y is at torso height (~0.46m above floor), not floor y=0
	t.assert_true(p.has_method("get_construct_spawn_origin"), "PlayerController exposes torso-centered construct spawn origin")
	if p.has_method("get_construct_spawn_origin"):
		p.position = Vector3(0.0, 0.0, 0.0)
		var orig: Vector3 = p.get_construct_spawn_origin(Vector2(1.0, 0.0))
		t.assert_true(orig.y >= 0.40, "Horizontal construct spawns at torso height (>= 0.40m)")

	# #4: Melee contact cooldown prevents 60Hz energy drain on sustained Guard & parry spam
	p.energy = 100.0
	p.guard_held = true
	p.guard_elapsed = 0.40
	p.ring_shield_timer = 0.0
	p.hurt_timer = 0.0
	p.receive_hit("melee", 10, null)
	var after_first: float = p.energy
	p.receive_hit("melee", 10, null)
	t.assert_near(p.energy, after_first, 0.001, "Consecutive same-frame melee block does NOT drain energy twice")

	# #5: SunlineSkyway has visible meshes on platforms/reflector wall, Sector 3 has pit gap
	var stage = stage_scene.instantiate()
	t.assert_true(stage.get_node_or_null("UpperPlatLeft/MeshInstance3D") != null, "UpperPlatLeft has visible MeshInstance3D")
	t.assert_true(stage.get_node_or_null("UpperPlatRight/MeshInstance3D") != null, "UpperPlatRight has visible MeshInstance3D")
	t.assert_true(stage.get_node_or_null("ReflectorWallRight/MeshInstance3D") != null, "ReflectorWallRight has visible MeshInstance3D")
	stage.load_sector(2)
	t.assert_true(stage.get_node_or_null("MainDeck") == null or not stage.get_node("MainDeck").visible, "Sector 3 opens pit gap (MainDeck disabled/hidden)")

	var center_deck = stage.get_node("UpperPlatCenter")
	t.assert_true(center_deck.visible and not center_deck.get_node("CollisionShape3D").disabled, "Sunrail Ascent enables the intermediate deck")
	t.assert_eq(center_deck.collision_layer, 2, "Sunrail intermediate deck is one-way")
	var ascent_glider = stage.get_node("ActiveEntities").get_children().filter(func(e): return not e.is_queued_for_deletion() and e.is_aerial)[0]
	t.assert_eq(ascent_glider.position, Vector3(0.4, 2.45, 0.0), "Ascent glider starts above the transfer deck")
	stage.load_sector(3)
	t.assert_true(stage.get_node("MainDeck").visible and not center_deck.visible and center_deck.get_node("CollisionShape3D").disabled, "Kanon's Deck restores solid ground and removes the ascent transfer deck")

	# #6: BenchmarkRoom has visible meshes on platforms, placed Shieldbearer + Lancer, and HUD binding script
	var bench = bench_scene.instantiate()
	t.assert_true(bench.get_node_or_null("PlatformMid/MeshInstance3D") != null, "BenchmarkRoom PlatformMid has visible MeshInstance3D")
	t.assert_true(bench.get_node_or_null("PlatformHigh/MeshInstance3D") != null, "BenchmarkRoom PlatformHigh has visible MeshInstance3D")
	t.assert_true(bench.get_script() != null, "BenchmarkRoom has controller script binding HUD & enemies")
	bench.free()

	# #7: Sector transition cleans up constructs/bridges in cleanup group; BossKanon reset clears projectiles
	t.assert_true(stage.has_method("clear_transient_entities"), "SectorManager exposes clear_transient_entities")

	# #8: HeroRigSetup connects animation playback and supports Mixamo clip loading
	var rig = rig_s.new()
	t.assert_true(rig.has_method("play_anim"), "HeroRigSetup exposes play_anim(clip_name)")
	rig.free()

	# #9: Live drawing preview & Pulse Ring shield bubble exist on PlayerController; Kanon has shield visual
	var p_scene = load("res://scenes/player/CrescentPlayer.tscn").instantiate()
	t.assert_true(p_scene.get_node_or_null("DrawPreview") != null, "CrescentPlayer has DrawPreview mesh")
	t.assert_true(p_scene.get_node_or_null("ShieldVisual") != null, "CrescentPlayer has ShieldVisual mesh")
	p_scene.free()

	# #10: TitleScreen and VictoryOverlay set initial button focus; Victory freezes player/projectiles
	var title = title_scene.instantiate()
	t.assert_true(title.has_method("focus_default"), "TitleScreen exposes focus_default()")
	title.free()
	var vic = victory_scene.instantiate()
	t.assert_true(vic.has_method("focus_default"), "VictoryOverlay exposes focus_default()")
	vic.free()

	# #11: Reverse Crescent despawns cleanly on reaching owner; Ricochet rotates pts; quick_cast flips crescent/raw
	var c = construct_s.new()
	c.setup({
		"type": "crescent",
		"pts": PackedVector2Array([Vector2(-0.5, -0.2), Vector2(0.0, 0.3), Vector2(0.5, 0.2)]),
		"dir": Vector2(1.0, 0.0),
		"damage": 32,
		"speed": 4.3,
		"returning": true,
		"ricochet_bounces": 1,
		"owner_player": p,
	})
	var old_pt0: Vector2 = c.pts[0]
	c.vel = Vector2(3.0, 3.0)
	c.try_wall_bounce(Vector2(0.0, -1.0))
	t.assert_true(c.pts[0] != old_pt0, "Ricochet bounce rotates/reflects construct pts to match new velocity")
	c.free()

	stage.free()
	p.free()
