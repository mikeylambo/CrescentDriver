extends Node3D

## Traveling Hybrid/Raw energy construct or Radial Burst shockwave on the Z=0 plane.

const CombatResolverScript = preload("res://scripts/combat/CombatResolver.gd")

signal hit_enemy(enemy: Node, is_radial: bool, killed: bool)

var shape_type: String = "line"
var pts: PackedVector2Array = PackedVector2Array()
var vel: Vector2 = Vector2.ZERO
var damage: int = 32
var life: float = 1.15
var max_life: float = 1.15
var is_fresh: bool = false
var is_returning: bool = false
var has_turned: bool = false
var ricochet_bounces: int = 0
## Sibling rule this construct has actually shown ("ricochet" after a bounce, "split" pieces,
## "afterimage" echo). Sealed Prism Shards check it.
var rule_tag: String = ""
var split_enabled: bool = false
var has_split: bool = false
var accent_color: Color = Color(0.39, 0.90, 0.96)
var radial_radius: float = 0.24
var radial_prev_radius: float = 0.0
var radial_reach: float = 2.20
var owner_player: Node3D = null
var _hit_ids: Dictionary = {}
var _mesh_inst: MeshInstance3D = null

func setup(params: Dictionary) -> void:
	add_to_group("transient_entities")
	shape_type = str(params.get("type", "line"))
	pts = params.get("pts", PackedVector2Array()).duplicate()
	var dir: Vector2 = params.get("dir", Vector2.RIGHT).normalized()
	if dir.length_squared() < 0.001:
		dir = Vector2.RIGHT
	var speed: float = float(params.get("speed", 4.3))
	var keep_y: bool = shape_type in ["line", "raw"] or bool(params.get("preserve_dir_y", false))
	vel = Vector2(dir.x, -dir.y) * speed if keep_y else Vector2(dir.x * speed, 0.0)
	if params.has("initial_hit_ids"):
		_hit_ids = params.get("initial_hit_ids").duplicate()
	damage = int(params.get("damage", 32))
	is_fresh = bool(params.get("is_fresh", false))
	is_returning = bool(params.get("returning", false))
	ricochet_bounces = int(params.get("ricochet_bounces", 0))
	rule_tag = str(params.get("rule_tag", ""))
	split_enabled = bool(params.get("split_enabled", false))
	accent_color = params.get("accent_color", Color(0.68, 0.98, 1.0) if is_fresh else Color(0.39, 0.90, 0.96))
	owner_player = params.get("owner_player", null)
	if shape_type == "circle":
		max_life = 0.38
		life = 0.38
		radial_reach = float(params.get("reach", 2.20))
		vel = Vector2.ZERO
	else:
		max_life = float(params.get("life", 1.15))
		life = max_life
	_build_visual()

func try_wall_bounce(normal: Vector2) -> bool:
	if ricochet_bounces <= 0:
		return false
	ricochet_bounces -= 1
	rule_tag = "ricochet"
	var old_ang := vel.angle()
	vel = vel.bounce(normal.normalized())
	var delta_ang := vel.angle() - old_ang
	var rotated := PackedVector2Array()
	for q in pts:
		# pts are in pad space (Y inverted vs world Y), so negate angle for pad-space rotation
		rotated.append(q.rotated(-delta_ang))
	pts = rotated
	_build_visual()
	return true

func build_split_children() -> Array:
	if has_split:
		return []
	has_split = true
	var rem_life := maxf(0.25, life)
	life = 0.0 # Deactivate parent immediately so it can NEVER double-hit on the split frame
	var spd := maxf(1.0, vel.length())
	var base_ang := vel.angle()
	var small_pts := PackedVector2Array()
	for q in pts:
		small_pts.append(q * 0.65)
	var child_dmg := maxi(8, int(round(float(damage) * 0.48)))
	var out: Array = []
	for off in [-0.32, 0.0, 0.32]:
		var ang: float = base_ang + off
		out.append({
			"type": shape_type,
			"pts": small_pts,
			"dir": Vector2(cos(ang), -sin(ang)),
			"speed": spd,
			"damage": child_dmg,
			"life": rem_life,
			"is_fresh": false,
			"returning": is_returning,
			"ricochet_bounces": ricochet_bounces,
			"split_enabled": false,
			"rule_tag": "split",
			"preserve_dir_y": true,
			"initial_hit_ids": _hit_ids.duplicate(),
			"accent_color": Color(0.18, 0.92, 0.56),
			"owner_player": owner_player,
		})
	return out

func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return

	if split_enabled and not has_split and (max_life - life) >= 0.22:
		var specs := build_split_children()
		if is_inside_tree() and get_parent() != null:
			var jm_sp := get_node_or_null("/root/JuiceManager")
			if jm_sp != null and jm_sp.has_method("spawn_vfx"):
				jm_sp.spawn_vfx(global_position, Color(0.18, 0.92, 0.56), 1.35, 0.24, 6)
				jm_sp.spawn_callout(global_position, "SPLIT!", Color(0.28, 1.0, 0.64), 0.95)
			for sp in specs:
				var child = get_script().new()
				child.setup(sp)
				get_parent().add_child(child)
				child.global_position = global_position
				if owner_player != null and is_instance_valid(owner_player) and owner_player.has_method("_on_construct_hit_enemy"):
					child.hit_enemy.connect(owner_player._on_construct_hit_enemy)
		queue_free()
		return

	if shape_type == "circle":
		radial_prev_radius = radial_radius
		var k := clampf(1.0 - (life / maxf(0.01, max_life)), 0.0, 1.0)
		radial_radius = lerpf(0.24, radial_reach, k)
		_update_radial_visual()
		_check_radial_hits()
		return

	if is_returning and life < max_life * 0.48 and owner_player != null and is_instance_valid(owner_player):
		if not has_turned:
			has_turned = true
			_hit_ids.clear()
		var target_pos := Vector2(owner_player.global_position.x, owner_player.global_position.y + 0.46)
		var to_p := target_pos - Vector2(global_position.x, global_position.y)
		if to_p.length() < 0.35:
			queue_free()
			return
		vel = to_p.normalized() * 5.40

	var next_pos := global_position + Vector3(vel.x * delta, vel.y * delta, 0.0)
	if ricochet_bounces > 0 and get_world_3d() != null:
		var query := PhysicsRayQueryParameters3D.create(global_position, next_pos, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			var n3: Vector3 = hit.get("normal", Vector3.LEFT)
			if try_wall_bounce(Vector2(n3.x, n3.y)):
				next_pos = hit.get("position", next_pos) + n3 * 0.05
				var jm_ric := get_node_or_null("/root/JuiceManager")
				if jm_ric != null and jm_ric.has_method("spawn_vfx"):
					jm_ric.spawn_vfx(next_pos, Color(0.0, 0.65, 1.0), 1.25, 0.22, 6)
					jm_ric.spawn_callout(next_pos, "RICOCHET!", Color(0.35, 0.85, 1.0), 0.95)

	global_position = Vector3(next_pos.x, next_pos.y, 0.0)
	_check_polyline_hits()

func _check_radial_hits() -> void:
	if not is_inside_tree():
		return
	var pos2 := Vector2(global_position.x, global_position.y)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or _hit_ids.has(enemy.get_instance_id()) or enemy.get("arriving") == true:
			continue
		var ep := Vector2(enemy.global_position.x, enemy.global_position.y)
		var er: float = float(enemy.get("hit_radius")) if "hit_radius" in enemy else 0.35
		var d := pos2.distance_to(ep)
		if d - er <= radial_radius and d + er >= radial_prev_radius - 0.15:
			_hit_ids[enemy.get_instance_id()] = true
			if enemy.has_method("take_hit"):
				var killed: bool = enemy.take_hit(damage, pos2, 3.0, true)
				hit_enemy.emit(enemy, true, killed)
				var jm_r := get_node_or_null("/root/JuiceManager")
				if jm_r != null and jm_r.has_method("on_impact"):
					jm_r.on_impact(enemy.global_position, damage, is_fresh, shape_type == "raw", "KO!" if killed else "", ep - pos2)
				var am_r := get_node_or_null("/root/AudioManager")
				if am_r != null and killed and am_r.has_method("play_ko"):
					am_r.play_ko()
				elif am_r != null and am_r.has_method("play_hit"):
					am_r.play_hit(is_fresh)

func _check_polyline_hits() -> void:
	if not is_inside_tree() or pts.size() < 2:
		return
	var pos2 := Vector2(global_position.x, global_position.y)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or _hit_ids.has(enemy.get_instance_id()) or enemy.get("arriving") == true:
			continue
		var ep := Vector2(enemy.global_position.x, enemy.global_position.y)
		var er: float = float(enemy.get("hit_radius")) if "hit_radius" in enemy else 0.35
		var impact := _closest_hit_point(ep, pos2, er + 0.14)
		if impact != Vector2.INF:
			_hit_ids[enemy.get_instance_id()] = true
			if enemy.has_method("take_hit"):
				var killed: bool = enemy.take_hit(damage, impact, 1.2 if is_fresh else 0.6, false)
				hit_enemy.emit(enemy, false, killed)
				var jm_p := get_node_or_null("/root/JuiceManager")
				if jm_p != null and jm_p.has_method("on_impact"):
					jm_p.on_impact(Vector3(impact.x, impact.y, 0.0), damage, is_fresh, shape_type == "raw", "KO!" if killed else "", ep - pos2)
				var am_p := get_node_or_null("/root/AudioManager")
				if am_p != null and killed and am_p.has_method("play_ko"):
					am_p.play_ko()
				elif am_p != null and am_p.has_method("play_hit"):
					am_p.play_hit(is_fresh)

func _closest_hit_point(target: Vector2, origin: Vector2, radius: float) -> Vector2:
	for i in range(1, pts.size()):
		var a := origin + Vector2(pts[i - 1].x, -pts[i - 1].y)
		var b := origin + Vector2(pts[i].x, -pts[i].y)
		var ab := b - a
		var denom := ab.length_squared()
		var k := clampf((target - a).dot(ab) / denom, 0.0, 1.0) if denom > 0.00001 else 0.0
		var closest := a + ab * k
		if target.distance_to(closest) <= radius:
			return closest
	return Vector2.INF

func _build_visual() -> void:
	if _mesh_inst == null:
		_mesh_inst = MeshInstance3D.new()
		add_child(_mesh_inst)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.84, 0.42) if shape_type == "circle" else accent_color
	mat.emission_enabled = true
	mat.emission = mat.albedo_color
	mat.emission_energy_multiplier = 2.0 if is_fresh else 1.5
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh_inst.material_override = mat

	if shape_type == "circle":
		_update_radial_visual()
		return

	var im := ImmediateMesh.new()
	if pts.size() >= 2:
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var half_w := 0.105 if is_fresh else 0.068
		for i in range(pts.size()):
			var p2 := Vector2(pts[i].x, -pts[i].y)
			var tangent := Vector2.RIGHT
			if i + 1 < pts.size():
				tangent = (Vector2(pts[i + 1].x, -pts[i + 1].y) - p2).normalized()
			elif i > 0:
				tangent = (p2 - Vector2(pts[i - 1].x, -pts[i - 1].y)).normalized()
			var t_rat := float(i) / float(maxi(1, pts.size() - 1))
			var w := half_w * lerpf(0.45, 1.0, sin(t_rat * PI))
			var perp := Vector2(-tangent.y, tangent.x) * w
			im.surface_add_vertex(Vector3(p2.x + perp.x, p2.y + perp.y, 0.0))
			im.surface_add_vertex(Vector3(p2.x - perp.x, p2.y - perp.y, 0.0))
		im.surface_end()
	_mesh_inst.mesh = im

	# Fresh Ink gets a luminous golden outer aura halo behind the primary ribbon
	if is_fresh and pts.size() >= 2 and get_node_or_null("FreshAura") == null:
		var aura := MeshInstance3D.new()
		aura.name = "FreshAura"
		aura.mesh = im
		aura.scale = Vector3(1.12, 1.35, 1.0)
		aura.position = Vector3(0.0, 0.0, -0.04)
		var amat := StandardMaterial3D.new()
		amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		amat.cull_mode = BaseMaterial3D.CULL_DISABLED
		amat.albedo_color = Color(1.0, 0.86, 0.30, 0.48)
		amat.emission_enabled = true
		amat.emission = Color(1.0, 0.86, 0.30)
		amat.emission_energy_multiplier = 2.2
		aura.material_override = amat
		add_child(aura)

func _update_radial_visual() -> void:
	if _mesh_inst == null:
		return
	var im := ImmediateMesh.new()
	var segs := 28
	var inner := maxf(0.05, radial_radius - 0.12)
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(segs + 1):
		var a := TAU * float(i) / float(segs)
		var ca := cos(a)
		var sa := sin(a)
		im.surface_add_vertex(Vector3(ca * radial_radius, sa * radial_radius, 0.0))
		im.surface_add_vertex(Vector3(ca * inner, sa * inner, 0.0))
	im.surface_end()
	_mesh_inst.mesh = im
