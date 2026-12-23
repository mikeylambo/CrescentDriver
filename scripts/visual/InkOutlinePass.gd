extends Node

## Attaches the full-screen InkOutline pass to whatever Camera3D is current.
## Lives as an autoload so every stage gets consistent MM11-style silhouettes without per-scene wiring.

const INK_SHADER := preload("res://scripts/visual/InkOutline.gdshader")
const ShaderWarmup := preload("res://scripts/visual/ShaderWarmup.gd")
const PASS_NAME := "InkOutlineQuad"

var enabled: bool = true
var _mat: ShaderMaterial = null

func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var quad := cam.get_node_or_null(PASS_NAME) as MeshInstance3D
	if quad == null:
		quad = _make_quad()
		cam.add_child(quad)
		ShaderWarmup.attach(cam)   # first frame of a new stage: compile effect shaders now
	quad.visible = enabled

func _make_quad() -> MeshInstance3D:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = INK_SHADER
		_mat.render_priority = 100
	var q := MeshInstance3D.new()
	q.name = PASS_NAME
	var qm := QuadMesh.new()
	qm.size = Vector2(2.0, 2.0)
	q.mesh = qm
	q.material_override = _mat
	q.extra_cull_margin = 16384.0
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.position = Vector3(0.0, 0.0, -1.0)
	return q
