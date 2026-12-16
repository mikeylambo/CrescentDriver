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
	blocked_hit.connect(_on_blocked)

func _build_mesh() -> void:
	pass

## Hit reaction (every enemy and boss): white flash on all meshes + squash, so a hit reads on the
## body, not just in the damage number. Tweens run in game time, so they hold through hit-stop.
static var _flash_mat: StandardMaterial3D = null
var _react_tw: Tween = null

func _hit_react(impact_pos: Vector2, damage: int) -> void:
	if not is_inside_tree():
		return
	if _flash_mat == null:
		_flash_mat = StandardMaterial3D.new()
		_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flash_mat.albedo_color = Color(1, 1, 1, 0.0)
	var meshes := find_children("*", "MeshInstance3D", true, false)
	var mat := _flash_mat.duplicate() as StandardMaterial3D
	for m in meshes:
		(m as MeshInstance3D).material_overlay = mat
	var strength := clampf(float(damage) / 30.0, 0.5, 1.4)
	if _react_tw != null and _react_tw.is_valid():
		_react_tw.kill()
		scale = Vector3.ONE
	_react_tw = create_tween().set_parallel()
	mat.albedo_color.a = 0.85
	_react_tw.tween_property(mat, "albedo_color:a", 0.0, 0.12)
	var push := signf(global_position.x - impact_pos.x)
	scale = Vector3(1.0 + 0.16 * strength, 1.0 - 0.14 * strength, 1.0)
	_react_tw.tween_property(self, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_react_tw.chain().tween_callback(func():
		for m in meshes:
			if is_instance_valid(m) and (m as MeshInstance3D).material_overlay == mat:
				(m as MeshInstance3D).material_overlay = null)
	if push != 0.0:
		rotation.z = -push * 0.12 * strength
		_react_tw.parallel().tween_property(self, "rotation:z", 0.0, 0.16)

## Shield block: visible + audible "clank" so the contact-side rule is readable.
func _on_blocked(impact_pos: Vector2) -> void:
	var jm := get_node_or_null("/root/JuiceManager") if is_inside_tree() else null
	if jm != null and jm.has_method("on_block"):
		jm.on_block(Vector3(impact_pos.x, impact_pos.y, 0.0))

func take_hit(damage: int, impact_pos: Vector2, knockback: float = 0.0, is_radial: bool = false) -> bool:
	if hp <= 0:
		return false
	var my_pos := Vector2(global_position.x, global_position.y) if is_inside_tree() else Vector2(position.x, position.y)
	if not is_radial and CombatResolverScript.is_blocked_by_directional_shield(impact_pos, my_pos, shield_dir_x):
		blocked_hit.emit(impact_pos)
		return false
	hp = maxi(0, hp - damage)
	_hit_react(impact_pos, damage)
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
