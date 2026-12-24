extends Node3D

const GameOverScript := preload("res://scripts/ui/GameOverOverlay.gd")

## Phase 6 — Boss Rush Mode.
## Back-to-back gauntlet of all 4 Sibling Bosses: Kanon -> Zippora -> Hector -> Tyra.
## Restores +40 Integrity and full Energy between rounds, tracks split time and Style Rank.

const KanonScene = preload("res://scenes/boss/KanonBoss.tscn")
const ZipporaScene = preload("res://scenes/boss/ZipporaBoss.tscn")
const HectorScene = preload("res://scenes/boss/HectorBoss.tscn")
const TyraScene = preload("res://scenes/boss/TyraBoss.tscn")
const PatternTrackerScript = preload("res://scripts/boss/PatternTracker.gd")
const RunMetricsScript = preload("res://scripts/combat/RunMetrics.gd")
const ParallaxScript = preload("res://scripts/visual/ParallaxBackdrop.gd")
const DialogueScript = preload("res://scripts/ui/DialogueBanner.gd")
const PauseMenuScript = preload("res://scripts/ui/PauseMenu.gd")

signal round_started(round_idx: int, boss_name: String)
signal boss_rush_completed(elapsed: float, score: int, rank: String)

const ROSTER := [
	{"id": "kanon", "title": "ROUND 1/4 · KANON (SUNLINE)", "scene": KanonScene, "beat": "kanon_intro"},
	{"id": "zippora", "title": "ROUND 2/4 · ZIPPORA (PENDULUM)", "scene": ZipporaScene, "beat": "zippora_intro"},
	{"id": "hector", "title": "ROUND 3/4 · HECTOR (CANOPY)", "scene": HectorScene, "beat": "hector_intro"},
	{"id": "tyra", "title": "ROUND 4/4 · TYRA (KEYSTONE)", "scene": TyraScene, "beat": "tyra_intro"},
]

var current_round: int = 0
var rush_complete: bool = false
var _active_entities: Node3D = null
var _pattern_tracker = PatternTrackerScript.new()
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
	bg.name = "BossRushBackdrop"
	add_child(bg)
	bg.apply_preset("bossrush")
	_dialogue = DialogueScript.new()
	_dialogue.name = "DialogueBanner"
	add_child(_dialogue)
	_pause_menu = PauseMenuScript.new()
	_pause_menu.name = "PauseMenu"
	_pause_menu.restart_scene_path = "res://scenes/stages/BossRush.tscn"
	add_child(_pause_menu)
	_run_metrics.reset("boss_rush", "boss_rush")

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
		if player.has_signal("guard_blocked"):
			player.guard_blocked.connect(func(): _pattern_tracker.record_guard_block())
		if player.has_signal("integrity_changed"):
			player.integrity_changed.connect(func(hp: int):
				if hp < _last_hp:
					_run_metrics.record_damage(_last_hp - hp)
				_last_hp = hp
			)
	if victory_overlay != null:
		victory_overlay.visible = false
	start_round(0)

func clear_transient_entities() -> void:
	if is_inside_tree():
		for node in get_tree().get_nodes_in_group("transient_entities"):
			if is_instance_valid(node):
				node.queue_free()

func start_round(idx: int) -> void:
	current_round = clampi(idx, 0, ROSTER.size() - 1)
	clear_transient_entities()
	if _active_entities == null:
		_active_entities = Node3D.new()
		_active_entities.name = "ActiveEntities"
		add_child(_active_entities)
	for c in _active_entities.get_children():
		c.queue_free()
	_pattern_tracker.reset()

	if player != null and player.has_method("reset_for_sector"):
		var prev_hp: int = int(player.integrity) if "integrity" in player else 100
		player.set_physics_process(true)
		player.set_process_unhandled_input(true)
		player.reset_for_sector(Vector3(-4.5, 0.3, 0.0))
		if current_round > 0:
			var recovered: int = clampi(prev_hp + 40, 40, 100)
			player.integrity = recovered
			_last_hp = recovered
			if player.has_signal("integrity_changed"):
				player.integrity_changed.emit(recovered)
		else:
			_last_hp = 100

	var entry: Dictionary = ROSTER[current_round]
	var boss_scene: PackedScene = entry["scene"]
	var title: String = str(entry["title"])
	var boss: Node3D = boss_scene.instantiate()
	_active_entities.add_child(boss)
	boss.position = Vector3(1.6, 1.5, 0.0)
	# home_pos is captured in _ready (at the origin); set it to the real spawn so the boss circles its
	# mark instead of dipping through the deck. 1.5 m keeps feet above the floor for every y_amp.
	boss.home_pos = boss.position
	if boss.has_signal("phase_changed"):
		boss.phase_changed.connect(func(_ph: int):
			if "adaptation" in boss:
				boss.adaptation = _pattern_tracker.recommend_adaptation()
			var am := get_node_or_null("/root/AudioManager") if is_inside_tree() else null
			if am != null and am.has_method("play_boss_phase_break"):
				am.play_boss_phase_break()
			var jm := get_node_or_null("/root/JuiceManager") if is_inside_tree() else null
			if jm != null and jm.has_method("on_boss_phase_break") and is_instance_valid(boss):
				jm.on_boss_phase_break(boss.global_position, Color(1.0, 0.72, 0.20))
		)
	if boss.has_signal("hp_changed") and hud != null:
		boss.hp_changed.connect(func(hp: int, mhp: int): hud.show_boss(title, hp, mhp))
	if boss.has_signal("boss_defeated"):
		boss.boss_defeated.connect(_on_round_boss_defeated)
	if hud != null:
		hud.show_boss(title, boss.max_hp, boss.max_hp)
	if _dialogue != null and _dialogue.has_method("show_beat"):
		_dialogue.show_beat(str(entry["beat"]), 3.2)
	round_started.emit(current_round, str(entry["id"]))

func _on_round_boss_defeated() -> void:
	_run_metrics.record_enemy_ko(false)
	if current_round + 1 < ROSTER.size():
		start_round(current_round + 1)
		return
	rush_complete = true
	_run_metrics.running = false
	clear_transient_entities()
	if _active_entities != null:
		for c in _active_entities.get_children():
			if is_instance_valid(c):
				c.queue_free()
	var am := get_node_or_null("/root/AudioManager") if is_inside_tree() else null
	if am != null and am.has_method("play_victory"):
		am.play_victory(true)
	var score: int = _run_metrics.compute_style_score()
	var rank: String = _run_metrics.compute_rank()
	var gs := get_node_or_null("/root/GameState") if is_inside_tree() else null
	if gs != null and gs.has_method("record_run_result"):
		gs.record_run_result("boss_rush", _run_metrics.elapsed, score, rank, "boss_rush")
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
			vic.configure("BOSS RUSH COMPLETE", "ALL 4 SIBLINGS DEFEATED · %s · %d PTS · RANK %s" % [RunMetricsScript.format_time(_run_metrics.elapsed), score, rank], "res://scenes/stages/BossRush.tscn")
		vic.visible = true
		if vic.has_method("focus_default"):
			vic.focus_default()
	boss_rush_completed.emit(_run_metrics.elapsed, score, rank)

func _on_player_defeated() -> void:
	if rush_complete:
		return
	GameOverScript.open(self, _retry, true)

func _retry() -> void:
	_run_metrics.reset("boss_rush", "boss_rush")
	start_round(0)

func _physics_process(delta: float) -> void:
	_run_metrics.tick(delta)
	if hud != null and hud.has_method("set_run_readout"):
		hud.set_run_readout(_run_metrics.get_hud_summary())
	if player != null and player.global_position.y < -3.5:
		player.apply_pit_fall()
