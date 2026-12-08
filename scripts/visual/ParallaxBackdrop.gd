extends Node3D

## Layered 2.5D Parallax Backdrop for Crescent Driver.
## Loads a district's sliced GPT art texture at runtime and applies a deep twilight-slate readability tint
## so foreground cyan/gold kinetic constructs and pearl-white armor dominate every frame.
## In the Skylight Engine finale, brighten_for_dawn() smoothly lifts the tint to sunlit dawn!

@export var texture_path: String = "res://assets/textures/parallax/sunline_backdrop.png"
@export var twilight_tint: Color = Color(0.32, 0.40, 0.58, 1.0)
@export var parallax_depth: float = -12.0
@export var quad_size: Vector2 = Vector2(36.0, 18.0)

var _quad: MeshInstance3D = null
var _mat: StandardMaterial3D = null
var _base_x: float = 0.0

func _ready() -> void:
	_build_backdrop()

func configure(tex_path: String, tint: Color = Color(0.32, 0.40, 0.58, 1.0), depth: float = -12.0) -> void:
	texture_path = tex_path
	twilight_tint = tint
	parallax_depth = depth
	if _quad != null:
		_apply_texture_and_tint()

func _build_backdrop() -> void:
	if _quad != null:
		return
	_quad = MeshInstance3D.new()
	_quad.name = "BackdropQuad"
	var qm := QuadMesh.new()
	qm.size = quad_size
	_quad.mesh = qm
	_quad.position = Vector3(0.0, 2.8, parallax_depth)
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.albedo_color = twilight_tint
	_quad.material_override = _mat
	add_child(_quad)
	_apply_texture_and_tint()

func _apply_texture_and_tint() -> void:
	if _mat == null:
		return
	_mat.albedo_color = twilight_tint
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
		if loaded_tex is AtlasTexture and loaded_tex.atlas != null:
			var atlas: AtlasTexture = loaded_tex
			var size: Vector2 = atlas.atlas.get_size()
			_mat.albedo_texture = atlas.atlas
			_mat.uv1_scale = Vector3(atlas.region.size.x / size.x, atlas.region.size.y / size.y, 1)
			_mat.uv1_offset = Vector3(atlas.region.position.x / size.x, atlas.region.position.y / size.y, 0)
		elif loaded_tex != null:
			_mat.albedo_texture = loaded_tex
			_mat.uv1_scale = Vector3.ONE
			_mat.uv1_offset = Vector3.ZERO
	if _quad != null:
		_quad.position.z = parallax_depth

func brighten_for_dawn() -> void:
	if _mat != null:
		# Semi-translucent warm dawn glaze so ProceduralSkyMaterial's golden sky shines cleanly behind the silhouette
		_mat.albedo_color = Color(1.0, 0.96, 0.88, 0.42)

func update_parallax(camera_x: float) -> void:
	if _quad != null:
		_quad.position.x = _base_x + camera_x * 0.35
