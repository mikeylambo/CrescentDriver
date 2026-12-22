extends Node3D
## Time Attack ghost: records the current run and races it against the best one.
## The stage only calls tick() every physics frame and finish() on a clear; a run that restarts is
## noticed because its clock goes backwards. Saved per profile and stage, only for a new best time.

const HeroRigScript = preload("res://scripts/visual/HeroRigSetup.gd")
const DIR := "user://ghosts"
const VERSION := 1       # bump when stage layouts change: an old route would run through new walls
const RATE := 1.0 / 30.0
const STRIDE := 8        # t, sector, x, y, facing, vx, vy, anim
const MAX_SECONDS := 600.0

var stage_key := ""
var active := false
var _player: Node3D = null
var _rec := PackedFloat32Array()
var _rec_anims := PackedStringArray()
var _rec_splits := PackedFloat32Array()
var _best := {}
var _cursor := 0
var _last_t := 0.0
var _sector := -1
var _rig: Node3D = null
var _shown_anim := ""

static func path_for(slot: int, key: String) -> String:
	return "%s/slot%d_%s.dat" % [DIR, slot, key]

static func delete_slot(slot: int) -> void:
	var d := DirAccess.open(DIR)
	if d == null:
		return
	for f in d.get_files():
		if f.begins_with("slot%d_" % slot) and f.ends_with(".dat"):
			d.remove(f)

static func load_run(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 8:
		return {}
	var v: Variant = f.get_var(false)
	if not (v is Dictionary) or int(v.get("version", 0)) != VERSION:
		return {}
	if not (v.get("frames") is PackedFloat32Array and v.get("anims") is PackedStringArray and v.get("splits") is PackedFloat32Array):
		return {}
	return v if v.frames.size() >= STRIDE and v.frames.size() % STRIDE == 0 else {}

func setup(key: String, mode: String, player: Node3D) -> void:
	stage_key = key
	_player = player
	active = mode == "time_attack" and player != null
	if not active:
		return
	var gs := get_node_or_null("/root/GameState")
	_best = load_run(path_for(int(gs.active_slot) if gs != null else 1, key))
	if not _best.is_empty():
		_rig = HeroRigScript.new()
		_rig.name = "GhostRig"
		_rig.motion_override = {"velocity": Vector3.ZERO, "on_floor": true}
		add_child(_rig)
		_make_ghostly(_rig)
		_rig.visible = false

func _make_ghostly(rig: Node3D) -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/visual/Ghost.gdshader")
	for mi in rig.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _restart() -> void:
	_rec.clear()
	_rec_anims.clear()
	_rec_splits.clear()
	_cursor = 0
	_last_t = 0.0
	_sector = -1

func tick(elapsed: float, sector: int) -> void:
	if not active:
		return
	if elapsed < _last_t:
		_restart()
	if sector != _sector:
		_on_sector(elapsed, sector)
	if (_rec.is_empty() or elapsed - _rec[_rec.size() - STRIDE] >= RATE - 0.001) and elapsed < MAX_SECONDS:
		var anim := str(_player.get("_current_anim"))
		var ai := _rec_anims.find(anim)
		if ai < 0:
			ai = _rec_anims.size()
			_rec_anims.append(anim)
		var p := _player.global_position
		var v: Vector3 = _player.velocity
		_rec.append_array(PackedFloat32Array([elapsed, sector, p.x, p.y, float(_player.facing), v.x, v.y, ai]))
	_last_t = elapsed
	_show_ghost(elapsed, sector)

func _on_sector(elapsed: float, sector: int) -> void:
	# Going back to an arena already entered (Retry Arena) is not a new split.
	if sector == _rec_splits.size():
		_rec_splits.append(elapsed)
		if sector > 0 and not _best.is_empty() and sector < _best.splits.size():
			var jm := get_node_or_null("/root/JuiceManager")
			if jm != null:
				var diff: float = elapsed - _best.splits[sector]
				jm.spawn_callout(_player.global_position + Vector3(1.0, 1.5, 0), split_text(diff),
					Color(0.35, 0.95, 1.0) if diff <= 0.0 else Color(1.0, 0.62, 0.2), 1.0)
	_sector = sector

static func split_text(diff: float) -> String:
	return "%s%.2f s" % ["-" if diff <= 0.0 else "+", absf(diff)]

## Best-run state at time t: {sector, pos, facing, velocity, anim}, or {} when that run is over.
func sample(t: float) -> Dictionary:
	if _best.is_empty():
		return {}
	var fr: PackedFloat32Array = _best.frames
	var n := fr.size() / STRIDE
	if _cursor >= n or fr[_cursor * STRIDE] > t:
		_cursor = 0
	while _cursor + 1 < n and fr[(_cursor + 1) * STRIDE] <= t:
		_cursor += 1
	if _cursor + 1 >= n:
		return {}
	var a := _cursor * STRIDE
	var b := a + STRIDE
	var pos := Vector3(fr[a + 2], fr[a + 3], 0.0)
	var nxt := Vector3(fr[b + 2], fr[b + 3], 0.0)
	# Teleports (respawn, next arena) snap instead of sliding across the screen.
	if fr[a + 1] == fr[b + 1] and pos.distance_to(nxt) < 1.0:
		pos = pos.lerp(nxt, clampf((t - fr[a]) / maxf(0.001, fr[b] - fr[a]), 0.0, 1.0))
	var ai := int(fr[a + 7])
	return {"sector": int(fr[a + 1]), "pos": pos, "facing": fr[a + 4], "velocity": Vector3(fr[a + 5], fr[a + 6], 0.0),
		"anim": _best.anims[ai] if ai >= 0 and ai < _best.anims.size() else ""}

func _show_ghost(elapsed: float, sector: int) -> void:
	if _rig == null:
		return
	var s := sample(elapsed)
	var gs := get_node_or_null("/root/GameState")
	_rig.visible = not s.is_empty() and s.sector == sector and (gs == null or bool(gs.show_ghost))
	if not _rig.visible:
		return
	_rig.global_position = s.pos + Vector3(0, 0, -0.45)  # just behind the play plane
	_rig.rotation.y = 0.0 if s.facing >= 0.0 else PI
	_rig.motion_override = {"velocity": s.velocity, "on_floor": absf(s.velocity.y) < 0.05}
	if s.anim != _shown_anim and s.anim != "":
		_shown_anim = s.anim
		_rig.play_anim(s.anim)

func finish(new_best_time: bool) -> void:
	if not active:
		return
	active = false
	if _rig != null:
		_rig.visible = false
	if not new_best_time or _rec.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(DIR)
	var gs := get_node_or_null("/root/GameState")
	var f := FileAccess.open(path_for(int(gs.active_slot) if gs != null else 1, stage_key), FileAccess.WRITE)
	if f != null:
		f.store_var({"version": VERSION, "frames": _rec, "anims": _rec_anims, "splits": _rec_splits})
