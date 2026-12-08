extends Control

const PORTRAIT := preload("res://assets/textures/ui/crescent-portrait.webp")
const NAVY := Color("#0a172d")
const WHITE := Color("#edf8ff")
const CYAN := Color("#21edff")
const GOLD := Color("#ffbd5b")
const LIME := Color("#b1fa28")
const SEGMENTS := 8

var integrity_ratio := 1.0
var energy_ratio := 1.0
var air_charges := 2
var _font: FontVariation

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = FontVariation.new()
	_font.base_font = ThemeDB.fallback_font
	_font.variation_embolden = 0.8
	_font.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.20, 1), Vector2.ZERO)

func _draw() -> void:
	var shell := PackedVector2Array([
		Vector2(0, 39), Vector2(29, 4), Vector2(291, 4), Vector2(275, 28),
		Vector2(405, 28), Vector2(421, 40), Vector2(396, 72), Vector2(329, 72),
		Vector2(322, 91), Vector2(30, 91)
	])
	draw_colored_polygon(shell, NAVY)
	shell.append(shell[0])
	draw_polyline(shell, Color(0.12, 0.83, 1.0, 0.15), 7, true)
	draw_polyline(shell, CYAN, 3.0, true)
	draw_polyline(shell, WHITE, 1.1, true)
	# The dark silhouette keeps the square source art inside the bezel.
	draw_texture_rect(PORTRAIT, Rect2(27, 8, 78, 78), false)
	draw_polyline(PackedVector2Array([Vector2(5, 39), Vector2(32, 8), Vector2(49, 8)]), CYAN, 2.5, true)
	draw_polyline(PackedVector2Array([Vector2(8, 52), Vector2(33, 87), Vector2(53, 87)]), CYAN, 2.5, true)
	for index in range(2):
		_slant(Vector2(288 + index * 10, 7), 7, 18, CYAN)
	for index in range(2):
		_slant(Vector2(116 + index * 9, 89), 6, 5, CYAN)

	draw_string(_font, Vector2(112, 23), "CRESCENT DRIVER", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, WHITE)
	_draw_meter(Vector2(107, 35), "INTEGRITY", integrity_ratio, LIME)
	_draw_meter(Vector2(98, 58), "ENERGY", energy_ratio, CYAN)
	draw_string(_font, Vector2(357, 44), "AIR", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, WHITE)
	for index in range(2):
		var center := Vector2(354 + index * 24, 60)
		var lit := index < air_charges
		if lit:
			draw_arc(center, 8.0, 0, TAU, 36, Color(1.0, 0.58, 0.14, 0.24), 5, true)
		draw_arc(center, 8.0, 0, TAU, 36, GOLD if lit else Color("#697188"), 2.4, true)
		if lit:
			draw_arc(center, 7.8, 0, TAU, 36, WHITE, 0.8, true)

func _draw_meter(origin: Vector2, caption: String, fill: float, color: Color) -> void:
	_slant(origin, 66, 16, WHITE)
	draw_string(_font, origin + Vector2(7, 12), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, NAVY)
	var track := origin + Vector2(70, 0)
	_slant(track - Vector2(2, 2), 165, 20, WHITE)
	_slant(track, 160, 16, NAVY)
	for index in range(SEGMENTS):
		var cell := track + Vector2(index * 20 + 1, 1)
		var charge := clampf(fill * SEGMENTS - index, 0, 1)
		_slant(cell, 18, 14, color.darkened(0.80))
		if charge > 0.0:
			_slant(cell, 18 * charge, 14, color)
			_slant(cell + Vector2(0.8, 0.6), maxf(0.01, 18 * charge - 1.6), 2, color.lightened(0.30))

func _slant(origin: Vector2, width: float, height: float, color: Color) -> void:
	var skew := height * 0.55
	draw_colored_polygon(PackedVector2Array([
		origin + Vector2(skew, 0), origin + Vector2(skew + width, 0),
		origin + Vector2(width, height), origin + Vector2(0, height)
	]), color)
