extends SceneTree
## Screenshot any scene after N frames: godot --path . --script res://tools/anim/ui_shot.gd -- SCENE OUT.png [frames]
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var frames := int(a[2]) if a.size() > 2 else 30
	change_scene_to_file(a[0])
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a[1])
	quit()
