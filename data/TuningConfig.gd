class_name TuningConfig
extends Resource

## Canonical v0.5+ physics, energy, combat, and classifier constants.
## Scale: 100 reference px = 1.0 Godot meter.

@export_group("Movement")
@export var run_speed: float = 2.90
@export var guard_walk_speed: float = 1.20
@export var jump_velocity: float = 5.60
## 1.0 = fixed-height jump exactly like v0.5. Set < 1.0 for a variable (release-to-cut) jump.
@export var jump_cut_mult: float = 1.0
@export var gravity: float = 14.50
## v0.5 has no terminal velocity; 60 m/s is effectively uncapped at stage heights.
@export var max_fall_speed: float = 60.0
@export var coyote_time: float = 0.12
@export var jump_buffer: float = 0.12
@export var boost_buffer: float = 0.12
@export var drop_through_time: float = 0.32

@export_group("Boost")
@export var boost_speed: float = 7.50
@export var boost_time: float = 0.19
@export var boost_cooldown: float = 0.36
@export var carry_time: float = 0.15
@export var boost_iframes: float = 0.12
@export var air_boost_max: int = 2

@export_group("Defense")
@export var parry_window: float = 0.22
@export var parry_energy_gain: float = 15.0
@export var guard_block_cost: float = 8.0
@export var ring_shield_duration: float = 1.70
@export var guard_regen_lock: float = 0.50
## Length of the hit animation, during which he cannot boost or cast. Matches HeroRigSetup.FULL_SHOTS.
@export var flinch_time: float = 0.45
@export var hurt_invuln: float = 0.75

@export_group("Energy")
@export var max_energy: float = 100.0
@export var regen_rate: float = 18.0
@export var guard_regen_rate: float = 9.0

@export_group("Drawing & Combat")
@export var fresh_ink_mult: float = 1.25
@export var repeat_mult: float = 1.00
@export var line_cost: int = 12
@export var crescent_cost: int = 16
@export var bridge_cost: int = 20
@export var ring_cost: int = 25
@export var raw_cost_min: int = 9
@export var raw_cost_max: int = 60
@export var line_damage: int = 38
@export var crescent_damage: int = 52
## Reverse Crescent, per pass: it strikes on the way out and again on the way back.
@export var return_damage: int = 34
## Arc Bridge, dealt once to anything it rises through.
@export var bridge_damage: int = 38
@export var raw_damage_base: float = 18.0
@export var raw_damage_per_energy: float = 1.6
@export var ring_damage: int = 72
@export var line_speed: float = 6.50
@export var crescent_speed: float = 4.30
@export var return_speed: float = 5.40
@export var bridge_duration: float = 5.0
@export var pit_damage: int = 10

@export_group("Focus Drawing (experiment)")
## Game speed while drawing in Focus. The Pause menu offers 15 / 25 / 50 / 100 %.
@export var focus_time_scale: float = 0.25
## Longest Focus, real seconds. None at 100 % speed.
@export var focus_max_time: float = 0.80
## Game seconds until the next Focus. A parry refills it at once.
@export var focus_recharge: float = 3.0
## Hold R2 let go this soon (real seconds) with nothing drawn gives the charge back.
@export var focus_refund_time: float = 0.20
@export var focus_ease_in: float = 0.05
@export var focus_ease_out: float = 0.10
## Afterimage and Split work on every shot in the Focus schemes, not only on Fresh Ink.
@export var focus_rules_on_repeats: bool = true
