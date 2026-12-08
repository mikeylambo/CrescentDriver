extends Node3D

## Layered 2.5D parallax backdrop for Crescent Driver.
## apply_preset(id) builds sky → far skyline → district art → near skyline from
## data/backdrops/BackdropPresets.gd; each layer tracks the camera at its own rate and can drift.
## configure() (single painting) stays for older callers. The "Calm Backdrop" setting grades every
## layer (per-layer strength) so foreground constructs and Crescent dominate every frame.
## In the Skylight Engine finale, brighten_for_dawn() lifts the art layer to sunlit dawn.

const BACKDROP_SHADER := preload("res://scripts/visual/Backdrop.gdshader")
const PresetsScript = preload("res://data/backdrops/BackdropPresets.gd")

@export var texture_path: String = "res://assets/textures/parallax/sunline_backdrop.png"
@export var twilight_tint: Color = Color(0.80, 0.86, 0.94, 1.0)
@export var parallax_depth: float = -12.0
@export var quad_size: Vector2 = Vector2(36.0, 18.0)

## The district-art layer (kept as _quad / _mat for existing callers and tests).
var _quad: MeshInstance3D = null
var _mat: ShaderMaterial = null
var _layers: Array = []   # [{node, mat, follow, x0}]
var _calm: float = -1.0
var _base_x: float = 0.0
var preset_id: String = ""

func _ready() -> void:
	if _layers.is_empty():
		_build_single()

## Legacy single-painting setup.
func configure(tex_path: String, tint: Color = Color(0.80, 0.86, 0.94, 1.0), depth: float = -12.0) -> void:
	texture_path = tex_path
	twilight_tint = daylight_haze(tint)
	parallax_depth = depth
	if _quad != null:
		_apply_texture_and_tint()

## Clarity rule (MM11 / Dual Override): backdrops stay bright but lower-contrast than the play
## layer. A district's mood hue is kept as a light haze instead of a dark multiply.
static func daylight_haze(mood: Color) -> Color:
	var h := mood.lerp(Color(1, 1, 1, 1), 0.62)
	return Color(h.r * 0.92, h.g * 0.92, h.b * 0.92, mood.a)

func apply_preset(id: String) -> void:
	var spec: Array = PresetsScript.get_preset(id)
	if spec.is_empty():
		return
	_clear()
	preset_id = id
	for l in spec:
		var d: Dictionary = l
		var mi := _add_layer(d)
		if bool(d.get("art", false)):
			_quad = mi
			_mat = mi.material_override as ShaderMaterial
			texture_path = str(d.get("texture", ""))
			twilight_tint = daylight_haze(d.get("mood", Color.WHITE))
			parallax_depth = float(d.get("depth", -13.0))
			_apply_texture_and_tint()
	_apply_calm(true)

func _clear() -> void:
	for l in _layers:
		(l["node"] as Node).queue_free()
	_layers.clear()
	_quad = null
	_mat = null

func _add_layer(d: Dictionary) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Layer_%d" % _layers.size()
	var qm := QuadMesh.new()
	qm.size = d.get("size", quad_size)
	mi.mesh = qm
	mi.position = Vector3(0.0, float(d.get("y", 2.8)), float(d.get("depth", -13.0)))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = BACKDROP_SHADER
	m.render_priority = -10 + _layers.size()
	m.set_shader_parameter("mode", int(d.get("mode", 0)))
	m.set_shader_parameter("use_texture", false)
	m.set_shader_parameter("layer_calm", float(d.get("calm", 1.0)))
	m.set_shader_parameter("uv_drift", d.get("drift", Vector2.ZERO))
	for k in ["sky_top", "sky_bottom", "silhouette", "tint"]:
		if d.has(k):
			m.set_shader_parameter(k, d[k])
	if d.has("seed"):
		m.set_shader_parameter("seed", float(d["seed"]))
	if d.has("height"):
		m.set_shader_parameter("skyline_height", float(d["height"]))
	if d.has("lights"):
		m.set_shader_parameter("lights", float(d["lights"]))
	if int(d.get("mode", 0)) == 0 and d.has("texture") and not bool(d.get("art", false)):
		var t := _load_tex(str(d["texture"]))
		if t != null:
			m.set_shader_parameter("albedo_texture", t)
			m.set_shader_parameter("use_texture", true)
	mi.material_override = m
	add_child(mi)
	_layers.append({"node": mi, "mat": m, "follow": float(d.get("follow", 0.35)), "x0": 0.0})
	return mi

func _build_single() -> void:
	_add_layer({"mode": 0, "depth": parallax_depth, "size": quad_size, "y": 2.8, "follow": 0.35, "calm": 1.0})
	_quad = _layers[0]["node"]
	_quad.name = "BackdropQuad"
	_mat = _layers[0]["mat"]
	_apply_texture_and_tint()
	_apply_calm(true)

static func _load_tex(path: String) -> Texture2D:
	if path == "":
		return null
	if ResourceLoader.exists(path):
		var res = load(path)
		if res is Texture2D:
			return res
	var abs_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null

func _apply_texture_and_tint() -> void:
	if _mat == null:
		return
	_mat.set_shader_parameter("tint", twilight_tint)
	var t := _load_tex(texture_path)
	if t != null:
		_mat.set_shader_parameter("albedo_texture", t)
		_mat.set_shader_parameter("use_texture", true)
	if _quad != null:
		_quad.position.z = parallax_depth

func brighten_for_dawn() -> void:
	if _mat != null:
		# Semi-translucent warm dawn glaze so the golden sky behind shines through.
		_mat.set_shader_parameter("tint", Color(1.0, 0.96, 0.88, 0.42))

func update_parallax(camera_x: float) -> void:
	for l in _layers:
		var n: Node3D = l["node"]
		n.position.x = _base_x + camera_x * float(l["follow"])

## Settings → "Calm Backdrop" (GameState.calm_backdrop). Eases in/out so toggling mid-run is smooth.
static func calm_enabled() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return true
	var gs := tree.root.get_node_or_null("GameState")
	return gs == null or not ("calm_backdrop" in gs) or bool(gs.calm_backdrop)

func _apply_calm(snap: bool, delta: float = 0.0) -> void:
	var target := 1.0 if calm_enabled() else 0.0
	_calm = target if snap or _calm < 0.0 else move_toward(_calm, target, delta * 4.0)
	for l in _layers:
		(l["mat"] as ShaderMaterial).set_shader_parameter("calm", _calm)

func _process(delta: float) -> void:
	_apply_calm(false, delta)
