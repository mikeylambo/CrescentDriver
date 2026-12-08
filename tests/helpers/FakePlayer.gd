extends Node3D
## Minimal stand-in target for boss attack tests.
var hits: int = 0
var hurt_timer: float = 0.0
func _ready() -> void:
	add_to_group("player")
func receive_hit(_kind: String, _dmg: int, _src: Node) -> void:
	hits += 1
func apply_damage(_dmg: int) -> void:
	hits += 1
