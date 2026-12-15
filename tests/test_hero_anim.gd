extends RefCounted

## Crescent's animation driver. Regressions this guards: the run clip didn't loop, so holding a
## direction froze him on the last run frame; casting replaced the whole body (legs stopped).

func run(t) -> void:
	var rig_s = load("res://scripts/visual/HeroRigSetup.gd")
	var rig: Node3D = rig_s.new()
	t.root.add_child(rig)
	if rig.get("_tree") == null:
		t.assert_true(true, "hero anim: no Meshy model in this build, tree checks skipped")
		rig.queue_free()
		return
	var ap: AnimationPlayer = rig.get("_anim_player")
	for st in ["idle", "run", "rise", "fall", "draw", "boost"]:
		var clip: String = rig.LOCO_CLIPS[st]
		t.assert_eq(ap.get_animation(clip).loop_mode, Animation.LOOP_LINEAR, "hero anim: %s (%s) loops" % [st, clip])
	t.assert_true(rig.LOCO_CLIPS["run"] != "Run_Anime", "hero anim: run is not the head-down anime run")
	rig.play_anim("Run")
	for i in 3:
		rig._process(1.0 / 60.0)
		rig.get("_tree").advance(1.0 / 60.0)
	t.assert_eq(rig.current_loco(), "run", "hero anim: Run request reaches the run state")
	# Hold the run well past one clip length; state stays run and the clip keeps advancing.
	var tree: AnimationTree = rig.get("_tree")
	for i in 90:
		rig._process(1.0 / 60.0)
		tree.advance(1.0 / 60.0)
	t.assert_eq(rig.current_loco(), "run", "hero anim: still running after 1.5 s held")
	var sk := rig.find_child("GeneralSkeleton", true, false) as Skeleton3D
	t.assert_true(sk != null and sk.find_child("HeadLift", false, false) != null, "hero anim: HeadLift modifier attached")
	rig.play_anim("Spell_Simple_Shoot")
	tree.advance(1.0 / 60.0)
	t.assert_true(bool(tree.get("parameters/upper/active")), "hero anim: cast fires the upper-body one-shot")
	t.assert_eq(rig.current_loco(), "run", "hero anim: legs keep running while casting")
	rig.play_anim("Death_A")
	for i in 20:
		rig._process(1.0 / 60.0)
		tree.advance(1.0 / 60.0)
	t.assert_eq(rig.current_loco(), "dead", "hero anim: death state")
	rig.queue_free()
