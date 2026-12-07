extends Node3D

## Visual Benchmark Room / Driver Lab controller: binds HUD, places Shieldbearer + Lancer, handles pit recovery.

const ShieldbearerScript = preload("res://scripts/enemies/EnemyShieldbearer.gd")
const LancerScript = preload("res://scripts/enemies/EnemyLancer.gd")
const PauseMenuScript = preload("res://scripts/ui/PauseMenu.gd")
const ParallaxScript = preload("res://scripts/visual/ParallaxBackdrop.gd")

@onready var player: Node3D = $CrescentPlayer
@onready var hud: CanvasLayer = $GameHUD

func _ready() -> void:
	var bg := ParallaxScript.new()
	bg.name = "LabBackdrop"
	add_child(bg)
	bg.configure("res://assets/textures/parallax/sunline_backdrop.png", Color(0.28, 0.36, 0.56, 1.0), -13.0)
	var pm := PauseMenuScript.new()
	pm.name = "PauseMenu"
	pm.restart_scene_path = "res://scenes/stages/BenchmarkRoom.tscn"
	add_child(pm)
	if hud != null and player != null:
		hud.bind_player(player)
	var sb := ShieldbearerScript.new()
	add_child(sb)
	sb.global_position = Vector3(1.8, 0.45, 0.0)
	var ln := LancerScript.new()
	add_child(ln)
	ln.global_position = Vector3(3.2, 3.28, 0.0)

func _physics_process(_delta: float) -> void:
	if player != null and player.global_position.y < -3.5:
		player.apply_pit_fall()
