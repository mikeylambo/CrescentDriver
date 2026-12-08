extends Node3D

## Environmental hazards (art: docs/refs/hud-production/ui/04-pickups-and-hazards.png).
## Physical geometry only: damage comes from actual overlap with the hazard's live shape.
## Environmental damage goes through apply_damage (respects hurt i-frames) — Parry and the
## Pulse Ring answer enemy attacks, not the stage. Every timed hazard telegraphs before it bites.
##
## kinds:
##   spikes   — static strip. Damage + upward pop.
##   electric — floor strip on a cycle: off → telegraph (flicker) → live. Damage only when live.
##   grid     — violet energy barrier on a cycle: solid + damaging when on, passable when off.
##   pendulum — swinging ram from a pivot. Damage + knockback in its swing direction.

const HeroRigScript = preload("res://scripts/visual/HeroRigSetup.gd")
const SIGN_DIR := "res://assets/textures/hazards/"
const PLAYER_LAYER := 4

@export_enum("spikes", "electric", "grid", "pendulum") var kind: String = "spikes"
@export var width: float = 1.2
@export var damage: int = 15
## Cycle (electric / grid): off, telegraph, live seconds. Pendulum: full swing period.
@export var off_time: float = 1.4
@export var telegraph_time: float = 0.6
@export var live_time: float = 1.2
@export var phase_offset: float = 0.0
@export var swing_period: float = 2.4
@export var swing_degrees: float = 62.0
@export var arm_length: float = 2.4
@export var show_sign: bool = true

var state: String = "live"   # "off" | "telegraph" | "live"
var _t: float = 0.0
var _area: Area3D = null
var _shape: CollisionShape3D = null
var _blocker: StaticBody3D = null
var _pivot: Node3D = null
var _live_mats: Array = []
var _sign: Sprite3D = null

func _ready() -> void:
	add_to_group("hazards")
	_t = phase_offset
	match kind:
		"spikes": _build_spikes()
		"electric": _build_electric()
		"grid": _build_grid()
		"pendulum": _build_pendulum()
	if show_sign:
		_build_sign()
	_update_state()

# ------------------------------------------------------------------ build

func _make_area(size: Vector3, pos: Vector3, parent: Node3D = self) -> void:
	_area = Area3D.new()
	_area.collision_layer = 0
	_area.collision_mask = PLAYER_LAYER
	_area.monitorable = false
	_shape = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	_shape.shape = bs
	_area.position = pos
	_area.add_child(_shape)
	parent.add_child(_area)

func _mesh(m: Mesh, mat: Material, pos: Vector3, parent: Node3D = self, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

func _build_spikes() -> void:
	var base_mat := HeroRigScript.make_toon_mat(Color(0.16, 0.12, 0.16))
	var spike_mat := HeroRigScript.make_toon_mat(Color(1.0, 0.32, 0.34), Color(1.0, 0.25, 0.25), 0.25)
	var base := BoxMesh.new()
	base.size = Vector3(width, 0.1, 0.9)
	_mesh(base, base_mat, Vector3(0, 0.05, 0))
	var n := maxi(2, int(round(width / 0.3)))
	for i in n:
		var c := CylinderMesh.new()
		c.top_radius = 0.0
		c.bottom_radius = 0.13
		c.height = 0.42 if i % 2 == 0 else 0.32
		c.radial_segments = 4
		var x := -width * 0.5 + (i + 0.5) * width / n
		_mesh(c, spike_mat, Vector3(x, 0.1 + c.height * 0.5, 0))
	_make_area(Vector3(width * 0.92, 0.36, 1.0), Vector3(0, 0.24, 0))

func _build_electric() -> void:
	var rail_mat := HeroRigScript.make_toon_mat(Color(0.18, 0.2, 0.28))
	var rail := BoxMesh.new()
	rail.size = Vector3(width, 0.08, 1.0)
	_mesh(rail, rail_mat, Vector3(0, 0.04, 0))
	var strip_mat := HeroRigScript.make_toon_mat(Color(1.0, 0.86, 0.25), Color(1.0, 0.86, 0.25), 2.2)
	_live_mats.append(strip_mat)
	for z in [-0.28, 0.0, 0.28]:
		var s := BoxMesh.new()
		s.size = Vector3(width * 0.96, 0.03, 0.06)
		_mesh(s, strip_mat, Vector3(0, 0.095, z))
	# Arc zig-zags along the strip
	var n := maxi(2, int(width / 0.35))
	for i in n:
		var b := BoxMesh.new()
		b.size = Vector3(0.05, 0.34, 0.05)
		var x := -width * 0.5 + (i + 0.5) * width / n
		_mesh(b, strip_mat, Vector3(x, 0.24, 0), self, Vector3(0, 0, 28.0 if i % 2 == 0 else -28.0))
	_make_area(Vector3(width * 0.95, 0.3, 1.0), Vector3(0, 0.18, 0))

func _build_grid() -> void:
	var post_mat := HeroRigScript.make_toon_mat(Color(0.2, 0.16, 0.3))
	var h := 2.4
	for sx in [-0.5, 0.5]:
		var post := BoxMesh.new()
		post.size = Vector3(0.18, h + 0.2, 0.5)
		_mesh(post, post_mat, Vector3(sx * width, (h + 0.2) * 0.5, 0))
	var field_mat := StandardMaterial3D.new()
	field_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	field_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	field_mat.albedo_color = Color(0.78, 0.36, 1.0, 0.45)
	_live_mats.append(field_mat)
	var bars := 4
	for i in bars + 1:
		var hb := BoxMesh.new()
		hb.size = Vector3(width, 0.05, 0.05)
		_mesh(hb, field_mat, Vector3(0, 0.2 + i * (h - 0.2) / bars, 0))
	for i in 3:
		var vb := BoxMesh.new()
		vb.size = Vector3(0.05, h - 0.2, 0.05)
		_mesh(vb, field_mat, Vector3(-width * 0.5 + (i + 1) * width / 4.0, 0.2 + (h - 0.2) * 0.5, 0))
	var sheet := BoxMesh.new()
	sheet.size = Vector3(width, h - 0.2, 0.02)
	_mesh(sheet, field_mat, Vector3(0, 0.2 + (h - 0.2) * 0.5, 0))
	_blocker = StaticBody3D.new()
	_blocker.collision_layer = 1
	var bcol := CollisionShape3D.new()
	var bbs := BoxShape3D.new()
	bbs.size = Vector3(width * 0.6, h, 2.0)
	bcol.shape = bbs
	_blocker.position = Vector3(0, h * 0.5, 0)
	_blocker.add_child(bcol)
	add_child(_blocker)
	_make_area(Vector3(width * 0.75, h, 1.2), Vector3(0, h * 0.5, 0))

func _build_pendulum() -> void:
	var metal := HeroRigScript.make_toon_mat(Color(0.62, 0.5, 0.3))
	var head_mat := HeroRigScript.make_toon_mat(Color(0.95, 0.7, 0.2), Color(1.0, 0.6, 0.1), 0.15)
	var cap := CylinderMesh.new()
	cap.top_radius = 0.22
	cap.bottom_radius = 0.22
	cap.height = 0.3
	_mesh(cap, metal, Vector3.ZERO, self, Vector3(90, 0, 0))
	_pivot = Node3D.new()
	add_child(_pivot)
	var arm := BoxMesh.new()
	arm.size = Vector3(0.12, arm_length, 0.12)
	_mesh(arm, metal, Vector3(0, -arm_length * 0.5, 0), _pivot)
	var head := BoxMesh.new()
	head.size = Vector3(0.9, 0.55, 0.6)
	_mesh(head, head_mat, Vector3(0, -arm_length - 0.2, 0), _pivot)
	_make_area(Vector3(0.9, 0.6, 1.0), Vector3(0, -arm_length - 0.2, 0), _pivot)

func _build_sign() -> void:
	var p := SIGN_DIR + "hazard_" + kind + ".png"
	if not ResourceLoader.exists(p):
		return
	_sign = Sprite3D.new()
	_sign.texture = load(p)
	_sign.pixel_size = 0.0016
	_sign.shaded = false
	_sign.position = Vector3(0, 0.95, -0.55) if kind != "pendulum" else Vector3(0.55, 0.25, -0.3)
	if kind == "grid":
		_sign.position = Vector3(width * 0.5 + 0.45, 0.6, -0.3)
	add_child(_sign)

# ------------------------------------------------------------------ run

func cycle_state(t: float) -> String:
	var period := off_time + telegraph_time + live_time
	if period <= 0.0:
		return "live"
	var u := fposmod(t, period)
	if u < off_time:
		return "off"
	if u < off_time + telegraph_time:
		return "telegraph"
	return "live"

func _physics_process(dt: float) -> void:
	_t += dt
	_update_state()
	if state == "live" and _area != null:
		for body in _area.get_overlapping_bodies():
			if body.has_method("apply_damage"):
				_hurt(body)

func _update_state() -> void:
	if kind in ["electric", "grid"]:
		state = cycle_state(_t)
		var live := state == "live"
		var tele := state == "telegraph"
		var flick := 0.5 + 0.5 * sin(_t * 40.0)
		for m in _live_mats:
			if m is ShaderMaterial:
				(m as ShaderMaterial).set_shader_parameter("emission_strength", 2.2 if live else (1.2 * flick if tele else 0.0))
				(m as ShaderMaterial).set_shader_parameter("albedo_color", Color(1.0, 0.86, 0.25) if live or tele else Color(0.35, 0.32, 0.22))
			elif m is StandardMaterial3D:
				(m as StandardMaterial3D).albedo_color.a = 0.5 if live else (0.25 * flick if tele else 0.05)
		if _blocker != null:
			_blocker.process_mode = Node.PROCESS_MODE_INHERIT if live else Node.PROCESS_MODE_DISABLED
			(_blocker.get_child(0) as CollisionShape3D).disabled = not live
	elif kind == "pendulum" and _pivot != null:
		state = "live"
		_pivot.rotation.z = deg_to_rad(swing_degrees) * sin(TAU * _t / maxf(0.1, swing_period))

func _hurt(body: Node) -> void:
	if "hurt_timer" in body and float(body.get("hurt_timer")) > 0.0:
		return
	body.apply_damage(damage)
	if body.has_method("apply_external_knockback"):
		match kind:
			"spikes", "electric":
				body.apply_external_knockback(0.0, 7.5, 0.18)
			"grid":
				var dir := signf(body.global_position.x - global_position.x)
				body.apply_external_knockback((dir if dir != 0.0 else -1.0) * 6.0, 3.0, 0.2)
			"pendulum":
				var swing_dir := signf(cos(TAU * _t / maxf(0.1, swing_period)))
				body.apply_external_knockback(swing_dir * 8.0, 4.0, 0.24)
