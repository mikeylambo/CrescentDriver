extends RefCounted

## Data-driven sector spawns.
##
## One base layout per sector plus per-sibling overlays. Each overlay has two states:
## "hostile" (that sibling is still active) and "settled" (they have been reconciled).
## Load transfer prototype (two districts only: Sunline <-> Pendulum Works, sector 1):
##   - a base entry with "shed": true is removed when its district's owner is settled;
##   - overlays[<sibling>]["settled"] entries are added to that district when <sibling> is settled.
## Shed load and added load are equal, so the pair's total is the same in all four states.
## All other overlays are empty, so every other sector still resolves to its legacy spawns.
## Which sibling absorbs shed load across four districts is NOT decided yet.
##
## Every spawn carries a `load` value (provisional, experimental) so a gate can check the
## conserved-load invariant once overlays exist: the total across districts must be the same
## for every combination of settled siblings.
##
## Boss sectors are not data-driven here; the boss scene is still spawned by the stage controller.

const SIBLINGS: Array[String] = ["kanon", "zippora", "hector", "tyra"]

## Provisional load cost per enemy type. All values are experimental.
const ENEMY_LOAD := {
	"chaser": 1,
	"shieldbearer": 2,
	"glider": 2,
	"lancer": 3,
	"swarmlet": 1,
	"bumper": 2,
	"tether": 2,
	"drafter": 2,
}

const ENEMY_SCRIPTS := {
	"chaser": preload("res://scripts/enemies/EnemyChaser.gd"),
	"shieldbearer": preload("res://scripts/enemies/EnemyShieldbearer.gd"),
	"glider": preload("res://scripts/enemies/EnemyGlider.gd"),
	"lancer": preload("res://scripts/enemies/EnemyLancer.gd"),
	"swarmlet": preload("res://scripts/enemies/EnemySwarmlet.gd"),
	"bumper": preload("res://scripts/enemies/EnemyBumper.gd"),
	"tether": preload("res://scripts/enemies/EnemyTether.gd"),
	"drafter": preload("res://scripts/enemies/EnemyDrafter.gd"),
}

const SUNLINE := {
	"id": "sunline",
	"owner": "kanon",
	"sectors": [
		{ # 0: Entry Skyway — Chasers warm-up
			"id": "entry_skyway",
			"base": [
				{"enemy": "chaser", "pos": Vector3(0.5, 0.4, 0.0), "origin": "kanon"},
				{"enemy": "chaser", "pos": Vector3(2.8, 0.4, 0.0), "origin": "kanon"},
				{"enemy": "chaser", "pos": Vector3(4.6, 0.4, 0.0), "origin": "kanon"},
			],
			"slots": [],
			"overlays": {},
		},
		{ # 1: Mirror Overpass — Shieldbearers + Glider + Lancer perched on the upper platform
			"id": "mirror_overpass",
			"base": [
				{"enemy": "shieldbearer", "pos": Vector3(0.8, 0.45, 0.0), "origin": "kanon"},
				{"enemy": "shieldbearer", "pos": Vector3(4.2, 0.45, 0.0), "origin": "kanon"},
				{"enemy": "glider", "pos": Vector3(2.0, 2.7, 0.0), "origin": "kanon"},
				{"enemy": "lancer", "pos": Vector3(3.6, 2.84, 0.0), "origin": "kanon", "shed": true},
			],
			"slots": [],
			"overlays": {
				# Zippora settled: her slack lands here as more of Kanon's own machines (load 3 = the Lancer shed in Pendulum).
				"zippora": {"hostile": [], "settled": [
					{"enemy": "glider", "pos": Vector3(1.2, 3.2, 0.0), "origin": "kanon"},
					{"enemy": "chaser", "pos": Vector3(2.6, 0.4, 0.0), "origin": "kanon"},
				]},
			},
		},
		{ # 2: Sunrail Ascent — pit-gap vertical platforming + high Gliders
			"id": "sunrail_ascent",
			"base": [
				{"enemy": "glider", "pos": Vector3(0.0, 2.6, 0.0), "origin": "kanon"},
				{"enemy": "glider", "pos": Vector3(3.6, 3.6, 0.0), "origin": "kanon"},
			],
			"slots": [],
			"overlays": {},
		},
	],
}

const PENDULUM := {
	"id": "pendulum",
	"owner": "zippora",
	"sectors": [
		{
			"id": "pendulum_0",
			"base": [
				{"enemy": "swarmlet", "pos": Vector3(0.5, 2.2, 0.0), "origin": "zippora"},
				{"enemy": "swarmlet", "pos": Vector3(1.5, 2.6, 0.0), "origin": "zippora"},
				{"enemy": "bumper", "pos": Vector3(3.4, 0.4, 0.0), "origin": "zippora"},
			],
			"slots": [],
			"overlays": {},
		},
		{
			"id": "pendulum_1",
			"base": [
				{"enemy": "bumper", "pos": Vector3(1.0, 0.4, 0.0), "origin": "zippora"},
				{"enemy": "lancer", "pos": Vector3(3.6, 2.84, 0.0), "origin": "zippora", "shed": true},
				{"enemy": "swarmlet", "pos": Vector3(4.2, 3.2, 0.0), "origin": "zippora"},
			],
			"slots": [],
			"overlays": {
				# Kanon settled: his slack lands here as more of Zippora's own machines (load 3 = the Lancer shed in Sunline).
				"kanon": {"hostile": [], "settled": [
					{"enemy": "swarmlet", "pos": Vector3(2.4, 2.4, 0.0), "origin": "zippora"},
					{"enemy": "bumper", "pos": Vector3(2.2, 0.4, 0.0), "origin": "zippora"},
				]},
			},
		},
		{
			"id": "pendulum_2",
			"base": [
				{"enemy": "glider", "pos": Vector3(0.0, 2.6, 0.0), "origin": "zippora"},
				{"enemy": "swarmlet", "pos": Vector3(3.2, 2.8, 0.0), "origin": "zippora"},
			],
			"slots": [],
			"overlays": {},
		},
	],
}

const CANOPY := {
	"id": "canopy",
	"owner": "hector",
	"sectors": [
		{
			"id": "canopy_0",
			"base": [
				{"enemy": "tether", "pos": Vector3(1.2, 1.4, 0.0), "origin": "hector"},
				{"enemy": "chaser", "pos": Vector3(3.8, 0.4, 0.0), "origin": "hector"},
			],
			"slots": [],
			"overlays": {},
		},
		{
			"id": "canopy_1",
			"base": [
				{"enemy": "tether", "pos": Vector3(0.8, 1.8, 0.0), "origin": "hector"},
				{"enemy": "shieldbearer", "pos": Vector3(3.4, 0.45, 0.0), "origin": "hector"},
				{"enemy": "glider", "pos": Vector3(2.4, 3.0, 0.0), "origin": "hector"},
			],
			"slots": [],
			"overlays": {},
		},
		{
			"id": "canopy_2",
			"base": [
				{"enemy": "glider", "pos": Vector3(0.0, 2.6, 0.0), "origin": "hector"},
				{"enemy": "tether", "pos": Vector3(3.2, 2.8, 0.0), "origin": "hector"},
			],
			"slots": [],
			"overlays": {},
		},
	],
}

const KEYSTONE := {
	"id": "keystone",
	"owner": "tyra",
	"sectors": [
		{
			"id": "keystone_0",
			"base": [
				{"enemy": "drafter", "pos": Vector3(2.2, 1.8, 0.0), "origin": "tyra"},
				{"enemy": "shieldbearer", "pos": Vector3(4.2, 0.45, 0.0), "origin": "tyra"},
			],
			"slots": [],
			"overlays": {},
		},
		{
			"id": "keystone_1",
			"base": [
				{"enemy": "drafter", "pos": Vector3(1.4, 2.2, 0.0), "origin": "tyra"},
				{"enemy": "bumper", "pos": Vector3(3.8, 0.4, 0.0), "origin": "tyra"},
				{"enemy": "lancer", "pos": Vector3(3.6, 2.84, 0.0), "origin": "tyra"},
			],
			"slots": [],
			"overlays": {},
		},
		{
			"id": "keystone_2",
			"base": [
				{"enemy": "glider", "pos": Vector3(0.0, 2.6, 0.0), "origin": "tyra"},
				{"enemy": "drafter", "pos": Vector3(3.2, 2.8, 0.0), "origin": "tyra"},
			],
			"slots": [],
			"overlays": {},
		},
	],
}

const DISTRICTS := {"sunline": SUNLINE, "pendulum": PENDULUM, "canopy": CANOPY, "keystone": KEYSTONE}

static func enemy_script(key: String) -> Script:
	if not ENEMY_SCRIPTS.has(key):
		push_error("Unknown enemy key in district layout: " + key)
		return ENEMY_SCRIPTS["chaser"]
	return ENEMY_SCRIPTS[key]

static func sector_count(district_id: String) -> int:
	var d: Dictionary = DISTRICTS.get(district_id, {})
	return (d.get("sectors", []) as Array).size()

## Resolve one sector's spawns: base entries, then each non-owner sibling's overlay for
## its current state. `settled` maps sibling id -> bool. Each result is a fresh Dictionary
## {enemy, pos, origin, load}. Returns [] for unknown districts or sector indexes.
static func resolve(district_id: String, sector: int, settled: Dictionary = {}) -> Array:
	return resolve_in(DISTRICTS.get(district_id, {}), sector, settled)

## Same as resolve() but takes the district Dictionary directly (used by tests with synthetic overlays).
static func resolve_in(d: Dictionary, sector: int, settled: Dictionary = {}) -> Array:
	var sectors: Array = d.get("sectors", [])
	if sector < 0 or sector >= sectors.size():
		return []
	var sec: Dictionary = sectors[sector]
	var slot_pos := {}
	for s in sec.get("slots", []):
		slot_pos[s["id"]] = s["pos"]
	var out: Array = []
	var owner_settled := bool(settled.get(d.get("owner", ""), false))
	for e in sec.get("base", []):
		if owner_settled and bool(e.get("shed", false)):
			continue
		out.append(_entry(e, e.get("pos", Vector3.ZERO)))
	var overlays: Dictionary = sec.get("overlays", {})
	for sib in SIBLINGS:
		if sib == d.get("owner", "") or not overlays.has(sib):
			continue
		var state := "settled" if bool(settled.get(sib, false)) else "hostile"
		for e in overlays[sib].get(state, []):
			out.append(_entry(e, slot_pos.get(e.get("slot", ""), e.get("pos", Vector3.ZERO))))
	return out

static func total_load(spawns: Array) -> int:
	var total := 0
	for s in spawns:
		total += int(s.get("load", 0))
	return total

static func _entry(e: Dictionary, pos: Vector3) -> Dictionary:
	var enemy := str(e.get("enemy", ""))
	return {
		"enemy": enemy,
		"pos": pos,
		"origin": str(e.get("origin", "")),
		"load": int(e.get("load", ENEMY_LOAD.get(enemy, 1))),
	}
