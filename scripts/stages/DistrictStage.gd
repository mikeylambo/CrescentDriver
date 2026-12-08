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
const ParallaxScript = preload("res://scripts/visual/ParallaxBackdrop.gd")
const DialogueScript = preload("res://scripts/ui/DialogueBanner.gd")
const PauseMenuScript = preload("res://scripts/ui/PauseMenu.gd")
const PendulumDeckArt = preload("res://scripts/visual/PendulumDeckArt.gd")
const DistrictTransferDeck = preload("res://scripts/stages/DistrictTransferDeck.gd")
const RunMetricsScript = preload("res://scripts/combat/RunMetrics.gd")

const ZipporaScene = preload("res://scenes/boss/ZipporaBoss.tscn")
const HectorScene = preload("res://scenes/boss/HectorBoss.tscn")
const TyraScene = preload("res://scenes/boss/TyraBoss.tscn")

@export var district_id: String = "pendulum" # "pendulum" | "canopy" | "keystone"

@export var practice_run := false

var current_sector: int = 0
var sector_cleared: bool = false
var pit_y: float = -3.5
var _active_entities: Node3D = null
var _pattern_tracker = PatternTrackerScript.new()
var _backdrop: Node3D = null
var _dialogue: CanvasLayer = null
var _pause_menu: CanvasLayer = null
var _run_metrics = RunMetricsScript.new()
var _last_hp: int = 100
var _arena_turbine: Node3D

@onready var player: Node3D = $CrescentPlayer
@onready var hud: CanvasLayer = $GameHUD
@onready var victory_overlay: CanvasLayer = $VictoryOverlay
@onready var camera: Camera3D = $Camera3D

func _ready() -> void:
	_active_entities = Node3D.new()
	_active_entities.name = "ActiveEntities"
	add_child(_active_entities)
	_ensure_reflector_walls()
	_backdrop = ParallaxScript.new()
	_backdrop.name = "DistrictBackdrop"
	if district_id == "pendulum":
		_backdrop.quad_size = Vector2(85, 15.6)
	add_child(_backdrop)
	if district_id == "pendulum":
		_backdrop.configure("res://assets/textures/parallax/pendulum_backdrop.jpg", Color(0.92, 0.97, 1.0, 0.58), -13.0)
		_finish_pendulum_decks()
	elif district_id == "canopy":
		_backdrop.configure("res://assets/textures/parallax/canopy_backdrop.jpg", Color(0.22, 0.38, 0.34, 1.0), -13.0)
	else:
		_backdrop.configure("res://assets/textures/parallax/keystone_backdrop.jpg", Color(0.30, 0.24, 0.44, 1.0), -13.0)
	_dialogue = DialogueScript.new()
	_dialogue.name = "DialogueBanner"
	add_child(_dialogue)
	_pause_menu = PauseMenuScript.new()
	_pause_menu.name = "PauseMenu"
	_pause_menu.restart_scene_path = scene_file_path
	add_child(_pause_menu)
	var gs := get_node_or_null("/root/GameState")
	_run_metrics.reset(district_id, str(gs.run_mode) if gs != null and "run_mode" in gs else "story")
	if hud != null and player != null:
		hud.bind_player(player)
	if player != null:
		if player.has_signal("player_defeated"):
			player.player_defeated.connect(_on_player_defeated)
		if player.has_signal("cast_executed"):
			player.cast_executed.connect(func(shape: Dictionary, is_fresh: bool):
				_pattern_tracker.record_cast(str(shape.get("type", "line")), int(shape.get("cost", 12)))
				_run_metrics.record_cast(shape, is_fresh)
			)
		if player.has_signal("parry_landed"):
			player.parry_landed.connect(func(_pos: Vector3): _run_metrics.record_parry())
		if player.has_signal("integrity_changed"):
			player.integrity_changed.connect(func(hp: int):
				if hp < _last_hp:
					_run_metrics.record_damage(_last_hp - hp)
				_last_hp = hp
			)
		if player.has_signal("boost_started"):
			player.boost_started.connect(func(_d: Vector2):
				if not player.is_on_floor():
					_pattern_tracker.record_air_boost()
			)
		if player.has_signal("guard_blocked"):
			player.guard_blocked.connect(func(): _pattern_tracker.record_guard_block())
	if victory_overlay != null:
		victory_overlay.visible = false
	load_sector(2 if practice_run else 0)

func _finish_pendulum_decks() -> void:
	for deck_name in ["MainDeck", "StartLedge", "ExitLedge", "UpperPlatLeft", "UpperPlatRight"]:
		var deck := get_node(NodePath(deck_name)) as StaticBody3D
		var surface := deck.get_node("MeshInstance3D") as MeshInstance3D
		var box := surface.mesh as BoxMesh
		surface.hide()
		PendulumDeckArt.finish_deck(deck, box.size)

	_arena_turbine = Node3D.new()
	_arena_turbine.position = Vector3(0, 3.5, -5.5)
	add_child(_arena_turbine)
	var outer := TorusMesh.new()
	outer.inner_radius = 2.75
	outer.outer_radius = 3.08
	PendulumDeckArt.part(_arena_turbine, outer, Vector3.ZERO, Color("#c0ad92")).rotation_degrees.x = 90.0
	var hub := CylinderMesh.new()
	hub.top_radius = 0.48
	hub.bottom_radius = 0.48
	hub.height = 0.18
	PendulumDeckArt.part(_arena_turbine, hub, Vector3.ZERO, Color("#d1b17b")).rotation_degrees.x = 90.0
	for blade in range(5):
		var angle := TAU * float(blade) / 5.0
		var radial := Vector3(cos(angle), sin(angle), 0)
		PendulumDeckArt.box(_arena_turbine, Vector3(2.2, 0.28, 0.12), radial * 1.45, Color("#cad5df")).rotation.z = angle
	_arena_turbine.hide()

func _ensure_reflector_walls() -> void:
	if get_node_or_null("ReflectorLeft") != null:
		return
	var accent := Color(1.0, 0.62, 0.0) if district_id == "pendulum" else (Color(0.0, 0.78, 0.46) if district_id == "canopy" else Color(0.48, 0.23, 1.0))
	for side in [-1.0, 1.0]:
		var wall := StaticBody3D.new()
		wall.name = "ReflectorLeft" if side < 0.0 else "ReflectorRight"
		wall.collision_layer = 1
		wall.position = Vector3(side * 8.4, 2.7, 0.0)
		wall.add_to_group("reflector_walls")
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.4, 5.5, 2.0)
		col.shape = bs
		wall.add_child(col)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.4, 5.5, 1.4)
		mi.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = accent
		mat.emission_enabled = true
		mat.emission = accent
		mat.emission_energy_multiplier = 0.85
		if district_id == "pendulum":
			mat.albedo_color = Color("#7286a5")
			mat.emission_energy_multiplier = 0.10
		mi.material_override = mat
		wall.add_child(mi)
		add_child(wall)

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

	if _arena_turbine != null:
		_arena_turbine.visible = current_sector == 3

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
		player.set_process_unhandled_input(true)
		var spawn := Vector3(-5.8, 0.25, 0.0) if current_sector == 2 else Vector3(-4.8, 0.25, 0.0)
		player.reset_for_sector(spawn)

	_spawn_sector_content()

func _spawn_sector_content() -> void:
	match current_sector:
		0:
			if district_id == "pendulum":
				_spawn_enemy(SwarmletScript, Vector3(0.5, 2.2, 0.0))
				_spawn_enemy(SwarmletScript, Vector3(1.5, 2.6, 0.0))
				if _dialogue != null:
					_dialogue.show_custom("PENDULUM WORKS", "Draw a wide sweep as the Swarmlets close in.", 3.2)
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
				if _dialogue != null:
					_dialogue.show_custom("TURBINE HALL", "Watch the gold sightline. Move clear or parry the shot.", 3.2)
			elif district_id == "canopy":
				_spawn_enemy(TetherScript, Vector3(0.8, 1.8, 0.0))
				_spawn_enemy(ShieldbearerScript, Vector3(3.4, 0.45, 0.0))
				_spawn_enemy(GliderScript, Vector3(2.4, 3.0, 0.0))
			else:
				_spawn_enemy(DrafterScript, Vector3(1.4, 2.2, 0.0))
				_spawn_enemy(BumperScript, Vector3(3.8, 0.4, 0.0))
				_spawn_enemy(LancerScript, Vector3(3.6, 2.84, 0.0))
		2:
			var transfer := DistrictTransferDeck.new()
			transfer.district_id = district_id
			_active_entities.add_child(transfer)
			if _dialogue != null:
				match district_id:
					"pendulum":
						_dialogue.show_custom("PENDULUM WORKS", "Board the swing at its low point; jump on the rise.", 3.2)
					"canopy":
						_dialogue.show_custom("CANOPY TERRACES", "Catch the prism lift as it rises toward the upper deck.", 3.2)
					"keystone":
						_dialogue.show_custom("KEYSTONE HEIGHTS", "The hardlight deck pauses at each dock. Use the wait to line up your next boost.", 3.2)
			if district_id == "pendulum":
				for offset in [Vector2(-0.38, 0.0), Vector2.ZERO, Vector2(0.38, 0.0)]:
					_spawn_enemy(SwarmletScript, Vector3(4.0 + offset.x, 3.12 + absf(offset.x), 0.0))
				_spawn_enemy(BumperScript, Vector3(6.5, 0.42, 0.0))
			else:
				_spawn_enemy(GliderScript, Vector3(0.0, 2.6, 0.0))
				_spawn_enemy(TetherScript if district_id == "canopy" else DrafterScript, Vector3(3.2, 2.8, 0.0))
		3:
			_pattern_tracker.reset()
			var boss_scene: PackedScene = ZipporaScene if district_id == "pendulum" else (HectorScene if district_id == "canopy" else TyraScene)
			var title := "ZIPPORA — PENDULUM WORKS" if district_id == "pendulum" else ("HECTOR — CANOPY TERRACES" if district_id == "canopy" else "TYRA — KEYSTONE HEIGHTS")
			var boss: Node3D = boss_scene.instantiate()
			boss.position = Vector3(3.6, 1.8, 0.0)
			if district_id == "pendulum":
				boss.award_afterimage = not practice_run
			_active_entities.add_child(boss)
			if boss.has_signal("phase_changed"):
				boss.phase_changed.connect(func(_ph: int):
					if "adaptation" in boss:
						boss.adaptation = _pattern_tracker.recommend_adaptation()
					var am := get_node_or_null("/root/AudioManager") if is_inside_tree() else null
					if am != null and am.has_method("play_boss_phase_break"):
						am.play_boss_phase_break()
					var jm := get_node_or_null("/root/JuiceManager") if is_inside_tree() else null
					if jm != null and jm.has_method("on_boss_phase_break") and is_instance_valid(boss):
						var col := Color(1.0, 0.68, 0.12) if district_id == "pendulum" else (Color(0.0, 0.84, 0.50) if district_id == "canopy" else Color(0.56, 0.30, 1.0))
						jm.on_boss_phase_break(boss.global_position, col)
				)
			if boss.has_signal("hp_changed") and hud != null:
				boss.hp_changed.connect(func(hp: int, mhp: int): hud.show_boss(title, hp, mhp))
			if boss.has_signal("boss_defeated"):
				boss.boss_defeated.connect(_on_boss_defeated)
			if _dialogue != null and _dialogue.has_method("show_beat"):
				var intro_id := "zippora_intro" if district_id == "pendulum" else ("hector_intro" if district_id == "canopy" else "tyra_intro")
				_dialogue.show_beat(intro_id, 4.0)
			if hud != null:
				hud.show_boss(title, boss.max_hp, boss.max_hp)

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

func _on_player_defeated() -> void:
	if sector_cleared and current_sector == 3:
		return
	if not practice_run and _run_metrics.mode != "story":
		_run_metrics.reset(district_id, _run_metrics.mode)
		load_sector(0)
	else:
		load_sector(current_sector)

func _on_boss_defeated() -> void:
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
		var clr_id := "zippora_clear" if district_id == "pendulum" else ("hector_clear" if district_id == "canopy" else "tyra_clear")
		_dialogue.show_beat(clr_id, 4.5)
	var score: int = _run_metrics.compute_style_score()
	var rank: String = _run_metrics.compute_rank()
	var gs := get_node_or_null("/root/GameState") if is_inside_tree() else null
	if not practice_run and gs != null and gs.has_method("record_run_result"):
		gs.record_run_result(district_id, _run_metrics.elapsed, score, rank, _run_metrics.mode)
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
			var stats := " · %s · %d PTS · RANK %s" % [RunMetricsScript.format_time(_run_metrics.elapsed), score, rank]
			if practice_run:
				victory_overlay.configure("PENDULUM WORKS CLEAR", "PRACTICE RUN" + stats, scene_file_path)
			elif district_id == "pendulum":
				victory_overlay.configure("PENDULUM WORKS CLEAR", "ZIPPORA RECONCILED · AFTERIMAGE UNLOCKED" + stats, "res://scenes/stages/PendulumWorks.tscn")
			elif district_id == "canopy":
				victory_overlay.configure("CANOPY TERRACES CLEAR", "HECTOR RECONCILED · SPLIT UNLOCKED" + stats, "res://scenes/stages/CanopyTerraces.tscn")
			else:
				victory_overlay.configure("KEYSTONE HEIGHTS CLEAR", "TYRA RECONCILED · CONSTRUCT OVERDRIVE UNLOCKED" + stats, "res://scenes/stages/KeystoneHeights.tscn")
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
	if sector_cleared and current_sector < 3 and player.global_position.x > 6.8:
		load_sector(current_sector + 1)
	if camera != null:
		var crossing := district_id == "pendulum" and current_sector == 2
		var camera_x := clampf(player.global_position.x * 0.42, -1.35, 1.35) if crossing else clampf(player.global_position.x, -2.5, 2.5)
		camera.global_position.x = lerpf(camera.global_position.x, camera_x, 0.12)
		if _arena_turbine != null and _arena_turbine.visible:
			_arena_turbine.rotate_z(delta * 0.18)
		if district_id == "pendulum":
			camera.fov = lerpf(camera.fov, 31.0 if crossing else 25.0, 0.12)
		if _backdrop != null and _backdrop.has_method("update_parallax"):
			_backdrop.update_parallax(camera.global_position.x)
