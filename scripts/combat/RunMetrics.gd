extends RefCounted

## Pure, deterministic Run Metrics & Style Rank engine for Time Attack, Style Trials, Boss Rush, and Challenge Rooms.

const PAR_TIMES := {
	"sunline": 95.0,
	"pendulum": 100.0,
	"canopy": 105.0,
	"keystone": 110.0,
	"skylight": 65.0,
	"boss_rush": 150.0,
	"challenge_rooms": 120.0,
}

var stage_key: String = "sunline"
var mode: String = "story"
var elapsed: float = 0.0
var damage_taken: int = 0
var fresh_casts: int = 0
var repeat_casts: int = 0
var raw_casts: int = 0
var parries: int = 0
var enemies_defeated: int = 0
var aerial_kos: int = 0
var shapes_used: Dictionary = {}
var running: bool = true

func reset(p_stage_key: String, p_mode: String = "story") -> void:
	stage_key = p_stage_key
	mode = p_mode
	elapsed = 0.0
	damage_taken = 0
	fresh_casts = 0
	repeat_casts = 0
	raw_casts = 0
	parries = 0
	enemies_defeated = 0
	aerial_kos = 0
	shapes_used.clear()
	running = true

func tick(delta: float) -> void:
	if running:
		elapsed += maxf(0.0, delta)

func record_cast(shape_data: Dictionary, is_fresh: bool) -> void:
	var stype := str(shape_data.get("type", "line"))
	shapes_used[stype] = int(shapes_used.get(stype, 0)) + 1
	if is_fresh:
		fresh_casts += 1
	else:
		repeat_casts += 1
	if bool(shape_data.get("is_raw", false)):
		raw_casts += 1

func record_parry() -> void:
	parries += 1

func record_damage(amount: int) -> void:
	damage_taken += maxi(0, amount)

func record_enemy_ko(was_aerial: bool = false) -> void:
	enemies_defeated += 1
	if was_aerial:
		aerial_kos += 1

func get_par_time() -> float:
	return float(PAR_TIMES.get(stage_key, 100.0))

func compute_style_score() -> int:
	var total_casts := fresh_casts + repeat_casts
	var fresh_ratio := float(fresh_casts) / float(maxi(1, total_casts))
	var variety_bonus := mini(5, shapes_used.size()) * 160
	var fresh_bonus := int(round(fresh_ratio * 900.0)) + fresh_casts * 55
	var raw_bonus := raw_casts * 85
	var parry_bonus := parries * 240
	var ko_bonus := enemies_defeated * 110 + aerial_kos * 95
	var par := get_par_time()
	var time_bonus := int(round(clampf((par - elapsed) * 14.0, 0.0, 900.0)))
	var damage_penalty := damage_taken * 9
	return maxi(0, 600 + variety_bonus + fresh_bonus + raw_bonus + parry_bonus + ko_bonus + time_bonus - damage_penalty)

func compute_rank() -> String:
	if mode == "time_attack":
		var par := get_par_time()
		if elapsed <= par:
			return "S"
		if elapsed <= par * 1.25:
			return "A"
		if elapsed <= par * 1.55:
			return "B"
		return "C"
	var score := compute_style_score()
	if score >= 2200:
		return "S"
	if score >= 1650:
		return "A"
	if score >= 1150:
		return "B"
	return "C"

static func format_time(sec: float) -> String:
	var total_cs := int(round(maxf(0.0, sec) * 100.0))
	@warning_ignore("integer_division")
	var mins := total_cs / 6000
	var rem_cs := total_cs % 6000
	@warning_ignore("integer_division")
	var secs := rem_cs / 100
	var cs := rem_cs % 100
	return "%02d:%02d.%02d" % [mins, secs, cs]

func get_hud_summary() -> String:
	if mode == "time_attack":
		return "TIME ATTACK · %s  (PAR %s)" % [format_time(elapsed), format_time(get_par_time())]
	if mode == "style_trial":
		return "STYLE TRIAL · %d PTS · RANK %s" % [compute_style_score(), compute_rank()]
	if mode == "boss_rush":
		return "BOSS RUSH · %s · %d PTS" % [format_time(elapsed), compute_style_score()]
	if mode == "challenge":
		return "CHALLENGE · %s · %d PTS" % [format_time(elapsed), compute_style_score()]
	return ""
