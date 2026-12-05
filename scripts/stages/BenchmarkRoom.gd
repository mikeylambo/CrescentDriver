extends Node3D

## Visual Benchmark Room / Driver Lab controller: binds HUD, places Shieldbearer + Lancer, handles pit recovery.

const ShieldbearerScript = preload("res://scripts/enemies/EnemyShieldbearer.gd")
const LancerScript = preload("res://scripts/enemies/EnemyLancer.gd")

@onready var player: Node3D = $CrescentPlayer
@onready var hud: CanvasLayer = $GameHUD

func _ready() -> void:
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
