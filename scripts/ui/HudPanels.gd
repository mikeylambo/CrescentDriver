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
var title_text := "CRESCENT DRIVER"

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
		_step_segments(_en_segs, _ratio(hud.get("energy_bar")), dt)
		_step_rings(int(hud.get("air_boosts_shown")), dt)
		_step_boss(dt)
	queue_redraw()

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
	if _boss_visible:
		_draw_boss_bar()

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
	_text(o + Vector2(140, 31), title_text, 21, PEARL, 5)

	var hp := _ratio(hud.get("hp_bar"))
	var low := hp <= LOW_HEALTH and hp > 0.0
	_stat_row(o + Vector2(118, 40), "INTEGRITY", _hp_segs, "bar-segment-low-health" if low else "bar-segment-integrity", low)
	_stat_row(o + Vector2(110, 68), "ENERGY", _en_segs, "bar-segment-energy", false)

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
	var k := 0.43
	_tex("label-tag", Rect2(o + Vector2(-6, 1), Vector2(172, 48) * 0.5))
	_text(o + Vector2(8, 17), label, 12, INK, 0)
	var tray := o + Vector2(78, 0)
	_tex("bar-tray", Rect2(tray, Vector2(466, 48) * k))
	var seg := Vector2(40, 36) * k
	var pulse_mod := Color.WHITE
	if pulse:
		var p := 0.5 + 0.5 * sin(_t * 9.0)
		pulse_mod = Color(1.0, 0.75 + 0.25 * p, 0.75 + 0.25 * p)
	for i in SEGMENTS:
		var s: Dictionary = segs[i]
		var pos := tray + Vector2(18 + 44 * i, 6) * k
		_tex("bar-segment-unlit", Rect2(pos, seg))
		if s.lit:
			var grow: float = 1.0 + 0.45 * float(s.pop)
			var sz: Vector2 = seg * grow
			_tex(lit_key, Rect2(pos - (sz - seg) * 0.5, sz), pulse_mod.lerp(Color(2, 2, 2), float(s.pop) * 0.6))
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
	# Fill channel measured from the frame art (fractions of the 1800x110 source)
	var cx := o.x + w * 0.215
	var cw := w * 0.752
	var cy := o.y + h * 0.31
	var ch := h * 0.38
	if _boss_chip > _boss_shown:
		_tex("boss-bar-fill-damage-white", Rect2(Vector2(cx, cy), Vector2(cw * _boss_chip, ch)))
	if _boss_shown > 0.0:
		var flash := Color(1.6, 1.6, 1.6) if _boss_shake > 0.6 else Color.WHITE
		_tex("boss-bar-fill-gold", Rect2(Vector2(cx, cy), Vector2(cw * _boss_shown, ch)), flash)
	var name_label: Label = hud.get("boss_name_label")
	var title := name_label.text.split(" — ")[0] if name_label != null else "BOSS"
	_text(Vector2(o.x + w * 0.022, o.y + h * 0.68), title, int(h * 0.42), PEARL, 6)
