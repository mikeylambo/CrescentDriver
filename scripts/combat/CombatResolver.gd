class_name CombatResolver
extends RefCounted

## Pure-logic defense priority, Fresh Ink damage, contact-side shield check, and aerial boost refresh.

static func resolve_incoming_hit(
	hit_kind: String,
	shield_active: bool,
	guard_held: bool,
	guard_elapsed: float,
	iframes_active: bool,
	energy: float,
	cfg: Resource = null
) -> Dictionary:
	var parry_win: float = cfg.parry_window if cfg else 0.22
	var parry_gain: float = cfg.parry_energy_gain if cfg else 15.0
	var guard_cost: float = cfg.guard_block_cost if cfg else 8.0

	# 1. Timed Parry always takes top priority when freshly tapped
	if guard_held and guard_elapsed < parry_win:
		return {
			"outcome": "parry",
			"energy_delta": parry_gain,
			"reflect": hit_kind == "projectile",
			"stagger_attacker": hit_kind == "melee",
		}

	# 2. Active Pulse Ring shield absorbs for free AHEAD of sustained LT Guard
	if shield_active:
		return {
			"outcome": "ring_absorb",
			"energy_delta": 0.0,
			"reflect": false,
			"stagger_attacker": false,
		}

	# 3. Sustained LT Guard blocks for guard_block_cost energy
	if guard_held:
		if energy >= guard_cost:
			return {
				"outcome": "guard_block",
				"energy_delta": -guard_cost,
				"reflect": false,
				"stagger_attacker": false,
			}
		return {
			"outcome": "guard_break",
			"energy_delta": 0.0,
			"reflect": false,
			"stagger_attacker": false,
		}

	# 4. Boost startup i-frames
	if iframes_active:
		return {
			"outcome": "iframe",
			"energy_delta": 0.0,
			"reflect": false,
			"stagger_attacker": false,
		}

	return {
		"outcome": "damage",
		"energy_delta": 0.0,
		"reflect": false,
		"stagger_attacker": false,
	}

static func calc_attack_damage(base_damage: float, is_fresh: bool, cfg: Resource = null) -> int:
	var mult: float = (cfg.fresh_ink_mult if cfg else 1.25) if is_fresh else (cfg.repeat_mult if cfg else 1.0)
	return int(round(base_damage * mult))

static func is_blocked_by_directional_shield(impact_pos: Vector2, enemy_pos: Vector2, shield_dir_x: float) -> bool:
	if absf(shield_dir_x) < 0.01:
		return false
	var dx := impact_pos.x - enemy_pos.x
	return (dx * signf(shield_dir_x)) > 0.0

static func apply_air_boost_refresh(current_air_boosts: int, max_air_boosts: int = 2) -> int:
	return mini(current_air_boosts + 1, max_air_boosts)
