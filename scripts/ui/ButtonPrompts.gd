extends Control

## First-time contextual button prompts (replaces the always-on hint strip).
## Each lesson appears once, when the move first matters, and fades out after the player does it.
## Glyphs resolve from the live InputMap (rebinds included) and the last-used device; the icon
## flashes its _pressed art whenever the button is hit. Lessons learned persist via GameState.taught.

const ICON_DIR := "res://assets/textures/ui/buttons/"
const HudPanelsScript = preload("res://scripts/ui/HudPanels.gd")

## id → [label, action]. Order is the teaching order.
const LESSONS := [
	["move", "MOVE", "move_right"],
	["jump", "JUMP", "jump"],
	["boost", "BOOST · ANY DIRECTION", "boost"],
	["draw", "HOLD & DRAW A SHAPE", "draw_trigger"],
	["parry", "TAP TO PARRY", "guard"],
	["rule", "SWITCH RULE", "rule_next"],
]

const KEY_ICONS := {
	KEY_A: "kb_a", KEY_D: "kb_d", KEY_W: "kb_w", KEY_S: "kb_s", KEY_E: "kb_e", KEY_Q: "kb_q",
	KEY_F: "kb_f", KEY_1: "kb_1", KEY_2: "kb_2", KEY_SPACE: "kb_space", KEY_SHIFT: "kb_shift",
	KEY_TAB: "kb_tab", KEY_ESCAPE: "kb_esc", KEY_LEFT: "kb_arrow_left", KEY_RIGHT: "kb_arrow_right",
	KEY_UP: "kb_arrow_up", KEY_DOWN: "kb_arrow_down",
}
## JoyButton index → [xbox, playstation]
const PAD_BUTTONS := {
	0: ["a", "cross"], 1: ["b", "circle"], 2: ["x", "square"], 3: ["y", "triangle"],
	4: ["view", "create"], 6: ["menu", "options"], 7: ["ls", "ls"], 8: ["rs", "rs"],
	9: ["lb", "l1"], 10: ["rb", "r1"], 11: ["dpad_up", "dpad_up"], 12: ["dpad_down", "dpad_down"],
	13: ["dpad_left", "dpad_left"], 14: ["dpad_right", "dpad_right"],
}
const PAD_AXES := {4: ["lt", "l2"], 5: ["rt", "r2"], 0: ["ls", "ls"], 1: ["ls", "ls"], 2: ["rs", "rs"], 3: ["rs", "rs"]}

var hud: Node = null
var _font: Font = null
var _icons := {}
var _current := ""
var _done_flag := false
var _show := 0.0        # 0..1 slide/fade
var _press := 0.0
var _hold := 0.0        # time current lesson has been visible
var _wait := 1.2        # delay before the next lesson may appear
var _t := 0.0
var _start_x := INF
var _player: Node = null
var _boosted_at := -1.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_font = HudPanelsScript.make_font(700, 92)

# ---------------------------------------------------------------- glyphs

static func device() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var st: Node = tree.root.get_node_or_null("SceneTransition") if tree != null else null
	return str(st.last_input_device) if st != null and "last_input_device" in st else "keyboard"

## Icon names (without .png) for an action on a device. Special cases teach the gesture, not just the key.
static func glyphs_for(action: String, dev: String) -> Array[String]:
	var pad := dev != "keyboard"
	var pre := "ps_" if dev == "playstation" else "xb_"
	var fam := 1 if dev == "playstation" else 0
	var out: Array[String] = []
	if action == "move_right":
		if pad:
			out.append(pre + "ls")
		else:
			out.append_array(["kb_a", "kb_d"])
		return out
	if action == "draw_trigger" and not pad:
		out.append("mouse_left")
		return out
	if action.begins_with("focus_"):
		var gs: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("GameState")
		var click: bool = gs != null and gs.active_scheme() == "focus_click"
		var r2 := "ps_r2" if dev == "playstation" else "xb_rt"
		match action:
			"focus_aim": out.append(pre + "rs_move" if pad else "mouse_move")
			"focus_fire": out.append(r2 if pad else "mouse_left")
			"focus_draw":
				out.append((pre + "rs" if click else r2) if pad else "mouse_right")
				out.append(pre + "rs_move" if pad else "mouse_move")
		return out
	if not InputMap.has_action(action):
		return out
	for ev in InputMap.action_get_events(action):
		if not pad and ev is InputEventKey:
			var k: int = (ev as InputEventKey).keycode
			if k == 0:
				k = (ev as InputEventKey).physical_keycode
			if KEY_ICONS.has(k):
				out.append(str(KEY_ICONS[k]))
				break
		elif pad and ev is InputEventJoypadButton and PAD_BUTTONS.has((ev as InputEventJoypadButton).button_index):
			out.append(pre + str(PAD_BUTTONS[(ev as InputEventJoypadButton).button_index][fam]))
			break
		elif pad and ev is InputEventJoypadMotion and PAD_AXES.has((ev as InputEventJoypadMotion).axis):
			out.append(pre + str(PAD_AXES[(ev as InputEventJoypadMotion).axis][fam]))
			break
	if action == "draw_trigger" and pad:
		out.append(pre + "rs_move")
	if action == "jump" and pad:
		var state: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("GameState")
		if state != null and state.l1_jumps():
			out.append("ps_l1" if dev == "playstation" else "xb_lb")
	return out

func _icon(name: String, pressed: bool) -> Texture2D:
	var key := name + ("_pressed" if pressed else "")
	if not _icons.has(key):
		var p := ICON_DIR + key + ".png"
		_icons[key] = load(p) if ResourceLoader.exists(p) else null
	var t: Texture2D = _icons[key]
	return t if t != null or not pressed else _icon(name, false)

# ---------------------------------------------------------------- lessons

func _taught() -> Dictionary:
	var gs := get_node_or_null("/root/GameState")
	return gs.taught if gs != null and "taught" in gs else {}

func _mark_taught(id: String) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and "taught" in gs:
		gs.taught[id] = true
		var sm := get_node_or_null("/root/SaveManager")
		if sm != null and sm.has_method("save_slot"):
			sm.save_slot(gs)

func _ready_for(id: String) -> bool:
	match id:
		"move", "jump", "boost":
			return true
		"draw":
			if _boosted_at >= 0.0 and _t - _boosted_at > 2.0:
				return true
			return _nearest(get_tree().get_nodes_in_group("enemies")) < 9.0
		"parry":
			return _nearest(get_tree().get_nodes_in_group("enemy_projectiles")) < 6.0
		"rule":
			var gs := get_node_or_null("/root/GameState")
			return gs != null and gs.has_method("get_unlocked_rules") and gs.get_unlocked_rules().size() > 1
	return false

func _nearest(nodes: Array) -> float:
	if _player == null:
		return INF
	var best := INF
	var px: Vector3 = (_player as Node3D).global_position
	for n in nodes:
		if n is Node3D and (n as Node3D).is_inside_tree():
			best = minf(best, px.distance_to((n as Node3D).global_position))
	return best

func _bind_player() -> void:
	var p: Node = hud.get("bound_player") if hud != null else null
	if p == _player or p == null:
		return
	_player = p
	_start_x = (p as Node3D).global_position.x
	if p.has_signal("boost_started"):
		p.boost_started.connect(func(_d: Vector2): _boosted_at = _t; _complete("boost"))
	if p.has_signal("cast_executed"):
		p.cast_executed.connect(func(_s: Dictionary, _f: bool):
			if _scheme() == "classic":
				_complete("draw"))
	if p.has_signal("shape_equipped"):
		p.shape_equipped.connect(func(_s): _complete("draw"))
	if p.has_signal("parry_landed"):
		p.parry_landed.connect(func(_pos: Vector3): _complete("parry"))
	if p.has_signal("guard_blocked"):
		p.guard_blocked.connect(func(): _complete("parry"))
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_signal("rule_changed"):
		gs.rule_changed.connect(func(_r: String): _complete("rule"))

func _complete(id: String) -> void:
	if _taught().has(id):
		return
	_mark_taught(id)
	if _current == id:
		_done_flag = true
		_press = 0.25

func _scheme() -> String:
	var gs := get_node_or_null("/root/GameState")
	return gs.active_scheme() if gs != null and "draw_scheme" in gs else "classic"

func _lesson(id: String) -> Array:
	for l in LESSONS:
		if l[0] == id:
			if id == "draw" and _scheme() != "classic":
				return ["draw", "CLICK, THEN DRAW A SHAPE" if _scheme() == "focus_click" and device() != "keyboard" else "HOLD & DRAW A SHAPE", "focus_draw"]
			return l
	return []

func _input(event: InputEvent) -> void:
	if _current == "":
		return
	var act := str(_lesson(_current)[2])
	if act == "move_right":
		if event.is_action_pressed("move_left") or event.is_action_pressed("move_right"):
			_press = 0.18
	elif InputMap.has_action(act) and event.is_action_pressed(act):
		_press = 0.18
		if _current == "jump":
			_complete("jump")

func _process(delta: float) -> void:
	_t += delta
	_press = maxf(0.0, _press - delta)
	_bind_player()
	if _player == null:
		return
	if _current == "move" and absf((_player as Node3D).global_position.x - _start_x) > 1.5:
		_complete("move")
	if _current != "":
		_hold += delta
		if _done_flag and _press <= 0.0:
			_show = maxf(0.0, _show - delta * 4.0)
			if _show <= 0.0:
				_current = ""
				_done_flag = false
				_wait = 0.8
		else:
			_show = minf(1.0, _show + delta * 5.0)
	else:
		_wait -= delta
		if _wait <= 0.0:
			var taught := _taught()
			for l in LESSONS:
				var id := str(l[0])
				if not taught.has(id) and _ready_for(id):
					_current = id
					_hold = 0.0
					_show = 0.0
					break
	queue_redraw()

# ---------------------------------------------------------------- draw

func _draw() -> void:
	if _current == "" or _show <= 0.0:
		return
	var l := _lesson(_current)
	var dev := device()
	var glyphs := glyphs_for(str(l[2]), dev)
	var vp := get_viewport_rect().size
	var e := ease(_show, -2.2)
	var a := e
	var ih := 44.0
	var label := str(l[1])
	var fs := 20
	var tw := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var iw := 0.0
	for g in glyphs:
		var t := _icon(g, false)
		if t != null:
			iw += ih * t.get_width() / t.get_height() + 4.0
	var w := iw + tw + 54.0
	var h := 58.0
	var o := Vector2((vp.x - w) * 0.5, vp.y - 118.0 + (1.0 - e) * 40.0)
	# Slanted navy plate with cyan edge — same language as the HUD frames.
	var sk := 14.0
	var pts := PackedVector2Array([o + Vector2(sk, 0), o + Vector2(w + sk, 0), o + Vector2(w - sk, h), o + Vector2(-sk, h)])
	draw_colored_polygon(pts, Color(0.035, 0.07, 0.14, 0.88 * a))
	var edge := Color(0.2, 0.9, 1.0, a)
	if _done_flag:
		edge = Color(1.0, 0.86, 0.3, a)
	pts.append(pts[0])
	draw_polyline(pts, edge, 2.0, true)
	# Gentle bob so it reads as live, not as wallpaper.
	var bob := sin(_hold * 5.0) * 1.5
	var x := o.x + 18.0
	var pressed := _press > 0.0
	for g in glyphs:
		var t := _icon(g, pressed)
		if t == null:
			continue
		var gw := ih * t.get_width() / t.get_height()
		var pop := 1.0 + (0.12 if pressed else 0.0)
		var r := Rect2(Vector2(x, o.y + (h - ih) * 0.5 + bob) - Vector2(gw, ih) * (pop - 1.0) * 0.5, Vector2(gw, ih) * pop)
		draw_texture_rect(t, r, false, Color(1, 1, 1, a))
		x += gw + 4.0
	var tc := Color(1.0, 0.9, 0.5, a) if _done_flag else Color(0.95, 0.97, 1.0, a)
	draw_string_outline(_font, Vector2(x + 10.0, o.y + h * 0.5 + fs * 0.36), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0.02, 0.04, 0.09, a))
	draw_string(_font, Vector2(x + 10.0, o.y + h * 0.5 + fs * 0.36), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tc)
