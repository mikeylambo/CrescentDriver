extends Node3D

## Base class for Sunline Skyway physical-problem enemies (no arbitrary damage multipliers).

const CombatResolverScript = preload("res://scripts/combat/CombatResolver.gd")
const HeroRigScript = preload("res://scripts/visual/HeroRigSetup.gd")
const HighContrastScript = preload("res://scripts/visual/HighContrast.gd")
const SpawnPortalScript = preload("res://scripts/visual/SpawnPortal.gd")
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

const SPAWN_WARNING := 0.6   # GDD §19: every spawn telegraphs this long
const SPAWN_CLEARANCE := 1.2 # and never lands on top of the player
const ARENA_HALF_X := 6.5
const TOUCH_DAMAGE := 10     # one Integrity pip
var arriving := false        # true while only the ring marker is showing: harmless and unhittable
var _arrive_t := 0.0
var _arrive_hidden: Array[Node3D] = []
var _portal: Node3D = null

func _ready() -> void:
	hp = max_hp
	home_pos = global_position
	add_to_group("enemies")
	_build_mesh()
	blocked_hit.connect(_on_blocked)
	if not arriving:
		set_process(false)
	if HighContrastScript.is_on(self):
		apply_high_contrast(true)

func apply_high_contrast(on: bool) -> void:
	HighContrastScript.apply(self, on)

## Show a ring marker for SPAWN_WARNING seconds, then appear. Call right after adding to the tree.
func arrive(delay: float = SPAWN_WARNING) -> void:
	if not is_inside_tree() or arriving:
		return
	arriving = true
	_arrive_t = delay
	var p := _find_player()
	if p != null and Vector2(global_position.x - p.global_position.x, global_position.y - (p.global_position.y + 0.46)).length() < SPAWN_CLEARANCE:
		var side := 1.0 if global_position.x >= p.global_position.x else -1.0
		if absf(p.global_position.x + side * SPAWN_CLEARANCE) > ARENA_HALF_X:
			side = -side
		global_position.x = p.global_position.x + side * SPAWN_CLEARANCE
		home_pos = global_position
	for c in get_children():
		if c is Node3D and (c as Node3D).visible:
			(c as Node3D).visible = false
			_arrive_hidden.append(c)
	_portal = SpawnPortalScript.new()
	add_child(_portal)
	_portal.setup(hit_radius)
	set_physics_process(false)
	set_process(true)

func _process(delta: float) -> void:
	if not arriving:
		return
	_arrive_t -= delta
	if _portal != null:
		_portal.set_progress(clampf(1.0 - _arrive_t / SPAWN_WARNING, 0.0, 1.0))
	if _arrive_t <= 0.0:
		_finish_arrival()

func _finish_arrival() -> void:
	arriving = false
	set_process(false)
	set_physics_process(true)
	for c in _arrive_hidden:
		if is_instance_valid(c):
			c.visible = true
	_arrive_hidden.clear()
	if _portal != null:
		_portal.queue_free()
		_portal = null
	scale = Vector3(0.3, 1.5, 1.0)
	_react_tw = create_tween()
	_react_tw.tween_property(self, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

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
	if hp <= 0 or arriving:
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

## Every enemy body is solid: touching it hurts and shoves Crescent back out the way he came.
## Boosting passes through, so flanking stays free. (Chasers and Swarmlets hit in their own chase code.)
func _touch_player() -> void:
	var p := _find_player()
	if p == null or stagger_timer > 0.0 or p.dash_timer > 0.0 or p.carry_timer > 0.0:
		return
	var d := Vector2(p.global_position.x - global_position.x, p.global_position.y + 0.46 - global_position.y)
	if absf(d.x) > hit_radius + 0.08 or absf(d.y) > hit_radius + 0.38:
		return
	var outcome := str(p.receive_hit("melee", TOUCH_DAMAGE, self).get("outcome", "damage"))
	if outcome in ["parry", "iframe", "ring_absorb"]:
		return
	var side: float = signf(d.x) if d.x != 0.0 else -p.facing
	p.apply_external_knockback(side * 4.2, 1.6 if outcome in ["damage", "guard_break"] else 0.0, 0.18)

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
