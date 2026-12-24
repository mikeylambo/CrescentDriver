extends Node3D
## Energy on Crescent's body: ink gathering at his drawing hand, and jets on his boots while boosting.
## Only observes the player. Materials match ShaderWarmup so neither effect compiles mid-fight.

const INK := Color(0.28, 0.95, 1.0)
const JET := Color(0.25, 0.85, 1.0)
const MOTES := 6

var _body: Node = null
var _hand: BoneAttachment3D = null
var _boots: Array[BoneAttachment3D] = []
var _orb: Node3D = null
var _motes: Array[MeshInstance3D] = []
var _halo_mat: StandardMaterial3D = null
var _core: MeshInstance3D = null
var _halo: MeshInstance3D = null
var _jets: Array[Node3D] = []
var _forearm: BoneAttachment3D = null
var _wrist: MeshInstance3D = null   # Focus schemes: gold while Fresh Ink is loaded
var _wrist_mat: StandardMaterial3D = null
const FRESH := Color(1.0, 0.84, 0.26)
var _charge := 0.0   # 0..1 ink held at the hand
var _flare := 0.0    # release pop
var _thrust := 0.0   # 0..1 boot jets
var _t := 0.0

func setup(skeleton: Skeleton3D, body: Node) -> void:
	_body = body
	_hand = _attach(skeleton, "LeftHand")
	_boots = [_attach(skeleton, "LeftFoot"), _attach(skeleton, "RightFoot")]
	_halo_mat = _mat(INK, 0.38)
	_orb = Node3D.new()
	_orb.name = "HandInk"
	_orb.top_level = true
	add_child(_orb)
	_halo = _part(_orb, _ball(0.085), _halo_mat)
	_core = _part(_orb, _ball(0.036), _mat(Color(1, 1, 0.97)))
	for i in MOTES:
		_motes.append(_part(_orb, _ball(0.017), _mat(Color(1, 1, 0.97))))
	_forearm = _attach(skeleton, "LeftLowerArm")
	_wrist_mat = _mat(INK)
	var band := TorusMesh.new()
	band.inner_radius = 0.105
	band.outer_radius = 0.135
	band.rings = 20
	band.ring_segments = 8
	_wrist = _part(self, band, _wrist_mat)
	_wrist.name = "WristRing"
	_wrist.top_level = true
	_wrist.visible = false
	for i in 2:
		var j := Node3D.new()
		j.name = "BootJet%d" % i
		j.top_level = true
		add_child(j)
		_part(j, _flame(0.085, 0.62), _mat(JET, 0.55)).position.y = -0.31
		_part(j, _flame(0.042, 0.40), _mat(Color(1, 1, 0.97))).position.y = -0.20
		_jets.append(j)
	# Follow the finished pose, so nothing trails a frame behind his hand or boots.
	skeleton.skeleton_updated.connect(func():
		_step_hand()
		_step_boots())
	_orb.visible = false
	for j in _jets:
		j.visible = false
	if body.has_signal("cast_executed"):
		body.cast_executed.connect(func(_shape: Dictionary, _fresh: bool): _flare = 1.0)

func _attach(sk: Skeleton3D, bone: String) -> BoneAttachment3D:
	var a := BoneAttachment3D.new()
	a.name = "FX_" + bone
	sk.add_child(a)
	a.bone_name = bone
	return a

func _mat(col: Color, alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(col, alpha)
	m.emission_enabled = true
	m.emission = col
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func _ball(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 12
	s.rings = 6
	return s

## Points down its own -Y; wide at the boot, tapering to nothing.
func _flame(r: float, length: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = 0.0
	c.height = length
	c.radial_segments = 10
	c.rings = 1
	return c

func _part(parent: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _process(delta: float) -> void:
	if _body == null or not is_instance_valid(_body):
		return
	_t += delta
	_flare = maxf(0.0, _flare - delta * 5.0)
	var drawing := bool(_body.get("is_drawing"))
	if _in_focus():   # ink gathers at normal speed while the world is slow
		delta /= maxf(0.05, Engine.time_scale)
	_charge = move_toward(_charge, 1.0 if drawing else (0.5 if _fresh_loaded() else 0.0), delta * 9.0)
	_thrust = move_toward(_thrust, 1.0 if float(_body.get("dash_timer")) > 0.0 else 0.0, delta * (40.0 if float(_body.get("dash_timer")) > 0.0 else 7.0))

func _in_focus() -> bool:
	return "focus" in _body and _body.focus.active

func _fresh_loaded() -> bool:
	return _body.has_method("uses_focus") and _body.uses_focus() and _body.equipped.fresh_loaded and not _body.defeated

## Idle puts his drawing hand behind his body. The loaded-shot signal must still be seen.
func _in_front(at: Vector3) -> Vector3:
	return Vector3(at.x, at.y, maxf(at.z, (_body as Node3D).global_position.z + 0.45))

func _step_wrist() -> void:
	_wrist.visible = _in_focus() or _fresh_loaded()
	if not _wrist.visible:
		return
	var along := (_hand.global_position - _forearm.global_position).normalized()
	var axis := (along * 0.4 + Vector3(0, 0, 1)).normalized()   # turned to the camera, so it reads as a ring
	var side := axis.cross(Vector3.UP).normalized()
	_wrist.global_basis = Basis(side, axis, side.cross(axis)).scaled(Vector3.ONE * (1.25 if _in_focus() else 1.0 + 0.08 * sin(_t * 6.0)))
	_wrist.global_position = _in_front(_hand.global_position - along * 0.06)
	var col := INK.lightened(0.3) if _in_focus() else FRESH
	_wrist_mat.albedo_color = col
	_wrist_mat.emission = col

func _step_hand() -> void:
	_step_wrist()
	var power := maxf(_charge, _flare)
	_orb.visible = power > 0.01
	if not _orb.visible:
		return
	_orb.global_position = _hand.global_position + Vector3(0, 0, 0.10)
	if _fresh_loaded():
		_orb.global_position = _in_front(_orb.global_position)
	var col: Color = FRESH if _fresh_loaded() and not bool(_body.get("is_drawing")) else _body.get("ink_color")
	_halo_mat.albedo_color = Color(col, 0.38)
	_halo_mat.emission = col
	var pulse := 1.0 + 0.14 * sin(_t * 16.0)
	_core.scale = Vector3.ONE * maxf(0.01, power * pulse)
	_halo.scale = Vector3.ONE * maxf(0.01, power * pulse + _flare * 0.9)
	# Motes spiral in while he draws and burst out on release.
	for i in MOTES:
		var k := fposmod(_t * 1.7 + float(i) / MOTES, 1.0)
		var r := lerpf(0.24, 0.03, k) if _charge >= _flare else lerpf(0.30, 0.05, _flare)
		var a := TAU * float(i) / MOTES + _t * 5.0 + k * 2.0
		_motes[i].position = Vector3(cos(a) * r, sin(a) * r, 0.02)
		_motes[i].scale = Vector3.ONE * maxf(0.01, power * lerpf(0.4, 1.0, k))

func _step_boots() -> void:
	var on := _thrust > 0.02
	var d: Vector2 = _body.get("boost_dir")
	for i in 2:
		var j := _jets[i]
		j.visible = on
		if not on:
			continue
		var dir := Vector3(d.x, d.y, 0.0).normalized() if d != Vector2.ZERO else Vector3.UP
		j.global_position = _boots[i].global_position - dir * 0.05
		var flick := 0.86 + 0.14 * sin(_t * 70.0 + i * 2.1)
		j.global_basis = Basis(Vector3(0, 0, 1), Vector2.UP.angle_to(Vector2(dir.x, -dir.y)) * -1.0) \
			* Basis.from_scale(Vector3(0.6 + 0.4 * _thrust, maxf(0.05, _thrust * flick), 0.6 + 0.4 * _thrust))
