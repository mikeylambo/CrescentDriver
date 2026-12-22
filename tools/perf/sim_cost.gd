extends SceneTree
## CPU cost of one whole headless frame per arena (GDD §36 gameplay budget: 2 ms), timed with the clock
## between physics steps, so it is an upper bound on the gameplay step. "load" is the arena build hitch.
## Performance.TIME_PHYSICS_PROCESS is not used: it only updates once a second, with the worst step.
## real frame rate has to come from Pause → Copy Playtest Report on the target machine.
## Run: godot --headless --path . --fixed-fps 60 --script res://tools/perf/sim_cost.gd
func _initialize() -> void:
	await process_frame
	for key in ["SunlineSkyway", "PendulumWorks", "CanopyTerraces", "KeystoneHeights"]:
		var st: Node = load("res://scenes/stages/%s.tscn" % key).instantiate()
		root.add_child(st)
		var line: String = key + ":"
		for sector in 4:
			var t0 := Time.get_ticks_usec()
			st.load_sector(sector)
			var load_ms := (Time.get_ticks_usec() - t0) / 1000.0
			var last := 0
			st.get_node("CrescentPlayer").integrity = 100000
			var ms := []
			for i in 300:
				await physics_frame
				if i > 50:
					ms.append((Time.get_ticks_usec() - last) / 1000.0)
				last = Time.get_ticks_usec()
			ms.sort()
			line += "  s%d p50 %.2f p95 %.2f load %.0f |" % [sector + 1, ms[ms.size() / 2], ms[int(ms.size() * 0.95)], load_ms]
		print(line + "  ms")
		st.queue_free()
		await process_frame
	quit()
