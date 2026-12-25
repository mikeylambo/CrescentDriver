extends Node

## Pillar 9 — SaveManager v4: 3 Save Slots, Difficulty Presets, Accessibility, Custom Keybinds, & Legacy Migration.

const UnlocksScript := preload("res://data/Unlocks.gd")
const GhostRunScript := preload("res://scripts/stages/GhostRun.gd")
const DEFAULT_SAVE_PATH := "user://save.json"
const SCHEMA_VERSION := 4

func get_slot_path(slot: int) -> String:
	return "user://save_slot_%d.json" % clampi(slot, 1, 3)

func save_slot(state: Object, slot: int = -1) -> bool:
	var target_slot: int = slot if slot >= 1 and slot <= 3 else (int(state.active_slot) if "active_slot" in state else 1)
	if "active_slot" in state:
		state.active_slot = target_slot
	return save_state(state, get_slot_path(target_slot))

func load_slot(state: Object, slot: int = 1) -> bool:
	var clamped := clampi(slot, 1, 3)
	if "active_slot" in state:
		state.active_slot = clamped
	var path := get_slot_path(clamped)
	if FileAccess.file_exists(path):
		return load_state(state, path)
	if clamped == 1 and FileAccess.file_exists(DEFAULT_SAVE_PATH):
		var ok := load_state(state, DEFAULT_SAVE_PATH)
		if ok:
			save_state(state, path)
		return ok
	if state.has_method("reset_progress_for_new_game"):
		state.reset_progress_for_new_game()
	return false

func delete_slot(slot: int) -> bool:
	GhostRunScript.delete_slot(slot)
	var path := get_slot_path(slot)
	if FileAccess.file_exists(path):
		return DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK
	return false

func get_slot_summary(slot: int) -> Dictionary:
	var path := get_slot_path(slot)
	if not FileAccess.file_exists(path) and slot == 1 and FileAccess.file_exists(DEFAULT_SAVE_PATH):
		path = DEFAULT_SAVE_PATH
	if not FileAccess.file_exists(path):
		return {"exists": false, "siblings": 0, "campaign_complete": false, "difficulty": "standard"}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"exists": false, "siblings": 0, "campaign_complete": false, "difficulty": "standard"}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"exists": false, "siblings": 0, "campaign_complete": false, "difficulty": "standard"}
	var sibs := 0
	if bool(parsed.get("ricochet_unlocked", false)): sibs += 1
	if bool(parsed.get("afterimage_unlocked", false)): sibs += 1
	if bool(parsed.get("split_unlocked", false)): sibs += 1
	if bool(parsed.get("construct_overdrive_unlocked", false)): sibs += 1
	return {
		"exists": true,
		"siblings": sibs,
		"campaign_complete": bool(parsed.get("campaign_complete", false)),
		"difficulty": str(parsed.get("difficulty", "standard")),
	}

func save_state(state: Object, path: String = "") -> bool:
	var target := path if path != "" else get_slot_path(int(state.active_slot) if "active_slot" in state else 1)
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
		"draw_scheme": str(state.draw_scheme) if "draw_scheme" in state else "classic",
		"focus_time_scale": float(state.focus_time_scale) if "focus_time_scale" in state else 0.25,
		"reduce_flashes": bool(state.reduce_flashes),
		"reduce_shake": bool(state.reduce_shake),
		"calm_backdrop": bool(state.calm_backdrop),
		"taught": state.taught.duplicate() if "taught" in state else {},
		"haptics_enabled": bool(state.haptics_enabled),
		"infinite_energy": bool(state.infinite_energy),
		"colorblind_shapes": bool(state.colorblind_shapes) if "colorblind_shapes" in state else false,
		"high_contrast": bool(state.high_contrast) if "high_contrast" in state else false,
		"show_ghost": bool(state.show_ghost) if "show_ghost" in state else true,
		"prism_shards": state.prism_shards.keys() if "prism_shards" in state else [],
		"active_suit": str(state.active_suit) if "active_suit" in state else "original",
		"difficulty": str(state.difficulty) if "difficulty" in state else "standard",
		"custom_keybinds": state.custom_keybinds.duplicate(true) if "custom_keybinds" in state else {},
		"custom_padbinds": state.custom_padbinds.duplicate(true) if "custom_padbinds" in state else {},
		"sfx_volume": float(state.sfx_volume),
		"music_volume": float(state.music_volume),
		"best_times": state.best_times.duplicate(true) if "best_times" in state else {},
		"best_style_scores": state.best_style_scores.duplicate(true) if "best_style_scores" in state else {},
		"best_ranks": state.best_ranks.duplicate(true) if "best_ranks" in state else {},
	}
	var f := FileAccess.open(target, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	return true

func _safe_float(dict: Dictionary, key: String, fallback: float) -> float:
	var v = dict.get(key, fallback)
	return float(v) if typeof(v) in [TYPE_FLOAT, TYPE_INT] else fallback

func load_state(state: Object, path: String = "") -> bool:
	var target := path if path != "" else get_slot_path(int(state.active_slot) if "active_slot" in state else 1)
	if not FileAccess.file_exists(target):
		return false
	var f := FileAccess.open(target, FileAccess.READ)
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
	var d := str(parsed.get("difficulty", "standard"))
	if state.has_method("set_difficulty"):
		state.set_difficulty(d)
	var m := str(parsed.get("mode", "hybrid"))
	if (m == "hybrid" or m == "raw") and d != "raw_master":
		state.mode = m
	var a := str(parsed.get("assist", "high"))
	if a in ["high", "mid", "low"]:
		state.assist = a
	state.deadzone = clampf(_safe_float(parsed, "deadzone", 0.30), 0.15, 0.55)
	if "draw_scheme" in state:
		var scheme := str(parsed.get("draw_scheme", state.DEFAULT_SCHEME))
		state.draw_scheme = scheme if scheme in state.MENU_SCHEMES else state.DEFAULT_SCHEME
		state.focus_time_scale = 0.25   # the setter ignores anything that is not a real option
		state.focus_time_scale = _safe_float(parsed, "focus_time_scale", 0.25)
	state.reduce_flashes = bool(parsed.get("reduce_flashes", false))
	state.reduce_shake = bool(parsed.get("reduce_shake", false))
	state.calm_backdrop = bool(parsed.get("calm_backdrop", true))
	if "taught" in state:
		var tv: Variant = parsed.get("taught", {})
		state.taught = tv if tv is Dictionary else {}
	state.haptics_enabled = bool(parsed.get("haptics_enabled", true))
	state.infinite_energy = bool(parsed.get("infinite_energy", false))
	if "colorblind_shapes" in state:
		state.colorblind_shapes = bool(parsed.get("colorblind_shapes", false))
	if "high_contrast" in state:
		state.high_contrast = bool(parsed.get("high_contrast", false))
	if "show_ghost" in state:
		state.show_ghost = bool(parsed.get("show_ghost", true))
	if "prism_shards" in state:
		state.prism_shards = {}
		var ps = parsed.get("prism_shards", [])
		if typeof(ps) == TYPE_ARRAY:
			for id in ps:
				if UnlocksScript.is_shard_id(str(id)):
					state.prism_shards[str(id)] = true
	if "active_suit" in state:
		var suit := str(parsed.get("active_suit", "original"))
		state.active_suit = suit if UnlocksScript.suit_unlocked(suit, state.prism_shards.size()) else "original"
	if "custom_keybinds" in state:
		var kb = parsed.get("custom_keybinds", {})
		state.custom_keybinds = kb.duplicate(true) if typeof(kb) == TYPE_DICTIONARY else {}
		if state.has_method("apply_custom_keybinds"):
			state.apply_custom_keybinds()
	if "custom_padbinds" in state:
		var pb = parsed.get("custom_padbinds", {})
		state.custom_padbinds = {}
		if typeof(pb) == TYPE_DICTIONARY:
			for k in pb:
				state.custom_padbinds[str(k)] = int(pb[k])  # JSON numbers load as floats
		if state.has_method("apply_custom_padbinds"):
			state.apply_custom_padbinds()
	state.sfx_volume = clampf(_safe_float(parsed, "sfx_volume", 0.80), 0.0, 1.0)
	state.music_volume = clampf(_safe_float(parsed, "music_volume", 0.45), 0.0, 1.0)
	state.best_times = parsed.get("best_times", {}).duplicate(true) if typeof(parsed.get("best_times", null)) == TYPE_DICTIONARY else {}
	state.best_style_scores = parsed.get("best_style_scores", {}).duplicate(true) if typeof(parsed.get("best_style_scores", null)) == TYPE_DICTIONARY else {}
	state.best_ranks = parsed.get("best_ranks", {}).duplicate(true) if typeof(parsed.get("best_ranks", null)) == TYPE_DICTIONARY else {}
	return true
