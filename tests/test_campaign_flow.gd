extends RefCounted

func run(t) -> void:
	var sel_s = load("res://scenes/ui/DistrictSelect.tscn")
	var d2_s = load("res://scenes/stages/PendulumWorks.tscn")
	var d3_s = load("res://scenes/stages/CanopyTerraces.tscn")
	var d4_s = load("res://scenes/stages/KeystoneHeights.tscn")
	var fin_s = load("res://scenes/stages/SkylightEngine.tscn")
	t.assert_true(sel_s != null, "DistrictSelect.tscn must exist")
	t.assert_true(d2_s != null, "PendulumWorks.tscn must exist")
	t.assert_true(d3_s != null, "CanopyTerraces.tscn must exist")
	t.assert_true(d4_s != null, "KeystoneHeights.tscn must exist")
	t.assert_true(fin_s != null, "SkylightEngine.tscn must exist")
	if sel_s == null or d2_s == null or d3_s == null or d4_s == null or fin_s == null:
		return

	# DistrictSelect instantiates & exposes focus_default()
	var sel = sel_s.instantiate()
	t.assert_true(sel.has_method("focus_default"), "DistrictSelect exposes focus_default()")
	sel.free()

	# All 3 new Districts instantiate and load all 4 sectors cleanly
	for pair in [["PendulumWorks", d2_s], ["CanopyTerraces", d3_s], ["KeystoneHeights", d4_s]]:
		var st = pair[1].instantiate()
		t.assert_true(st.has_method("load_sector"), "%s exposes load_sector()" % pair[0])
		for idx in range(4):
			st.load_sector(idx)
			t.assert_eq(st.current_sector, idx, "%s loads sector %d" % [pair[0], idx])
		st.free()

	# SkylightEngine Finale: 4 rings start unaligned in twilight; stabilizing all 4 triggers dawn & campaign win
	var fin = fin_s.instantiate()
	t.assert_eq(fin.rings_stabilized, 0, "Skylight Engine starts with 0/4 rings stabilized")
	t.assert_eq(fin.dawn_broken, false, "Skylight Engine starts in twilight (dawn_broken == false)")
	for i in range(4):
		fin.stabilize_next_ring(true) # Raw / large energy arc
	t.assert_eq(fin.rings_stabilized, 4, "All 4 concentric rings stabilized")
	t.assert_eq(fin.dawn_broken, true, "Stabilizing all 4 rings breaks dawn")
	var vic = fin.get_node_or_null("VictoryOverlay")
	t.assert_true(vic != null and vic.visible, "Campaign VictoryOverlay shows when dawn breaks")
	fin.free()
