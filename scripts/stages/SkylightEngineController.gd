extends Node3D

const GameOverScript := preload("res://scripts/ui/GameOverOverlay.gd")

## Finale — The Skylight Engine.
## Starts in deep twilight with 4 misaligned concentric sibling rings spinning around the sun-prism core.
## Sketching Fresh Ink / Raw energy arcs stabilizes each ring; stabilizing all 4 breaks dawn across Meridian!

const HeroRigScript = preload("res://scripts/visual/HeroRigSetup.gd")
const EnemyProjectileScript = preload("res://scripts/enemies/EnemyProjectile.gd")
const ParallaxScript = preload("res://scripts/visual/ParallaxBackdrop.gd")
const DialogueScript = preload("res://scripts/ui/DialogueBanner.gd")
const PauseMenuScript = preload("res://scripts/ui/PauseMenu.gd")

signal ring_stabilized(count: int)
signal dawn_achieved

var rings_stabilized: int = 0
var dawn_broken: bool = false
var _clock: float = 0.0
var _hazard_timer: float = 1.8
var _rings: Array[MeshInstance3D] = []
var _backdrop: Node3D = null
var _dialogue: CanvasLayer = null
var _pause_menu: CanvasLayer = null

const RING_COLORS: Array[Color] = [
	Color(0.0, 0.47, 1.0),   # Kanon — Electric Blue
	Color(1.0, 0.62, 0.0),   # Zippora — Amber Gold
	Color(0.0, 0.78, 0.46),  # Hector — Vivid Emerald
	Color(0.48, 0.23, 1.0),  # Tyra — Royal Violet
]

@onready var player: Node3D = $CrescentPlayer
@onready var hud: CanvasLayer = $GameHUD
@onready var victory_overlay: CanvasLayer = $VictoryOverlay
@onready var world_env: WorldEnvironment = $WorldEnvironment

func _ready() -> void:
	# Duplicate sky material so dawn transition never mutates shared sub-resource across replays
	if world_env != null and world_env.environment != null and world_env.environment.sky != null:
		world_env.environment = world_env.environment.duplicate(true)
	_backdrop = ParallaxScript.new()
	_backdrop.name = "SkylightBackdrop"
	add_child(_backdrop)
	_backdrop.apply_preset("skylight")
	_dialogue = DialogueScript.new()
	_dialogue.name = "DialogueBanner"
	add_child(_dialogue)
	_dialogue.show_beat("skylight_intro", 4.2)
	_pause_menu = PauseMenuScript.new()
	_pause_menu.name = "PauseMenu"
	_pause_menu.restart_scene_path = "res://scenes/stages/SkylightEngine.tscn"
	add_child(_pause_menu)
	_build_skylight_rings()
	if hud != null and player != null:
		hud.bind_player(player)
	if player != null:
		if player.has_signal("cast_executed"):
			player.cast_executed.connect(_on_player_cast)
		if player.has_signal("player_defeated"):
			player.player_defeated.connect(_on_player_defeated)
	if victory_overlay != null:
		victory_overlay.visible = false
	if hud != null:
		hud.show_boss("THE SKYLIGHT ENGINE — STABILIZE 4 RINGS (RAW / FRESH INK)", 4, 4)

func _build_skylight_rings() -> void:
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.55
	sm.height = 1.1
	core.mesh = sm
	core.position = Vector3(2.2, 2.6, -1.2)
	core.material_override = HeroRigScript.make_toon_mat(Color(1.0, 0.92, 0.55), Color(1.0, 0.88, 0.40), 2.2)
	add_child(core)

	for i in range(4):
		var r := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 1.15 + float(i) * 0.42
		tm.outer_radius = 1.28 + float(i) * 0.42
		r.mesh = tm
		r.position = Vector3(2.2, 2.6, -1.2)
		r.rotation_degrees = Vector3(25.0 + i * 18.0, i * 22.0, 0.0)
		r.material_override = HeroRigScript.make_toon_mat(RING_COLORS[i], RING_COLORS[i], 1.8)
		add_child(r)
		_rings.append(r)

func _on_player_cast(shape_data: Dictionary, is_fresh: bool) -> void:
	if dawn_broken:
		return
	var stype: String = str(shape_data.get("type", "none"))
	if stype == "arch" or stype == "none":
		return
	var is_raw: bool = bool(shape_data.get("is_raw", false))
	var cost: int = int(shape_data.get("cost", 0))
	if is_fresh and (is_raw or cost >= 16):
		stabilize_next_ring(is_raw)

func stabilize_next_ring(_used_raw: bool = false) -> void:
	if dawn_broken:
		return
	rings_stabilized = mini(4, rings_stabilized + 1)
	if rings_stabilized - 1 < _rings.size():
		_rings[rings_stabilized - 1].rotation_degrees = Vector3(90.0, 0.0, 0.0)
	var jm_ring := get_node_or_null("/root/JuiceManager") if is_inside_tree() else null
	if jm_ring != null and jm_ring.has_method("spawn_vfx"):
		var col := RING_COLORS[clampi(rings_stabilized - 1, 0, 3)]
		jm_ring.spawn_vfx(Vector3(2.2, 2.6, 0.0), col, 2.4, 0.36, 10)
		jm_ring.spawn_callout(Vector3(2.2, 2.6, 0.0), "RING %d/4 ALIGNED!" % rings_stabilized, col, 1.2)
		jm_ring.trigger_shake(0.16, 0.16)
	ring_stabilized.emit(rings_stabilized)
	if hud != null:
		hud.show_boss("THE SKYLIGHT ENGINE — %d/4 RINGS ALIGNED" % rings_stabilized, 4 - rings_stabilized, 4)
	if rings_stabilized >= 4:
		_trigger_dawn()

func _trigger_dawn() -> void:
	dawn_broken = true
	if is_inside_tree():
		for node in get_tree().get_nodes_in_group("transient_entities"):
			if is_instance_valid(node):
				node.queue_free()
	if _backdrop != null and _backdrop.has_method("brighten_for_dawn"):
		_backdrop.brighten_for_dawn()
	var am := get_node_or_null("/root/AudioManager") if is_inside_tree() else null
	if am != null and am.has_method("play_victory"):
		am.play_victory(true)
	var jm_d := get_node_or_null("/root/JuiceManager") if is_inside_tree() else null
	if jm_d != null and jm_d.has_method("on_dawn_break"):
		jm_d.on_dawn_break(Vector3(2.2, 2.6, 0.0))
	if _dialogue != null and _dialogue.has_method("show_beat"):
		_dialogue.show_beat("skylight_clear", 5.0)
	# Shift WorldEnvironment from deep twilight to blazing golden dawn!
	var env_node := world_env if world_env != null else get_node_or_null("WorldEnvironment") as WorldEnvironment
	if env_node != null and env_node.environment != null and env_node.environment.sky != null:
		var mat := env_node.environment.sky.sky_material as ProceduralSkyMaterial
		if mat != null:
			mat.sky_top_color = Color(0.18, 0.56, 0.96, 1.0)
			mat.sky_horizon_color = Color(1.0, 0.84, 0.54, 1.0)
	var gs := get_node_or_null("/root/GameState") if is_inside_tree() else null
	if gs != null:
		gs.campaign_complete = true
		var sm := get_node_or_null("/root/SaveManager")
		if sm != null:
			sm.save_state(gs)
	if player != null:
		player.cancel_active_draw()
		player.set_physics_process(false)
		player.set_process_unhandled_input(false)
	if hud != null:
		hud.hide_boss()
	var vic := victory_overlay if victory_overlay != null else get_node_or_null("VictoryOverlay")
	if vic != null:
		if vic.has_method("configure"):
			vic.configure("THE SKYLIGHT ENGINE STABILIZED", "DAWN BREAKS OVER MERIDIAN · ALL FOUR SIBLINGS RECONCILED", "res://scenes/stages/SkylightEngine.tscn")
		vic.visible = true
		if vic.has_method("focus_default"):
			vic.focus_default()
	dawn_achieved.emit()

func _on_player_defeated() -> void:
	if dawn_broken:
		return
	GameOverScript.open(self, _retry, false)

func _retry() -> void:
	rings_stabilized = 0
	dawn_broken = false
	_hazard_timer = 1.8
	for i in range(_rings.size()):
		if is_instance_valid(_rings[i]):
			_rings[i].rotation_degrees = Vector3(25.0 + i * 18.0, i * 22.0, 0.0)
	if is_inside_tree():
		for node in get_tree().get_nodes_in_group("transient_entities"):
			if is_instance_valid(node):
				node.queue_free()
	if hud != null:
		hud.show_boss("THE SKYLIGHT ENGINE — STABILIZE 4 RINGS (RAW / FRESH INK)", 4, 4)
	if player != null and player.has_method("reset_for_sector"):
		player.set_physics_process(true)
		player.set_process_unhandled_input(true)
		player.reset_for_sector(Vector3(-4.5, 0.3, 0.0))

func _physics_process(delta: float) -> void:
	_clock += delta
	for i in range(_rings.size()):
		if i >= rings_stabilized:
			_rings[i].rotation_degrees.z += delta * (48.0 + i * 16.0)
	if dawn_broken or player == null:
		return
	if player.global_position.y < -3.5:
		player.apply_pit_fall()
	_hazard_timer -= delta
	if _hazard_timer <= 0.0:
		_hazard_timer = 1.65
		var p := EnemyProjectileScript.new()
		var d := Vector2(player.global_position.x - 2.2, (player.global_position.y + 0.46) - 2.6).normalized()
		p.setup(d, 2.8, 12, RING_COLORS[rings_stabilized % 4])
		add_child(p)
		p.global_position = Vector3(2.2, 2.6, 0.0)
