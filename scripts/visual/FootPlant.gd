extends SkeletonModifier3D
## Plants Crescent's boots while he stands: levels each sole, then lowers the body so the lowest sole
## rests on the deck. Retargeted clips leave his toes tipped up and his soles a few cm high.

## 0 = clip as authored, 1 = planted. HeroRigSetup raises it only while he stands on the ground.
var weight := 0.0

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or weight <= 0.001:
		return
	var gap := INF
	for side in ["Left", "Right"]:
		var foot := sk.find_bone(side + "Foot")
		if foot < 0:
			return
		var rest := sk.get_bone_global_rest(foot)
		var pose := sk.get_bone_global_pose(foot)
		# How far this foot has tipped from its standing pose; undo the tip but keep where it points.
		var tipped_up := (pose.basis.orthonormalized() * rest.basis.orthonormalized().inverse()) * Vector3.UP
		var level := Quaternion(tipped_up.normalized(), Vector3.UP)
		pose.basis = Basis(Quaternion.IDENTITY.slerp(level, weight)) * pose.basis
		sk.set_bone_global_pose(foot, pose)
		var toes := sk.find_bone(side + "Toes")
		if toes >= 0:
			sk.set_bone_pose_rotation(toes, sk.get_bone_pose_rotation(toes).slerp(sk.get_bone_rest(toes).basis.get_rotation_quaternion(), weight))
		gap = minf(gap, pose.origin.y - rest.origin.y)
	var hips := sk.find_bone("Hips")
	if hips >= 0:
		var h := sk.get_bone_global_pose(hips)
		h.origin.y -= gap * weight
		sk.set_bone_global_pose(hips, h)
