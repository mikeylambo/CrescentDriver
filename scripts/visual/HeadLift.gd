extends SkeletonModifier3D
## Pitches Neck/Head up after animation so Mixamo clips retargeted onto Crescent
## don't read chin-down (worst on runs). Runs after the AnimationTree each frame.

@export var neck_deg := 6.0
@export var head_deg := 12.0
@export var axis := Vector3.RIGHT

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for pair in [["Neck", neck_deg], ["Head", head_deg]]:
		var b := sk.find_bone(pair[0])
		if b < 0 or is_zero_approx(pair[1]):
			continue
		var q := sk.get_bone_pose_rotation(b)
		sk.set_bone_pose_rotation(b, q * Quaternion(axis, deg_to_rad(-float(pair[1]))))
