extends Node

## Boss entrances and defeats (MM11-style story beats), shared by every district.
## Intro: boss drops in from above and lands (shake + flash in their colour), a slanted name card
## sweeps across, the boss holds still ~2 s so the player can read the card and the intro line.
## Defeat: hit-stop → brief slow-motion → the sibling's body kneels on the deck instead of vanishing,
## the reconciliation line plays, and the victory panel fades in after the beat.

const HudPanelsScript = preload("res://scripts/ui/HudPanels.gd")
const SiblingRigScript = preload("res://scripts/visual/SiblingRig.gd")

const INTRO_HOLD := 2.2
const REVEAL_DELAY := 5.0  # after the reconciliation line has been read

## key → [accent, district, epithet]
const CARDS := {
	"Kanon": [Color(0.2, 0.62, 1.0), "SUNLINE SKYWAY", "THE ELDEST · MIRROR OF THE RAILS"],
	"Zippora": [Color(1.0, 0.72, 0.12), "PENDULUM WORKS", "THE SWIFTEST · TWO STEPS AHEAD"],
	"Hector": [Color(0.12, 0.86, 0.56), "CANOPY TERRACES", "THE STEADFAST · KEEPER OF THE TERRACES"],
	"Tyra": [Color(0.68, 0.40, 1.0), "KEYSTONE HEIGHTS", "THE FOUNDATION · BEARER OF THE ROOF"],
}
const RIMS := {"Kanon": Color(0.35, 0.7, 1.0), "Zippora": Color(1.0, 0.8, 0.35), "Hector": Color(0.4, 1.0, 0.7), "Tyra": Color(0.75, 0.55, 1.0)}

var _card: Control = null
var _card_key := ""
## Bosses already introduced this session: retries skip the card + line and hold briefly.
static var _seen := {}
const RETRY_HOLD := 0.6
var _card_t := -1.0
var _font: Font = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = HudPanelsScript.make_font(800, 100)
	var layer := CanvasLayer.new()
	layer.layer = 11
	add_child(layer)
	_card = Control.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	_card.draw.connect(_draw_card)
	layer.add_child(_card)

## Story beats run on game time; only the slow-motion restore runs on real time.
func _timer(sec: float, real_time: bool = false) -> SceneTreeTimer:
	return get_tree().create_timer(sec, true, false, real_time)

# ------------------------------------------------------------------ intro

## The intro line waits until the card has cleared, so card and banner never stack.
func intro(boss: Node3D, key: String, dialogue: Node = null, intro_beat: String = "") -> void:
	if boss == null or not is_inside_tree():
		return
	var retry := _seen.has(key)
	_seen[key] = true
	var hold := RETRY_HOLD if retry else INTRO_HOLD
	if not retry and dialogue != null and intro_beat != "" and dialogue.has_method("show_beat"):
		_timer(INTRO_HOLD + 0.2).timeout.connect(func():
			if is_instance_valid(dialogue):
				dialogue.show_beat(intro_beat, 4.0))
	_card_key = key
	_card_t = -1.0 if retry else 0.0
	var target := boss.position
	boss.set_physics_process(false)
	boss.position = target + Vector3(0, 3.6, 0)
	var tw := create_tween()
	tw.tween_property(boss, "position", target, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): _land(boss, key))
	_timer(hold).timeout.connect(func():
		if is_instance_valid(boss):
			boss.set_physics_process(true))

func _land(boss: Node3D, key: String) -> void:
	if not is_instance_valid(boss):
		return
	var col: Color = CARDS.get(key, [Color.WHITE])[0]
	var jm := get_node_or_null("/root/JuiceManager")
	if jm != null:
		jm.trigger_shake(0.55, 0.22)
		jm.trigger_flash(col, 0.25, 0.18)
		jm.spawn_vfx(boss.global_position, col, 2.2, 0.4, 12)
	var rig := boss.find_child("SiblingRig", true, false)
	if rig != null and rig.has_method("_oneshot_play"):
		rig._oneshot_play("Power_Up", 3, 1.2)

func _process(delta: float) -> void:
	if _card_t >= 0.0:
		_card_t += delta
		if _card_t > INTRO_HOLD + 0.4:
			_card_t = -1.0
		_card.queue_redraw()

func _draw_card() -> void:
	if _card_t < 0.0 or not CARDS.has(_card_key):
		return
	var spec: Array = CARDS[_card_key]
	var col: Color = spec[0]
	var vp := _card.get_viewport_rect().size
	var t := _card_t
	var tin := ease(clampf(t / 0.35, 0.0, 1.0), -2.4)
	var tout := ease(clampf((t - INTRO_HOLD + 0.1) / 0.3, 0.0, 1.0), 2.0)
	var a := 1.0 - tout
	var y := vp.y * 0.34
	var h := 118.0
	var sk := 40.0
	# Band sweeps in from the left, exits to the right.
	var x0 := lerpf(-vp.x, 0.0, tin) + tout * vp.x
	var band := PackedVector2Array([Vector2(x0 + sk, y), Vector2(x0 + vp.x + sk, y), Vector2(x0 + vp.x - sk, y + h), Vector2(x0 - sk, y + h)])
	_card.draw_colored_polygon(band, Color(0.03, 0.06, 0.12, 0.86 * a))
	var stripe := PackedVector2Array([Vector2(x0 + sk, y - 6), Vector2(x0 + vp.x + sk, y - 6), Vector2(x0 + vp.x + sk - 3, y), Vector2(x0 + sk - 3, y)])
	_card.draw_colored_polygon(stripe, Color(col.r, col.g, col.b, a))
	var stripe2 := PackedVector2Array([Vector2(x0 - sk, y + h), Vector2(x0 + vp.x - sk, y + h), Vector2(x0 + vp.x - sk - 3, y + h + 6), Vector2(x0 - sk - 3, y + h + 6)])
	_card.draw_colored_polygon(stripe2, Color(col.r, col.g, col.b, a))
	# Name slides a touch slower than the band (parallax), subtitle trails.
	var nx := vp.x * 0.5 + lerpf(-260.0, 0.0, ease(clampf((t - 0.08) / 0.4, 0.0, 1.0), -2.4)) + tout * 300.0
	var name_s := _card_key.to_upper()
	var fs := 64
	var nw := _font.get_string_size(name_s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_card.draw_string_outline(_font, Vector2(nx - nw * 0.5, y + 70), name_s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(0.01, 0.02, 0.05, a))
	_card.draw_string(_font, Vector2(nx - nw * 0.5, y + 70), name_s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.96, 0.98, 1.0, a))
	var sub := str(spec[1])  # district only; character titles wait on the story map
	var sfs := 17
	var sw := _font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x
	var sx := vp.x * 0.5 + lerpf(-160.0, 0.0, ease(clampf((t - 0.18) / 0.4, 0.0, 1.0), -2.4)) + tout * 200.0
	_card.draw_string(_font, Vector2(sx - sw * 0.5, y + 100), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, Color(col.r, col.g, col.b, a).lerp(Color(1, 1, 1, a), 0.35))

# ------------------------------------------------------------------ defeat

## Call before the stage frees its entities. `stage_root` hosts the kneeling body.
func defeat_at(pos: Vector3, key: String, stage_root: Node3D, dialogue: Node, clear_beat: String, overlay: Node) -> void:
	var col: Color = CARDS.get(key, [Color.WHITE])[0]
	var facing := -1.0
	var pl := get_tree().get_first_node_in_group("player") as Node3D if is_inside_tree() else null
	if pl != null:
		if pl.has_method("cancel_active_draw"):
			pl.cancel_active_draw()
		facing = 1.0 if pl.global_position.x >= pos.x else -1.0
	var jm := get_node_or_null("/root/JuiceManager")
	if jm != null:
		jm.trigger_hitstop(0.16)
		jm.trigger_flash(Color(1, 1, 1), 0.45, 0.2)
		jm.trigger_shake(0.8, 0.3)
		jm.spawn_vfx(pos, col, 3.0, 0.6, 18)
	if is_inside_tree():
		# Slow-motion beat after the hit-stop releases.
		_timer(0.18, true).timeout.connect(func():
			var tc := get_node_or_null("/root/TimeControl")
			if tc != null:
				tc.slow(self, 0.35, 0.0, 0.7))
	# The sibling kneels where they fell, then settles to the deck.
	if stage_root != null and stage_root.is_inside_tree():
		var holder := Node3D.new()
		holder.name = "DefeatedSibling"
		stage_root.add_child(holder)
		holder.global_position = pos
		var rig := SiblingRigScript.attach(holder, key, RIMS.get(key, Color.WHITE), "Kneeling_Tired", [], 1.15)
		if rig != null:
			rig.set("face_lock", func() -> float: return facing)
			var floor_y := _floor_below(stage_root, pos)
			var tw := holder.create_tween()
			tw.tween_property(holder, "global_position:y", floor_y + 0.5, 0.5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		else:
			holder.queue_free()
	if dialogue != null and dialogue.has_method("show_beat") and is_inside_tree():
		_timer(0.9).timeout.connect(func():
			if is_instance_valid(dialogue):
				dialogue.show_beat(clear_beat, 4.5))
	reveal_later(overlay, REVEAL_DELAY)
	if dialogue != null:
		_timer(REVEAL_DELAY).timeout.connect(func():
			if is_instance_valid(dialogue):
				dialogue.visible = false)

func _floor_below(root: Node3D, pos: Vector3) -> float:
	var space := root.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 0.2, 0), pos + Vector3(0, -12, 0), 1)
	var hit := space.intersect_ray(q)
	return float(hit.position.y) if hit.has("position") else pos.y - 1.3

## Overlay becomes visible at once (state), but its panel fades in after the story beat.
func reveal_later(overlay: Node, delay: float) -> void:
	if overlay == null or not is_inside_tree():
		return
	var center := overlay.get_node_or_null("Center") as Control
	if center == null:
		return
	center.modulate.a = 0.0
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer(delay).timeout.connect(func():
		if is_instance_valid(center):
			center.mouse_filter = Control.MOUSE_FILTER_STOP
			var tw := center.create_tween()
			tw.tween_property(center, "modulate:a", 1.0, 0.35)
			if overlay.has_method("focus_default"):
				overlay.focus_default())
