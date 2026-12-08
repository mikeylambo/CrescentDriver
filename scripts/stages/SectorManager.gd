extends Node3D

## Manages the 4-sector Sunline Skyway vertical slice (Entry Skyway -> Mirror Overpass -> Sunrail Ascent -> Kanon's Deck).

const ChaserScript = preload("res://scripts/enemies/EnemyChaser.gd")
const ShieldbearerScript = preload("res://scripts/enemies/EnemyShieldbearer.gd")
const GliderScript = preload("res://scripts/enemies/EnemyGlider.gd")
const LancerScript = preload("res://scripts/enemies/EnemyLancer.gd")
const KanonScene = preload("res://scenes/boss/KanonBoss.tscn")
const ParallaxScript = preload("res://scripts/visual/ParallaxBackdrop.gd")
const DialogueScript = preload("res://scripts/ui/DialogueBanner.gd")
const PauseMenuScript = preload("res://scripts/ui/PauseMenu.gd")
const RunMetricsScript = preload("res://scripts/combat/RunMetrics.gd")

const SUNLINE_SCENE := "res://scenes/stages/SunlineSkyway.tscn"

@export_range(0, 3) var start_sector: int = 0
@export var practice_run := false

var current_sector: int = 0
var sector_cleared: bool = false
var pit_y: float = -3.5
var _active_entities: Node3D = null
var _backdrop: Node3D = null
var _dialogue: CanvasLayer = null
var _pause_menu: CanvasLayer = null
var _run_metrics = RunMetricsScript.new()
var _last_hp: int = 100

const EXIT_X := 6.8
const EXIT_LOCKED := Color(0.85, 0.37, 0.10)
const EXIT_OPEN := Color(0.25, 0.95, 0.82)

var _exit_material: StandardMaterial3D

@onready var player: Node3D = $CrescentPlayer
@onready var hud: CanvasLayer = $GameHUD
@onready var victory_overlay: CanvasLayer = $VictoryOverlay
@onready var camera: Camera3D = $Camera3D

func _ready() -> void:
	_active_entities = Node3D.new()
	_active_entities.name = "ActiveEntities"
	add_child(_active_entities)
	_backdrop = ParallaxScript.new()
	_backdrop.name = "SunlineBackdrop"
	_backdrop.quad_size = Vector2(100.0, 14.0)
	_backdrop.configure("res://assets/textures/parallax/sunline-city-band.tres", Color(0.65, 0.75, 0.88, 1.0), -13.0)
	add_child(_backdrop)
	_dialogue = DialogueScript.new()
	_dialogue.name = "DialogueBanner"
	add_child(_dialogue)
	_pause_menu = PauseMenuScript.new()
	_pause_menu.name = "PauseMenu"
	_pause_menu.restart_scene_path = _stage_scene_path()
	add_child(_pause_menu)
	var gs := get_node_or_null("/root/GameState")
	var mode := str(gs.run_mode) if gs != null and "run_mode" in gs else "story"
	_run_metrics.reset("sunline", "practice" if practice_run else mode)
	if hud != null and player != null:
		hud.bind_player(player)
	if player != null:
		if player.has_signal("player_defeated"):
			player.player_defeated.connect(_on_player_defeated)
		if player.has_signal("cast_executed"):
			player.cast_executed.connect(func(shape: Dictionary, is_fresh: bool): _run_metrics.record_cast(shape, is_fresh))
		if player.has_signal("parry_landed"):
			player.parry_landed.connect(func(_pos: Vector3): _run_metrics.record_parry())
		if player.has_signal("integrity_changed"):
			player.integrity_changed.connect(func(hp: int):
				if hp < _last_hp:
					_run_metrics.record_damage(_last_hp - hp)
				_last_hp = hp
			)
	if victory_overlay != null:
		victory_overlay.visible = false
	var beacon := get_node_or_null("ExitBeacon") as MeshInstance3D
	if beacon != null:
		_exit_material = StandardMaterial3D.new()
		_exit_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		beacon.material_override = _exit_material
	load_sector(start_sector)

func _stage_scene_path() -> String:
	return scene_file_path if not scene_file_path.is_empty() else SUNLINE_SCENE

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

	_configure_route()
	_update_exit_beacon()

	if victory_overlay != null:
		victory_overlay.visible = false
	if hud != null and hud.has_method("hide_boss"):
		hud.hide_boss()
	if player != null and player.has_method("reset_for_sector"):
		player.set_physics_process(true)
		player.set_process_unhandled_input(true)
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
		2: # Sunrail Ascent — rising transfer decks under a Lancer firing lane.
			_spawn_enemy(GliderScript, Vector3(0.4, 2.45, 0.0))
			_spawn_enemy(LancerScript, Vector3(3.8, 2.84, 0.0))
			if _dialogue != null and _dialogue.has_method("show_custom"):
				_dialogue.show_custom("SUNRAIL ASCENT", "Follow the amber decks. Parry the Lancer's shot back across the gap.", 3.5)
		3: # Kanon's Deck — 2-phase boss duel
			var kanon: Node3D = KanonScene.instantiate()
			kanon.position = Vector3(3.6, 1.8, 0.0)
			kanon.award_ricochet = not practice_run
			_active_entities.add_child(kanon)
			if kanon.has_signal("hp_changed") and hud != null:
				kanon.hp_changed.connect(func(hp: int, mhp: int): hud.show_boss("KANON — SUNLINE SKYWAY", hp, mhp))
			if kanon.has_signal("phase_changed"):
				kanon.phase_changed.connect(func(_ph: int):
					var am := get_node_or_null("/root/AudioManager") if is_inside_tree() else null
					if am != null and am.has_method("play_boss_phase_break"):
						am.play_boss_phase_break()
					var jm := get_node_or_null("/root/JuiceManager") if is_inside_tree() else null
					if jm != null and jm.has_method("on_boss_phase_break") and is_instance_valid(kanon):
						jm.on_boss_phase_break(kanon.global_position, Color(0.0, 0.55, 1.0))
				)
			if kanon.has_signal("boss_defeated"):
				kanon.boss_defeated.connect(_on_kanon_defeated)
			if _dialogue != null and _dialogue.has_method("show_beat"):
				_dialogue.show_beat("kanon_intro", 4.0)
			if hud != null:
				hud.show_boss("KANON — SUNLINE SKYWAY", kanon.max_hp, kanon.max_hp)

func _configure_route() -> void:
	var ascent := current_sector == 2
	for deck_name in ["MainDeck", "UpperPlatCenter"]:
		var deck := get_node_or_null(deck_name) as StaticBody3D
		if deck == null:
			continue
		deck.visible = ascent if deck_name == "UpperPlatCenter" else not ascent
		var shape := deck.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if shape != null:
			shape.disabled = not deck.visible
	var left_deck := get_node_or_null("UpperPlatLeft") as StaticBody3D
	if left_deck != null:
		left_deck.position = Vector3(-3.1, 0.76, 0.0) if ascent else Vector3(-2.4, 1.65, 0.0)

func _update_exit_beacon() -> void:
	var beacon := get_node_or_null("ExitBeacon") as MeshInstance3D
	if beacon != null and _exit_material != null:
		beacon.visible = current_sector < 3
		_exit_material.albedo_color = EXIT_OPEN if sector_cleared else EXIT_LOCKED
		beacon.scale = Vector3.ONE if sector_cleared else Vector3.ONE * 0.65

func _spawn_enemy(script_res: Script, pos: Vector3) -> Node:
	var e: Node3D = script_res.new()
	e.position = pos
	_active_entities.add_child(e)
	if e.has_signal("defeated"):
		e.defeated.connect(_on_enemy_defeated)
	return e

func _on_enemy_defeated(enemy: Node) -> void:
	var was_aerial := bool(enemy.get("is_aerial")) if enemy != null and "is_aerial" in enemy else false
	_run_metrics.record_enemy_ko(was_aerial)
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
		_update_exit_beacon()

func _on_player_defeated() -> void:
	if sector_cleared and current_sector == 3:
		return
	if _run_metrics.mode != "story" and not practice_run:
		_run_metrics.reset("sunline", _run_metrics.mode)
		load_sector(0)
	else:
		load_sector(current_sector)

func _on_kanon_defeated() -> void:
	sector_cleared = true
	_run_metrics.running = false
	clear_transient_entities()
	if _active_entities != null:
		for c in _active_entities.get_children():
			if is_instance_valid(c):
				c.queue_free()
	var am := get_node_or_null("/root/AudioManager") if is_inside_tree() else null
	if am != null and am.has_method("play_victory"):
		am.play_victory(false)
	if _dialogue != null and _dialogue.has_method("show_beat"):
		_dialogue.show_beat("kanon_clear", 4.5)
	var score: int = _run_metrics.compute_style_score()
	var rank: String = _run_metrics.compute_rank()
	var gs := get_node_or_null("/root/GameState") if is_inside_tree() else null
	if not practice_run and gs != null and gs.has_method("record_run_result"):
		gs.record_run_result("sunline", _run_metrics.elapsed, score, rank, _run_metrics.mode)
		var sm := get_node_or_null("/root/SaveManager")
		if sm != null:
			sm.save_state(gs)
	if player != null:
		player.set_physics_process(false)
		player.set_process_unhandled_input(false)
	if hud != null and hud.has_method("hide_boss"):
		hud.hide_boss()
	if victory_overlay != null:
		if victory_overlay.has_method("configure"):
			var result := "%s · %d PTS · RANK %s" % [RunMetricsScript.format_time(_run_metrics.elapsed), score, rank]
			var note := "PRACTICE RUN · " + result if practice_run else "KANON RECONCILED · RICOCHET UNLOCKED · " + result
			victory_overlay.configure("SUNLINE SKYWAY CLEAR", note, _stage_scene_path())
		victory_overlay.visible = true
		if victory_overlay.has_method("focus_default"):
			victory_overlay.focus_default()

func _physics_process(delta: float) -> void:
	_run_metrics.tick(delta)
	if hud != null and hud.has_method("set_run_readout"):
		hud.set_run_readout(_run_metrics.get_hud_summary())
	if player == null:
		return
	if player.global_position.y < pit_y:
		player.apply_pit_fall()
	if sector_cleared and current_sector < 3 and player.global_position.x > EXIT_X:
		load_sector(current_sector + 1)
	if camera != null:
		var left_limit := -1.5 if current_sector == 2 else -2.5
		camera.global_position.x = lerpf(camera.global_position.x, clampf(player.global_position.x, left_limit, 2.5), 0.12)
		var target_y := 2.2
		if current_sector == 2:
			target_y += clampf(player.global_position.y * 0.30, 0.0, 0.85)
		camera.global_position.y = lerpf(camera.global_position.y, target_y, 0.08)
		if _backdrop != null and _backdrop.has_method("update_parallax"):
			_backdrop.update_parallax(camera.global_position.x)
