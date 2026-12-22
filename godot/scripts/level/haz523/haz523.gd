extends RefCounted
## haz523 (`--no-haz523` leaves it out; PC only): the round parts of the fight hazards (volt barrels, cable junction,
## magnet crane, sprinklers, floor rings, lamps) had 4 to 18 corners and knife edges, and the junction's arcs were
## four-sided rods. Round parts are now round with a small rolled edge, a volt barrel is a ribbed steel drum with rims
## and a dished lid, and the arcs are jagged forks. Same places, sizes, colours, timing, colliders and rules.
## (use501 does the boxes; this leaves them alone.)
static var ON: bool = not OS.get_cmdline_user_args().has("--no-haz523") and preload("res://scripts/device.gd").tier() == "pc"
const K511 := preload("res://scripts/level/kit511/kit511.gd")
static var _kept := {}

## In place of a CylinderMesh. Unit-high rods are stretched by their owners, so those only get more sides.
static func cyl(rt: float, rb: float, h: float) -> Mesh:
	if h != 1.0: return K511.tube(rt, rb, h)
	var m := CylinderMesh.new(); m.top_radius = rt; m.bottom_radius = rb; m.height = h; m.radial_segments = 16; m.rings = 1
	return m

static func torus(m: TorusMesh) -> void:
	if ON: m.rings = maxi(m.rings, 96 if m.outer_radius > 0.6 else 32); m.ring_segments = maxi(m.ring_segments, 10)

static func ball(m: SphereMesh) -> void:
	if ON: m.radial_segments = 24; m.rings = 12

## The barrel's body: a steel drum in the old cylinder's space (0.38 m round, 0.92 m high, centred), two rolled hoops
## clear of the lit bands, a rim at each end and a dished lid.
static func drum() -> Mesh:
	if not _kept.has("drum"):
		var line: Array[Vector2] = [Vector2(0, 0.43), Vector2(0.33, 0.43), Vector2(0.345, 0.46), Vector2(0.37, 0.46), Vector2(0.38, 0.445)]
		for y in [0.29, 0.0, -0.29]:
			for d in [[0.05, 0.38], [0.03, 0.386], [0.0, 0.398], [-0.03, 0.386], [-0.05, 0.38]]:
				if y != 0.0 or absf(d[0]) < 0.04: line.append(Vector2(d[1], y + d[0] * (1.0 if y != 0.0 else 0.8)))
		line.append_array([Vector2(0.38, -0.445), Vector2(0.37, -0.46), Vector2(0, -0.46)] as Array[Vector2])
		_kept["drum"] = K511._lathe(line)
	return _kept["drum"]

## A lightning fork one metre long up +Y, centred, `k` picks one of four shapes. Its owner stretches it to length.
static func arc(k: int) -> Mesh:
	var key := "arc%d" % (k % 4)
	if not _kept.has(key):
		var rng := RandomNumberGenerator.new(); rng.seed = 523 + k % 4
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var p: Array[Vector3] = []
		for i in 11:
			var u := i / 10.0; var w := sin(u * PI) * 0.2 + (0.05 if i % 10 != 0 else 0.0)
			p.append(Vector3(rng.randf_range(-w, w), u - 0.5, rng.randf_range(-w, w)))
		_strand(st, p, 0.03, 0.022)
		for b in [3, 6]:      # two forks that die out
			var q: Array[Vector3] = [p[b]]
			var out := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
			for i in 3: q.append(q[-1] + out * rng.randf_range(0.08, 0.16) + Vector3(rng.randf_range(-0.05, 0.05), 0.06, rng.randf_range(-0.05, 0.05)))
			_strand(st, q, 0.016, 0.002)
		st.generate_normals(); _kept[key] = st.commit()
	return _kept[key]

static func _strand(st: SurfaceTool, p: Array[Vector3], r0: float, r1: float) -> void:
	for i in p.size() - 1:
		var ra := lerpf(r0, r1, float(i) / (p.size() - 1)); var rb := lerpf(r0, r1, float(i + 1) / (p.size() - 1))
		for s in 6:
			var a := Vector3(sin(TAU * s / 6), 0, cos(TAU * s / 6)); var b := Vector3(sin(TAU * (s + 1) / 6), 0, cos(TAU * (s + 1) / 6))
			for v in [p[i] + a * ra, p[i + 1] + b * rb, p[i] + b * ra, p[i] + a * ra, p[i + 1] + a * rb, p[i + 1] + b * rb]: st.add_vertex(v)
