extends RefCounted

## Shared cel-shaded part kit for enemies (art: docs/refs/art-pack/05a-enemies-lineup.png,
## 11-enemies-fullgame-telegraphs.jpg). One palette so the roster reads as one army:
## pearl shells, navy armour, red threat accents, glowing cyan / amber eyes.

const HeroRigScript = preload("res://scripts/visual/HeroRigSetup.gd")

const PEARL := Color(0.90, 0.92, 0.96)
const NAVY := Color(0.12, 0.17, 0.32)
const SLATE := Color(0.22, 0.24, 0.30)
const RED := Color(0.92, 0.18, 0.24)
const CYAN := Color(0.20, 0.90, 1.0)
const AMBER := Color(1.0, 0.72, 0.18)

static func mat(c: Color, glow: float = 0.0) -> ShaderMaterial:
	return HeroRigScript.make_toon_mat(c, c if glow > 0.0 else Color.BLACK, glow)

static func part(parent: Node3D, m: Mesh, material: Material, pos: Vector3 = Vector3.ZERO, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	parent.add_child(mi)
	return mi

static func sphere(r: float, segs: int = 24, rings: int = 12) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = segs
	s.rings = rings
	return s

static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b

static func prism(size: Vector3) -> PrismMesh:
	var p := PrismMesh.new()
	p.size = size
	return p

static func cyl(top: float, bottom: float, h: float, segs: int = 24) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = segs
	return c

static func torus(inner: float, outer: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	return t

## Faceted crystal (low-poly diamond).
static func crystal(r: float, h: float) -> SphereMesh:
	var s := sphere(r, 6, 2)
	s.height = h
	return s

## Glowing eye facing the camera (+Z).
static func eye(parent: Node3D, pos: Vector3, r: float, c: Color = CYAN) -> void:
	part(parent, sphere(r * 1.45, 16, 8), mat(NAVY), pos - Vector3(0, 0, r * 0.9))
	part(parent, sphere(r, 16, 8), mat(c, 2.4), pos)
