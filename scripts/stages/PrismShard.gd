extends Node3D
## Hidden collectible. From afar it is only a brief glint; get close and it shows itself.
## Sealed shards sit in a coloured shell that opens only when that sibling rule's effect strikes it
## (a bounced shot, a split piece, an echo), so districts are worth revisiting with new rules.

const Unlocks := preload("res://data/Unlocks.gd")
const Art := preload("res://scripts/enemies/EnemyArt.gd")
const REVEAL_DIST := 2.2
const TOUCH_DIST := 0.6
const HIT_RADIUS := 0.42
const COLOR := Color(0.80, 0.95, 1.0)

var shard_id := ""
var seal := ""
var collected := false
var _t := 0.0
var _body: Node3D = null
var _shell: Node3D = null
var _glint: MeshInstance3D = null

## Adds the uncollected shards of one arena. Story runs only, so timed runs stay clean.
static func populate(district: String, sector: int, parent: Node3D, mode: String) -> void:
	if mode != "story" or not parent.is_inside_tree() or not Unlocks.SHARDS.has(district):
		return
	var gs := parent.get_node_or_null("/root/GameState")
	var list: Array = Unlocks.SHARDS[district]
	for i in list.size():
		var id := "%s:%d" % [district, i]
		if int(list[i]["sector"]) != sector or (gs != null and gs.prism_shards.has(id)):
			continue
		var s: Node3D = load("res://scripts/stages/PrismShard.gd").new()
		s.shard_id = id
		s.seal = str(list[i]["seal"])
		s.position = list[i]["pos"]
		s.add_to_group("prism_shards")
		parent.add_child(s)

func _ready() -> void:
	_body = Node3D.new()
	add_child(_body)
	Art.part(_body, Art.crystal(0.17, 0.52), Art.mat(COLOR, 1.1))
	Art.part(_body, Art.crystal(0.08, 0.26), Art.mat(Color.WHITE, 2.4), Vector3(0, 0, 0.1))
	if seal != "":
		var c: Color = Unlocks.SEAL_COLORS[seal]
		_shell = Node3D.new()
		add_child(_shell)
		Art.part(_shell, Art.torus(0.36, 0.42), Art.flat(c), Vector3.ZERO, Vector3(90, 0, 0))
		Art.part(_shell, Art.torus(0.36, 0.42), Art.flat(c), Vector3.ZERO, Vector3(90, 60, 0))
		Art.part(_shell, Art.torus(0.36, 0.42), Art.flat(c), Vector3.ZERO, Vector3(90, -60, 0))
	_glint = Art.part(self, Art.crystal(0.05, 0.34), Art.mat(Color.WHITE, 3.0))
	_body.visible = false

func _physics_process(delta: float) -> void:
	if collected:
		return
	_t += delta
	rotation.y += delta * 1.8
	var players := get_tree().get_nodes_in_group("player")
	var dist := INF
	if not players.is_empty():
		var pp: Vector3 = players[0].global_position
		dist = Vector2(pp.x - global_position.x, pp.y + 0.46 - global_position.y).length()
	var near := dist < REVEAL_DIST or _shell != null  # a sealed shard is a visible question
	_body.visible = near
	var g := fposmod(_t, 2.4)
	_glint.visible = not near and g < 0.35
	_glint.scale = Vector3.ONE * sin(clampf(g / 0.35, 0.0, 1.0) * PI)
	if _shell != null:
		_check_seal()
	elif dist < TOUCH_DIST:
		_collect()

func _check_seal() -> void:
	var here := Vector2(global_position.x, global_position.y)
	for c in get_tree().get_nodes_in_group("transient_entities"):
		if c.get("rule_tag") == seal and c.has_method("_closest_hit_point") and c.shape_type != "circle":
			if c._closest_hit_point(here, Vector2(c.global_position.x, c.global_position.y), HIT_RADIUS) != Vector2.INF:
				open_seal()
				return

func open_seal() -> void:
	if _shell == null:
		return
	var jm := get_node_or_null("/root/JuiceManager")
	if jm != null:
		jm.spawn_vfx(global_position, Unlocks.SEAL_COLORS[seal], 1.6, 0.3, 10)
		jm.spawn_callout(global_position, "SEAL OPEN", Unlocks.SEAL_COLORS[seal], 0.95)
	_shell.queue_free()
	_shell = null

func _collect() -> void:
	collected = true
	var gs := get_node_or_null("/root/GameState")
	var unlocked: Array[String] = []
	var district := shard_id.get_slice(":", 0)
	if gs != null:
		unlocked = gs.collect_shard(shard_id)
		var sm := get_node_or_null("/root/SaveManager")
		if sm != null:
			sm.save_state(gs)
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		am.play_sfx("cast_raw", true)
	var jm := get_node_or_null("/root/JuiceManager")
	if jm != null and gs != null:
		jm.spawn_vfx(global_position, COLOR, 2.0, 0.4, 12)
		jm.spawn_callout(global_position + Vector3(0, 0.3, 0), "PRISM SHARD %d/%d" % [gs.shard_count(district), Unlocks.SHARDS[district].size()], COLOR, 1.1)
		for i in unlocked.size():
			jm.spawn_callout(global_position + Vector3(0, -0.15 - 0.4 * i, 0), unlocked[i], Color(1.0, 0.78, 0.25), 0.95)
	queue_free()
