extends RefCounted

## Stops mid-fight shader compiles. Godot frees a StandardMaterial3D's compiled shader when the last
## material with those settings goes away, so every cast, hit ring and enemy shot used to recompile
## its shaders (11-21 programs per cast in the web build, each one a visible stutter).
## keep() holds one material of every kind the effects use, for the whole session; attach() draws
## them once as specks in front of a new camera, so the compile happens behind the stage curtain.
##
## New effect material? Use the settings below or add yours here. tests/live_gates.gd fails if an
## effect in a real fight uses a material that is not covered.

const FloatingTextScript := preload("res://scripts/visual/FloatingText.gd")

static var _kept: Array[StandardMaterial3D] = []

static func keep() -> Array[StandardMaterial3D]:
	if _kept.is_empty():
		for alpha in [false, true]:
			for emissive in [false, true]:
				for two_sided in [false, true]:
					var m := StandardMaterial3D.new()
					m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					m.albedo_color = Color(0.5, 0.6, 0.7, 0.02 if alpha else 1.0)
					if alpha:
						m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					if emissive:
						m.emission_enabled = true
						m.emission = Color(0.5, 0.6, 0.7)
					if two_sided:
						m.cull_mode = BaseMaterial3D.CULL_DISABLED
					_kept.append(m)
	return _kept

static func covers(mat: Material) -> bool:
	if not (mat is BaseMaterial3D):
		return true   # ShaderMaterials share one preloaded shader
	for m in keep():
		if _key(m) == _key(mat as BaseMaterial3D):
			return true
	return false

## The settings that decide which shader a material compiles to (Godot does not expose the shader).
static func _key(m: BaseMaterial3D) -> Array:
	return [m.shading_mode, m.transparency, m.emission_enabled, m.cull_mode, m.blend_mode, m.depth_draw_mode,
		m.no_depth_test, m.billboard_mode, m.vertex_color_use_as_albedo, m.rim_enabled, m.normal_enabled,
		m.grow, m.proximity_fade_enabled, m.albedo_texture != null]

static func attach(cam: Camera3D) -> void:
	var holder := Node3D.new()
	holder.name = "ShaderWarmup"
	holder.position = Vector3(0, 0, -4.0)
	cam.add_child(holder)
	var speck := BoxMesh.new()
	speck.size = Vector3.ONE * 0.004
	var x := 0.0
	for m in keep():
		var mi := MeshInstance3D.new()
		mi.mesh = speck
		mi.material_override = m
		mi.position.x = x
		x += 0.01
		holder.add_child(mi)
	var lbl: Label3D = FloatingTextScript.new()
	lbl.setup("-0123456789", Color(1, 1, 1, 0.02), 1.0, 5.0)
	lbl.pixel_size = 0.00002
	holder.add_child(lbl)
	# Count drawn frames, not time: a slow machine can spend a whole second on the first frame.
	for i in 4:
		await RenderingServer.frame_post_draw
	if is_instance_valid(holder):
		holder.queue_free()
