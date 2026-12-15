extends RefCounted
## Controller remapping: rebind, swap on conflict, reset, and persistence through a save.

static func _pad_buttons(action: String) -> Array:
	var out := []
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton:
			out.append((ev as InputEventJoypadButton).button_index)
	return out

func run(t) -> void:
	var gs = t.root.get_node_or_null("GameState")
	if gs == null:
		gs = load("res://scripts/autoload/GameState.gd").new()
		t.root.add_child(gs)
	gs.reset_padbinds()
	var jump0: int = gs.pad_button_for("jump")
	var boost0: int = gs.pad_button_for("boost")
	t.assert_true(jump0 >= 0 and boost0 >= 0, "pad remap: jump and boost have default buttons")
	gs.rebind_action_pad("jump", JOY_BUTTON_X)
	t.assert_true(JOY_BUTTON_X in _pad_buttons("jump"), "pad remap: jump now on the new button in the InputMap")
	t.assert_true(not jump0 in _pad_buttons("jump"), "pad remap: old jump button removed")
	gs.rebind_action_pad("boost", JOY_BUTTON_X)
	t.assert_eq(gs.pad_button_for("boost"), JOY_BUTTON_X, "pad remap: boost takes the button")
	t.assert_eq(gs.pad_button_for("jump"), boost0, "pad remap: jump swaps to boost's old button (no two actions share one)")
	var sm = load("res://scripts/autoload/SaveManager.gd").new()
	var path := "user://test_padbind_slot.json"
	if true:
		sm.save_state(gs, path)
		gs.reset_padbinds()
		sm.load_state(gs, path)
		t.assert_eq(gs.pad_button_for("boost"), JOY_BUTTON_X, "pad remap: survives save/load")
	sm.free()
	gs.reset_padbinds()
	t.assert_eq(gs.pad_button_for("jump"), jump0, "pad remap: reset restores default jump")
	t.assert_true(jump0 in _pad_buttons("jump"), "pad remap: reset restores InputMap events")
