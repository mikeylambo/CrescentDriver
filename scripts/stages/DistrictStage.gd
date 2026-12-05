extends Node3D

## Generic 4-sector District controller for Districts 2–4 (Pendulum Works, Canopy Terraces, Keystone Heights).

const ChaserScript = preload("res://scripts/enemies/EnemyChaser.gd")
const ShieldbearerScript = preload("res://scripts/enemies/EnemyShieldbearer.gd")
const GliderScript = preload("res://scripts/enemies/EnemyGlider.gd")
const LancerScript = preload("res://scripts/enemies/EnemyLancer.gd")
const SwarmletScript = preload("res://scripts/enemies/EnemySwarmlet.gd")
const TetherScript = preload("res://scripts/enemies/EnemyTether.gd")
const BumperScript = preload("res://scripts/enemies/EnemyBumper.gd")
const DrafterScript = preload("res://scripts/enemies/EnemyDrafter.gd")
const PatternTrackerScript = preload("res://scripts/boss/PatternTracker.gd")

const ZipporaScene = preload("res://scenes/boss/ZipporaBoss.tscn")
const HectorScene = preload("res://scenes/boss/HectorBoss.tscn")
const TyraScene = preload("res://scenes/boss/TyraBoss.tscn")

@export var district_id: String = "pendulum" # "pendulum" | "canopy" | "keystone"

var current_sector: int = 0
var sector_cleared: bool = false
var pit_y: float = -3.5
var _active_entities: Node3D = null
var _pattern_tracker = PatternTrackerScript.new()

@onready var player: Node3D = $CrescentPlayer
@onready var hud: CanvasLayer = $GameHUD
@onready var victory_overlay: CanvasLayer = $VictoryOverlay
@onready var camera: Camera3D = $Camera3D

func _ready() -> void:
	_active_entities = Node3D.new()
	_active_entities.name = "ActiveEntities"
	add_child(_active_entities)
	if hud != null and player != null:
		hud.bind_player(player)
	if player != null:
		if player.has_signal("player_defeated"):
			player.player_defeated.connect(_on_player_defeated)
		if player.has_signal("cast_executed"):
			player.cast_executed.connect(func(shape: Dictionary, _f: bool): _pattern_tracker.record_cast(str(shape.get("type", "line")), int(shape.get("cost", 12))))
		if player.has_signal("boost_started"):
			player.boost_started.connect(func(_d: Vector2):
				if not player.is_on_floor():
					_pattern_tracker.record_air_boost()
			)
		if player.has_signal("guard_blocked"):
			player.guard_blocked.connect(func(): _pattern_tracker.record_guard_block())
	if victory_overlay != null:
		victory_overlay.visible = false
	load_sector(0)

func clear_transient_entities() -> void:
	if is_inside_tree():
		for node in get_tree().get_nodes_in_group("transient_entities"):
			if is_instance_valid(node):
				node.queue_free()

func load_sector(index: int) -> void:
	current_sector = clampi(index, 0, 3)
	sector_cleared = false
	clear_transient_entities()
	if _active_entities == null:
		_active_entities = get_node_or_null("ActiveEntities")
		if _active_entities == null:
			_active_entities = Node3D.new()
			_active_entities.name = "ActiveEntities"
			add_child(_active_entities)
	for child in _active_entities.get_children():
		child.queue_free()

	if victory_overlay == null:
		victory_overlay = get_node_or_null("VictoryOverlay")
	if hud == null:
		hud = get_node_or_null("GameHUD")
	if player == null:
		player = get_node_or_null("CrescentPlayer")

	var main_deck := get_node_or_null("MainDeck") as StaticBody3D
	if main_deck != null:
		var open_pit := (current_sector == 2)
		main_deck.visible = not open_pit
		var col := main_deck.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if col != null:
			col.disabled = open_pit

	if victory_overlay != null:
		victory_overlay.visible = false
	if hud != null and hud.has_method("hide_boss"):
		hud.hide_boss()
	if player != null and player.has_method("reset_for_sector"):
		player.set_physics_process(true)
		var spawn := Vector3(-5.8, 0.25, 0.0) if current_sector == 2 else Vector3(-4.8, 0.25, 0.0)
		player.reset_for_sector(spawn)

	_spawn_sector_content()

func _spawn_sector_content() -> void:
	match current_sector:
		0:
			if district_id == "pendulum":
				_spawn_enemy(SwarmletScript, Vector3(0.5, 2.2, 0.0))
				_spawn_enemy(SwarmletScript, Vector3(1.5, 2.6, 0.0))
				_spawn_enemy(BumperScript, Vector3(3.4, 0.4, 0.0))
			elif district_id == "canopy":
				_spawn_enemy(TetherScript, Vector3(1.2, 1.4, 0.0))
				_spawn_enemy(ChaserScript, Vector3(3.8, 0.4, 0.0))
			else:
				_spawn_enemy(DrafterScript, Vector3(2.2, 1.8, 0.0))
				_spawn_enemy(ShieldbearerScript, Vector3(4.2, 0.45, 0.0))
		1:
			if district_id == "pendulum":
				_spawn_enemy(BumperScript, Vector3(1.0, 0.4, 0.0))
				_spawn_enemy(LancerScript, Vector3(3.6, 2.84, 0.0))
				_spawn_enemy(SwarmletScript, Vector3(4.2, 3.2, 0.0))
			elif district_id == "canopy":
				_spawn_enemy(TetherScript, Vector3(0.8, 1.8, 0.0))
				_spawn_enemy(ShieldbearerScript, Vector3(3.4, 0.45, 0.0))
				_spawn_enemy(GliderScript, Vector3(2.4, 3.0, 0.0))
			else:
				_spawn_enemy(DrafterScript, Vector3(1.4, 2.2, 0.0))
				_spawn_enemy(BumperScript, Vector3(3.8, 0.4, 0.0))
				_spawn_enemy(LancerScript, Vector3(3.6, 2.84, 0.0))
		2:
			_spawn_enemy(GliderScript, Vector3(0.0, 2.6, 0.0))
			_spawn_enemy(SwarmletScript if district_id == "pendulum" else (TetherScript if district_id == "canopy" else DrafterScript), Vector3(3.2, 2.8, 0.0))
		3:
			_pattern_tracker.reset()
			var boss_scene: PackedScene = ZipporaScene if district_id == "pendulum" else (HectorScene if district_id == "canopy" else TyraScene)
			var title := "ZIPPORA — PENDULUM WORKS" if district_id == "pendulum" else ("HECTOR — CANOPY TERRACES" if district_id == "canopy" else "TYRA — KEYSTONE HEIGHTS")
			var boss: Node3D = boss_scene.instantiate()
			_active_entities.add_child(boss)
			boss.position = Vector3(3.6, 1.8, 0.0)
			if boss.has_signal("phase_changed"):
				boss.phase_changed.connect(func(_ph: int):
					if "adaptation" in boss:
						boss.adaptation = _pattern_tracker.recommend_adaptation()
				)
			if boss.has_signal("hp_changed") and hud != null:
				boss.hp_changed.connect(func(hp: int, mhp: int): hud.show_boss(title, hp, mhp))
			if boss.has_signal("boss_defeated"):
				boss.boss_defeated.connect(_on_boss_defeated)
			if hud != null:
				hud.show_boss(title, boss.max_hp, boss.max_hp)

func _spawn_enemy(script_res: Script, pos: Vector3) -> Node:
	var e: Node3D = script_res.new()
	_active_entities.add_child(e)
	e.position = pos
	if e.has_signal("defeated"):
		e.defeated.connect(_on_enemy_defeated)
	return e

func _on_enemy_defeated(_enemy: Node) -> void:
	call_deferred("_check_sector_clear")

func _check_sector_clear() -> void:
	if current_sector == 3:
		return
	var remaining := 0
	for c in _active_entities.get_children():
		if is_instance_valid(c) and not c.is_queued_for_deletion() and c.is_in_group("enemies"):
			remaining += 1
	if remaining == 0:
		sector_cleared = true

func _on_player_defeated() -> void:
	load_sector(current_sector)

func _on_boss_defeated() -> void:
	sector_cleared = true
	clear_transient_entities()
	if player != null:
		player.set_physics_process(false)
	if hud != null and hud.has_method("hide_boss"):
		hud.hide_boss()
	if victory_overlay != null:
		if victory_overlay.has_method("configure"):
			if district_id == "pendulum":
				victory_overlay.configure("PENDULUM WORKS CLEAR", "ZIPPORA RECONCILED · AFTERIMAGE UNLOCKED (Fresh Ink echoes 0.8s later)", "res://scenes/stages/PendulumWorks.tscn")
			elif district_id == "canopy":
				victory_overlay.configure("CANOPY TERRACES CLEAR", "HECTOR RECONCILED · SPLIT UNLOCKED (Fresh Ink divides into 3-way spread)", "res://scenes/stages/CanopyTerraces.tscn")
			else:
				victory_overlay.configure("KEYSTONE HEIGHTS CLEAR", "TYRA RECONCILED · CONSTRUCT OVERDRIVE UNLOCKED (Hold Y / F to build ramps & bounce pads)", "res://scenes/stages/KeystoneHeights.tscn")
		victory_overlay.visible = true
		if victory_overlay.has_method("focus_default"):
			victory_overlay.focus_default()

func _physics_process(_delta: float) -> void:
	if player == null:
		return
	if player.global_position.y < pit_y:
		player.apply_pit_fall()
	if sector_cleared and current_sector < 3 and player.global_position.x > 6.8:
		load_sector(current_sector + 1)
	if camera != null:
		camera.global_position.x = lerpf(camera.global_position.x, clampf(player.global_position.x, -2.5, 2.5), 0.12)
