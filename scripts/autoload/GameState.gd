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

## EXPERIMENT (DECISIONS.md 2026-12-24): how shapes are drawn and fired.
## classic = draw in real time, release fires. focus_* = time slows to draw, the shape is kept, R2 fires it.
const DRAW_SCHEMES := ["classic", "focus_hold", "focus_click"]
const FOCUS_SPEEDS := [0.15, 0.25, 0.50, 1.0]
const DEFAULT_SCHEME := "focus_hold"
## What Pause offers. focus_click lost the first playtest and is kept for the gates only.
const MENU_SCHEMES := ["focus_hold", "classic"]
var draw_scheme: String = DEFAULT_SCHEME:
	set(v):
		if v in DRAW_SCHEMES:
			draw_scheme = v
var focus_time_scale: float = preload("res://data/TuningConfig.tres").focus_time_scale:
	set(v):
		if FOCUS_SPEEDS.any(func(s): return is_equal_approx(s, v)):
			focus_time_scale = v

## The scheme in force. Time Attack stays Classic so its records and ghosts stay comparable.
func active_scheme() -> String:
	return "classic" if run_mode == "time_attack" else draw_scheme

## Focus schemes add L1 as a second jump button, unless the player gave L1 or jump another job.
func l1_jumps() -> bool:
	if active_scheme() == "classic" or custom_padbinds.has("jump"):
		return false
	return not PAD_REMAPPABLE.any(func(a): return pad_button_for(a) == JOY_BUTTON_LEFT_SHOULDER)

var assist: String = "high"
var deadzone: float = 0.30
var reduce_flashes: bool = false
var reduce_shake: bool = false
var haptics_enabled: bool = true
var infinite_energy: bool = false
var colorblind_shapes: bool = false
var high_contrast: bool = false:  # bright outline on enemies, bosses and their shots
	set(v):
		high_contrast = v
		if is_inside_tree():
			for g in ["enemies", "enemy_projectiles"]:
				get_tree().call_group(g, "apply_high_contrast", v)
var show_ghost: bool = true  # Time Attack: race your best run
var taught: Dictionary = {}  # first-time button prompts already learned (ButtonPrompts)
var calm_backdrop: bool = true  # backdrop desaturate/dim so the play layer reads first
var sfx_volume: float = 0.80
var music_volume: float = 0.45

# Pillar 9: Save Slots, Difficulty Presets & Custom Keybinds
var active_slot: int = 1
var difficulty: String = "standard" # "story" | "standard" | "driven" | "raw_master"
var custom_keybinds: Dictionary = {}
## Pad remapping: action -> JoyButton index. Sticks and the R2 draw trigger stay fixed.
const PAD_REMAPPABLE := ["jump", "boost", "guard", "cancel_draw", "construct_modifier", "rule_prev", "rule_next", "toggle_mode"]
var custom_padbinds: Dictionary = {}
var _default_pad_events: Dictionary = {}

const DEFAULT_KEYBINDS := {
	"jump": KEY_SPACE,
	"boost": KEY_SHIFT,
	"guard": KEY_Q,
	"draw_trigger": KEY_E,
	"construct_modifier": KEY_F,
}

# Phase 6 Replay Modes & Persistent Records
var run_mode: String = "story" # "story" | "time_attack" | "style_trial" | "boss_rush" | "challenge"
var best_times: Dictionary = {}
var best_style_scores: Dictionary = {}
var best_ranks: Dictionary = {}

# Collection: hidden Prism Shards ("district:index" -> true) and the suit Crescent wears.
const UnlocksScript := preload("res://data/Unlocks.gd")
var prism_shards: Dictionary = {}
var active_suit: String = "original"

func shard_count(district: String = "") -> int:
	if district == "":
		return prism_shards.size()
	var n := 0
	for id in prism_shards:
		if str(id).begins_with(district + ":"):
			n += 1
	return n

## Marks a shard found. Returns the names of anything it just unlocked.
func collect_shard(id: String) -> Array[String]:
	if prism_shards.has(id) or not UnlocksScript.is_shard_id(id):
		return []
	prism_shards[id] = true
	return UnlocksScript.unlocked_at(prism_shards.size())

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
	if difficulty == "raw_master":
		mode = "raw"
		return mode
	mode = "raw" if mode == "hybrid" else "hybrid"
	return mode

func set_difficulty(diff: String) -> void:
	if diff in ["story", "standard", "driven", "raw_master"]:
		difficulty = diff
		if difficulty == "raw_master":
			mode = "raw"

func get_damage_taken_mult() -> float:
	match difficulty:
		"story":
			return 0.65
		"driven":
			return 1.35
		"raw_master":
			return 1.50
		_:
			return 1.0

func get_energy_regen_mult() -> float:
	match difficulty:
		"story":
			return 1.25
		"driven":
			return 0.95
		"raw_master":
			return 1.05
		_:
			return 1.0

func rebind_action_key(action_name: String, keycode: int) -> bool:
	if not DEFAULT_KEYBINDS.has(action_name) or keycode <= 0:
		return false
	custom_keybinds[action_name] = keycode
	apply_custom_keybinds()
	return true

func _snapshot_default_pad() -> void:
	if not _default_pad_events.is_empty():
		return
	for a in PAD_REMAPPABLE:
		if not InputMap.has_action(a):
			continue
		var evs: Array = []
		for ev in InputMap.action_get_events(a):
			if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				evs.append(ev.duplicate())
		_default_pad_events[a] = evs

## Current pad button for an action (-1 if it is on a trigger/axis by default).
func pad_button_for(action_name: String) -> int:
	if custom_padbinds.has(action_name):
		return int(custom_padbinds[action_name])
	_snapshot_default_pad()
	for ev in _default_pad_events.get(action_name, []):
		if ev is InputEventJoypadButton:
			return (ev as InputEventJoypadButton).button_index
	return -1

## Binds a pad button; an action already on that button takes this action's old one (swap).
func rebind_action_pad(action_name: String, button: int) -> bool:
	if not action_name in PAD_REMAPPABLE or button < 0:
		return false
	_snapshot_default_pad()
	var old := pad_button_for(action_name)
	for other in PAD_REMAPPABLE:
		if other != action_name and pad_button_for(other) == button:
			if old >= 0:
				custom_padbinds[other] = old
			else:
				custom_padbinds.erase(other)
	custom_padbinds[action_name] = button
	apply_custom_padbinds()
	return true

func reset_padbinds() -> void:
	custom_padbinds.clear()
	apply_custom_padbinds()

func apply_custom_padbinds() -> void:
	_snapshot_default_pad()
	for a in PAD_REMAPPABLE:
		if not InputMap.has_action(a):
			continue
		for ev in InputMap.action_get_events(a):
			if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				InputMap.action_erase_event(a, ev)
		if custom_padbinds.has(a):
			var jb := InputEventJoypadButton.new()
			jb.button_index = int(custom_padbinds[a]) as JoyButton
			jb.device = -1
			InputMap.action_add_event(a, jb)
		else:
			for ev in _default_pad_events.get(a, []):
				InputMap.action_add_event(a, ev.duplicate())

func reset_keybinds() -> void:
	custom_keybinds.clear()
	apply_custom_keybinds()

func apply_custom_keybinds() -> void:
	for action_name in DEFAULT_KEYBINDS.keys():
		if not InputMap.has_action(action_name):
			continue
		var target_key: int = int(custom_keybinds.get(action_name, DEFAULT_KEYBINDS[action_name]))
		var existing := InputMap.action_get_events(action_name)
		var kept: Array[InputEvent] = []
		for ev in existing:
			if not (ev is InputEventKey):
				kept.append(ev)
		InputMap.action_erase_events(action_name)
		var kev := InputEventKey.new()
		kev.keycode = target_key
		kev.physical_keycode = target_key
		InputMap.action_add_event(action_name, kev)
		for ev in kept:
			InputMap.action_add_event(action_name, ev)

func reset_progress_for_new_game() -> void:
	ricochet_unlocked = false
	afterimage_unlocked = false
	split_unlocked = false
	construct_overdrive_unlocked = false
	campaign_complete = false
	active_rule = "standard"
	best_times.clear()
	best_style_scores.clear()
	best_ranks.clear()
	prism_shards.clear()
	active_suit = "original"
	reset_telemetry()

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
