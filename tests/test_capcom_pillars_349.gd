extends RefCounted

## Pillar 3, 4 & 9 Gates: KineticTheme, SceneTransition, Lagging Boss HP + Live Style Rank HUD,
## Tapered Ink Ribbon + Shape-Lock Preview + Fresh Aura, 3 Save Slots, Difficulty Presets, Key Remapping.

func run(r) -> void:
	_test_pillar3_ui_and_transition(r)
	_test_pillar4_drawing_and_vfx(r)
	_test_pillar9_saves_difficulty_remapping(r)

func _test_pillar3_ui_and_transition(r) -> void:
	var kt = load("res://scripts/ui/KineticTheme.gd")
	var th: Theme = kt.build_theme()
	r.assert_true(th != null, "KineticTheme.build_theme returns a valid Theme")
	r.assert_true("R2 + RS" in kt.get_glyph_hint("playstation"), "PlayStation glyph hint formats Sony controls")
	r.assert_true("RT + RS" in kt.get_glyph_hint("xbox"), "Xbox glyph hint formats Xbox controls")
	r.assert_true("LMB Drag" in kt.get_glyph_hint("keyboard"), "Keyboard glyph hint formats KB/Mouse controls")

	var st = load("res://scripts/autoload/SceneTransition.gd").new()
	st._ready()
	r.assert_eq(st.shaders_prewarmed, true, "SceneTransition pre-warms shaders at boot")
	st.free()

	var hud: CanvasLayer = load("res://scenes/ui/GameHUD.tscn").instantiate()
	hud.hp_bar = hud.get_node("Root/TopLeft/IntegrityBar")
	hud.energy_bar = hud.get_node("Root/TopLeft/EnergyBar")
	hud.boost_label = hud.get_node("Root/TopLeft/BoostPips")
	hud.mode_label = hud.get_node("Root/BottomLeft/ModeShapeLabel")
	hud.boss_box = hud.get_node("Root/BottomCenter")
	hud.boss_name_label = hud.get_node("Root/BottomCenter/BossName")
	hud.boss_bar = hud.get_node("Root/BottomCenter/BossBar")
	hud._ensure_extra_hud()
	hud.show_boss("KANON", 400, 400)
	hud.show_boss("KANON", 280, 400)
	r.assert_true(hud._boss_lag_bar != null and hud._boss_lag_bar.value > 280.0, "Boss lag bar trails behind boss HP bar on hit")
	hud._process(0.5)
	r.assert_true(hud._boss_lag_bar.value < 400.0, "Boss lag bar smoothly drains toward boss HP")
	hud.add_style_points(95.0)
	r.assert_eq(hud.style_rank, "CRESCENT", "Live HUD Style Rank reaches CRESCENT at high momentum")
	hud.free()

func _test_pillar4_drawing_and_vfx(r) -> void:
	var p: CharacterBody3D = load("res://scenes/player/CrescentPlayer.tscn").instantiate()
	p.is_drawing = true
	p.stroke_points = PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.4, 0.0), Vector2(0.9, 0.0)])
	p._update_draw_preview()
	var prev := p.get_node("DrawPreview") as MeshInstance3D
	r.assert_true(prev.visible and prev.mesh != null, "DrawPreview renders tapered 3D ink ribbon while drawing")
	r.assert_true(prev.material_override != null, "DrawPreview applies live color-shifted glowing material")
	# It was once switched on but invisible: one-sided, and facing away for most stroke directions.
	const Warmup := preload("res://scripts/visual/ShaderWarmup.gd")
	for ink in [prev, prev.get_node("Core")]:
		var m := (ink as MeshInstance3D).material_override as StandardMaterial3D
		r.assert_eq(m.cull_mode, BaseMaterial3D.CULL_DISABLED, "%s ink shows from both sides" % ink.name)
		r.assert_true(Warmup.covers(m), "%s ink shader is pre-compiled" % ink.name)
		r.assert_true((ink as MeshInstance3D).mesh.get_aabb().position.y > 0.0, "%s ink stays above the floor" % ink.name)
	p.free()

	var ec: Node3D = load("res://scripts/combat/EnergyConstruct.gd").new()
	ec.setup({
		"type": "line",
		"pts": PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.8, 0.0)]),
		"dir": Vector2.RIGHT,
		"is_fresh": true,
		"damage": 28,
		"life": 1.0,
	})
	r.assert_true(ec.get_node_or_null("FreshAura") != null, "Fresh Ink EnergyConstruct builds golden FreshAura halo")
	ec.free()

	var kc: StaticBody3D = load("res://scripts/combat/KineticConstruct.gd").new()
	kc.setup("boost_ramp", 1.0, 4.0)
	r.assert_true(kc._mesh_inst.get_node_or_null("HardlightRail") != null, "KineticConstruct builds glowing HardlightRail trim")
	kc.free()

func _test_pillar9_saves_difficulty_remapping(r) -> void:
	var gs = load("res://scripts/autoload/GameState.gd").new()
	var sm = load("res://scripts/autoload/SaveManager.gd").new()

	# Difficulty presets
	gs.set_difficulty("story")
	r.assert_near(gs.get_damage_taken_mult(), 0.65, 0.01, "Story difficulty reduces incoming damage to 0.65x")
	r.assert_near(gs.get_energy_regen_mult(), 1.25, 0.01, "Story difficulty boosts energy regen to 1.25x")
	gs.set_difficulty("raw_master")
	r.assert_eq(gs.mode, "raw", "Raw Master difficulty locks draw mode to raw")
	r.assert_eq(gs.toggle_mode(), "raw", "Raw Master prevents toggling back to hybrid")
	r.assert_near(gs.get_damage_taken_mult(), 1.50, 0.01, "Raw Master scales incoming damage to 1.50x")

	# 3 Save Slots + Key Remapping + Colorblind Shapes round-trip
	gs.set_difficulty("driven")
	gs.colorblind_shapes = true
	gs.ricochet_unlocked = true
	r.assert_true(gs.rebind_action_key("jump", KEY_K), "GameState.rebind_action_key updates jump keybind")
	r.assert_true(sm.save_slot(gs, 2), "SaveManager saves to Slot 2")
	var summary: Dictionary = sm.get_slot_summary(2)
	r.assert_eq(bool(summary.get("exists", false)), true, "Slot 2 summary reports exists=true")
	r.assert_eq(int(summary.get("siblings", 0)), 1, "Slot 2 summary counts unlocked siblings")
	r.assert_eq(str(summary.get("difficulty", "")), "driven", "Slot 2 summary reports difficulty")

	var gs2 = load("res://scripts/autoload/GameState.gd").new()
	r.assert_true(sm.load_slot(gs2, 2), "SaveManager loads Slot 2 cleanly")
	r.assert_eq(gs2.difficulty, "driven", "Slot 2 round-trips difficulty")
	r.assert_eq(gs2.colorblind_shapes, true, "Slot 2 round-trips colorblind_shapes")
	r.assert_eq(int(gs2.custom_keybinds.get("jump", 0)), KEY_K, "Slot 2 round-trips custom keybinds")

	# Clean up test slot & restore default InputMap
	gs2.reset_keybinds()
	r.assert_true(sm.delete_slot(2), "SaveManager.delete_slot removes Slot 2 cleanly")
	gs.free()
	gs2.free()
	sm.free()
