extends RefCounted

const Layouts = preload("res://data/districts/DistrictLayouts.gd")

# The spawn lists the stage controllers hard-coded before the data refactor. Must stay identical.
# (Only the Sunline s1 / Pendulum s1 Lancer is flagged "shed" and only changes once its owner is settled.)
const LEGACY := {
	0: [["chaser", Vector3(0.5, 0.4, 0.0)], ["chaser", Vector3(2.8, 0.4, 0.0)], ["chaser", Vector3(4.6, 0.4, 0.0)]],
	1: [["shieldbearer", Vector3(0.8, 0.45, 0.0)], ["shieldbearer", Vector3(4.2, 0.45, 0.0)], ["glider", Vector3(2.0, 2.7, 0.0)], ["lancer", Vector3(3.6, 2.84, 0.0)]],
	2: [["glider", Vector3(0.0, 2.6, 0.0)], ["glider", Vector3(3.6, 3.6, 0.0)]],
}

const LEGACY_OTHERS := {
	"pendulum": {
		0: [["swarmlet", Vector3(0.5, 2.2, 0.0)], ["swarmlet", Vector3(1.5, 2.6, 0.0)], ["bumper", Vector3(3.4, 0.4, 0.0)]],
		1: [["bumper", Vector3(1.0, 0.4, 0.0)], ["lancer", Vector3(3.6, 2.84, 0.0)], ["swarmlet", Vector3(4.2, 3.2, 0.0)]],
		2: [["glider", Vector3(0.0, 2.6, 0.0)], ["swarmlet", Vector3(3.2, 2.8, 0.0)]],
	},
	"canopy": {
		0: [["tether", Vector3(1.2, 1.4, 0.0)], ["chaser", Vector3(3.8, 0.4, 0.0)]],
		1: [["tether", Vector3(0.8, 1.8, 0.0)], ["shieldbearer", Vector3(3.4, 0.45, 0.0)], ["glider", Vector3(2.4, 3.0, 0.0)]],
		2: [["glider", Vector3(0.0, 2.6, 0.0)], ["tether", Vector3(3.2, 2.8, 0.0)]],
	},
	"keystone": {
		0: [["drafter", Vector3(2.2, 1.8, 0.0)], ["shieldbearer", Vector3(4.2, 0.45, 0.0)]],
		1: [["drafter", Vector3(1.4, 2.2, 0.0)], ["bumper", Vector3(3.8, 0.4, 0.0)], ["lancer", Vector3(3.6, 2.84, 0.0)]],
		2: [["glider", Vector3(0.0, 2.6, 0.0)], ["drafter", Vector3(3.2, 2.8, 0.0)]],
	},
}

func run(t) -> void:
	# 1. Sunline resolves to exactly the legacy hard-coded spawns (same enemies, same positions, same order).
	t.assert_eq(Layouts.sector_count("sunline"), 3, "Sunline has 3 data-driven sectors (boss sector is separate)")
	for did in ["pendulum", "canopy", "keystone"]:
		t.assert_eq(Layouts.sector_count(did), 3, "%s has 3 data-driven sectors" % did)
	for idx in LEGACY.keys():
		var got: Array = Layouts.resolve("sunline", idx)
		t.assert_eq(got.size(), LEGACY[idx].size(), "Sunline sector %d spawn count matches legacy" % idx)
		for i in range(mini(got.size(), LEGACY[idx].size())):
			t.assert_eq(got[i]["enemy"], LEGACY[idx][i][0], "Sunline s%d spawn %d enemy matches legacy" % [idx, i])
			t.assert_eq(got[i]["pos"], LEGACY[idx][i][1], "Sunline s%d spawn %d position matches legacy" % [idx, i])
			t.assert_eq(got[i]["origin"], "kanon", "Sunline s%d spawn %d carries Kanon's origin" % [idx, i])

	# 2. Every other district matches its legacy spawns, and sectors without overlays ignore settled state.
	for did in LEGACY_OTHERS.keys():
		for idx in LEGACY_OTHERS[did].keys():
			var got2: Array = Layouts.resolve(did, idx)
			t.assert_eq(got2.size(), LEGACY_OTHERS[did][idx].size(), "%s s%d spawn count matches legacy" % [did, idx])
			for i in range(mini(got2.size(), LEGACY_OTHERS[did][idx].size())):
				t.assert_eq(got2[i]["enemy"], LEGACY_OTHERS[did][idx][i][0], "%s s%d spawn %d enemy matches legacy" % [did, idx, i])
				t.assert_eq(got2[i]["pos"], LEGACY_OTHERS[did][idx][i][1], "%s s%d spawn %d position matches legacy" % [did, idx, i])
	var all_settled := {"kanon": true, "zippora": true, "hector": true, "tyra": true}
	for did in ["sunline", "pendulum", "canopy", "keystone"]:
		for idx in [0, 2]:
			t.assert_eq(Layouts.resolve(did, idx, all_settled).size(), Layouts.resolve(did, idx).size(), "%s s%d ignores settled state (no overlay)" % [did, idx])
	for idx in [0, 1, 2]:
		t.assert_eq(Layouts.resolve("canopy", idx, all_settled).size(), Layouts.resolve("canopy", idx).size(), "canopy s%d ignores settled state" % idx)
		t.assert_eq(Layouts.resolve("keystone", idx, all_settled).size(), Layouts.resolve("keystone", idx).size(), "keystone s%d ignores settled state" % idx)

	# 2b. Load-transfer prototype: Sunline s1 + Pendulum s1 total load is conserved in all four states.
	var states := [{}, {"kanon": true}, {"zippora": true}, {"kanon": true, "zippora": true}]
	var totals := []
	var expect_sun := [9, 6, 12, 9]
	var expect_pen := [6, 9, 3, 6]
	for i in range(states.size()):
		var sun_load: int = Layouts.total_load(Layouts.resolve("sunline", 1, states[i]))
		var pen_load: int = Layouts.total_load(Layouts.resolve("pendulum", 1, states[i]))
		t.assert_eq(sun_load, expect_sun[i], "Sunline s1 load in state %d" % i)
		t.assert_eq(pen_load, expect_pen[i], "Pendulum s1 load in state %d" % i)
		totals.append(sun_load + pen_load)
	for i in range(1, totals.size()):
		t.assert_eq(totals[i], totals[0], "Pair load conserved in state %d" % i)
	t.assert_eq(Layouts.resolve("sunline", 1, {"kanon": true}).size(), 3, "Kanon settled: Sunline s1 loses its Lancer")
	var pen_k: Array = Layouts.resolve("pendulum", 1, {"kanon": true})
	t.assert_eq(pen_k.size(), 5, "Kanon settled: Pendulum s1 gains two of Zippora's machines")
	t.assert_eq(pen_k[pen_k.size() - 1]["origin"], "zippora", "Annexed Pendulum spawns carry Zippora's origin")
	var sun_z: Array = Layouts.resolve("sunline", 1, {"zippora": true})
	t.assert_eq(sun_z[sun_z.size() - 1]["origin"], "kanon", "Annexed Sunline spawns carry Kanon's origin")

	# 2c. GameState derives settled siblings from the persisted reward flags.
	var gs = load("res://scripts/autoload/GameState.gd").new()
	t.assert_eq(gs.settled_siblings(), {"kanon": false, "zippora": false, "hector": false, "tyra": false}, "Fresh GameState has no settled siblings")
	gs.ricochet_unlocked = true
	gs.afterimage_unlocked = true
	t.assert_eq(gs.settled_siblings()["kanon"], true, "Ricochet unlock marks Kanon settled")
	t.assert_eq(gs.settled_siblings()["zippora"], true, "Afterimage unlock marks Zippora settled")
	t.assert_eq(gs.settled_siblings()["hector"], false, "Hector stays unsettled until Split unlocks")
	gs.free()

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

	# 6. District stages (Pendulum, Canopy, Keystone) spawn the same counts through the data path.
	for pair in [["pendulum", "res://scenes/stages/PendulumWorks.tscn"], ["canopy", "res://scenes/stages/CanopyTerraces.tscn"], ["keystone", "res://scenes/stages/KeystoneHeights.tscn"]]:
		var ds = load(pair[1])
		t.assert_true(ds != null, "%s scene loads for the spawn check" % pair[0])
		if ds == null:
			continue
		var dstage = ds.instantiate()
		for idx in LEGACY_OTHERS[pair[0]].keys():
			dstage.load_sector(idx)
			var dents: Node = dstage.get_node_or_null("ActiveEntities")
			var dcount := 0
			if dents != null:
				for c in dents.get_children():
					# Hazards also live under ActiveEntities; count only enemy scripts.
					if not c.is_queued_for_deletion() and Layouts.ENEMY_SCRIPTS.values().has(c.get_script()):
						dcount += 1
			t.assert_eq(dcount, LEGACY_OTHERS[pair[0]][idx].size(), "%s sector %d spawns %d enemies" % [pair[0], idx, LEGACY_OTHERS[pair[0]][idx].size()])
		dstage.free()
