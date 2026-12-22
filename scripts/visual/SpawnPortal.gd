extends Node3D
## 0.6 s ring marker shown where an enemy is about to appear (GDD §19 spawn rule).
## Purely visual: EnemyBase.arrive() owns the countdown.

const Art = preload("res://scripts/enemies/EnemyArt.gd")
const COLOR := Color(1.0, 0.22, 0.20)

var _outer: MeshInstance3D = null
var _inner: MeshInstance3D = null
var _r := 0.5

func setup(radius: float) -> void:
	_r = maxf(0.34, radius * 1.35)
	_outer = _ring(0.05)
	_inner = _ring(0.035)
	set_progress(0.0)

func _ring(thick: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.0 - thick * 2.0
	tm.outer_radius = 1.0
	tm.rings = 32
	tm.ring_segments = 8
	mi.mesh = tm
	mi.rotation_degrees.x = 90.0
	mi.material_override = Art.flat(COLOR)
	mi.add_to_group("no_outline")
	add_child(mi)
	return mi

## k 0..1: the outer ring closes onto the spawn point while the inner ring opens to meet it.
func set_progress(k: float) -> void:
	var o := lerpf(_r * 2.1, _r, ease(k, 0.5))
	var i := lerpf(0.05, _r * 0.92, k)
	_outer.scale = Vector3(o, 1.0, o)
	_inner.scale = Vector3(i, 1.0, i)
