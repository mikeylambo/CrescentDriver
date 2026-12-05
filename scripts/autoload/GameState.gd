extends Node

## Authoritative session & persistent unlock state for Crescent Driver (Full Campaign).

signal mode_changed(new_mode: String)
signal rule_changed(new_rule: String)
signal ricochet_unlocked_changed(unlocked: bool)
signal sibling_unlock_changed

var ricochet_unlocked: bool = false:
	set(v):
		ricochet_unlocked = v
		ricochet_unlocked_changed.emit(v)
		sibling_unlock_changed.emit()

var afterimage_unlocked: bool = false:
	set(v):
		afterimage_unlocked = v
		sibling_unlock_changed.emit()

var split_unlocked: bool = false:
	set(v):
		split_unlocked = v
		sibling_unlock_changed.emit()

var construct_overdrive_unlocked: bool = false:
	set(v):
		construct_overdrive_unlocked = v
		sibling_unlock_changed.emit()

var campaign_complete: bool = false

var active_rule: String = "standard":
	set(v):
		if v in ["standard", "ricochet", "afterimage", "split"]:
			active_rule = v
			rule_changed.emit(v)

var mode: String = "hybrid":
	set(v):
		if v == "hybrid" or v == "raw":
			mode = v
			mode_changed.emit(v)

var assist: String = "high"
var deadzone: float = 0.30
var reduce_flashes: bool = false
var reduce_shake: bool = false
var haptics_enabled: bool = true
var infinite_energy: bool = false
var sfx_volume: float = 0.80
var music_volume: float = 0.45

# Phase 6 Replay Modes & Persistent Records
var run_mode: String = "story" # "story" | "time_attack" | "style_trial" | "boss_rush" | "challenge"
var best_times: Dictionary = {}
var best_style_scores: Dictionary = {}
var best_ranks: Dictionary = {}

const RANK_ORDER := {"C": 1, "B": 2, "A": 3, "S": 4}

# Telemetry counters
var total_casts: int = 0
var fresh_casts: int = 0
var repeat_casts: int = 0
var parries_landed: int = 0
var shape_casts: Dictionary = {}

func get_unlocked_rules() -> Array[String]:
	var rules: Array[String] = ["standard"]
	if ricochet_unlocked:
		rules.append("ricochet")
	if afterimage_unlocked:
		rules.append("afterimage")
	if split_unlocked:
		rules.append("split")
	return rules

func cycle_rule(dir: int) -> String:
	var rules := get_unlocked_rules()
	if rules.size() <= 1:
		active_rule = "standard"
		return active_rule
	var idx := rules.find(active_rule)
	if idx < 0:
		idx = 0
	active_rule = rules[(idx + dir + rules.size()) % rules.size()]
	return active_rule

func all_siblings_reconciled() -> bool:
	return ricochet_unlocked and afterimage_unlocked and split_unlocked and construct_overdrive_unlocked

func unlock_all_for_lab() -> void:
	ricochet_unlocked = true
	afterimage_unlocked = true
	split_unlocked = true
	construct_overdrive_unlocked = true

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

func record_run_result(stage_key: String, elapsed: float, style_score: int, rank: String, p_mode: String = "") -> Dictionary:
	var mode_key := p_mode if p_mode != "" else run_mode
	if mode_key == "story" or infinite_energy:
		return {"new_best_time": false, "new_best_score": false, "recorded": false}
	var rec_key := "%s:%s" % [mode_key, stage_key]
	var new_time := false
	var new_score := false
	if elapsed > 0.0:
		if not best_times.has(rec_key) or elapsed < float(best_times[rec_key]):
			best_times[rec_key] = elapsed
			new_time = true
	if style_score > int(best_style_scores.get(rec_key, -1)):
		best_style_scores[rec_key] = style_score
		new_score = true
	var prev_rank := str(best_ranks.get(rec_key, ""))
	if int(RANK_ORDER.get(rank, 0)) > int(RANK_ORDER.get(prev_rank, 0)):
		best_ranks[rec_key] = rank
	return {"new_best_time": new_time, "new_best_score": new_score, "recorded": true}
