extends SceneTree
## Renders Crescent in a list of clips (side view, 4 phases each) to PNGs for picking/reviewing.
## xvfb-run -a godot --path . --rendering-driver vulkan --script res://tools/anim/clip_sheet.gd -- OUTDIR Clip1,Clip2,...
const Rig := preload("res://scripts/visual/HeroRigSetup.gd")

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://sheet"
	var clips: PackedStringArray = (args[1] if args.size() > 1 else "Idle_A,Run_Anime").split(",")
	DirAccess.make_dir_recursive_absolute(out)
	var vp := SubViewport.new()
	vp.size = Vector2i(220, 300)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.75, 0.82, 0.9)
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.6
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 30, 0)
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0.55, 2.2)
	cam.fov = 35
	vp.add_child(cam)
	var rig := Node3D.new()
	rig.set_script(Rig)
	vp.add_child(rig)
	await process_frame
	await process_frame
	for c in clips:
		for i in 4:
			if rig.has_method("debug_pose"):
				rig.debug_pose(c, float(i) / 4.0)
			await process_frame
			await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_png("%s/%s_%d.png" % [out, c, i])
	quit()
