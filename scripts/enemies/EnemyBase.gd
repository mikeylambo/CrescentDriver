extends Node3D

## Base class for Sunline Skyway physical-problem enemies (no arbitrary damage multipliers).

const CombatResolverScript = preload("res://scripts/combat/CombatResolver.gd")
const HeroRigScript = preload("res://scripts/visual/HeroRigSetup.gd")
const EnemyProjectileScript = preload("res://scripts/enemies/EnemyProjectile.gd")

signal defeated(enemy: Node)
signal blocked_hit(impact_pos: Vector2)
## Emitted on every shot (drives attack animation on rigged bodies).
signal attacked(dir: Vector2)

@export var max_hp: int = 80
@export var hit_radius: float = 0.35
@export var shield_dir_x: float = 0.0
@export var is_aerial: bool = false
@export var contact_damage: int = 12

var hp: int = 80
var knockback_vx: float = 0.0
var stagger_timer: float = 0.0
var home_pos: Vector3 = Vector3.ZERO

func _ready() -> void:
	hp = max_hp
	home_pos = global_position
	add_to_group("enemies")
	_build_mesh()

func _build_mesh() -> void:
	pass

func take_hit(damage: int, impact_pos: Vector2, knockback: float = 0.0, is_radial: bool = false) -> bool:
	if hp <= 0:
		return false
	var my_pos := Vector2(global_position.x, global_position.y) if is_inside_tree() else Vector2(position.x, position.y)
	if not is_radial and CombatResolverScript.is_blocked_by_directional_shield(impact_pos, my_pos, shield_dir_x):
		blocked_hit.emit(impact_pos)
		return false
	hp = maxi(0, hp - damage)
	if knockback > 0.0:
		var push_dir := signf(my_pos.x - impact_pos.x)
		if push_dir == 0.0:
			push_dir = 1.0
		knockback_vx = push_dir * knockback
	if hp <= 0:
		defeated.emit(self)
		if is_inside_tree():
			queue_free()
		return true
	return false

func on_parried(player_pos: Vector3) -> void:
	stagger_timer = 0.65
	var push_dir := signf(global_position.x - player_pos.x)
	if push_dir == 0.0:
		push_dir = 1.0
	knockback_vx = push_dir * 4.5

func _find_player() -> Node3D:
	if not is_inside_tree():
		return null
	var players := get_tree().get_nodes_in_group("player")
	return players[0] if players.size() > 0 else null

func _fire_projectile(dir: Vector2, speed: float = 2.4, dmg: int = 12, color: Color = Color(1.0, 0.56, 0.50)) -> void:
	if not is_inside_tree() or get_parent() == null:
		return
	attacked.emit(dir)
	var proj := EnemyProjectileScript.new()
	proj.setup(dir, speed, dmg, color)
	get_parent().add_child(proj)
	proj.global_position = global_position
