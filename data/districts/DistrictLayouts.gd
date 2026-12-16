extends RefCounted

## Data-driven sector spawns.
##
## One base layout per sector plus per-sibling overlays. Each overlay has two states:
## "hostile" (that sibling is still active) and "settled" (they have been reconciled).
## Overlays are empty for now, so resolved spawns equal the old hard-coded lists.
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
				{"enemy": "lancer", "pos": Vector3(3.6, 2.84, 0.0), "origin": "kanon"},
			],
			"slots": [],
			"overlays": {},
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

const DISTRICTS := {"sunline": SUNLINE}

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
	for e in sec.get("base", []):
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
