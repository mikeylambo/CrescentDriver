extends RefCounted

const Layouts = preload("res://data/districts/DistrictLayouts.gd")

# The spawn lists SectorManager hard-coded before the data refactor. Must stay identical.
const LEGACY := {
	0: [["chaser", Vector3(0.5, 0.4, 0.0)], ["chaser", Vector3(2.8, 0.4, 0.0)], ["chaser", Vector3(4.6, 0.4, 0.0)]],
	1: [["shieldbearer", Vector3(0.8, 0.45, 0.0)], ["shieldbearer", Vector3(4.2, 0.45, 0.0)], ["glider", Vector3(2.0, 2.7, 0.0)], ["lancer", Vector3(3.6, 2.84, 0.0)]],
	2: [["glider", Vector3(0.0, 2.6, 0.0)], ["glider", Vector3(3.6, 3.6, 0.0)]],
}

func run(t) -> void:
	# 1. Sunline resolves to exactly the legacy hard-coded spawns (same enemies, same positions, same order).
	t.assert_eq(Layouts.sector_count("sunline"), 3, "Sunline has 3 data-driven sectors (boss sector is separate)")
	for idx in LEGACY.keys():
		var got: Array = Layouts.resolve("sunline", idx)
		t.assert_eq(got.size(), LEGACY[idx].size(), "Sunline sector %d spawn count matches legacy" % idx)
		for i in range(mini(got.size(), LEGACY[idx].size())):
			t.assert_eq(got[i]["enemy"], LEGACY[idx][i][0], "Sunline s%d spawn %d enemy matches legacy" % [idx, i])
			t.assert_eq(got[i]["pos"], LEGACY[idx][i][1], "Sunline s%d spawn %d position matches legacy" % [idx, i])
			t.assert_eq(got[i]["origin"], "kanon", "Sunline s%d spawn %d carries Kanon's origin" % [idx, i])

	# 2. Settled state is a no-op while no overlays exist.
	for idx in LEGACY.keys():
		var all_settled := {"zippora": true, "hector": true, "tyra": true}
		t.assert_eq(Layouts.resolve("sunline", idx, all_settled).size(), LEGACY[idx].size(), "Settled siblings change nothing while overlays are empty (s%d)" % idx)

	# 3. Unknown inputs are safe.
	t.assert_eq(Layouts.resolve("nowhere", 0).size(), 0, "Unknown district resolves to no spawns")
	t.assert_eq(Layouts.resolve("sunline", 99).size(), 0, "Out-of-range sector resolves to no spawns")
	t.assert_eq(Layouts.resolve("sunline", -1).size(), 0, "Negative sector resolves to no spawns")

	# 4. Overlay mechanics on a synthetic district: hostile vs settled, slot lookup, owner exclusion, load totals.
	var synth := {
		"owner": "kanon",
		"sectors": [{
			"base": [{"enemy": "chaser", "pos": Vector3(1, 0, 0), "origin": "kanon"}],
			"slots": [{"id": "hi", "pos": Vector3(3, 2, 0), "tier": "high"}],
			"overlays": {
				"zippora": {"hostile": [{"slot": "hi", "enemy": "glider", "origin": "zippora"}], "settled": []},
				"hector": {"hostile": [], "settled": [{"slot": "hi", "enemy": "lancer", "origin": "hector"}]},
				"kanon": {"hostile": [{"enemy": "lancer"}], "settled": []},
			},
		}],
	}
	var hostile: Array = Layouts.resolve_in(synth, 0, {})
	t.assert_eq(hostile.size(), 2, "Hostile state: base plus Zippora's overlay (owner's own overlay ignored)")
	t.assert_eq(hostile[1]["enemy"], "glider", "Hostile overlay enemy resolves")
	t.assert_eq(hostile[1]["pos"], Vector3(3, 2, 0), "Overlay slot resolves to slot position")
	t.assert_eq(hostile[1]["origin"], "zippora", "Overlay spawn keeps its sibling origin")
	var settled: Array = Layouts.resolve_in(synth, 0, {"zippora": true, "hector": true})
	t.assert_eq(settled.size(), 2, "Settled state: base plus Hector's settled overlay only")
	t.assert_eq(settled[1]["enemy"], "lancer", "Settled overlay enemy resolves")
	t.assert_eq(Layouts.total_load(hostile), 1 + 2, "Load total: chaser 1 + glider 2")
	t.assert_eq(Layouts.total_load(settled), 1 + 3, "Load total: chaser 1 + lancer 3")

	# 5. The real scene spawns the same enemies the data resolves (behavior-preserving refactor).
	var stage_s = load("res://scenes/stages/SunlineSkyway.tscn")
	t.assert_true(stage_s != null, "SunlineSkyway.tscn loads for the spawn check")
	if stage_s == null:
		return
	var stage = stage_s.instantiate()
	for idx in LEGACY.keys():
		stage.load_sector(idx)
		var ents: Node = stage.get_node_or_null("ActiveEntities")
		var count := 0
		if ents != null:
			for c in ents.get_children():
				if not c.is_queued_for_deletion():
					count += 1
		t.assert_eq(count, LEGACY[idx].size(), "SunlineSkyway sector %d spawns %d enemies" % [idx, LEGACY[idx].size()])
	stage.free()
