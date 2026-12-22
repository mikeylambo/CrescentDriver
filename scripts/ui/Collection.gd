extends Control
## Collection: Prism Shard totals, Crescent's suits (live preview) and the concept-art gallery.

const KineticThemeScript = preload("res://scripts/ui/KineticTheme.gd")
const MenuKit := preload("res://scripts/ui/MenuKit.gd")
const HeroRig := preload("res://scripts/visual/HeroRigSetup.gd")
const Unlocks := preload("res://data/Unlocks.gd")
const ART_DIR := "res://assets/gallery/"
const DISTRICTS := [["sunline", "SUNLINE"], ["pendulum", "PENDULUM"], ["canopy", "CANOPY"], ["keystone", "KEYSTONE"]]

var _pages := {}
var _tabs := {}
var _suit_btns := {}
var _art_btns: Array[Button] = []
var _caption: Label = null
var _rig: Node3D = null
var _viewer: Control = null
var _viewer_tex: TextureRect = null
var _viewer_lbl: Label = null
var _viewer_i := -1

func _gs() -> Node:
	return get_node_or_null("/root/GameState")

func _go(path: String) -> void:
	var st := get_node_or_null("/root/SceneTransition")
	if st != null and st.has_method("change_scene"):
		st.change_scene(path)
	else:
		get_tree().change_scene_to_file(path)

func _ready() -> void:
	theme = KineticThemeScript.build_theme()
	MenuKit.add_backdrop(self, "res://assets/textures/parallax/canopy_backdrop.jpg")
	var vb := VBoxContainer.new()
	vb.name = "VBox"
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 70
	vb.offset_right = -70
	vb.offset_top = 26
	vb.offset_bottom = -22
	vb.add_theme_constant_override("separation", 10)
	add_child(vb)
	vb.add_child(MenuKit.make_heading("COLLECTION", 44, _shard_line()))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 14)
	vb.add_child(tabs)
	for pair in [["suits", "SUITS"], ["art", "GALLERY"]]:
		var b := Button.new()
		b.name = str(pair[1]).capitalize() + "Tab"
		b.text = pair[1]
		b.toggle_mode = true
		b.custom_minimum_size.x = 190
		b.pressed.connect(show_page.bind(pair[0]))
		tabs.add_child(b)
		_tabs[pair[0]] = b
	var back := Button.new()
	back.name = "BackBtn"
	back.text = "BACK"
	back.custom_minimum_size.x = 150
	back.pressed.connect(_back)
	tabs.add_child(back)
	_build_suits(vb)
	_build_gallery(vb)
	_caption = Label.new()
	_caption.add_theme_color_override("font_color", MenuKit.GOLD)
	vb.add_child(_caption)
	_build_viewer()
	var i := 0
	for b in find_children("*", "Button", true, false):
		if not b in _art_btns:
			MenuKit.wire_button(b as Button, i)
			i += 1
	show_page("suits")
	_suit_btns[str(_gs().active_suit) if _gs() != null else "original"].grab_focus()

func _shard_line() -> String:
	var gs := _gs()
	if gs == null:
		return ""
	var parts: Array[String] = ["PRISM SHARDS ◆ %d/%d" % [gs.shard_count(), Unlocks.total_shards()]]
	for d in DISTRICTS:
		parts.append("%s %d/%d" % [d[1], gs.shard_count(d[0]), Unlocks.SHARDS[d[0]].size()])
	return "   ·   ".join(parts)

func show_page(id: String) -> void:
	for k in _pages:
		_pages[k].visible = k == id
		_tabs[k].set_pressed_no_signal(k == id)
	_caption.text = "SUITS CHANGE COLOUR ONLY" if id == "suits" else "SELECT A PIECE TO VIEW IT FULL SCREEN"

func _build_suits(vb: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.name = "Suits"
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(row)
	_pages["suits"] = row
	var list := VBoxContainer.new()
	list.custom_minimum_size.x = 440
	list.alignment = BoxContainer.ALIGNMENT_CENTER
	list.add_theme_constant_override("separation", 12)
	row.add_child(list)
	for s in Unlocks.SUITS:
		var b := Button.new()
		b.name = "Suit_" + s["id"]
		b.pressed.connect(_wear.bind(s["id"]))
		b.focus_entered.connect(_preview_suit.bind(s["id"]))
		list.add_child(b)
		_suit_btns[s["id"]] = b
	_refresh_suits()
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	svc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(svc)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	svc.add_child(vp)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0.52, 2.5)
	cam.fov = 26
	vp.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	vp.add_child(sun)
	_rig = HeroRig.new()
	_rig.rotation_degrees.y = -50.0
	vp.add_child(_rig)
	_rig.call_deferred("play_anim", "Idle_A")

func _unlocked(id: String) -> bool:
	return Unlocks.suit_unlocked(id, _gs().shard_count() if _gs() != null else 0)

func _refresh_suits() -> void:
	var worn := str(_gs().active_suit) if _gs() != null else "original"
	for s in Unlocks.SUITS:
		var b: Button = _suit_btns[s["id"]]
		if not _unlocked(s["id"]):
			b.text = "LOCKED · %d PRISM SHARDS" % int(s["shards"])
			b.self_modulate = Color(1, 1, 1, 0.55)  # modulate belongs to the entrance fade
		else:
			b.text = str(s["name"]) + ("   ✓ WEARING" if s["id"] == worn else "")

## Locked suits stay a surprise: the preview keeps showing what Crescent wears.
func _preview_suit(id: String) -> void:
	if _rig != null:
		_rig.apply_suit(id if _unlocked(id) else (str(_gs().active_suit) if _gs() != null else "original"))

func _wear(id: String) -> void:
	var gs := _gs()
	if gs == null or not _unlocked(id):
		MenuKit.sfx(self, "ui_deny")
		return
	gs.active_suit = id
	var sm := get_node_or_null("/root/SaveManager")
	if sm != null:
		sm.save_slot(gs)
	_refresh_suits()
	_preview_suit(id)

func _build_gallery(vb: VBoxContainer) -> void:
	var grid := GridContainer.new()
	grid.name = "Gallery"
	grid.columns = 5
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	vb.add_child(grid)
	_pages["art"] = grid
	for i in Unlocks.GALLERY.size():
		var piece: Dictionary = Unlocks.GALLERY[i]
		var open: bool = Unlocks.art_unlocked(piece, _gs())
		var b := Button.new()
		b.name = "Art_" + str(piece["id"])
		b.custom_minimum_size = Vector2(216, 136)
		b.clip_contents = true
		for st in ["normal", "hover", "focus", "pressed"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.03, 0.07, 0.15)
			sb.border_color = MenuKit.GOLD if st in ["focus", "hover"] else Color(0.22, 0.44, 0.72)
			sb.set_border_width_all(4 if st in ["focus", "hover"] else 2)
			sb.draw_center = st != "focus"
			sb.set_content_margin_all(4)
			b.add_theme_stylebox_override(st, sb)
		if open:
			b.icon = load(ART_DIR + str(piece["id"]) + "_thumb.jpg")
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		else:
			b.text = "?"
			b.add_theme_font_size_override("font_size", 44)
		b.focus_entered.connect(func():
			MenuKit.sfx(self, "ui_move")
			_caption.text = str(piece["name"]) if open else "LOCKED · " + Unlocks.art_hint(piece))
		b.mouse_entered.connect(b.grab_focus)
		b.pressed.connect(func():
			if open:
				view_art(i)
			else:
				MenuKit.sfx(self, "ui_deny"))
		grid.add_child(b)
		_art_btns.append(b)

func _build_viewer() -> void:
	_viewer = ColorRect.new()
	_viewer.name = "Viewer"
	(_viewer as ColorRect).color = Color(0.015, 0.03, 0.07, 0.97)
	_viewer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_viewer.visible = false
	_viewer.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			close_viewer())
	add_child(_viewer)
	_viewer_tex = TextureRect.new()
	_viewer_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	_viewer_tex.offset_left = 30
	_viewer_tex.offset_right = -30
	_viewer_tex.offset_top = 24
	_viewer_tex.offset_bottom = -64
	_viewer_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_viewer_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_viewer_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewer.add_child(_viewer_tex)
	_viewer_lbl = Label.new()
	_viewer_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_viewer_lbl.offset_top = -50
	_viewer_lbl.offset_bottom = -16
	_viewer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_viewer_lbl.add_theme_color_override("font_color", MenuKit.GOLD)
	_viewer.add_child(_viewer_lbl)

func view_art(i: int) -> void:
	var piece: Dictionary = Unlocks.GALLERY[i]
	if not Unlocks.art_unlocked(piece, _gs()):
		return
	_viewer_i = i
	_viewer_tex.texture = load(ART_DIR + str(piece["id"]) + ".jpg")
	_viewer_lbl.text = "‹   %s   ›" % str(piece["name"])
	_viewer.visible = true
	MenuKit.sfx(self, "ui_confirm")

## Next unlocked piece in a direction (wraps).
func step_art(dir: int) -> void:
	var n := Unlocks.GALLERY.size()
	for k in range(1, n + 1):
		var j := posmod(_viewer_i + dir * k, n)
		if Unlocks.art_unlocked(Unlocks.GALLERY[j], _gs()):
			view_art(j)
			return

func close_viewer() -> void:
	MenuKit.sfx(self, "ui_back")
	_viewer.visible = false
	_viewer_tex.texture = null
	_art_btns[_viewer_i].grab_focus()

func _back() -> void:
	MenuKit.sfx(self, "ui_back")
	_go("res://scenes/ui/TitleScreen.tscn")

## _input, not _unhandled_input: while the viewer is open the focused thumbnail must not react.
func _input(event: InputEvent) -> void:
	if _viewer != null and _viewer.visible:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
			close_viewer()
		elif event.is_action_pressed("ui_left"):
			step_art(-1)
		elif event.is_action_pressed("ui_right"):
			step_art(1)
		elif event is InputEventMouse:
			return
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		_back()
		get_viewport().set_input_as_handled()
