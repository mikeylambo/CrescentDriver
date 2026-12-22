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

## Flat colour that ignores light and rim: markers whose hue carries meaning.
static func flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	return m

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

## Extrude a closed 2D outline (XY) into a slab `depth` thick along Z.
static func extrude(poly: PackedVector2Array, depth: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var idx := Geometry2D.triangulate_polygon(poly)
	var hz := depth * 0.5
	for face in [1.0, -1.0]:
		st.set_normal(Vector3(0, 0, face))
		for k in range(0, idx.size(), 3):
			var order := [0, 1, 2] if face > 0.0 else [0, 2, 1]
			for o in order:
				var p := poly[idx[k + o]]
				st.add_vertex(Vector3(p.x, p.y, hz * face))
	var n := poly.size()
	for i in n:
		var a := poly[i]
		var b := poly[(i + 1) % n]
		var nrm := Vector3(b.y - a.y, -(b.x - a.x), 0).normalized()
		st.set_normal(nrm)
		for v in [Vector3(a.x, a.y, hz), Vector3(b.x, b.y, hz), Vector3(b.x, b.y, -hz), Vector3(a.x, a.y, hz), Vector3(b.x, b.y, -hz), Vector3(a.x, a.y, -hz)]:
			st.add_vertex(v)
	return st.commit()

## Crescent outline bowed toward -X: outer arc radius r, inner arc offset by `bite`.
static func crescent(r: float, bite: float, segs: int = 24) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in segs + 1:
		var a := deg_to_rad(lerpf(125.0, 235.0, float(i) / segs))
		pts.append(Vector2(cos(a), sin(a)) * r)
	for i in range(segs, -1, -1):
		var a := deg_to_rad(lerpf(132.0, 228.0, float(i) / segs))
		pts.append(Vector2(cos(a), sin(a)) * r + Vector2(bite, 0))
	return pts
