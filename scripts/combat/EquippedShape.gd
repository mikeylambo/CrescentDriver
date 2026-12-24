extends RefCounted
## A shape held ready to fire, on its own: no player, no input, no time scale. Drawing makes one,
## equipping keeps it, firing turns it to an aim. Points are pad space (Y down) and stored pointing
## right, so any aim is one mirror and one turn away.

const AIMED := ["line", "crescent", "raw"]   # the ring surrounds him, the bridge rises in front

var type := "line"
var title := "Piercing Line"
var points := PackedVector2Array([Vector2(-0.35, 0.0), Vector2(0.35, 0.0)])
var returning := false       # Reverse Crescent. Kept from the drawing: a mirrored stroke must not change it.
var cost := 12
var fresh_loaded := false    # Fresh Ink waiting for the next shot
var is_raw := false
var straight := true
var is_drawn := false        # false for the plain Line he starts with
var stroke := PackedVector2Array()   # as the hand made it, for the playtest report
var turn := 0.0
var length := 0.0

## From a GestureClassifier result. `facing` is the way he faced while drawing.
static func from_drawing(shape: Dictionary, drawn: PackedVector2Array, facing: float) -> RefCounted:
	var e = new()
	e.type = str(shape.get("type", "line"))
	e.title = str(shape.get("name", e.type))
	e.cost = int(shape.get("cost", 12))
	e.is_raw = bool(shape.get("is_raw", false))
	e.straight = bool(shape.get("straight", e.type == "line"))
	e.turn = float(shape.get("turn", 0.0))
	e.length = float(shape.get("length", 0.0))
	e.returning = e.type == "crescent" and e.turn < 0.0
	e.stroke = drawn
	e.is_drawn = true
	e.fresh_loaded = true
	e.points = shape.get("pts", PackedVector2Array())
	if e.type in AIMED:
		# Lines and Raw point along themselves. A crescent points the way he faced.
		var forward := Vector2(facing, 0.0)
		if e.type != "crescent" and shape.get("dir", Vector2.ZERO) != Vector2.ZERO:
			forward = shape["dir"]
		e.points = _turned(e.points, forward, Vector2.RIGHT)
	return e

## The shape as a cast, pointing along `aim` (pad space). `facing` decides the side for a vertical aim.
func aimed(aim: Vector2, facing: float) -> Dictionary:
	if aim == Vector2.ZERO or not type in AIMED:
		aim = Vector2(facing, 0.0)
	aim = aim.normalized()
	var out := {
		"type": type, "name": title, "cost": cost, "is_raw": is_raw, "straight": straight, "turn": turn,
		"length": length, "returning": returning, "dir": aim, "aimed": true, "pts": points.duplicate(),
	}
	if type in AIMED:
		out["pts"] = _turned(points, Vector2.RIGHT, aim, facing)
	if fresh_loaded:
		out["drawn"] = stroke
	return out

## Moves points from one heading to another. Crossing between left and right mirrors them first, so
## the top of the drawing stays the top.
static func _turned(pts: PackedVector2Array, from: Vector2, to: Vector2, side: float = 1.0) -> PackedVector2Array:
	var to_left := to.x < -0.001 or (absf(to.x) <= 0.001 and side < 0.0)
	var flip := (from.x < -0.001) != to_left
	if flip:
		from.x = -from.x
	var ang := from.angle_to(to)
	var out := PackedVector2Array()
	for q in pts:
		out.append((Vector2(-q.x, q.y) if flip else q).rotated(ang))
	return out
