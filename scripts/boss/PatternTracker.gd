class_name PatternTracker
extends RefCounted

## Deterministic between-phase Pattern Recognition for Sibling Bosses.
## Law: The boss changes the spatial problem between phases, never the damage formula.

var cast_counts: Dictionary = {}
var total_casts: int = 0
var expensive_casts: int = 0
var air_boosts: int = 0
var guard_blocks: int = 0

func reset() -> void:
	cast_counts.clear()
	total_casts = 0
	expensive_casts = 0
	air_boosts = 0
	guard_blocks = 0

func record_cast(shape_type: String, cost: int) -> void:
	total_casts += 1
	cast_counts[shape_type] = int(cast_counts.get(shape_type, 0)) + 1
	if cost >= 30:
		expensive_casts += 1

func record_air_boost() -> void:
	air_boosts += 1

func record_guard_block() -> void:
	guard_blocks += 1

func recommend_adaptation() -> String:
	if total_casts >= 4 and float(cast_counts.get("line", 0)) / float(total_casts) >= 0.60:
		return "deploy_barriers"
	if air_boosts >= 5:
		return "aerial_sweep"
	if guard_blocks >= 4:
		return "delayed_feint"
	if expensive_casts >= 3:
		return "shorter_openings"
	return "balanced"
