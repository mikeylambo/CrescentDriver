extends SceneTree

## Run against the exported PCK. Packed scenes can discard children attached
## under scene instances even when the corresponding editor scene works.
func _initialize() -> void:
	call_deferred("_verify")

func _verify() -> void:
	for path in ["SunlineSkyway", "SunrailPractice", "PendulumPractice", "BenchmarkRoom"]:
		var stage := (load("res://scenes/stages/%s.tscn" % path) as PackedScene).instantiate()
		root.add_child(stage)
		var rig := stage.get_node_or_null("CrescentPlayer/VisualRoot/HeroRig")
		if rig == null or rig.find_children("*", "MeshInstance3D", true, false).is_empty():
			push_error("Exported %s is missing Crescent's visible rig." % path)
			quit(1)
			return
		stage.free()
	print("Exported PCK: Crescent visible in campaign, practice and lab.")
	quit()
