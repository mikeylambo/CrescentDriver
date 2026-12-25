extends Node3D

const GameOverScript := preload("res://scripts/ui/GameOverOverlay.gd")

## Phase 6 — Challenge Rooms (3 Curated Mastery Trials).
## Room 1: Bank-Shot Gallery (Shieldbearers + Lancers + Reflector Walls)
## Room 2: Sky Chain (Open abyss + aerial Gliders & Swarmlets)
## Room 3: Overdrive Foundry (Drafters + Bumpers + Tethers)

const ShieldbearerScript = preload("res://scripts/enemies/EnemyShieldbearer.gd")
const LancerScript = preload("res://scripts/enemies/EnemyLancer.gd")
const GliderScript = preload("res://scripts/enemies/EnemyGlider.gd")
const SwarmletScript = preload("res://scripts/enemies/EnemySwarmlet.gd")
const DrafterScript = preload("res://scripts/enemies/EnemyDrafter.gd")
const BumperScript = preload("res://scripts/enemies/EnemyBumper.gd")
const TetherScript = preload("res://scripts/enemies/EnemyTether.gd")
const RunMetricsScript = preload("res://scripts/combat/RunMetrics.gd")
const ParallaxScript = preload("res://scripts/visual/ParallaxBackdrop.gd")
const DialogueScript = preload("res://scripts/ui/DialogueBanner.gd")
const PauseMenuScript = preload("res://scripts/ui/PauseMenu.gd")

signal room_started(room_idx: int, title: String)
signal challenges_completed(elapsed: float, score: int, rank: String)

const ROOM_TITLES := [
	"TRIAL I · BANK-SHOT GALLERY",
	"TRIAL II · SKY CHAIN",
	"TRIAL III · OVERDRIVE FOUNDRY",
]

var current_room: int = 0
var room_cleared: bool = false
var all_cleared: bool = false
var _active_entities: Node3D = null
var _run_metrics = RunMetricsScript.new()
var _dialogue: CanvasLayer = null
var _pause_menu: CanvasLayer = null
var _last_hp: int = 100

@onready var player: Node3D = $CrescentPlayer
@onready var hud: CanvasLayer = $GameHUD
@onready var victory_overlay: CanvasLayer = $VictoryOverlay

func _ready() -> void:
	_active_entities = Node3D.new()
	_active_entities.name = "ActiveEntities"
	add_child(_active_entities)
	var bg := ParallaxScript.new()
	bg.name = "ChallengeBackdrop"
	add_child(bg)
	bg.apply_preset("challenge")
	_dialogue = DialogueScript.new()
	_dialogue.name = "DialogueBanner"
	add_child(_dialogue)
	_pause_menu = PauseMenuScript.new()
	_pause_menu.name = "PauseMenu"
	_pause_menu.restart_scene_path = "res://scenes/stages/ChallengeRooms.tscn"
	add_child(_pause_menu)
	_run_metrics.reset("challenge_rooms", "challenge")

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
	load_room(0)

func clear_transient_entities() -> void:
	if is_inside_tree():
		for node in get_tree().get_nodes_in_group("transient_entities"):
			if is_instance_valid(node):
				node.queue_free()

func load_room(idx: int) -> void:
	current_room = clampi(idx, 0, ROOM_TITLES.size() - 1)
	room_cleared = false
	clear_transient_entities()
	if _active_entities == null:
		_active_entities = Node3D.new()
		_active_entities.name = "ActiveEntities"
		add_child(_active_entities)
	for c in _active_entities.get_children():
		c.queue_free()

	var main_deck := get_node_or_null("MainDeck") as StaticBody3D
	if main_deck != null:
		var open_pit := (current_room == 1)
		main_deck.visible = not open_pit
		var col := main_deck.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if col != null:
			col.disabled = open_pit

	if player != null and player.has_method("reset_for_sector"):
		player.set_physics_process(true)
		player.set_process_unhandled_input(true)
		var spawn := Vector3(-5.8, 0.3, 0.0) if current_room == 1 else Vector3(-4.8, 0.3, 0.0)
		player.reset_for_sector(spawn)
		_last_hp = 100

	match current_room:
		0:
			_spawn_enemy(ShieldbearerScript, Vector3(1.2, 0.45, 0.0))
			_spawn_enemy(ShieldbearerScript, Vector3(4.2, 0.45, 0.0))
			_spawn_enemy(LancerScript, Vector3(3.6, 2.84, 0.0))
			if _dialogue != null:
				_dialogue.show_custom("TRIAL I", "Bank-Shot Gallery — Use Ricochet off the side reflectors or flank behind Shieldbearers!", 3.8)
		1:
			_spawn_enemy(GliderScript, Vector3(-0.5, 2.5, 0.0))
			_spawn_enemy(SwarmletScript, Vector3(1.8, 2.8, 0.0))
			_spawn_enemy(SwarmletScript, Vector3(3.4, 3.2, 0.0))
			if _dialogue != null:
				_dialogue.show_custom("TRIAL II", "Sky Chain — Chain aerial boosts and Fresh Ink KOs across the open skyway!", 3.8)
		2:
			_spawn_enemy(DrafterScript, Vector3(0.8, 2.0, 0.0))
			_spawn_enemy(BumperScript, Vector3(3.0, 0.4, 0.0))
			_spawn_enemy(TetherScript, Vector3(4.8, 1.8, 0.0))
			if _dialogue != null:
				_dialogue.show_custom("TRIAL III", "Overdrive Foundry — Parry Bumpers, break Drafter walls, and clear the Tether!", 3.8)

	if hud != null:
		hud.show_boss(ROOM_TITLES[current_room], ROOM_TITLES.size() - current_room, ROOM_TITLES.size())
	room_started.emit(current_room, ROOM_TITLES[current_room])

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
	call_deferred("_check_room_clear")

func _check_room_clear() -> void:
	if room_cleared or all_cleared:
		return
	var remaining := 0
	for c in _active_entities.get_children():
		if is_instance_valid(c) and not c.is_queued_for_deletion() and c.is_in_group("enemies"):
			remaining += 1
	if remaining > 0:
		return
	room_cleared = true
	if current_room + 1 < ROOM_TITLES.size():
		load_room(current_room + 1)
	else:
		_complete_challenges()

func _complete_challenges() -> void:
	if all_cleared:
		return
	all_cleared = true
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
		gs.record_run_result("challenge_rooms", _run_metrics.elapsed, score, rank, "challenge")
		var sm := get_node_or_null("/root/SaveManager")
		if sm != null:
			sm.save_state(gs)
	if player != null:
		player.cancel_active_draw()
		player.set_physics_process(false)
		player.set_process_unhandled_input(false)
	if hud != null and hud.has_method("hide_boss"):
		hud.hide_boss()
	var vic := victory_overlay if victory_overlay != null else get_node_or_null("VictoryOverlay")
	if vic != null:
		if vic.has_method("configure"):
			vic.configure("CHALLENGE ROOMS COMPLETE", "ALL 3 MASTERY TRIALS CLEARED · %s · %d PTS · RANK %s" % [RunMetricsScript.format_time(_run_metrics.elapsed), score, rank], "res://scenes/stages/ChallengeRooms.tscn")
		vic.visible = true
		if vic.has_method("focus_default"):
			vic.focus_default()
	challenges_completed.emit(_run_metrics.elapsed, score, rank)

func _on_player_defeated() -> void:
	if all_cleared:
		return
	GameOverScript.open(self, _retry, true)

func _retry() -> void:
	_run_metrics.reset("challenge_rooms", "challenge")
	load_room(0)

func _physics_process(delta: float) -> void:
	_run_metrics.tick(delta)
	if hud != null and hud.has_method("set_run_readout"):
		hud.set_run_readout(_run_metrics.get_hud_summary())
	if player != null and player.global_position.y < -3.5:
		player.apply_pit_fall()
