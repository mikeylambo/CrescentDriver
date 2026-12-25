extends SceneTree
## Live gate: plays spawn warnings, Prism Shards and Time Attack ghosts through real physics frames.
## Run: godot --headless --path . --fixed-fps 60 --script res://tests/live_gates.gd   (must exit 0)
## Uses profile slot 3 in memory and restores nothing: run with XDG_DATA_HOME set to keep real saves.

const Unlocks := preload("res://data/Unlocks.gd")
const Ghost := preload("res://scripts/stages/GhostRun.gd")
const Shard := preload("res://scripts/stages/PrismShard.gd")
const SCENES := {
	"sunline": "res://scenes/stages/SunlineSkyway.tscn", "pendulum": "res://scenes/stages/PendulumWorks.tscn",
	"canopy": "res://scenes/stages/CanopyTerraces.tscn", "keystone": "res://scenes/stages/KeystoneHeights.tscn",
}
var _pass := 0
var _fail := 0
var gs: Node
var stage: Node3D
var player: CharacterBody3D

func ok(cond: bool, msg: String) -> void:
	if cond:
		_pass += 1
	else:
		_fail += 1
		printerr("FAIL: " + msg)

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func open_stage(key: String, sector: int, mode: String = "story") -> void:
	if stage != null:
		stage.queue_free()
		await frames(2)
	gs.run_mode = mode
	stage = load(SCENES[key]).instantiate()
	root.add_child(stage)
	player = stage.get_node("CrescentPlayer")
	player.input_override = {}
	if sector > 0:
		stage.load_sector(sector)
	await frames(2)

func enemies() -> Array:
	return get_nodes_in_group("enemies").filter(func(e): return not e.is_queued_for_deletion())

func shard(id: String) -> Node3D:
	for s in get_nodes_in_group("prism_shards"):
		if s.shard_id == id and not s.is_queued_for_deletion():
			return s
	return null

func _initialize() -> void:
	await process_frame
	gs = root.get_node("GameState")
	gs.active_slot = 3
	gs.reset_progress_for_new_game()
	gs.haptics_enabled = false
	ok(gs.draw_scheme == "focus_hold", "a new player starts on Hold R2")
	gs.draw_scheme = "classic"   # the parts below test Classic unless they say otherwise
	# Optional part names after "--" (spawns shards seals effects ghost body defeat kit focus) so parts can run side by side.
	var only := OS.get_cmdline_user_args()
	for part in ["spawns", "shards", "seals", "effects", "ghost", "body", "defeat", "kit", "focus"]:
		if only.is_empty() or part in only:
			await call("test_" + part)
	print("=== LIVE SUMMARY: %d passed, %d failed ===" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)

func test_spawns() -> void:
	await open_stage("sunline", 1)
	var list := enemies()
	ok(list.size() == 4, "Mirror Overpass spawns 4 enemies")
	ok(list.all(func(e): return e.arriving and not e.is_physics_processing()), "enemies start as a ring marker")
	var hp0: int = list[0].hp
	list[0].take_hit(50, Vector2.ZERO, 0.0, true)
	ok(list[0].hp == hp0, "a marker cannot be hit")
	await frames(28)
	ok(list.all(func(e): return e.arriving), "still only a marker at 0.5 s")
	await frames(10)
	ok(list.all(func(e): return not e.arriving and e.is_physics_processing()), "all present after 0.6 s")
	await frames(120)
	for e in enemies():
		if e.get_script().resource_path.ends_with("EnemyGlider.gd"):
			ok(absf(e.global_position.y - 2.7) < 0.6 and absf(e.global_position.x - 2.0) < 1.4, "Glider flies at its placed spot (is at %s)" % e.global_position)
	# Every sibling must actually animate (they once stood in a T-pose under Crescent's AnimationTree).
	for key in SCENES:
		await open_stage(key, 3)
		var rig: Node = stage._boss_node.find_child("SiblingRig", true, false)
		var sk: Skeleton3D = rig.find_child("GeneralSkeleton", true, false)
		var arm := sk.find_bone("LeftUpperArm")
		await frames(20)
		var off_rest := sk.get_bone_pose_rotation(arm).angle_to(sk.get_bone_rest(arm).basis.get_rotation_quaternion())
		ok(off_rest > 0.2, "%s boss is posed by its clips" % key)
	# Boss adds: telegraphed, and pushed clear of the player.
	await open_stage("canopy", 3)
	var boss: Node3D = stage._boss_node
	boss.position = boss.home_pos
	player.global_position = Vector3(boss.home_pos.x - 2.6, 1.04, 0)
	boss.spawn_phase2_tethers()
	var adds := enemies().filter(func(e): return e.get_script().resource_path.ends_with("EnemyTether.gd"))
	ok(adds.size() == 2 and adds.all(func(e): return e.arriving), "Hector's tethers telegraph")
	for a in adds:
		ok(absf(a.global_position.x - player.global_position.x) >= 1.19, "tether never lands on the player")

## Every open shard must be touchable with jump + free boosts from solid ground, rules not needed.
func test_shards() -> void:
	for key in Unlocks.SHARDS:
		var list: Array = Unlocks.SHARDS[key]
		for i in list.size():
			if list[i]["seal"] != "":
				continue
			var id := "%s:%d" % [key, i]
			gs.prism_shards.erase(id)
			await open_stage(key, int(list[i]["sector"]))
			for e in enemies():
				e.queue_free()
			ok(shard(id) != null, id + " is placed")
			var how := await _reach(id, list[i]["pos"])
			ok(how != "", id + " can be reached")
			print("   %s reached: %s" % [id, how])
			ok(gs.prism_shards.has(id), id + " is recorded")
			stage.load_sector(int(list[i]["sector"]))
			await frames(2)
			ok(shard(id) == null, id + " does not return once found")
	await open_stage("sunline", 0, "time_attack")
	gs.prism_shards.clear()
	stage.load_sector(0)
	await frames(2)
	ok(get_nodes_in_group("prism_shards").filter(func(s): return not s.is_queued_for_deletion()).is_empty(), "no shards in timed runs")

func _reach(id: String, target: Vector3) -> String:
	var starts := [Vector3(-2.4, 1.78, 0), Vector3(3.4, 2.58, 0), Vector3(-6.2, 0.02, 0), Vector3(6.4, 0.02, 0)]
	if stage.current_sector != 2:
		starts.append(Vector3(0.6, 0.02, 0))
	starts.sort_custom(func(a, b): return a.distance_to(target) < b.distance_to(target))
	for st in starts:
		for spread in [0.0, 1.3, -1.3]:
			player.reset_for_sector(st + Vector3(spread, 0, 0))
			player.input_override = {}
			await frames(8)
			if not player.is_on_floor():
				continue
			var prev := false
			for f in 130:
				var d := Vector2(target.x - player.global_position.x, target.y - player.global_position.y - 0.46)
				var boost: bool = not prev and f > 14 and f % 24 < 2 and player.boost_cooldown <= 0.0
				var aim := d.normalized()
				player.input_override = {"lx": aim.x if absf(d.x) > 0.15 else 0.0, "ly": -aim.y if boost else 0.0, "lb": f < 12 and target.y > 0.0, "rb": boost}
				prev = boost
				await physics_frame
				if gs.prism_shards.has(id):
					return "from %s in %.1f s" % [st + Vector3(spread, 0, 0), f / 60.0]
				if player.global_position.y < -3.0:
					break
	return ""

## Seals open for a real cast with the right rule and stay shut for a plain one.
func test_seals() -> void:
	gs.unlock_all_for_lab()
	var stand := {"sunline": Vector3(-2.4, 2.9, 0), "pendulum": Vector3(-5.0, 0.05, 0), "canopy": Vector3(-4.6, 0.05, 0), "keystone": Vector3(3.6, 2.7, 0)}
	for key in Unlocks.SHARDS:
		for i in Unlocks.SHARDS[key].size():
			var spec: Dictionary = Unlocks.SHARDS[key][i]
			if spec["seal"] == "":
				continue
			var id := "%s:%d" % [key, i]
			gs.prism_shards.erase(id)
			await open_stage(key, int(spec["sector"]))
			for e in enemies():
				e.queue_free()
			var s := shard(id)
			for rule in ["afterimage" if spec["seal"] == "split" else "split", spec["seal"]]:
				gs.active_rule = rule
				player.reset_for_sector(stand[key])
				var origin := Vector2(stand[key].x, stand[key].y + 0.46)
				var d := (Vector2(spec["pos"].x, spec["pos"].y) - origin).normalized()
				if spec["seal"] == "ricochet":
					d = Vector2(-1, 0)  # a level bank shot off the left wall
				player.facing = 1.0 if d.x >= 0.0 else -1.0
				player._spawn_construct({"type": "line", "dir": Vector2(d.x, -d.y), "cost": 12, "pts": PackedVector2Array([Vector2(-0.4, 0), Vector2(0.4, 0)])}, true)
				await frames(130)
				if rule == spec["seal"]:
					ok(s._shell == null, "%s opens for %s" % [id, rule])
				else:
					ok(s._shell != null, "%s stays sealed for %s" % [id, rule])
			player.global_position = spec["pos"] - Vector3(0, 0.46, 0)
			await frames(3)
			ok(gs.prism_shards.has(id), id + " collects once open")
	gs.active_rule = "standard"

## Every effect material in a real fight must be one ShaderWarmup keeps, or it recompiles mid-fight.
func test_effects() -> void:
	const Warmup := preload("res://scripts/visual/ShaderWarmup.gd")
	gs.unlock_all_for_lab()
	var seen := 0
	var bad := {}
	for key in SCENES:
		for sector in [1, 3]:
			await open_stage(key, sector)
			player.integrity = 100000
			for f in 240:
				if f % 30 == 0:
					gs.active_rule = ["ricochet", "split", "afterimage"][(f / 30) % 3]
					var kind: String = ["line", "crescent", "circle", "arch"][(f / 30) % 4]
					player._spawn_construct({"type": kind, "dir": Vector2(1, 0), "cost": 0, "pts": PackedVector2Array([Vector2(-0.4, 0), Vector2(0, -0.2), Vector2(0.4, 0)])}, f % 60 == 0)
				await physics_frame
				if f % 5 == 0:
					for mi in stage.find_children("*", "MeshInstance3D", true, false):
						for m in [mi.material_override, mi.material_overlay]:
							if m is StandardMaterial3D:
								seen += 1
								if not Warmup.covers(m):
									bad[str(mi.get_parent().get_script().resource_path if mi.get_parent().get_script() else mi.get_path())] = true
	gs.active_rule = "standard"
	ok(seen > 100, "effects were on screen (%d samples)" % seen)
	ok(bad.is_empty(), "effect materials missing from ShaderWarmup: %s" % [bad.keys()])

func _clear_enemies() -> void:
	for e in enemies():
		e.queue_free()
	await frames(40)

## Body contact, guard rules and footing (third playtest notes).
func test_body() -> void:
	await open_stage("sunline", 0)
	await _clear_enemies()
	# Boots on the deck while standing, and a stance that breathes.
	var sk: Skeleton3D = player.find_child("GeneralSkeleton", true, false)
	var boots: Array = player.find_child("HeroFX", true, false)._boots
	var hand: Node3D = player.find_child("HeroFX", true, false)._hand
	var rest_y: float = (sk.global_transform * sk.get_bone_global_rest(sk.find_bone("LeftFoot"))).origin.y
	var lo := INF
	var hand_lo := INF
	var hand_hi := -INF
	for i in 100:
		await process_frame
		lo = minf(lo, minf(boots[0].global_position.y, boots[1].global_position.y) - rest_y)
		hand_lo = minf(hand_lo, hand.global_position.y)
		hand_hi = maxf(hand_hi, hand.global_position.y)
	ok(absf(lo) < 0.006, "standing boots rest on the deck (gap %.3f m)" % lo)
	ok(hand_hi - hand_lo > 0.01, "standing pose moves (%.3f m)" % (hand_hi - hand_lo))
	# Walking into any enemy hurts and never lets him through; boosting still passes unhurt.
	for kind in ["Shieldbearer", "Lancer", "Glider", "Drafter", "Bumper", "Tether"]:
		for boosting in [false, true]:
			while Engine.time_scale < 1.0:   # hit-stop from the last bump runs on the real clock
				await physics_frame
			var foe: Node3D = load("res://scripts/enemies/Enemy%s.gd" % kind).new()
			stage.add_child(foe)
			foe.global_position = Vector3(-2.0, 0.4, 0)
			foe.home_pos = foe.global_position
			# Bodies only: hold back shots, walls, pulses and the beam.
			for timer in ["_clock", "_shot_clock"]:
				if timer in foe and not (kind == "Glider" and timer == "_clock"):
					foe.set(timer, 99.0)
			if "beam_active" in foe:
				foe.beam_active = false
				foe._disrupt_timer = 99.0
			player.reset_for_sector(Vector3(-2.75 if boosting else -3.6, 0.02, 0))
			player.input_override = {}
			await frames(3)
			player.input_override = {"lx": 1.0, "rb": boosting}
			var max_x := -9.0
			for i in 40 if boosting else 90:
				# The Glider sways, so compare against where it is now.
				await physics_frame
				max_x = maxf(max_x, player.global_position.x - foe.global_position.x)
			if boosting:
				ok(max_x > 0.4 and player.integrity == 100, "boosting passes a %s unhurt (%.2f, hp %d)" % [kind, max_x, player.integrity])
			else:
				ok(player.integrity < 100, "touching a %s hurts" % kind)
				ok(max_x < 0.0, "nobody walks through a %s (got %.2f past it)" % [kind, max_x])
			foe.queue_free()
			await frames(1)
	# Guard plants him; the Pulse Ring lets him boost shielded.
	for ring in [false, true]:
		player.reset_for_sector(Vector3(-3.0, 0.02, 0))
		player.input_override = {"lt": true}
		await frames(20)
		player.ring_shield_timer = 1.7 if ring else 0.0
		player.input_override = {"lt": true, "lx": 1.0, "rb": true}
		await frames(3)
		ok((player.dash_timer > 0.0) == ring, "boost while guarding, Pulse Ring %s" % ring)
		player.input_override = {}
		await frames(30)
	# Boot jets fire only while boosting, and his body points along the boost.
	player.reset_for_sector(Vector3(-3.0, 0.02, 0))
	var rig: Node3D = player.find_child("HeroFX", true, false).get_parent()
	var jet: Node3D = player.find_child("HeroFX", true, false)._jets[0]
	await frames(20)
	ok(not jet.visible, "boot jets are off while standing")
	player.input_override = {"ly": -1.0, "rb": true}
	await frames(8)
	ok(jet.visible and rig.rotation.z > 1.2, "boosting up: jets on, body points up (%.2f rad)" % rig.rotation.z)
	player.input_override = {}
	await frames(90)
	ok(not jet.visible and absf(rig.rotation.z) < 0.02 and rig.position.length() < 0.02, "jets off and upright again")
	# Each rule announces itself with its own sound; with nothing to switch to it stays quiet.
	var am := root.get_node("AudioManager")
	player.input_override = null
	am.last_sfx_played = ""
	gs.reset_progress_for_new_game()
	await _press_pad(JOY_BUTTON_DPAD_RIGHT)
	ok(am.last_sfx_played == "", "no switch sound with one rule")
	gs.unlock_all_for_lab()
	var heard := {}
	for i in 4:
		await _press_pad(JOY_BUTTON_DPAD_RIGHT)
		await frames(2)
		ok(am.last_sfx_played == "rule_" + gs.active_rule and am.has_cue(am.last_sfx_played), "switching to %s sounds" % gs.active_rule)
		heard[am._streams[am.last_sfx_played].data] = true
	ok(heard.size() == 4, "the four rules sound different (%d)" % heard.size())
	# Hybrid / Raw has its own pair, and stays quiet where Raw is locked in.
	for i in 2:
		await _press_pad(JOY_BUTTON_BACK)
		await frames(2)
		ok(am.last_sfx_played == "mode_" + gs.mode and am.has_cue(am.last_sfx_played), "switching to %s sounds" % gs.mode)
	var difficulty: String = gs.difficulty
	gs.set_difficulty("raw_master")
	am.last_sfx_played = ""
	await _press_pad(JOY_BUTTON_BACK)
	await frames(2)
	ok(am.last_sfx_played == "", "no mode sound when Raw is locked in")
	gs.set_difficulty(difficulty)
	gs.mode = "hybrid"
	gs.reset_progress_for_new_game()
	# Every fall costs exactly one Integrity pip.
	player.reset_for_sector(Vector3(-3.0, 0.02, 0))
	for i in 3:
		player.apply_pit_fall()
	ok(player.integrity == 70, "three falls cost three pips (%d)" % player.integrity)

## Shape power, Raw aiming, boost timing, controller drop-out and the panels getting out of the way.
func test_kit() -> void:
	await open_stage("sunline", 0)
	await _clear_enemies()
	gs.set_difficulty("normal")
	# Raw shapes fly where they are drawn, from real stick input.
	gs.mode = "raw"
	for aim in [Vector2(0.75, -0.75), Vector2(0.95, 0.0), Vector2(0, -0.95), Vector2(-0.75, -0.75)]:
		player.reset_for_sector(Vector3(-3.0, 0.02, 0))
		player.input_override = {}
		await frames(20)
		for i in 10:
			var q: Vector2 = aim * (float(i) / 9.0)
			player.input_override = {"rt": 1.0, "rx": q.x, "ry": q.y}
			await physics_frame
		for back in [0.4, -0.5, -0.7, -0.4]:   # thumb lets go first: the stick springs back past centre
			player.input_override = {"rt": 1.0, "rx": aim.x * back, "ry": aim.y * back}
			await physics_frame
		player.input_override = {}
		await frames(2)
		var shot: Node = null
		for n in get_nodes_in_group("transient_entities"):
			if "shape_type" in n and n.shape_type == "raw":
				shot = n
		var want := Vector2(aim.x, -aim.y).normalized()
		ok(shot != null and shot.vel.normalized().dot(want) > 0.98, "Raw stroke toward %s flies there (%s)" % [aim, shot.vel if shot != null else "no shot"])
		if shot != null:
			shot.queue_free()
		await frames(2)
	gs.mode = "hybrid"
	# What each quick-cast takes off an enemy, and that the bridge is a weapon and a shelter.
	var cfg = player.cfg
	var want_dmg := {"line": cfg.line_damage, "crescent": cfg.crescent_damage, "circle": cfg.ring_damage, "arch": cfg.bridge_damage, "back": cfg.return_damage * 2}
	for kind in want_dmg:
		player.reset_for_sector(Vector3(-4.0, 0.02, 0))
		player.input_override = {}
		await frames(4)
		var foe: Node3D = load("res://scripts/enemies/EnemyLancer.gd").new()
		stage.add_child(foe)
		foe._clock = 99.0
		foe.max_hp = 500
		foe.hp = 500
		foe.global_position = Vector3(-2.75, 0.45, 0)
		foe.home_pos = foe.global_position
		player._spawn_construct({"type": "crescent" if kind == "back" else kind, "turn": -2.0 if kind == "back" else 2.0, "dir": Vector2.RIGHT, "cost": 16,
			"pts": PackedVector2Array([Vector2(-0.2, -0.3), Vector2(0.1, 0), Vector2(-0.2, 0.3)])}, false)
		await _shots_done()
		ok(500 - foe.hp == int(want_dmg[kind]), "%s deals %d (got %d)" % [kind, want_dmg[kind], 500 - foe.hp])
		foe.queue_free()
		await frames(2)
	await _shots_done()
	for bridged in [false, true]:
		for n in get_nodes_in_group("temporary_platforms"):
			n.queue_free()
		player.reset_for_sector(Vector3(-4.0, 0.02, 0))
		await frames(3)
		if bridged:
			player._spawn_construct({"type": "arch"}, false)
		var shot = load("res://scripts/enemies/EnemyProjectile.gd").new()
		stage.add_child(shot)
		shot.global_position = Vector3(-2.85, 1.9, 0)
		shot.setup(Vector2(0, -1), 2.4)   # world down
		await frames(40)
		ok((not is_instance_valid(shot)) == bridged, "a bridge stops enemy shots (bridge %s)" % bridged)
		if is_instance_valid(shot):
			shot.queue_free()
	# Boost pressed a touch early still comes out; pressed far too early it does not.
	for early in [4, 14]:
		player.reset_for_sector(Vector3(-5.0, 0.02, 0))
		player.input_override = {}
		await frames(4)
		player.boost_cooldown = float(early) / 60.0
		player.input_override = {"lx": 1.0, "rb": true}
		await frames(1)
		player.input_override = {"lx": 1.0}
		var boosted := false
		for i in 24:
			await physics_frame
			boosted = boosted or player.dash_timer > 0.0
		ok(boosted == (early == 4), "boost pressed %d frames early: boosted %s" % [early, boosted])
	# No boosting or casting through the hit animation; a stroke let go meanwhile fires as he recovers.
	var casts := [0]
	player.cast_executed.connect(func(_s, _f): casts[0] += 1)
	for act in [{"lx": 1.0, "rb": true}, {"rt": 1.0}, {"lt": true}]:
		player.reset_for_sector(Vector3(-5.0, 0.02, 0))
		player.input_override = {}
		await frames(4)
		casts[0] = 0
		player.apply_damage(10)
		var acted := false
		for i in 24:   # tapping every other frame
			player.input_override = act if i % 2 == 0 else {}
			await physics_frame
			acted = acted or player.guard_held or player.dash_timer > 0.0 or player.is_drawing or casts[0] > 0
		ok(not acted, "nothing fires during the hit animation: %s" % act)
		player.input_override = {}
		await _recovered()
		player.input_override = act
		await frames(2)
		ok(player.guard_held or player.dash_timer > 0.0 or player.is_drawing, "he can act again right after it: %s" % act)
		player.input_override = {}
		await frames(30)
	player.reset_for_sector(Vector3(-5.0, 0.02, 0))
	for i in 8:
		player.input_override = {"rt": 1.0, "rx": 0.9}
		await physics_frame
	casts[0] = 0
	player.apply_damage(10)
	player.input_override = {}
	await frames(20)
	ok(casts[0] == 0 and player.flinch_timer > 0.0, "a stroke let go while hurt waits")
	await _recovered()
	ok(casts[0] == 1, "and fires once he recovers (%d)" % casts[0])
	player.reset_for_sector(Vector3(-5.0, 0.02, 0))
	player.input_override = {"lx": 1.0, "rb": true}
	await frames(3)
	player.apply_damage(10)
	await frames(1)
	ok(player.dash_timer <= 0.0, "a hit knocks him out of a boost")
	# A guard that was up drops with the hit; held through, it returns as a block, not a parry.
	player.reset_for_sector(Vector3(-5.0, 0.02, 0))
	player.input_override = {"lt": true}
	await frames(4)
	ok(player.guard_held, "guard is up")
	player.apply_damage(10)
	ok(not player.guard_held, "a hit that lands drops the guard")
	await _recovered()
	ok(player.guard_held and player.guard_elapsed >= player.cfg.parry_window, "held through a hit: blocks again, no free parry")
	# Panels fade while he is behind them.
	player.input_override = {}
	var panels: Control = stage.find_children("*", "Control", true, false).filter(func(n): return n.has_method("notify_cast") and "VEIL_ALPHA" in n)[0]
	player.reset_for_sector(Vector3(-3.0, 0.02, 0))
	await frames(40)
	# The card keeps the last cast shape on show, through a cancelled stroke and low energy.
	player.quick_cast()
	await frames(200)
	ok(panels._card_state == "last" and panels._last_cast().size() > 1, "the last cast stays on the card (%s)" % panels._card_title)
	player.input_override = {"rt": 1.0, "rx": -0.9}
	await frames(6)
	player.input_override = {"rt": 1.0, "b": true}
	await frames(3)
	player.input_override = {}
	player.energy = 2.0
	await frames(6)
	ok(panels._card_state == "last" and panels._last_cast() == player.last_cast_shape["pts"], "a cancelled stroke does not replace it")
	ok(panels.self_modulate.a > 0.95, "panels solid in the open (%.2f)" % panels.self_modulate.a)
	var cam := root.get_camera_3d()
	var corner := cam.project_position(Vector2(200, 70), cam.global_position.z)
	player.set_physics_process(false)
	player.global_position = Vector3(corner.x, corner.y - 0.5, 0)
	for i in 20:
		await process_frame
	ok(panels.self_modulate.a < 0.95, "panels fade over Crescent (%.2f)" % panels.self_modulate.a)
	player.set_physics_process(true)
	player.reset_for_sector(Vector3(-3.0, 0.02, 0))
	# Losing the controller in use pauses with a notice; another pad or keyboard play does not.
	var pm: Node = stage.get_node("PauseMenu")
	var st := root.get_node("SceneTransition")
	player.input_override = null
	await _press_pad(JOY_BUTTON_DPAD_RIGHT)
	st.last_input_device = "keyboard"
	Input.joy_connection_changed.emit(0, false)
	ok(not paused, "keyboard play ignores a controller dropping out")
	st.last_input_device = "playstation"
	Input.joy_connection_changed.emit(3, false)
	ok(not paused, "a different controller dropping out is ignored")
	Input.joy_connection_changed.emit(0, false)
	ok(paused and pm._pad_notice.visible and "DISCONNECTED" in pm._pad_notice.text, "losing the controller pauses with a notice")
	Input.joy_connection_changed.emit(0, true)
	ok(paused and "RECONNECTED" in pm._pad_notice.text, "reconnecting says so and stays paused")
	pm.close_menu()
	ok(not paused and not pm._pad_notice.visible, "resuming clears the notice")

## Hit-stop stretches game time, so wait for the shots themselves, not a frame count.
func _shots_done() -> void:
	for i in 600:
		await physics_frame
		if Engine.time_scale >= 1.0 and not get_nodes_in_group("transient_entities").any(func(n): return "shape_type" in n):
			return

func _recovered() -> void:
	for i in 300:
		await physics_frame
		if player.flinch_timer <= 0.0:
			break
	await frames(2)

func _press_pad(button: int) -> void:
	for down in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button as JoyButton
		ev.pressed = down
		Input.parse_input_event(ev)
		await process_frame
		await process_frame

func _hold_down(source: String, on: bool) -> void:
	if source == "D-pad":
		var b := InputEventJoypadButton.new()
		b.button_index = JOY_BUTTON_DPAD_DOWN
		b.pressed = on
		Input.parse_input_event(b)
	else:
		var m := InputEventJoypadMotion.new()
		m.axis = JOY_AXIS_LEFT_Y
		m.axis_value = 1.0 if on else 0.0
		Input.parse_input_event(m)

## Losing all Integrity shows Game Over, and the pad's face buttons work the menus.
func test_defeat() -> void:
	for mode in ["story", "time_attack"]:
		await open_stage("sunline", 1, mode)
		await frames(40)
		player.apply_damage(500)
		await frames(5)
		ok(player.defeated and stage.current_sector == 1, mode + ": he falls before anything resets")
		player.input_override = {"lx": 1.0}
		var x0: float = player.global_position.x
		await frames(10)
		ok(absf(player.global_position.x - x0) < 0.01, mode + ": no control while down")
		for i in 400:
			await process_frame
			if paused:
				break
		var over := stage.get_node_or_null("GameOver")
		ok(paused and over != null and over.visible, mode + ": Game Over is shown and the stage waits")
		await _press_pad(JOY_BUTTON_A)
		await frames(3)
		ok(not paused and not player.defeated and player.integrity == 100, mode + ": pad A retries at full Integrity")
		ok(stage.current_sector == (1 if mode == "story" else 0), mode + ": retry starts in the right arena")
	player.input_override = {}
	var menu: Node = stage.find_child("PauseMenu", true, false)
	menu.open_menu()
	await process_frame
	await _press_pad(JOY_BUTTON_B)
	ok(not menu.is_open and not paused, "pad B closes the pause menu")
	# A tap moves one item; holding the D-pad or stick keeps going, and letting go stops it.
	menu.open_menu()
	await process_frame
	var moves := [0]
	root.gui_focus_changed.connect(func(_c): moves[0] += 1)
	await _press_pad(JOY_BUTTON_DPAD_DOWN)
	await create_timer(0.6, true, false, true).timeout
	ok(moves[0] == 1, "a D-pad tap moves one item (%d)" % moves[0])
	for source in ["D-pad", "stick"]:
		menu.close_menu()
		menu.open_menu()
		await process_frame
		moves[0] = 0
		_hold_down(source, true)
		var until := Time.get_ticks_msec() + 800
		while Time.get_ticks_msec() < until:
			await process_frame
		var held: int = moves[0]
		_hold_down(source, false)
		ok(held >= 3 and held <= 6, "holding the %s keeps moving (%d in 0.8 s)" % [source, held])
		until = Time.get_ticks_msec() + 500
		while Time.get_ticks_msec() < until:
			await process_frame
		ok(moves[0] - held <= 1, "letting go of the %s stops it" % source)
	menu.close_menu()
	menu.open_menu()
	await process_frame
	await _press_pad(JOY_BUTTON_A)
	ok(not menu.is_open and not paused, "pad A picks Resume")

func test_ghost() -> void:
	Ghost.delete_slot(3)
	gs.best_times.clear()
	await open_stage("sunline", 0, "time_attack")
	var trail := []
	for f in 90:
		player.input_override = {"lx": 1.0}
		await physics_frame
		trail.append([stage._run_metrics.elapsed, player.global_position.x])
	stage.load_sector(1)
	await frames(30)
	ok(stage._ghost._rec_splits.size() == 2, "ghost records a split per arena")
	stage._ghost.finish(false)
	ok(not FileAccess.file_exists(Ghost.path_for(3, "sunline")), "a slower run is not saved")
	stage._ghost.active = true
	stage._ghost.finish(true)
	ok(FileAccess.file_exists(Ghost.path_for(3, "sunline")), "a new best is saved")
	await open_stage("sunline", 0, "time_attack")
	player.input_override = {}
	await frames(60)
	var g: Node3D = stage._ghost
	ok(g._rig != null and g._rig.visible, "ghost appears on the next run")
	var t: float = stage._run_metrics.elapsed
	var want := 0.0
	for p in trail:
		if p[0] <= t + 0.001:
			want = p[1]
	ok(g._rig != null and absf(g._rig.global_position.x - want) < 0.12, "ghost is where the best run was")
	ok(absf(player.global_position.x - g._rig.global_position.x) > 0.5, "ghost moves on its own")
	gs.show_ghost = false
	await frames(2)
	ok(not g._rig.visible, "ghost can be switched off mid-run")
	gs.show_ghost = true
	stage._run_metrics.reset("sunline", "time_attack")
	stage.load_sector(0)
	await frames(3)
	ok(g._rec.size() <= Ghost.STRIDE * 3, "a restarted run records from zero")
	await open_stage("sunline", 0, "style_trial")
	ok(stage._ghost._rig == null, "ghosts are Time Attack only")
	root.get_node("SaveManager").delete_slot(3)
	ok(not FileAccess.file_exists(Ghost.path_for(3, "sunline")), "deleting a profile deletes its ghosts")

# ------------------------------------------------------------------ Focus drawing (experiment)

func _pad(p: Dictionary, n: int = 1) -> void:
	player.input_override = p
	await frames(n)

## Fresh start in an empty arena, full speed, nothing in the air.
func _focus_ready(scheme: String, face: float = 1.0) -> void:
	gs.draw_scheme = scheme
	await _pad({})
	await _shots_done()
	player.reset_for_sector(Vector3(-2.0, 0.02, 0))
	player.facing = face
	await _pad({}, 12)

func _stroke(name: String) -> Array:
	var out := []
	for i in 13:
		var t := i / 12.0
		match name:
			"line": out.append(Vector2(t, 0))
			"crescent": out.append(Vector2.from_angle(lerpf(-1.1, 1.1, t)))   # clockwise on the pad
			"back": out.append(Vector2.from_angle(lerpf(1.1, -1.1, t)))
			"circle": out.append(Vector2.from_angle(TAU * t * 1.05))
	return out

## Opens Focus, draws, and ends it the way the scheme does.
func _draw_shape(scheme: String, name: String) -> void:
	var hold: Dictionary = {"rt": 1.0} if scheme == "focus_hold" else {}
	await _pad({"rt": 1.0} if hold else {"rs": true}, 11 if hold else 1)
	for q in _stroke(name):
		await _pad(hold.merged({"rx": q.x, "ry": q.y}))
	if hold:
		await _pad({}, 2)
	else:
		await _pad({}, 8)

func _tap_fire(toward: Vector2) -> Node:
	for n in get_nodes_in_group("transient_entities"):
		n.queue_free()
	await frames(1)
	var a := {"rx": toward.x, "ry": toward.y}
	await _pad(a.merged({"rt": 1.0}))
	await _pad(a)
	await _pad(a)
	for n in get_nodes_in_group("transient_entities"):
		if "shape_type" in n and not n.is_queued_for_deletion():
			return n
	return null

func _full_speed(what: String) -> void:
	ok(Engine.time_scale == 1.0 and not player.focus.active and not player.is_drawing, "%s leaves full speed (%.2f)" % [what, Engine.time_scale])

func _unfrozen() -> void:
	for i in 600:
		await physics_frame
		if not root.get_node("JuiceManager")._hitstop_active:
			return

func test_focus() -> void:
	gs.set_difficulty("standard")
	gs.mode = "hybrid"
	gs.assist = "high"
	await open_stage("sunline", 0)
	await _clear_enemies()
	var casts := []
	player.cast_executed.connect(func(s, f): casts.append([s.type, f]))
	var sm := root.get_node("SaveManager")
	for scheme in ["focus_hold", "focus_click"]:
		var tag: String = scheme + ": "
		await _focus_ready(scheme)
		player.equipped = player.EquippedShapeScript.new()
		casts.clear()
		# The plain Line he starts with, no Fresh bonus.
		var shot := await _tap_fire(Vector2.ZERO)
		ok(shot != null and shot.shape_type == "line" and not shot.is_fresh and shot.vel.x > 0.0 and shot.vel.y == 0.0, tag + "starts with a plain Line fired forward")
		# Drawing: slow, nothing fired, shape kept with Fresh loaded.
		await _focus_ready(scheme)
		casts.clear()
		var e0: float = player.energy
		await _pad({"rt": 1.0} if scheme == "focus_hold" else {"rs": true}, 9 if scheme == "focus_hold" else 1)
		if scheme == "focus_hold":
			ok(not player.focus.active, tag + "0.15 s is still a tap")
			await _pad({"rt": 1.0}, 2)
		ok(player.focus.active, tag + "Focus opens")
		await _pad({"rt": 1.0}, 5)
		ok(is_equal_approx(Engine.time_scale, 0.25), tag + "time runs at 25%% (%.2f)" % Engine.time_scale)
		ok(is_equal_approx(player.get_physics_process_delta_time(), 0.25 / 60.0), tag + "each step carries a quarter of the time")
		# Hit-stop inside Focus goes back to Focus speed, not to 1.0.
		var jm := root.get_node("JuiceManager")
		jm.trigger_hitstop(0.03)
		ok(Engine.time_scale < 0.1, tag + "hit-stop wins while it lasts")
		for i in 40:
			if not jm._hitstop_active:
				break
			OS.delay_msec(5)
			await process_frame
		ok(player.focus.active and is_equal_approx(Engine.time_scale, 0.25), tag + "hit-stop returns to Focus speed (%.2f)" % Engine.time_scale)
		await _focus_ready(scheme)   # lets go of that empty Focus, which is a shot in focus_hold
		casts.clear()
		await _draw_shape(scheme, "crescent")
		ok(player.equipped.type == "crescent" and player.equipped.fresh_loaded, tag + "the stroke is equipped with Fresh Ink")
		ok(casts.is_empty() and player.energy == e0, tag + "finishing fires nothing and costs nothing")
		await frames(8)
		_full_speed(tag + "finishing")
		# No charge: refused, and in focus_hold letting go still fires.
		var log := []
		var on_reject := func(r): log.append(r)
		player.cast_rejected.connect(on_reject)
		await _pad({"rt": 1.0} if scheme == "focus_hold" else {"rs": true}, 14)
		ok(not player.focus.active and log == ["no_focus"], tag + "no charge: one refusal")
		if scheme == "focus_hold":
			await _pad({}, 2)
			ok(casts.size() == 1, tag + "letting go still fires")
		player.focus.refill()
		await _focus_ready(scheme)
		await _draw_shape(scheme, "crescent")
		# Fresh survives a refused shot and goes with exactly one.
		casts.clear()
		player.energy = 3.0
		await _tap_fire(Vector2.RIGHT)
		ok(casts.is_empty() and player.equipped.fresh_loaded and log.has("insufficient_energy"), tag + "a shot refused for energy keeps Fresh Ink")
		player.energy = 100.0
		shot = await _tap_fire(Vector2.RIGHT)
		ok(shot != null and shot.damage == 65, tag + "first shot is Fresh (65)")
		shot = await _tap_fire(Vector2.RIGHT)
		ok(shot != null and shot.damage == 52, tag + "second shot is plain (52)")
		ok(casts == [["crescent", true], ["crescent", false]], tag + "Fresh applies to exactly one shot")
		player.cast_rejected.disconnect(on_reject)
		# Cancelled and empty drawings keep the old shape.
		var kept = player.equipped
		await _focus_ready(scheme)
		await _pad({"rt": 1.0} if scheme == "focus_hold" else {"rs": true}, 11)
		await _pad({"rt": 1.0, "rx": 1.0}, 3)
		await _pad({"rt": 1.0, "rx": 1.0, "b": true}, 1)
		await _pad({"rx": 1.0}, 12)
		ok(player.equipped == kept, tag + "a cancelled stroke keeps the old shape")
		_full_speed(tag + "cancelling")
		await _focus_ready(scheme)
		await _pad({"rt": 1.0} if scheme == "focus_hold" else {"rs": true}, 12)
		await _pad({}, 1)
		await _pad({} if scheme == "focus_hold" else {"rs": true}, 1)
		await _pad({}, 12)
		ok(player.equipped == kept, tag + "an empty drawing keeps the old shape")
		_full_speed(tag + "an empty drawing")
		gs.mode = "raw"   # a tiny Raw stroke is unreadable
		await _focus_ready(scheme)
		await _pad({"rt": 1.0} if scheme == "focus_hold" else {"rs": true}, 11)
		player.stroke_points = PackedVector2Array([Vector2(0.1, 0), Vector2(0.12, 0.03)])
		player._close_focus("finish", 0.1)
		ok(player.equipped == kept, tag + "an unreadable stroke keeps the old shape")
		gs.mode = "hybrid"
		# A stick already tilted for aiming does not draw until it moves.
		await _focus_ready(scheme)
		await _pad({"rt": 1.0, "rx": 1.0} if scheme == "focus_hold" else {"rs": true, "rx": 1.0}, 14)
		ok(player.focus.active and player.stroke_points.is_empty(), tag + "a held aim is not ink")
		await _pad({"rt": 1.0, "rx": 0.8, "ry": 0.6}, 2)
		ok(not player.stroke_points.is_empty(), tag + "moving it is")
		# L2: full speed before the parry window, stroke kept, nothing fired.
		casts.clear()
		player.input_override = {"rt": 1.0, "rx": 0.8, "ry": 0.6, "lt": true}
		await frames(1)
		ok(Engine.time_scale == 1.0 and player.guard_held and player.guard_elapsed == 0.0, tag + "L2 restores full speed before the parry window (%.2f, %.3f)" % [Engine.time_scale, player.guard_elapsed])
		await _pad({"lt": true}, 6)
		ok(absf(player.guard_elapsed - 0.1) < 0.001, tag + "the parry window runs at normal speed")
		player.focus.charged = false
		player.receive_hit("projectile", 10)
		ok(player.focus.charged, tag + "a parry refills Focus")
		await _unfrozen()
		await _pad({}, 3)
		ok(casts.is_empty(), tag + "guarding out of Focus never fires")
		# Every other way out.
		for exit in ["timeout", "hit", "pause", "sector", "pit", "boss", "defeat"]:
			await _focus_ready(scheme)
			var before = player.equipped
			casts.clear()
			await _pad({"rt": 1.0} if scheme == "focus_hold" else {"rs": true}, 11)
			var ink := {"rt": 1.0, "rx": 0.6, "ry": -0.8}
			await _pad(ink, 4)
			ok(player.focus.active and Engine.time_scale < 0.3, tag + "in Focus before " + exit)
			var menu: Node = stage.find_child("PauseMenu", true, false)
			match exit:
				"timeout": await _pad(ink, 40)
				"hit": player.apply_damage(10)
				"pause": menu.open_menu()
				"defeat": player.apply_damage(500)
				"sector": stage.load_sector(0)
				"pit": player.apply_pit_fall()
				"boss":
					var bs = load("res://scripts/stages/BossStaging.gd").new()
					stage.add_child(bs)
					player.focus_ended.connect(func(how, _r, _s): casts.append(how), CONNECT_ONE_SHOT)
					bs.defeat_at(Vector3(3, 1, 0), "kanon", stage, null, "", null)
					ok(casts == ["cancel"], tag + "a boss falling ends Focus")
					casts.clear()
			if exit == "timeout":
				await frames(8)
			elif exit == "pause":
				_full_speed(tag + "pausing")
				menu.close_menu()
			elif exit == "boss":
				for i in 900:   # its own slow-motion beat, on the real clock
					await physics_frame
					if i > 30 and Engine.time_scale == 1.0 and not root.get_node("TimeControl")._asks.size():
						break
					OS.delay_msec(2)
			await _unfrozen()
			_full_speed(tag + exit)
			var keeps: bool = exit in ["pause", "sector", "boss"]
			ok((player.equipped == before) == keeps, tag + "%s %s" % [exit, "keeps the old shape" if keeps else "equips the stroke"])
			await _pad({}, 3)
			ok(casts.is_empty(), tag + exit + " never fires")
			await _clear_enemies()
		await open_stage("sunline", 0)   # the Game Over screen holds the old one
		paused = false
		await _clear_enemies()
		player.cast_executed.connect(func(s, f): casts.append([s.type, f]))
	# Hold R2 let go with nothing drawn is a shot, along the stick. Brief holds give the charge back.
	for held in [16, 40, 75]:
		await _focus_ready("focus_hold")
		casts.clear()
		var kept_shape = player.equipped
		await _pad({"rt": 1.0, "rx": -0.7, "ry": -0.7}, held)
		ok(casts.is_empty() and player.focus.active == (held < 58), "%d frames held: nothing fires while holding" % held)
		await _pad({"rx": -0.7, "ry": -0.7}, 2)
		var held_dir: Vector2 = player.last_cast_shape["dir"]
		ok(casts.size() == 1 and player.equipped == kept_shape and held_dir.dot(Vector2(-0.7, -0.7).normalized()) > 0.99, "%d frames held: letting go fires the old shape where he aims" % held)
		ok(player.focus.charged == (held == 16), "%d frames held: charge %s" % [held, "kept" if held == 16 else "spent"])
		await frames(8)
		_full_speed("%d frames held" % held)
	for out in ["b", "lt"]:   # Circle and L2 out of an empty Focus still never fire
		await _focus_ready("focus_hold")
		casts.clear()
		await _pad({"rt": 1.0}, 16)
		await _pad({"rt": 1.0, out: true}, 2)
		await _pad({}, 4)
		ok(casts.is_empty(), "leaving an empty Focus with %s fires nothing" % out)
	# Leaving the scene in the middle of Focus.
	await _focus_ready("focus_click")
	await _pad({"rs": true}, 8)
	ok(Engine.time_scale < 0.3, "in Focus before the scene goes")
	await open_stage("sunline", 0)
	ok(Engine.time_scale == 1.0, "a scene change restores full speed")
	await _clear_enemies()
	# Aim, for each shape, drawn facing one way and fired every way. The top of the drawing stays on top.
	for mode in ["hybrid", "raw"]:
		for name in (["line", "crescent", "back"] if mode == "hybrid" else ["crescent"]):
			for face in [1.0, -1.0]:
				gs.mode = mode
				await _focus_ready("focus_click", face)
				await _draw_shape("focus_click", name)
				gs.active_rule = "afterimage"   # no ricochet off the deck
				for to in [Vector2.RIGHT, Vector2.LEFT, Vector2(0.7, -0.7), Vector2(-0.7, -0.7), Vector2(0, -1), Vector2(-0.8, 0.6)]:
					player.energy = 100.0
					var s := await _tap_fire(to)
					var what := "%s %s facing %d toward %s" % [mode, name, face, to]
					ok(s != null and s.vel.normalized().dot(Vector2(to.x, -to.y).normalized()) > 0.999, what + " flies there (%s)" % (s.vel if s != null else "nothing"))
					ok(s != null and s.is_returning == (name == "back" and mode == "hybrid"), what + " keeps its kind")
					ok(player.facing == face, what + " does not turn him")
	gs.active_rule = "standard"
	# Mirrored, never upside down: a mark above the stroke stays above it for every sideways aim.
	var Shape = load("res://scripts/combat/EquippedShape.gd")
	for forward in [Vector2(1, 0), Vector2(-1, 0), Vector2(0.7, -0.7), Vector2(-0.7, 0.7)]:
		var up := Vector2(forward.y, -forward.x) * (1.0 if forward.x > 0 else -1.0)
		var e = Shape.from_drawing({"type": "raw", "dir": forward, "pts": PackedVector2Array([Vector2.ZERO, up])}, PackedVector2Array(), 1.0)
		for to in [Vector2(1, 0), Vector2(-1, 0), Vector2(0.8, 0.5), Vector2(-0.8, 0.5), Vector2(-0.8, -0.5)]:
			ok(e.aimed(to, 1.0)["pts"][1].y < -0.5, "drawn %s fired %s is upright" % [forward, to])
	# Ring ignores aim; bridge rises in front.
	gs.mode = "hybrid"
	await _focus_ready("focus_click")
	await _draw_shape("focus_click", "circle")
	var ring := await _tap_fire(Vector2(-1, 0))
	ok(ring != null and ring.shape_type == "circle" and player.ring_shield_timer > 0.0, "Pulse Ring ignores aim and shields")
	await _focus_ready("focus_click", -1.0)
	player.equipped = Shape.from_drawing({"type": "arch", "cost": 20}, PackedVector2Array(), 1.0)
	await _tap_fire(Vector2(0.7, -0.7))
	var bridges := get_nodes_in_group("temporary_platforms")
	ok(bridges.size() > 0 and bridges[-1].global_position.x < player.global_position.x, "Arc Bridge rises in front of him")
	# 100%: no slowing, no limit, no charge.
	gs.focus_time_scale = 1.0
	await _focus_ready("focus_click")
	player.focus.charged = false
	await _pad({"rs": true}, 1)
	await _pad({"rx": 0.9}, 90)
	ok(player.focus.active and Engine.time_scale == 1.0 and not player.focus.charged, "100% never slows, times out or spends a charge")
	await _pad({}, 8)
	gs.focus_time_scale = 0.25
	# Recharge is 3 s of game time.
	await _focus_ready("focus_click")
	await _draw_shape("focus_click", "line")
	await frames(165)
	ok(not player.focus.charged, "not yet at 2.75 s")
	await frames(25)
	ok(player.focus.charged, "charged after 3 s")
	# Time Attack uses the chosen scheme, and its clock slows with the world.
	await open_stage("sunline", 0, "time_attack")
	await _clear_enemies()
	await _focus_ready("focus_hold")
	await _pad({"rt": 1.0}, 11)
	await _pad({"rt": 1.0, "rx": 0.9}, 5)
	var t0: float = stage._run_metrics.elapsed
	var step0: float = stage._ghost._last_t
	await _pad({"rt": 1.0, "rx": 0.9}, 20)
	ok(player.focus.active and absf(stage._run_metrics.elapsed - t0 - 20 * 0.25 / 60.0) < 0.005, "Time Attack: hold R2 opens Focus and the clock runs at Focus speed")
	ok(is_equal_approx(stage._ghost._last_t - step0, stage._run_metrics.elapsed - t0), "Time Attack: the ghost keeps the same clock")
	await _pad({}, 10)
	ok(player.equipped.is_drawn, "Time Attack: the shape is equipped")
	await open_stage("sunline", 0)
	await _clear_enemies()
	# The Pause rows change and save the options.
	var pm: Node = stage.find_child("PauseMenu", true, false)
	gs.draw_scheme = "classic"
	pm.open_menu()
	ok(pm._focus_speed_btn.disabled, "Focus Speed is off in Classic")
	pm._scheme_btn.pressed.emit()
	pm._focus_speed_btn.pressed.emit()
	ok(gs.draw_scheme == "focus_hold" and is_equal_approx(gs.focus_time_scale, 0.5), "Pause cycles scheme and speed")
	gs.draw_scheme = "classic"
	gs.focus_time_scale = 0.25
	sm.load_slot(gs, 3)
	ok(gs.draw_scheme == "focus_hold" and is_equal_approx(gs.focus_time_scale, 0.5), "both options are saved")
	pm._scheme_btn.pressed.emit()
	ok(gs.draw_scheme == "classic", "Pause offers only Hold R2 and Classic")
	sm.load_slot(gs, 3)
	ok(gs.draw_scheme == "classic", "a saved choice of Classic is kept")
	gs.draw_scheme = "focus_click"
	sm.save_slot(gs, 3)
	sm.load_slot(gs, 3)
	ok(gs.draw_scheme == "focus_hold", "a save on Click R3 moves to Hold R2")
	pm.close_menu()
	gs.focus_time_scale = 0.25
	# L1 jumps unless the player gave L1, or jump, another button.
	ok(gs.l1_jumps(), "L1 is a second jump")
	gs.custom_padbinds = {"boost": 9}
	ok(not gs.l1_jumps(), "not when L1 is boost")
	gs.custom_padbinds = {"jump": 2}
	ok(not gs.l1_jumps(), "not when jump was moved")
	gs.custom_padbinds = {}
	# What the rules add when they work on every shot (reported, not balanced).
	gs.afterimage_unlocked = true
	gs.split_unlocked = true
	for kind in ["line", "crescent"]:
		for rule in ["standard", "afterimage", "split"]:
			var took := []
			for gap in [1.6, 3.2, 4.4]:
				gs.active_rule = rule
				await _focus_ready("focus_click")
				var foe: Node3D = load("res://scripts/enemies/EnemyLancer.gd").new()
				stage.add_child(foe)
				foe._clock = 99.0
				foe.max_hp = 900
				foe.hp = 900
				foe.global_position = player.global_position + Vector3(gap, 0.46, 0)
				foe.home_pos = foe.global_position
				if kind == "line":
					player.equipped = Shape.new()
				else:
					player.equipped = Shape.from_drawing({"type": "crescent", "turn": 2.2, "cost": 16, "pts": PackedVector2Array([Vector2(-0.2, -0.6), Vector2(0.15, 0), Vector2(-0.2, 0.6)])}, PackedVector2Array(), 1.0)
				player.equipped.fresh_loaded = false
				player.fire_equipped(Vector2.RIGHT)
				await frames(60)
				await _shots_done()
				took.append(900 - foe.hp)
				foe.queue_free()
				await frames(2)
			print("   REPEAT %s with %s: %s at 1.6 / 3.2 / 4.4 m" % [kind, rule, took])
			if rule != "standard":
				ok(took != [player.cfg.line_damage if kind == "line" else player.cfg.crescent_damage, 0, 0] and took[1] > 0, "%s changes a repeat %s" % [rule, kind])
	gs.active_rule = "standard"
	gs.draw_scheme = "classic"
