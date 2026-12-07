extends Node3D

## Procedural 3D Kinetic Impact VFX (expanding shock ring + radiating spark shards).
## 100% WebGL 2 compatible, zero external textures, tagged "transient_entities", auto-freed.

var _duration: float = 0.30
var _elapsed: float = 0.0
var _max_scale: float = 1.6
var _ring: MeshInstance3D = null
var _ring_mat: StandardMaterial3D = null
var _shards: Array[MeshInstance3D] = []
var _shard_vels: Array[Vector3] = []
var _base_color: Color = Color(0.28, 0.95, 1.0)

func setup(color: Color = Color(0.28, 0.95, 1.0), max_scale: float = 1.6, duration: float = 0.30, shard_count: int = 8) -> void:
	_base_color = color
	_max_scale = max_scale
	_duration = maxf(0.08, duration)
	add_to_group("transient_entities")

	_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.22
	tm.outer_radius = 0.30
	_ring.mesh = tm
	_ring.rotation_degrees.x = 90.0
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.albedo_color = Color(color.r, color.g, color.b, 0.92)
	_ring_mat.emission_enabled = true
	_ring_mat.emission = color
	_ring_mat.emission_energy_multiplier = 2.4
	_ring.material_override = _ring_mat
	add_child(_ring)

	var bm := BoxMesh.new()
	bm.size = Vector3(0.24, 0.055, 0.055)
	for i in range(maxi(0, shard_count)):
		var angle := (TAU * float(i)) / float(maxi(1, shard_count)) + float(i % 2) * 0.22
		var speed := lerpf(2.8, 5.4, float((i * 37) % 10) / 10.0) * (max_scale * 0.65)
		var shard := MeshInstance3D.new()
		shard.mesh = bm
		shard.rotation.z = angle
		shard.material_override = _ring_mat
		add_child(shard)
		_shards.append(shard)
		_shard_vels.append(Vector3(cos(angle) * speed, sin(angle) * speed, 0.0))

func _process(delta: float) -> void:
	_elapsed += delta
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	if t >= 1.0:
		queue_free()
		return
	var ease_out := 1.0 - pow(1.0 - t, 3.0)
	if _ring != null:
		var s := lerpf(0.25, _max_scale, ease_out)
		_ring.scale = Vector3(s, s, s)
	if _ring_mat != null:
		_ring_mat.albedo_color.a = (1.0 - t) * 0.92
	for i in range(_shards.size()):
		if is_instance_valid(_shards[i]):
			_shards[i].position += _shard_vels[i] * delta * (1.0 - t * 0.55)
			var sc := maxf(0.1, 1.0 - t)
			_shards[i].scale = Vector3(sc, sc, sc)
