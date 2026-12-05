extends Node

## Authoritative session & persistent unlock state for Crescent Driver.

signal mode_changed(new_mode: String)
signal ricochet_unlocked_changed(unlocked: bool)

var ricochet_unlocked: bool = false:
	set(v):
		ricochet_unlocked = v
		ricochet_unlocked_changed.emit(v)

var mode: String = "hybrid":
	set(v):
		if v == "hybrid" or v == "raw":
			mode = v
			mode_changed.emit(v)

var assist: String = "high" # "high" | "mid" | "low"
var deadzone: float = 0.30
var reduce_flashes: bool = false
var reduce_shake: bool = false
var infinite_energy: bool = false

# Telemetry counters (Driver Lab / Playtest verification)
var total_casts: int = 0
var fresh_casts: int = 0
var repeat_casts: int = 0
var parries_landed: int = 0
var shape_casts: Dictionary = {}

func toggle_mode() -> String:
	mode = "raw" if mode == "hybrid" else "hybrid"
	return mode

func record_cast(shape_type: String, is_fresh: bool) -> void:
	total_casts += 1
	if is_fresh:
		fresh_casts += 1
	else:
		repeat_casts += 1
	shape_casts[shape_type] = int(shape_casts.get(shape_type, 0)) + 1

func reset_telemetry() -> void:
	total_casts = 0
	fresh_casts = 0
	repeat_casts = 0
	parries_landed = 0
	shape_casts.clear()
