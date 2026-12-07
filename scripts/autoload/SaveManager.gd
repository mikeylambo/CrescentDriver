extends Node

const DEFAULT_SAVE_PATH := "user://save.json"
const SCHEMA_VERSION := 3

func save_state(state: Object, path: String = DEFAULT_SAVE_PATH) -> bool:
	var payload := {
		"version": SCHEMA_VERSION,
		"ricochet_unlocked": bool(state.ricochet_unlocked),
		"afterimage_unlocked": bool(state.afterimage_unlocked),
		"split_unlocked": bool(state.split_unlocked),
		"construct_overdrive_unlocked": bool(state.construct_overdrive_unlocked),
		"campaign_complete": bool(state.campaign_complete),
		"active_rule": str(state.active_rule),
		"mode": str(state.mode),
		"assist": str(state.assist),
		"deadzone": float(state.deadzone),
		"reduce_flashes": bool(state.reduce_flashes),
		"reduce_shake": bool(state.reduce_shake),
		"haptics_enabled": bool(state.haptics_enabled),
		"infinite_energy": bool(state.infinite_energy),
		"sfx_volume": float(state.sfx_volume),
		"music_volume": float(state.music_volume),
		"best_times": state.best_times.duplicate(true) if "best_times" in state else {},
		"best_style_scores": state.best_style_scores.duplicate(true) if "best_style_scores" in state else {},
		"best_ranks": state.best_ranks.duplicate(true) if "best_ranks" in state else {},
	}
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	return true

func _safe_float(dict: Dictionary, key: String, fallback: float) -> float:
	var v = dict.get(key, fallback)
	return float(v) if typeof(v) in [TYPE_FLOAT, TYPE_INT] else fallback

func load_state(state: Object, path: String = DEFAULT_SAVE_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var raw := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	state.ricochet_unlocked = bool(parsed.get("ricochet_unlocked", false))
	state.afterimage_unlocked = bool(parsed.get("afterimage_unlocked", false))
	state.split_unlocked = bool(parsed.get("split_unlocked", false))
	state.construct_overdrive_unlocked = bool(parsed.get("construct_overdrive_unlocked", false))
	state.campaign_complete = bool(parsed.get("campaign_complete", false))
	var r := str(parsed.get("active_rule", "standard"))
	if r in ["standard", "ricochet", "afterimage", "split"]:
		state.active_rule = r
	var m := str(parsed.get("mode", "hybrid"))
	if m == "hybrid" or m == "raw":
		state.mode = m
	var a := str(parsed.get("assist", "high"))
	if a in ["high", "mid", "low"]:
		state.assist = a
	state.deadzone = clampf(_safe_float(parsed, "deadzone", 0.30), 0.15, 0.55)
	state.reduce_flashes = bool(parsed.get("reduce_flashes", false))
	state.reduce_shake = bool(parsed.get("reduce_shake", false))
	state.haptics_enabled = bool(parsed.get("haptics_enabled", true))
	state.infinite_energy = bool(parsed.get("infinite_energy", false))
	state.sfx_volume = clampf(_safe_float(parsed, "sfx_volume", 0.80), 0.0, 1.0)
	state.music_volume = clampf(_safe_float(parsed, "music_volume", 0.45), 0.0, 1.0)
	state.best_times = parsed.get("best_times", {}).duplicate(true) if typeof(parsed.get("best_times", null)) == TYPE_DICTIONARY else {}
	state.best_style_scores = parsed.get("best_style_scores", {}).duplicate(true) if typeof(parsed.get("best_style_scores", null)) == TYPE_DICTIONARY else {}
	state.best_ranks = parsed.get("best_ranks", {}).duplicate(true) if typeof(parsed.get("best_ranks", null)) == TYPE_DICTIONARY else {}
	return true
