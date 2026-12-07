extends Label3D

## Crisp 3D Floating Damage & Callout Popup ("-28", "FRESH!", "PARRY! +15", "PHASE 2!").
## Pops upward with ease-out and fades cleanly; tagged "transient_entities".

var _elapsed: float = 0.0
var _duration: float = 0.65
var _rise_speed: float = 1.65

func setup(text_str: String, color: Color = Color(0.35, 0.96, 1.0), scale_mult: float = 1.0, duration: float = 0.65) -> void:
	text = text_str
	modulate = color
	outline_modulate = Color(0.04, 0.07, 0.14, 0.95)
	outline_size = 10
	font_size = int(round(44.0 * scale_mult))
	pixel_size = 0.0085
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true
	_duration = maxf(0.2, duration)
	add_to_group("transient_entities")

func _process(delta: float) -> void:
	_elapsed += delta
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	if t >= 1.0:
		queue_free()
		return
	position.y += _rise_speed * (1.0 - t * 0.65) * delta
	var pop := 1.0 + sin(minf(1.0, t * 4.5) * PI) * 0.22
	scale = Vector3(pop, pop, pop)
	modulate.a = 1.0 - pow(t, 2.2)
	outline_modulate.a = modulate.a * 0.95
