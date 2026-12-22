extends RefCounted
## Everything the Collection can unlock, in one place: Prism Shard placement, suits, gallery art.
## Shards are plain data so they can move freely when stage layouts change.

## district -> [{sector, pos, seal}]. `seal` = sibling rule whose effect must strike the shard first.
const SHARDS := {
	"sunline": [
		{"sector": 0, "pos": Vector3(-7.2, 4.1, 0), "seal": ""},
		{"sector": 1, "pos": Vector3(-0.6, 4.1, 0), "seal": "split"},
		{"sector": 2, "pos": Vector3(1.0, -0.7, 0), "seal": ""},
	],
	"pendulum": [
		{"sector": 0, "pos": Vector3(6.4, 4.2, 0), "seal": ""},
		{"sector": 1, "pos": Vector3(-7.0, 0.9, 0), "seal": "ricochet"},
		{"sector": 2, "pos": Vector3(-0.6, 4.4, 0), "seal": ""},
	],
	"canopy": [
		{"sector": 0, "pos": Vector3(0.6, 4.3, 0), "seal": ""},
		{"sector": 1, "pos": Vector3(-6.6, 1.6, 0), "seal": "afterimage"},
		{"sector": 2, "pos": Vector3(-1.4, -0.7, 0), "seal": ""},
	],
	"keystone": [
		{"sector": 0, "pos": Vector3(-6.8, 4.2, 0), "seal": ""},
		{"sector": 1, "pos": Vector3(6.4, 4.0, 0), "seal": "split"},
		{"sector": 2, "pos": Vector3(6.6, 4.2, 0), "seal": ""},
	],
}
const SEAL_COLORS := {"ricochet": Color(0.1, 0.55, 1.0), "afterimage": Color(1.0, 0.68, 0.12), "split": Color(0.1, 0.88, 0.52)}

## Colour only, no gameplay effect. accent = red panels, shell = white panels, base = dark bodysuit + hair.
const SUITS := [
	{"id": "original", "name": "ORIGINAL", "shards": 0},
	{"id": "night_run", "name": "NIGHT RUN", "shards": 3, "accent": Color(0.42, 0.80, 1.0), "shell": Color(0.30, 0.42, 0.70), "base": Color(0.05, 0.06, 0.13)},
	{"id": "amber_line", "name": "AMBER LINE", "shards": 6, "accent": Color(1.0, 0.62, 0.08), "shell": Color(1.0, 0.95, 0.86), "base": Color(0.17, 0.10, 0.08)},
	{"id": "evergreen", "name": "EVERGREEN", "shards": 9, "accent": Color(0.05, 0.70, 0.40), "shell": Color(0.90, 1.0, 0.94), "base": Color(0.05, 0.13, 0.12)},
	{"id": "first_light", "name": "FIRST LIGHT", "shards": 12, "accent": Color(1.0, 0.76, 0.22), "shell": Color(1.0, 0.99, 0.95), "base": Color(0.62, 0.66, 0.80)},
]

## need: {"shards": n} | {"flag": GameState bool} | {} (free)
const GALLERY := [
	{"id": "crescent-turnaround", "name": "CRESCENT · TURNAROUND", "need": {}},
	{"id": "sunline-target", "name": "SUNLINE SKYWAY · TARGET FRAME", "need": {"shards": 1}},
	{"id": "enemies-first-four", "name": "ENEMIES · FIRST FOUR", "need": {"shards": 2}},
	{"id": "sunline-kit", "name": "SUNLINE · PLATFORM KIT", "need": {"shards": 4}},
	{"id": "enemies-second-four", "name": "ENEMIES · SECOND FOUR", "need": {"shards": 5}},
	{"id": "vfx-sheet", "name": "ENERGY EFFECTS", "need": {"shards": 7}},
	{"id": "districts-strip", "name": "THREE DISTRICTS · MOOD STRIP", "need": {"shards": 8}},
	{"id": "zippora-expressions", "name": "ZIPPORA · EXPRESSIONS", "need": {"shards": 10}},
	{"id": "tyra-vignette", "name": "TYRA · ACTION STUDY", "need": {"shards": 11}},
	{"id": "kanon-turnaround", "name": "KANON · TURNAROUND", "need": {"flag": "ricochet_unlocked"}, "hint": "CLEAR SUNLINE SKYWAY"},
	{"id": "zippora-turnaround", "name": "ZIPPORA · TURNAROUND", "need": {"flag": "afterimage_unlocked"}, "hint": "CLEAR PENDULUM WORKS"},
	{"id": "pendulum-hall", "name": "PENDULUM WORKS · ARENA STUDY", "need": {"flag": "afterimage_unlocked"}, "hint": "CLEAR PENDULUM WORKS"},
	{"id": "hector-turnaround", "name": "HECTOR · TURNAROUND", "need": {"flag": "split_unlocked"}, "hint": "CLEAR CANOPY TERRACES"},
	{"id": "tyra-turnaround", "name": "TYRA · TURNAROUND", "need": {"flag": "construct_overdrive_unlocked"}, "hint": "CLEAR KEYSTONE HEIGHTS"},
	{"id": "skylight-finale", "name": "THE SKYLIGHT ENGINE", "need": {"flag": "campaign_complete"}, "hint": "CLEAR THE SKYLIGHT ENGINE"},
]

static func total_shards() -> int:
	var n := 0
	for d in SHARDS:
		n += SHARDS[d].size()
	return n

static func is_shard_id(id: String) -> bool:
	var parts := id.split(":")
	return parts.size() == 2 and SHARDS.has(parts[0]) and parts[1].is_valid_int() \
		and int(parts[1]) >= 0 and int(parts[1]) < SHARDS[parts[0]].size()

static func suit(id: String) -> Dictionary:
	for s in SUITS:
		if s["id"] == id:
			return s
	return SUITS[0]

static func suit_unlocked(id: String, shards: int) -> bool:
	for s in SUITS:
		if s["id"] == id:
			return shards >= int(s["shards"])
	return false

static func art_unlocked(piece: Dictionary, gs: Object) -> bool:
	var need: Dictionary = piece["need"]
	if need.has("shards"):
		return gs != null and gs.prism_shards.size() >= int(need["shards"])
	if need.has("flag"):
		return gs != null and bool(gs.get(need["flag"]))
	return true

static func art_hint(piece: Dictionary) -> String:
	if piece["need"].has("shards"):
		return "FIND %d PRISM SHARDS" % int(piece["need"]["shards"]) if int(piece["need"]["shards"]) > 1 else "FIND A PRISM SHARD"
	return str(piece.get("hint", ""))

## What reaching exactly `shards` unlocks.
static func unlocked_at(shards: int) -> Array[String]:
	var out: Array[String] = []
	for s in SUITS:
		if int(s["shards"]) == shards and shards > 0:
			out.append("NEW SUIT · " + str(s["name"]))
	for g in GALLERY:
		if int(g["need"].get("shards", -1)) == shards:
			out.append("NEW ARTWORK")
	return out
