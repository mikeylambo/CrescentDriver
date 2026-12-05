extends CanvasLayer

## Minimal Crescent Driver HUD (Integrity, Energy, 2 Air Boost pips, Mode/Shape, Boss bar).

@onready var hp_bar: ProgressBar = $Root/TopLeft/IntegrityBar
@onready var energy_bar: ProgressBar = $Root/TopLeft/EnergyBar
@onready var boost_label: Label = $Root/TopLeft/BoostPips
@onready var mode_label: Label = $Root/BottomLeft/ModeShapeLabel
@onready var boss_box: VBoxContainer = $Root/BottomCenter
@onready var boss_name_label: Label = $Root/BottomCenter/BossName
@onready var boss_bar: ProgressBar = $Root/BottomCenter/BossBar

var _current_rule: String = "standard"
var _last_status: String = "HYBRID MODE · Ready (Hold RT + RS or Left-Drag to Draw)"
var _run_label: Label = null

func _ready() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		_current_rule = str(gs.active_rule)
		if gs.has_signal("mode_changed"):
			gs.mode_changed.connect(_on_mode_changed)
		if gs.has_signal("rule_changed"):
			gs.rule_changed.connect(_on_rule_changed)
	_ensure_run_label()
	_refresh_status_label()

func _ensure_run_label() -> void:
	var root := get_node_or_null("Root")
	if root == null or _run_label != null:
		return
	_run_label = Label.new()
	_run_label.name = "RunMetricsLabel"
	_run_label.anchor_left = 1.0
	_run_label.anchor_right = 1.0
	_run_label.offset_left = -360.0
	_run_label.offset_top = 16.0
	_run_label.offset_right = -18.0
	_run_label.offset_bottom = 64.0
	_run_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_run_label.visible = false
	root.add_child(_run_label)

func set_run_readout(text: String) -> void:
	_ensure_run_label()
	if _run_label == null:
		return
	_run_label.text = text
	_run_label.visible = (text != "")

func _refresh_status_label() -> void:
	if mode_label:
		mode_label.text = "[RULE: %s] · %s" % [_current_rule.to_upper(), _last_status]

func bind_player(player: Node) -> void:
	if player == null:
		return
	if player.has_signal("integrity_changed"):
		player.integrity_changed.connect(_on_hp)
	if player.has_signal("energy_changed"):
		player.energy_changed.connect(_on_energy)
	if player.has_signal("air_boosts_changed"):
		player.air_boosts_changed.connect(_on_boosts)
	if player.has_signal("cast_executed"):
		player.cast_executed.connect(_on_cast)
	if player.has_signal("cast_rejected"):
		player.cast_rejected.connect(_on_cast_rejected)
	_on_hp(int(player.get("integrity")) if "integrity" in player else 100)
	_on_energy(float(player.get("energy")) if "energy" in player else 100.0)
	_on_boosts(int(player.get("air_boosts")) if "air_boosts" in player else 2)

func show_boss(title: String, hp: int, max_hp: int) -> void:
	if boss_box == null:
		return
	boss_box.visible = true
	boss_name_label.text = title
	boss_bar.max_value = max_hp
	boss_bar.value = hp

func hide_boss() -> void:
	if boss_box != null:
		boss_box.visible = false

func _on_hp(v: int) -> void:
	if hp_bar:
		hp_bar.value = v

func _on_energy(v: float) -> void:
	if energy_bar:
		energy_bar.value = v

func _on_boosts(count: int) -> void:
	if boost_label:
		boost_label.text = "AIR BOOSTS: " + ("● ".repeat(maxi(0, count)) + "○ ".repeat(maxi(0, 2 - count))).strip_edges()

func _on_mode_changed(new_mode: String) -> void:
	_last_status = "%s MODE · Ready (Hold RT + RS or Left-Drag to Draw)" % new_mode.to_upper()
	_refresh_status_label()

func _on_rule_changed(new_rule: String) -> void:
	_current_rule = new_rule
	_refresh_status_label()

func _on_cast_rejected(reason: String) -> void:
	if reason == "insufficient_energy":
		_last_status = "INSUFFICIENT ENERGY · Parry (LT/Q) to refuel!"
		_refresh_status_label()

func _on_cast(shape_data: Dictionary, is_fresh: bool) -> void:
	var tag := "FRESH INK" if is_fresh else "QUICK"
	var mode_str := "RAW" if shape_data.get("is_raw", false) else "HYBRID"
	_last_status = "%s · %s (%s)" % [mode_str, str(shape_data.get("name", "Ready")), tag]
	_refresh_status_label()
