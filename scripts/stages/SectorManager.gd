extends Node3D

const GameOverScript := preload("res://scripts/ui/GameOverOverlay.gd")

## Manages the 4-sector Sunline Skyway vertical slice (Entry Skyway -> Mirror Overpass -> Sunrail Ascent -> Kanon's Deck).

const ChaserScript = preload("res://scripts/enemies/EnemyChaser.gd")
const ShieldbearerScript = preload("res://scripts/enemies/EnemyShieldbearer.gd")
const GliderScript = preload("res://scripts/enemies/EnemyGlider.gd")
const LancerScript = preload("res://scripts/enemies/EnemyLancer.gd")
const BossStagingScript = preload("res://scripts/stages/BossStaging.gd")
const KanonScene = preload("res://scenes/boss/KanonBoss.tscn")
const ParallaxScript = preload("res://scripts/visual/ParallaxBackdrop.gd")
const DialogueScript = preload("res://scripts/ui/DialogueBanner.gd")
const PauseMenuScript = preload("res://scripts/ui/PauseMenu.gd")
const GhostRunScript = preload("res://scripts/stages/GhostRun.gd")
const PrismShardScript = preload("res://scripts/stages/PrismShard.gd")
const RunMetricsScript = preload("res://scripts/combat/RunMetrics.gd")

var current_sector: int = 0
var sector_cleared: bool = false
var pit_y: float = -3.5
var _active_entities: Node3D = null
var _backdrop: Node3D = null
var _dialogue: CanvasLayer = null
var _staging: Node = null
var _boss_node: Node3D = null
var _pause_menu: CanvasLayer = null
var _run_metrics = RunMetricsScript.new()
var _last_hp: int = 100
var _ghost: Node3D = null
var _boss_model: Resource = null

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
	add_child(_backdrop)
	_backdrop.apply_preset("sunline")
	_staging = BossStagingScript.new()
	_staging.name = "BossStaging"
	add_child(_staging)
	_dialogue = DialogueScript.new()
	_dialogue.name = "DialogueBanner"
	add_child(_dialogue)
	_pause_menu = PauseMenuScript.new()
	_pause_menu.name = "PauseMenu"
	_pause_menu.restart_scene_path = "res://scenes/stages/SunlineSkyway.tscn"
	add_child(_pause_menu)
	var gs := get_node_or_null("/root/GameState")
	_run_metrics.reset("sunline", str(gs.run_mode) if gs != null and "run_mode" in gs else "story")
	# Load the boss's model behind the stage transition; loading it at the boss door froze the game ~0.5 s.
	# Not threaded: the web export has no threads.
	_boss_model = load("res://assets/models/characters/Kanon_rigged.glb")
	_ghost = GhostRunScript.new()
	_ghost.name = "GhostRun"
	add_child(_ghost)
	_ghost.setup("sunline", _run_metrics.mode, player)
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
	if hud != null and hud.has_method("show_go"):
		hud.show_go(false)
	var jm_t := get_node_or_null("/root/JuiceManager") if is_inside_tree() else null
	if jm_t != null and index > 0:
		jm_t.trigger_flash(Color(0.85, 0.95, 1.0), 0.35, 0.18)  # soft cut between arenas
	if player != null and player.has_method("reset_for_sector"):
		player.set_physics_process(true)
		player.set_process_unhandled_input(true)
		var spawn := Vector3(-5.8, 0.25, 0.0) if current_sector == 2 else Vector3(-4.8, 0.25, 0.0)
		player.reset_for_sector(spawn)

	PrismShardScript.populate("sunline", current_sector, _active_entities, _run_metrics.mode)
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
			kanon.position = Vector3(1.6, 1.5, 0.0)
			# home_pos is captured in _ready (at the origin); set it to the real spawn so the boss circles its
			# mark instead of dipping through the deck. 1.5 m keeps feet above the floor for every y_amp.
			kanon.home_pos = kanon.position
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
				pass  # intro line is staged after the name card (BossStaging)
			if hud != null:
				hud.show_boss("KANON — SUNLINE SKYWAY", kanon.max_hp, kanon.max_hp)
			_boss_node = kanon
			if _staging != null:
				_staging.intro(kanon, "Kanon", _dialogue, "kanon_intro")

func _spawn_enemy(script_res: Script, pos: Vector3) -> Node:
	var e: Node3D = script_res.new()
	e.position = pos  # before _ready, which records it as home_pos
	_active_entities.add_child(e)
	e.arrive()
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
	if remaining == 0 and not sector_cleared:
		sector_cleared = true
		_announce_clear()

## Tell the player the arena is done and where to go; the exit is the right edge.
func _announce_clear() -> void:
	if hud != null and hud.has_method("show_go"):
		hud.show_go(true)
	var am := get_node_or_null("/root/AudioManager") if is_inside_tree() else null
	if am != null and am.has_method("play_sfx"):
		am.play_sfx("victory")
	var jm := get_node_or_null("/root/JuiceManager") if is_inside_tree() else null
	if jm != null and player != null:
		jm.spawn_callout(player.global_position + Vector3(0, 1.4, 0), "CLEAR", Color(1.0, 0.8, 0.25), 1.2)

func _on_player_defeated() -> void:
	if sector_cleared and current_sector == 3:
		return
	GameOverScript.open(self, _retry, _run_metrics.mode != "story")

func _retry() -> void:
	if _run_metrics.mode != "story":
		_run_metrics.reset("sunline", _run_metrics.mode)
		load_sector(0)
	else:
		load_sector(current_sector)

func _on_kanon_defeated() -> void:
	sector_cleared = true
	var fallen_pos := _boss_node.global_position if is_instance_valid(_boss_node) else Vector3(3.6, 1.8, 0)
	_run_metrics.running = false
	clear_transient_entities()
	if _active_entities != null:
		for c in _active_entities.get_children():
			if is_instance_valid(c):
				c.queue_free()
	var am := get_node_or_null("/root/AudioManager") if is_inside_tree() else null
	if am != null and am.has_method("play_victory"):
		am.play_victory(false)
	var score: int = _run_metrics.compute_style_score()
	var rank: String = _run_metrics.compute_rank()
	var gs := get_node_or_null("/root/GameState") if is_inside_tree() else null
	if gs != null and gs.has_method("record_run_result"):
		var res: Dictionary = gs.record_run_result("sunline", _run_metrics.elapsed, score, rank, _run_metrics.mode)
		if _ghost != null:
			_ghost.finish(bool(res["new_best_time"]))
		var sm := get_node_or_null("/root/SaveManager")
		if sm != null:
			sm.save_state(gs)
	if player != null:
		player.cancel_active_draw()
		player.set_physics_process(false)
		player.set_process_unhandled_input(false)
	if hud != null and hud.has_method("hide_boss"):
		hud.hide_boss()
	if victory_overlay != null:
		if victory_overlay.has_method("configure"):
			var note := "KANON RECONCILED · RICOCHET UNLOCKED · %s · %d PTS · RANK %s" % [RunMetricsScript.format_time(_run_metrics.elapsed), score, rank]
			victory_overlay.configure("SUNLINE SKYWAY CLEAR", note, "res://scenes/stages/SunlineSkyway.tscn")
		victory_overlay.visible = true
		if victory_overlay.has_method("focus_default"):
			victory_overlay.focus_default()
	if _staging != null:
		_staging.defeat_at(fallen_pos, "Kanon", self, _dialogue, "kanon_clear", victory_overlay)

func _physics_process(delta: float) -> void:
	_run_metrics.tick(delta)
	if _ghost != null:
		_ghost.tick(_run_metrics.elapsed, current_sector)
	if hud != null and hud.has_method("set_run_readout"):
		hud.set_run_readout(_run_metrics.get_hud_summary())
	if player == null:
		return
	if player.global_position.y < pit_y:
		player.apply_pit_fall()
	if sector_cleared and current_sector < 3 and player.global_position.x > 6.8:
		load_sector(current_sector + 1)
	if camera != null:
		# Boss fights frame the player/boss midpoint so a boss sweeping to the arena edge stays in view.
		var focus_x := player.global_position.x
		if is_instance_valid(_boss_node) and _boss_node.is_inside_tree():
			focus_x = (focus_x + _boss_node.global_position.x) * 0.5
		camera.global_position.x = lerpf(camera.global_position.x, clampf(focus_x, -2.5, 2.5), 0.12)
		if _backdrop != null and _backdrop.has_method("update_parallax"):
			_backdrop.update_parallax(camera.global_position.x)
