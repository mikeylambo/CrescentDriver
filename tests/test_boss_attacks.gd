extends RefCounted

## Every boss must actually fire in both phases. Regression: Hector's and Tyra's volleys crashed on a
## typed-array ternary every shot (and Kanon's earlier), which no suite caught because none let a
## fight run long enough to shoot.

func run(t) -> void:
	var fake_s = load("res://tests/helpers/FakePlayer.gd")
	for n in ["Kanon", "Zippora", "Hector", "Tyra"]:
		var arena := Node3D.new()
		t.root.add_child(arena)
		var pl: Node3D = fake_s.new()
		arena.add_child(pl)
		pl.position = Vector3(-2.5, 0.0, 0.0)
		var b = load("res://scripts/boss/Boss%s.gd" % n).new()
		arena.add_child(b)
		b.position = Vector3(2.0, 1.8, 0.0)
		if "home_pos" in b:
			b.home_pos = b.position
		var shots := [0]
		b.attacked.connect(func(_d: Vector2): shots[0] += 1)
		for ph in [1, 2]:
			if ph == 2:
				b.phase = 2
			var before: int = shots[0]
			for _i in 600:   # 10 s of fight at 60 Hz
				b._physics_process(1.0 / 60.0)
			t.assert_true(shots[0] > before, "%s fires in phase %d (shots %d)" % [n, ph, shots[0] - before])
		arena.queue_free()
