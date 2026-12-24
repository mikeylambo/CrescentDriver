extends Control

## Player + boss HUD panels built from the production art pack
## (assets/textures/ui/hud-production, placement notes in docs/refs/hud-production/README.md).
## GameHUD's ProgressBars stay the data model; this node paints and animates them.
## Motion: panel slide-in, per-segment pop on gain, white break-flash on loss, hit shake + red flash,
## low-health pulse, AIR ring refill flash, boss bar sweep-in with a lagging white damage chip.

const ART := "res://assets/textures/ui/hud-production/"
const PORTRAIT_PATH := "res://assets/ui/crescent_portrait.png"
const FONT_PATH := "res://assets/fonts/Saira-Italic-Variable.ttf"
const SEGMENTS := 10
const LOW_HEALTH := 0.3

const PEARL := Color(0.95, 0.97, 1.0)
const INK := Color(0.02, 0.04, 0.09)
const CYAN := Color(0.30, 0.92, 1.0)
const RED := Color(1.0, 0.28, 0.32)

var hud: Node = null

const PANEL_AREA := Rect2(0, 0, 510, 136)
const CARD_AREA := Rect2(0, 110, 380, 130)
const VEIL_ALPHA := 0.3
const SHARD_NEAR := 4.0

var tex := {}
var portrait: Texture2D = null
var _font: Font = null
var _t := 0.0

# Animated state
var _intro := 0.0
var _shake := 0.0
var _hit_flash := 0.0
var _hp_segs := []   # per segment: {lit: bool, pop: float, brk: float}
var _en_segs := []
var _rings := [ {"ready": true, "refill": 0.0}, {"ready": true, "refill": 0.0} ]
var _last_hp := -1.0
var _boss_visible := false
var _boss_intro := 0.0
var _boss_shown := 0.0
var _boss_chip := 0.0
var _boss_chip_hold := 0.0
var _boss_shake := 0.0

# Shape indicator (docs/refs/hud-production/ui/01-shape-drawing.png, cut into shape/)
const SHAPE_ART := ART + "shape/"
const SHAPE_ICONS := ["idle", "drawing", "line", "crescent", "circle", "fresh_ink", "quick_cast", "raw", "low_energy"]
var shape_icons := {}
var _card_state := "idle"   # icon key
var _card_title := "READY"
var _card_queue: Array = []   # [{icon,title,time}]
var _card_timer := 0.0
var _card_pop := 0.0
var _card_shake := 0.0
var _card_gold := 0.0
var _was_drawing := false
## Last finished stroke: the card keeps showing what the player drew through the cast verdict.
var _last_stroke := PackedVector2Array()
var _last_title := "READY"

# Combat status (docs/refs/hud-production/ui/02-combat-status.png, cut into status/)
const STATUS_ART := ART + "status/"
const RANK_KEYS := {"C": "rank_c", "B": "rank_b", "A": "rank_a", "S": "rank_s", "CRESCENT": "rank_crescent"}
const RANK_ORDER := ["C", "B", "A", "S", "CRESCENT"]
var _rule_shown := ""
var _rule_flip := 0.0
var _rank_shown := ""
var _rank_pop := 0.0
var _rank_drop := 0.0
var _prompt_t := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for k in ["player-panel-frame", "bar-tray", "bar-segment-integrity", "bar-segment-energy",
			"bar-segment-low-health", "bar-segment-unlit", "label-tag", "air-ring-ready",
			"air-ring-spent", "air-ring-refilling", "boss-bar-frame", "boss-bar-fill-gold",
			"boss-bar-fill-damage-white"]:
		var p: String = ART + k + ".png"
		if ResourceLoader.exists(p):
			tex[k] = load(p)
	if ResourceLoader.exists(PORTRAIT_PATH):
		portrait = load(PORTRAIT_PATH)
	_font = make_font(800, 88)
	if ResourceLoader.exists(SHAPE_ART + "card_blank.png"):
		tex["card_blank"] = load(SHAPE_ART + "card_blank.png")
	for k in ["rule_standard", "rule_ricochet", "rule_afterimage", "rule_split", "rank_c", "rank_b",
			"rank_a", "rank_s", "rank_crescent", "prompt_low_energy", "prompt_parry"]:
		if ResourceLoader.exists(STATUS_ART + k + ".png"):
			tex[k] = load(STATUS_ART + k + ".png")
	for k in SHAPE_ICONS:
		var p: String = SHAPE_ART + "icon_" + k + ".png"
		if ResourceLoader.exists(p):
			shape_icons[k] = load(p)
	for i in SEGMENTS:
		_hp_segs.append({"lit": true, "pop": 0.0, "brk": 0.0})
		_en_segs.append({"lit": true, "pop": 0.0, "brk": 0.0})

static func make_font(weight: int = 800, width: int = 88) -> Font:
	if not ResourceLoader.exists(FONT_PATH):
		return ThemeDB.fallback_font
	var fv := FontVariation.new()
	fv.base_font = load(FONT_PATH)
	var ts := TextServerManager.get_primary_interface()
	fv.variation_opentype = {ts.name_to_tag("wght"): weight, ts.name_to_tag("wdth"): width}
	return fv

func _ratio(bar: Range) -> float:
	if bar == null or bar.max_value <= bar.min_value:
		return 0.0
	return clampf((bar.value - bar.min_value) / (bar.max_value - bar.min_value), 0.0, 1.0)

func _process(dt: float) -> void:
	_t += dt
	_intro = minf(1.0, _intro + dt * 2.6)
	_shake = maxf(0.0, _shake - dt * 3.5)
	_hit_flash = maxf(0.0, _hit_flash - dt * 4.0)
	if hud != null:
		var hp := _ratio(hud.get("hp_bar"))
		if _last_hp >= 0.0 and hp < _last_hp - 0.001:
			_shake = 1.0
			_hit_flash = 1.0
		_last_hp = hp
		_step_segments(_hp_segs, hp, dt)
		for i in SEGMENTS:
			_hp_segs[i]["part"] = clampf(hp * SEGMENTS - i, 0.0, 1.0)
		var veil := VEIL_ALPHA if _covering() else 1.0
		self_modulate.a = move_toward(self_modulate.a, veil, dt * 4.0)
		_step_segments(_en_segs, _ratio(hud.get("energy_bar")), dt)
		_step_rings(int(hud.get("air_boosts_shown")), dt)
		_step_boss(dt)
		_step_card(dt)
		_step_status(dt)
	queue_redraw()

## True while the top-left panels sit over Crescent, or over a Prism Shard he is close to.
func _covering() -> bool:
	var p := _player() as Node3D
	var cam := get_viewport().get_camera_3d()
	if p == null or not p.is_inside_tree() or cam == null:
		return false
	var spots: Array[Vector3] = [p.global_position + Vector3(0, 0.5, 0)]
	for s in get_tree().get_nodes_in_group("prism_shards"):
		if s is Node3D and not s.get("collected") and s.global_position.distance_to(p.global_position) < SHARD_NEAR:
			spots.append(s.global_position)
	for at in spots:
		var q := cam.unproject_position(at)
		if PANEL_AREA.has_point(q) or CARD_AREA.has_point(q):
			return true
	return false

func _step_segments(segs: Array, ratio: float, dt: float) -> void:
	var lit := int(ceil(ratio * SEGMENTS - 0.001))
	for i in SEGMENTS:
		var s: Dictionary = segs[i]
		var want := i < lit
		if want and not s.lit:
			s.pop = 1.0
		elif not want and s.lit:
			s.brk = 1.0
		s.lit = want
		s.pop = maxf(0.0, s.pop - dt * 5.0)
		s.brk = maxf(0.0, s.brk - dt * 3.0)

func _step_rings(count: int, dt: float) -> void:
	for i in 2:
		var r: Dictionary = _rings[i]
		var want := i < count
		if want and not r.ready:
			r.refill = 1.0
		r.ready = want
		r.refill = maxf(0.0, r.refill - dt * 3.2)

func _step_boss(dt: float) -> void:
	var box: Control = hud.get("boss_box")
	var vis := box != null and box.visible
	if vis and not _boss_visible:
		_boss_intro = 0.0
		_boss_shown = 0.0
		_boss_chip = 0.0
	_boss_visible = vis
	if not vis:
		return
	_boss_intro = minf(1.0, _boss_intro + dt * 1.4)
	var r := _ratio(hud.get("boss_bar"))
	if _boss_intro < 1.0:
		_boss_shown = r * ease(_boss_intro, -2.2)
		_boss_chip = _boss_shown
		return
	if r < _boss_shown - 0.0005:
		_boss_shake = 1.0
		_boss_chip_hold = 0.45
		_boss_chip = maxf(_boss_chip, _boss_shown)
	_boss_shown = r
	_boss_shake = maxf(0.0, _boss_shake - dt * 4.0)
	_boss_chip_hold = maxf(0.0, _boss_chip_hold - dt)
	if _boss_chip_hold <= 0.0:
		_boss_chip = maxf(_boss_shown, _boss_chip - dt * 0.6)

## Called by GameHUD on cast_executed: shape result first, then the Fresh Ink / Quick-Cast verdict.
func notify_cast(shape: Dictionary, is_fresh: bool) -> void:
	var raw := bool(shape.get("is_raw", false))
	var kind := str(shape.get("type", "none"))
	var title: String = "RAW" if raw else kind.replace("_", " ").to_upper()
	if title == "ARCH":
		title = "BRIDGE"
	if title == "" or title == "NONE":
		title = "CAST"
	_last_title = title
	if _equipped() != null:
		_last_stroke = _last_cast()   # what flew, not the last thing scribbled
	# Show the player's own stroke when there is one (a quick-cast repeat has none: fall back to icons).
	var has_stroke := _last_stroke.size() > 1
	var shape_icon: String = "stroke" if has_stroke else ("raw" if raw else ({"line": "line", "arch": "crescent", "circle": "circle"}.get(kind, "quick_cast")))
	_card_queue = [{"icon": shape_icon, "title": title, "time": 0.55}]
	if is_fresh:
		_card_queue.append({"icon": "stroke" if has_stroke else "fresh_ink", "title": "FRESH INK", "time": 0.9, "gold": true})
	else:
		_card_queue.append({"icon": "stroke" if has_stroke else "quick_cast", "title": "QUICK-CAST", "time": 0.7})
	_next_card()

func notify_rejected(reason: String) -> void:
	if reason == "insufficient_energy":
		_prompt_t = 2.0
		_card_queue = [{"icon": "low_energy", "title": "LOW ENERGY", "time": 1.1}]
		_next_card()
		_card_shake = 1.0

func _next_card() -> void:
	if _card_queue.is_empty():
		_card_timer = 0.0
		return
	var c: Dictionary = _card_queue.pop_front()
	_card_state = c.icon
	_card_title = c.title
	_card_timer = c.time
	_card_pop = 1.0
	_card_gold = 1.0 if c.get("gold", false) else 0.0

func _player() -> Node:
	return hud.get("bound_player") if hud != null else null

## The shape held ready in the Focus schemes, or null in Classic.
func _equipped() -> RefCounted:
	var p := _player()
	return p.equipped if p != null and p.has_method("uses_focus") and p.uses_focus() else null

func _step_card(dt: float) -> void:
	_card_pop = maxf(0.0, _card_pop - dt * 5.0)
	_card_shake = maxf(0.0, _card_shake - dt * 3.0)
	_card_gold = maxf(0.0, _card_gold - dt * 1.2)
	var p := _player()
	var drawing := p != null and bool(p.get("is_drawing"))
	if drawing and not _was_drawing:
		_last_stroke = PackedVector2Array()
		_card_queue.clear()
		_card_timer = 0.0
		_card_pop = 1.0
	_was_drawing = drawing
	if drawing:
		var pts = p.get("stroke_points")
		if pts is PackedVector2Array and (pts as PackedVector2Array).size() > 1:
			_last_stroke = (pts as PackedVector2Array).duplicate()
		_card_state = "drawing"
		_card_title = "DRAWING"
		return
	if _card_timer > 0.0:
		_card_timer -= dt
		if _card_timer <= 0.0:
			_next_card()
		return
	var en := _ratio(hud.get("energy_bar"))
	# At rest the card holds the last shape cast: it is what a quick-cast repeats.
	var last := _last_cast()
	_card_state = "last" if last.size() > 1 else ("low_energy" if en < 0.15 else "idle")
	_card_title = "LOW ENERGY" if en < 0.15 else (_last_title if last.size() > 1 else "READY")
	var held := _equipped()
	if held != null:
		if en * 100.0 >= held.cost:
			_card_title = "RAW" if held.is_raw else {"arch": "BRIDGE", "circle": "CIRCLE"}.get(held.type, held.type.to_upper())
		if held.fresh_loaded:   # stays gold until the Fresh shot is spent
			_card_gold = 0.75 + 0.25 * sin(_t * 5.0)

## The shape a quick-cast would fire right now, turned the way he faces.
func _last_cast() -> PackedVector2Array:
	var p := _player()
	var held := _equipped()
	if held != null:
		return held.aimed(Vector2.ZERO, p.facing)["pts"]
	var shape = p.get("last_cast_shape") if p != null else null
	if not (shape is Dictionary) or shape.is_empty():
		return PackedVector2Array()
	var pts: PackedVector2Array = shape.get("pts", PackedVector2Array())
	if p.get("last_cast_facing") == p.get("facing") or not str(shape.get("type", "")) in ["line", "crescent", "raw"]:
		return pts
	var turned := PackedVector2Array()
	for q in pts:
		turned.append(Vector2(-q.x, q.y))
	return turned

func _focus_free() -> bool:
	var gs := get_node_or_null("/root/GameState")
	return gs != null and gs.focus_time_scale >= 1.0

func _mode_text() -> String:
	var gs := get_node_or_null("/root/GameState")
	return str(gs.get("mode")).to_upper() if gs != null and gs.get("mode") != null else "HYBRID"

func _draw_shape_card(o: Vector2) -> void:
	if not tex.has("card_blank"):
		return
	var k := 0.5
	var size := Vector2(688, 202) * k
	var s := 1.0 + 0.08 * _card_pop
	var shake := Vector2(sin(_t * 70.0), 0.0) * 5.0 * _card_shake
	var c := o + shake
	var r := Rect2(c + size * (1.0 - s) * 0.5, size * s)
	draw_set_transform(r.position, 0.0, Vector2(s, s) * k)
	_tex("card_blank", Rect2(Vector2.ZERO, Vector2(688, 202)))
	# Icon well (source px 86,32 → 249,166)
	var well := Rect2(Vector2(86, 32), Vector2(163, 134))
	var p := _player()
	if _card_state == "drawing" and p != null and (p.get("stroke_points") as PackedVector2Array).size() > 1:
		_draw_live_stroke(p.get("stroke_points"), well)
	elif _card_state == "last":
		_draw_live_stroke(_last_cast(), well)
	elif _card_state == "stroke" and _last_stroke.size() > 1:
		_draw_live_stroke(_last_stroke, well)
	elif shape_icons.has(_card_state):
		var flash := Color(1, 1, 1).lerp(Color(2.2, 2.2, 2.2), _card_pop * 0.6)
		draw_texture_rect(shape_icons[_card_state], well, false, flash)
	if _card_gold > 0.0:
		draw_rect(well.grow(-2), Color(1.0, 0.78, 0.2, 0.35 * _card_gold), false, 6.0)
	var title_col := PEARL.lerp(Color(1.0, 0.82, 0.25), clampf(_card_gold * 2.0, 0.0, 1.0)) if _card_title != "LOW ENERGY" else RED.lightened(0.25)
	var held := _equipped()
	if held != null and p != null:   # Focus charge: a full dot is ready, a hollow one is refilling
		var at := Vector2(612, 132)
		draw_circle(at, 15.0, INK)
		draw_arc(at, 15.0, 0.0, TAU, 24, PEARL, 3.0, true)
		if p.focus.charged or _focus_free():
			draw_circle(at, 9.0, CYAN)
	_text(Vector2(278, 84), _card_title, 50, title_col, 10)
	var mode := _mode_text()
	_text(Vector2(338, 142), mode, 30, INK, 0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_live_stroke(pts: PackedVector2Array, well: Rect2) -> void:
	var lo := pts[0]
	var hi := pts[0]
	for q in pts:
		lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y))
		hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
	var span := maxf(maxf(hi.x - lo.x, hi.y - lo.y), 0.001)
	var inner := well.grow(-18.0)
	var sc := minf(inner.size.x, inner.size.y) / span
	var mid := (lo + hi) * 0.5
	var out := PackedVector2Array()
	for q in pts:
		out.append(inner.get_center() + (q - mid) * sc)
	draw_polyline(out, Color(CYAN.r, CYAN.g, CYAN.b, 0.35), 14.0, true)
	draw_polyline(out, CYAN, 6.0, true)
	draw_circle(out[out.size() - 1], 7.0, PEARL)

func _step_status(dt: float) -> void:
	var rule := str(hud.get("_current_rule"))
	if rule != _rule_shown:
		if _rule_shown != "":
			_rule_flip = 1.0
		_rule_shown = rule
	_rule_flip = maxf(0.0, _rule_flip - dt * 3.0)
	var rank := str(hud.get("style_rank"))
	if rank != _rank_shown:
		if _rank_shown != "":
			if RANK_ORDER.find(rank) > RANK_ORDER.find(_rank_shown):
				_rank_pop = 1.0
			else:
				_rank_drop = 1.0
		_rank_shown = rank
	_rank_pop = maxf(0.0, _rank_pop - dt * 2.2)
	_rank_drop = maxf(0.0, _rank_drop - dt * 2.5)
	_prompt_t = maxf(0.0, _prompt_t - dt)

func _draw_badge(key: String, center: Vector2, height: float, scale_xy: Vector2 = Vector2.ONE, mod: Color = Color.WHITE) -> void:
	if not tex.has(key):
		return
	var tx: Texture2D = tex[key]
	var sz := Vector2(tx.get_width() * height / tx.get_height(), height) * scale_xy
	draw_texture_rect(tx, Rect2(center - sz * 0.5, sz), false, mod)

func _draw_status(vp: Vector2) -> void:
	# Rule badge: beside the shape card; flips (squash) + flashes on change
	var flip := 1.0 - 0.9 * sin(_rule_flip * PI)
	var rmod := Color.WHITE.lerp(Color(2.0, 2.0, 2.0), _rule_flip * 0.7)
	var rtx: Texture2D = tex.get("rule_" + _rule_shown)
	var rw := (rtx.get_width() * 50.0 / rtx.get_height()) if rtx != null else 150.0
	_draw_badge("rule_" + _rule_shown, Vector2(lerpf(-200.0, 26.0 + rw * 0.5, ease(clampf(_intro * 1.3 - 0.4, 0.0, 1.0), -2.4)), 254.0), 50.0, Vector2(1.0, flip), rmod)
	# Style rank + meter: Style Trials only (GDD: avoid rank-anxiety in Story / other modes)
	var gs := get_node_or_null("/root/GameState")
	var show_style := gs != null and str(gs.get("run_mode")) == "style_trial"
	if show_style:
		_draw_style(vp)
	_draw_refuel_prompt(vp)

func _draw_style(vp: Vector2) -> void:
	# Style rank: top-right; pops + flashes on rank up, shrinks on drop, CRESCENT shimmers
	var key: String = RANK_KEYS.get(_rank_shown, "rank_c")
	var s := 1.0 + 0.45 * ease(_rank_pop, 2.0) - 0.15 * _rank_drop
	var mod := Color.WHITE.lerp(Color(2.4, 2.4, 2.4), _rank_pop * 0.8)
	if _rank_shown == "CRESCENT":
		var sh := 0.5 + 0.5 * sin(_t * 6.0)
		mod = mod * Color(1.0 + 0.25 * sh, 1.0 + 0.2 * sh, 1.0)
	var h := 56.0
	var tx: Texture2D = tex.get(key)
	var w := (tx.get_width() * h / tx.get_height()) if tx != null else 120.0
	_draw_badge(key, Vector2(vp.x - 20.0 - w * 0.5, 84.0), h, Vector2(s, s), mod)
	# Style meter: progress inside the current tier, drains with style decay
	var pts := float(hud.get("style_points"))
	var tiers := [0.0, 22.0, 44.0, 68.0, 92.0, 120.0]
	var ti := clampi(RANK_ORDER.find(_rank_shown), 0, 4)
	var frac := clampf((pts - tiers[ti]) / (tiers[ti + 1] - tiers[ti]), 0.0, 1.0)
	var mx := vp.x - 20.0 - w
	draw_rect(Rect2(Vector2(mx + 12, 116), Vector2(w - 24, 4)), Color(0.05, 0.1, 0.2, 0.8))
	draw_rect(Rect2(Vector2(mx + 12, 116), Vector2((w - 24) * frac, 4)), CYAN if _rank_shown != "CRESCENT" else Color(1.0, 0.82, 0.3))

func _draw_refuel_prompt(vp: Vector2) -> void:
	# Refuel prompt: LOW ENERGY, then PARRY TO REFUEL, above the play lane
	if _prompt_t > 0.0:
		var a := clampf(_prompt_t * 3.0, 0.0, 1.0) * clampf((2.0 - _prompt_t) * 6.0, 0.0, 1.0)
		var bob := sin(_t * 5.0) * 3.0
		var pk := "prompt_low_energy" if _prompt_t > 1.4 else "prompt_parry"
		var ps := 1.0 + 0.12 * clampf((_prompt_t - 1.25) * 6.0, 0.0, 1.0) if pk == "prompt_parry" else 1.0
		_draw_badge(pk, Vector2(vp.x * 0.5, vp.y * 0.64 + bob), 52.0, Vector2(ps, ps), Color(1, 1, 1, a))

# ---------------------------------------------------------------- drawing

func _tex(k: String, rect: Rect2, mod: Color = Color.WHITE) -> void:
	if tex.has(k):
		draw_texture_rect(tex[k], rect, false, mod)

func _text(pos: Vector2, s: String, size: int, col: Color, outline: int = 6) -> void:
	if outline > 0:
		draw_string_outline(_font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, INK)
	draw_string(_font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _draw() -> void:
	if hud == null:
		return
	var slide := ease(_intro, -2.4)
	var shake := Vector2(sin(_t * 90.0), cos(_t * 77.0)) * 5.0 * _shake * _shake
	_draw_player_panel(Vector2(lerpf(-520.0, 14.0, slide), 12.0) + shake)
	_draw_shape_card(Vector2(lerpf(-520.0, 18.0, ease(clampf(_intro * 1.3 - 0.3, 0.0, 1.0), -2.4)), 124.0))
	if _boss_visible:
		_draw_boss_bar()
	_draw_status(get_viewport_rect().size)

func _draw_player_panel(o: Vector2) -> void:
	_tex("player-panel-frame", Rect2(o, Vector2(480, 110)))
	# Portrait in the aperture (centre 129,110 r66 at source scale)
	var pc := o + Vector2(64.5, 55.0)
	if portrait != null:
		var pr := 32.0
		# Circular mask: textured polygon with UVs into the face crop of the 1254² bust
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		var src_c := Vector2(640, 520) / 1254.0
		var src_r := 470.0 / 1254.0
		for i in 48:
			var a := TAU * i / 48.0
			var d := Vector2(cos(a), sin(a))
			pts.append(pc + d * pr)
			uvs.append(src_c + d * src_r)
		draw_colored_polygon(pts, Color.WHITE, uvs, portrait)
	if _hit_flash > 0.0:
		draw_circle(pc, 33.0, Color(RED.r, RED.g, RED.b, 0.55 * _hit_flash))

	var hp := _ratio(hud.get("hp_bar"))
	var low := hp <= LOW_HEALTH and hp > 0.0
	# Two rows centred on the portrait; x steps back with the frame's slant.
	_stat_row(o + Vector2(122, 30), "INTEGRITY", _hp_segs, "bar-segment-low-health" if low else "bar-segment-integrity", low)
	_stat_row(o + Vector2(114, 60), "ENERGY", _en_segs, "bar-segment-energy", false)

	_text(o + Vector2(400, 52), "AIR", 17, PEARL, 5)
	for i in 2:
		var r: Dictionary = _rings[i]
		var c := o + Vector2(406 + i * 30, 74)
		var sz := 26.0
		if r.refill > 0.0:
			sz *= 1.0 + 0.35 * float(r.refill)
			_tex("air-ring-refilling", Rect2(c - Vector2(sz, sz) * 0.5, Vector2(sz, sz)))
		elif r.ready:
			sz *= 1.0 + 0.04 * sin(_t * 4.0 + i)
			_tex("air-ring-ready", Rect2(c - Vector2(sz, sz) * 0.5, Vector2(sz, sz)))
		else:
			_tex("air-ring-spent", Rect2(c - Vector2(sz, sz) * 0.5, Vector2(sz, sz)))

func _stat_row(o: Vector2, label: String, segs: Array, lit_key: String, pulse: bool) -> void:
	# Tag and tray share one height and baseline so the row reads as a single slanted bar.
	var k := 0.43
	var row_h := 48.0 * k
	var tag_w := 172.0 * k
	_tex("label-tag", Rect2(o, Vector2(tag_w, row_h)))
	var fs := 11
	var lw := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_text(o + Vector2((tag_w - lw) * 0.5 + 1.0, row_h * 0.5 + fs * 0.36), label, fs, INK, 0)
	var tray := o + Vector2(tag_w + 3.0, 0)
	_tex("bar-tray", Rect2(tray, Vector2(466, 48) * k))
	var seg := Vector2(40, 36) * k
	var pulse_mod := Color.WHITE
	if pulse:
		var p := 0.5 + 0.5 * sin(_t * 9.0)
		pulse_mod = Color(1.0, 0.75 + 0.25 * p, 0.75 + 0.25 * p)
	# Tray interior spans x 10..454 at mid-height (source px); 10 segments on a 44 px pitch
	# leave an equal 9 px margin each end.
	for i in SEGMENTS:
		var s: Dictionary = segs[i]
		var pos := tray + Vector2(14 + 44 * i, 6) * k
		_tex("bar-segment-unlit", Rect2(pos, seg))
		if s.lit:
			var grow: float = 1.0 + 0.45 * float(s.pop)
			var sz: Vector2 = seg * grow
			var col := pulse_mod.lerp(Color(2, 2, 2), float(s.pop) * 0.6)
			var part: float = s.get("part", 1.0)
			if part < 1.0:   # a partly spent pip shows how much of it is left
				var t: Texture2D = tex.get(lit_key)
				if t != null:
					draw_texture_rect_region(t, Rect2(pos, Vector2(seg.x * part, seg.y)), Rect2(Vector2.ZERO, t.get_size() * Vector2(part, 1.0)), col)
			else:
				_tex(lit_key, Rect2(pos - (sz - seg) * 0.5, sz), col)
		elif s.brk > 0.0:
			var drop: float = (1.0 - float(s.brk)) * 8.0
			_tex(lit_key, Rect2(pos + Vector2(0, drop), seg), Color(3, 3, 3, float(s.brk)))

func _draw_boss_bar() -> void:
	var vp := get_viewport_rect().size
	var w := minf(900.0, vp.x * 0.72)
	var h := w * 110.0 / 1800.0
	var shake := Vector2(sin(_t * 80.0), 0.0) * 4.0 * _boss_shake
	var rise := (1.0 - ease(minf(1.0, _boss_intro * 3.0), -2.0)) * 80.0
	var o := Vector2((vp.x - w) * 0.5, vp.y - h - 64.0 + rise) + shake
	_tex("boss-bar-frame", Rect2(o, Vector2(w, h)))
	# Fill channel measured from the frame art (1800x110 source): a parallelogram whose
	# top edge sits 26 px right of its bottom edge. Fills are clipped to that slant.
	var sx := w / 1800.0
	var sy := h / 110.0
	var ch_top := o.y + 32.0 * sy
	var ch_bot := o.y + 79.0 * sy
	var ch_left := o.x + 356.0 * sx
	var ch_slant := 26.0 * sx
	var ch_w := 1386.0 * sx
	if _boss_chip > _boss_shown:
		_slant_fill("boss-bar-fill-damage-white", ch_left, ch_top, ch_bot, ch_slant, ch_w * _boss_chip, Color.WHITE)
	if _boss_shown > 0.0:
		var flash := Color(1.6, 1.6, 1.6) if _boss_shake > 0.6 else Color.WHITE
		_slant_fill("boss-bar-fill-gold", ch_left, ch_top, ch_bot, ch_slant, ch_w * _boss_shown, flash)
	var name_label: Label = hud.get("boss_name_label")
	var title := boss_short_name(name_label.text if name_label != null else "BOSS")
	# Boss portrait medallion overlapping the plate's left end; pops in with the bar
	var spk: Dictionary = load("res://scripts/ui/DialogueBanner.gd").SPEAKERS
	if spk.has(title):
		var spec: Array = spk[title]
		if not tex.has("boss_" + title) and ResourceLoader.exists(spec[0]):
			tex["boss_" + title] = load(spec[0])
		var ptex: Texture2D = tex.get("boss_" + title)
		var pop := ease(clampf(_boss_intro * 3.0 - 0.6, 0.0, 1.0), -2.0)
		var pr := h * 0.78 * pop
		var pcen := Vector2(o.x - h * 0.15, o.y + h * 0.5)
		if ptex != null and pr > 1.0:
			draw_circle(pcen, pr + 4.0, INK)
			var pts := PackedVector2Array()
			var uvs := PackedVector2Array()
			for i in 48:
				var a := TAU * i / 48.0
				var d := Vector2(cos(a), sin(a))
				pts.append(pcen + d * pr)
				uvs.append(spec[1] + d * float(spec[2]))
			draw_colored_polygon(pts, Color.WHITE.lerp(Color(2.2, 2.2, 2.2), _boss_shake * 0.6), uvs, ptex)
			draw_arc(pcen, pr + 1.5, 0, TAU, 48, spec[3], 3.0, true)
	var fs := int(h * 0.42)
	var max_w := w * 0.14
	var tw := _font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if tw > max_w:
		fs = int(fs * max_w / tw)
	_text(Vector2(o.x + w * 0.055, o.y + h * 0.68), title, fs, PEARL, 6)

func _slant_fill(key: String, left: float, top: float, bot: float, slant: float, fw: float, mod: Color) -> void:
	var t: Texture2D = tex.get(key)
	if t == null or fw <= 0.5:
		return
	var pts := PackedVector2Array([Vector2(left + slant, top), Vector2(left + slant + fw, top), Vector2(left + fw, bot), Vector2(left, bot)])
	var uvs := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	draw_colored_polygon(pts, mod, uvs, t)

## "KANON — SUNLINE SKYWAY" / "ROUND 1/4 · KANON (SUNLINE)" -> "KANON"
static func boss_short_name(full: String) -> String:
	var s := full.split(" — ")[0]
	var parts := s.split(" · ")
	s = parts[parts.size() - 1]
	var paren := s.find(" (")
	if paren > 0:
		s = s.substr(0, paren)
	return s.strip_edges()
