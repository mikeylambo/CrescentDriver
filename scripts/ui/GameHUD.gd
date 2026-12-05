extends CanvasLayer

## Minimal Crescent Driver HUD (Integrity, Energy, 2 Air Boost pips, Mode/Shape, Boss bar).

@onready var hp_bar: ProgressBar = $Root/TopLeft/IntegrityBar
@onready var energy_bar: ProgressBar = $Root/TopLeft/EnergyBar
@onready var boost_label: Label = $Root/TopLeft/BoostPips
@onready var mode_label: Label = $Root/BottomLeft/ModeShapeLabel
@onready var boss_box: VBoxContainer = $Root/BottomCenter
@onready var boss_name_label: Label = $Root/BottomCenter/BossName
@onready var boss_bar: ProgressBar = $Root/BottomCenter/BossBar

func _ready() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		if gs.has_signal("mode_changed"):
			gs.mode_changed.connect(_on_mode_changed)
		if gs.has_signal("rule_changed"):
			gs.rule_changed.connect(_on_rule_changed)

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
	if mode_label:
		mode_label.text = "%s MODE · Ready (Hold RT + RS or Left-Drag to Draw)" % new_mode.to_upper()

func _on_rule_changed(new_rule: String) -> void:
	if mode_label:
		mode_label.text = "ACTIVE RULE · %s (D-Pad / 1–2 to cycle)" % new_rule.to_upper()

func _on_cast_rejected(reason: String) -> void:
	if mode_label and reason == "insufficient_energy":
		mode_label.text = "INSUFFICIENT ENERGY · Parry (LT/Q) to refuel!"

func _on_cast(shape_data: Dictionary, is_fresh: bool) -> void:
	if mode_label:
		var tag := "FRESH INK" if is_fresh else "QUICK"
		var mode_str := "RAW" if shape_data.get("is_raw", false) else "HYBRID"
		mode_label.text = "%s · %s (%s)" % [mode_str, str(shape_data.get("name", "Ready")), tag]
