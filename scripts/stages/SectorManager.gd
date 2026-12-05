extends Node3D

## Manages the 4-sector Sunline Skyway vertical slice (Entry Skyway -> Mirror Overpass -> Sunrail Ascent -> Kanon's Deck).

const ChaserScript = preload("res://scripts/enemies/EnemyChaser.gd")
const ShieldbearerScript = preload("res://scripts/enemies/EnemyShieldbearer.gd")
const GliderScript = preload("res://scripts/enemies/EnemyGlider.gd")
const LancerScript = preload("res://scripts/enemies/EnemyLancer.gd")
const KanonScene = preload("res://scenes/boss/KanonBoss.tscn")

var current_sector: int = 0
var sector_cleared: bool = false
var pit_y: float = -3.5
var _active_entities: Node3D = null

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
	if player != null and player.has_signal("player_defeated"):
		player.player_defeated.connect(_on_player_defeated)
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

	# Sector 3 (Sunrail Ascent) opens the main floor into a real pit-gap vertical ascent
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

	match current_sector:
		0: # Entry Skyway — Chasers warm-up
			_spawn_enemy(ChaserScript, Vector3(0.5, 0.4, 0.0))
			_spawn_enemy(ChaserScript, Vector3(2.8, 0.4, 0.0))
			_spawn_enemy(ChaserScript, Vector3(4.6, 0.4, 0.0))
		1: # Mirror Overpass — Shieldbearers + Glider + Lancer perched on UpperPlatRight
			_spawn_enemy(ShieldbearerScript, Vector3(0.8, 0.45, 0.0))
			_spawn_enemy(ShieldbearerScript, Vector3(4.2, 0.45, 0.0))
			_spawn_enemy(GliderScript, Vector3(2.0, 2.7, 0.0))
			_spawn_enemy(LancerScript, Vector3(3.6, 2.84, 0.0))
		2: # Sunrail Ascent — Pit-gap vertical platforming + high Gliders
			_spawn_enemy(GliderScript, Vector3(0.0, 2.6, 0.0))
			_spawn_enemy(GliderScript, Vector3(3.6, 3.6, 0.0))
		3: # Kanon's Deck — 2-phase boss duel
			var kanon: Node3D = KanonScene.instantiate()
			_active_entities.add_child(kanon)
			kanon.position = Vector3(3.6, 1.8, 0.0)
			if kanon.has_signal("hp_changed") and hud != null:
				kanon.hp_changed.connect(func(hp: int, mhp: int): hud.show_boss("KANON — SUNLINE SKYWAY", hp, mhp))
			if kanon.has_signal("boss_defeated"):
				kanon.boss_defeated.connect(_on_kanon_defeated)
			if hud != null:
				hud.show_boss("KANON — SUNLINE SKYWAY", kanon.max_hp, kanon.max_hp)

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

func _on_kanon_defeated() -> void:
	sector_cleared = true
	clear_transient_entities()
	if player != null:
		player.set_physics_process(false)
	if hud != null and hud.has_method("hide_boss"):
		hud.hide_boss()
	if victory_overlay != null:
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
