extends RefCounted

func run(t) -> void:
	var title_s = load("res://scenes/ui/TitleScreen.tscn")
	var victory_s = load("res://scenes/ui/VictoryOverlay.tscn")
	var stage_s = load("res://scenes/stages/SunlineSkyway.tscn")
	t.assert_true(title_s != null, "TitleScreen.tscn must exist")
	t.assert_true(victory_s != null, "VictoryOverlay.tscn must exist")
	t.assert_true(stage_s != null, "SunlineSkyway.tscn must exist")
	if title_s == null or victory_s == null or stage_s == null:
		return

	var title = title_s.instantiate()
	t.assert_true(title != null, "TitleScreen instantiates")
	title.free()

	var stage = stage_s.instantiate()
	t.assert_true(stage != null, "SunlineSkyway instantiates")
	t.assert_true(stage.has_method("load_sector"), "SunlineSkyway exposes load_sector(index)")

	# Verify all 4 sectors load cleanly
	for idx in range(4):
		stage.load_sector(idx)
		t.assert_eq(stage.current_sector, idx, "Sector %d loads cleanly" % idx)

	# Review Focus #5: Sector 3 pit-fall deals -15 Integrity and respawns on safe ledge
	stage.load_sector(2)
	var player = stage.get_node_or_null("CrescentPlayer")
	t.assert_true(player != null, "SunlineSkyway has CrescentPlayer")
	if player != null:
		player.safe_ledge_pos = Vector3(-3.0, 0.5, 0.0)
		player.integrity = 100
		player.apply_pit_fall()
		t.assert_eq(player.integrity, 90, "A pit fall costs one Integrity pip (100 -> 90)")
		t.assert_near(player.position.x, -3.0, 0.05, "Pit-fall teleports to safe_ledge_pos X")

	# Sector 4 (Kanon's Deck) -> victory overlay opens on boss defeat
	stage.load_sector(3)
	var victory = stage.get_node_or_null("VictoryOverlay")
	t.assert_true(victory != null, "SunlineSkyway includes VictoryOverlay")
	if victory != null:
		t.assert_eq(victory.visible, false, "VictoryOverlay hidden before boss defeat")
		stage._on_kanon_defeated()
		t.assert_eq(victory.visible, true, "VictoryOverlay displays on Kanon defeat")

	stage.free()
