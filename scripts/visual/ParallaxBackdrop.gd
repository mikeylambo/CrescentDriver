extends Node3D

## Layered 2.5D Parallax Backdrop for Crescent Driver.
## Loads a district's sliced GPT art texture at runtime and applies a light mood haze (see daylight_haze)
## so foreground cyan/gold kinetic constructs and pearl-white armor dominate every frame.
## In the Skylight Engine finale, brighten_for_dawn() smoothly lifts the tint to sunlit dawn!

@export var texture_path: String = "res://assets/textures/parallax/sunline_backdrop.png"
@export var twilight_tint: Color = Color(0.80, 0.86, 0.94, 1.0)
@export var parallax_depth: float = -12.0
@export var quad_size: Vector2 = Vector2(36.0, 18.0)

var _quad: MeshInstance3D = null
var _mat: ShaderMaterial = null
var _calm: float = -1.0
const BACKDROP_SHADER := preload("res://scripts/visual/Backdrop.gdshader")
var _base_x: float = 0.0

func _ready() -> void:
	_build_backdrop()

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

func _build_backdrop() -> void:
	if _quad != null:
		return
	_quad = MeshInstance3D.new()
	_quad.name = "BackdropQuad"
	var qm := QuadMesh.new()
	qm.size = quad_size
	_quad.mesh = qm
	_quad.position = Vector3(0.0, 2.8, parallax_depth)
	_mat = ShaderMaterial.new()
	_mat.shader = BACKDROP_SHADER
	_mat.set_shader_parameter("tint", twilight_tint)
	_mat.set_shader_parameter("use_texture", false)
	_apply_calm(true)
	_quad.material_override = _mat
	add_child(_quad)
	_apply_texture_and_tint()

func _apply_texture_and_tint() -> void:
	if _mat == null:
		return
	_mat.set_shader_parameter("tint", twilight_tint)
	if texture_path != "":
		var loaded_tex: Texture2D = null
		if ResourceLoader.exists(texture_path):
			var res = load(texture_path)
			if res is Texture2D:
				loaded_tex = res
		if loaded_tex == null:
			var abs_path := ProjectSettings.globalize_path(texture_path)
			if FileAccess.file_exists(abs_path):
				var img := Image.load_from_file(abs_path)
				if img != null and not img.is_empty():
					loaded_tex = ImageTexture.create_from_image(img)
		if loaded_tex != null:
			_mat.set_shader_parameter("albedo_texture", loaded_tex)
			_mat.set_shader_parameter("use_texture", true)
	if _quad != null:
		_quad.position.z = parallax_depth

func brighten_for_dawn() -> void:
	if _mat != null:
		# Semi-translucent warm dawn glaze so ProceduralSkyMaterial's golden sky shines cleanly behind the silhouette
		_mat.set_shader_parameter("tint", Color(1.0, 0.96, 0.88, 0.42))

func update_parallax(camera_x: float) -> void:
	if _quad != null:
		_quad.position.x = _base_x + camera_x * 0.35

## Settings → "Calm Backdrop" (GameState.calm_backdrop). Eases in/out so toggling mid-run is smooth.
static func calm_enabled() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return true
	var gs := tree.root.get_node_or_null("GameState")
	return gs == null or not ("calm_backdrop" in gs) or bool(gs.calm_backdrop)

func _apply_calm(snap: bool, delta: float = 0.0) -> void:
	if _mat == null:
		return
	var target := 1.0 if calm_enabled() else 0.0
	_calm = target if snap or _calm < 0.0 else move_toward(_calm, target, delta * 4.0)
	_mat.set_shader_parameter("calm", _calm)

func _process(delta: float) -> void:
	_apply_calm(false, delta)
