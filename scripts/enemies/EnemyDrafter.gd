extends "res://scripts/enemies/EnemyBase.gd"
const Art = preload("res://scripts/enemies/EnemyArt.gd")

## Drafter: Royal-violet architect-drone that projects temporary 3.5s hardlight barrier walls.

var barrier_interval: float = 3.6
var barrier_duration: float = 3.5
var _clock: float = 1.6

func _init() -> void:
	max_hp = 95
	hp = 95
	hit_radius = 0.36
	is_aerial = true

func _build_mesh() -> void:
	# Faceted prism-caster: pearl crystal core with a violet heart and halo.
	Art.part(self, Art.crystal(0.24, 0.6), Art.mat(Art.PEARL))
	Art.part(self, Art.crystal(0.1, 0.26), Art.mat(Color(0.62, 0.32, 1.0), 2.2), Vector3(0, 0, 0.16))
	var halo := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.36
	tm.outer_radius = 0.44
	halo.mesh = tm
	halo.rotation_degrees = Vector3(25, 0, 20)
	halo.material_override = HeroRigScript.make_toon_mat(Color(0.55, 0.28, 1.0), Color(0.62, 0.32, 1.0), 1.8)
	add_child(halo)

func create_barrier_node() -> StaticBody3D:
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	wall.collision_mask = 0
	wall.add_to_group("transient_entities")
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.24, 1.8, 1.0)
	col.shape = box
	wall.add_child(col)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.24, 1.8, 0.6)
	mi.mesh = bm
	mi.material_override = HeroRigScript.make_toon_mat(Color(0.58, 0.32, 1.0), Color(0.65, 0.38, 1.0), 1.6)
	wall.add_child(mi)
	return wall

func _physics_process(delta: float) -> void:
	stagger_timer = maxf(0.0, stagger_timer - delta)
	_touch_player()
	_clock -= delta
	if _clock <= 0.0 and is_inside_tree() and get_parent() != null:
		_clock = barrier_interval
		var wall := create_barrier_node()
		get_parent().add_child(wall)
		wall.global_position = global_position + Vector3(-1.1, -0.3, 0.0)
		get_tree().create_timer(barrier_duration).timeout.connect(func():
			if is_instance_valid(wall):
				wall.queue_free()
		)
