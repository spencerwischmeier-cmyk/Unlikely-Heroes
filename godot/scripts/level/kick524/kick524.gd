extends RefCounted
## kick524 (`--no-kick524` leaves it out; PC only): the small things Vesk knocks about, rings and shoots (react44_props,
## react73) were 5- to 12-sided tubes and knife-edged boxes. Tubes are now round with a small rolled edge, boxes have
## rounded edges, and the ones that lie at his feet have their real shape: hollow buckets and pots with a rim, cans with
## a neck, toothed gears, one-piece bottles, ribbed pumpkins. Same places, sizes, colours, materials and motion.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-kick524") and preload("res://scripts/device.gd").tier() == "pc"
const D505 := preload("res://scripts/level/debris505/debris505.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")
static var _kept := {}

## In place of a CylinderMesh; null leaves the old one (points, grass blades, rope-thin rods).
static func cyl(rt: float, rb: float, h: float, seg: int) -> Mesh:
	if not ON or rt <= 0.0 or seg <= 5: return null
	if rt > 0.25 and h > 0.3:      # a drum: a thin rim round a sunk lid
		var y := h * 0.5
		return _line("drum%.2f %.2f" % [rt, h], [[0, y - 0.025], [rt - 0.035, y - 0.025], [rt - 0.028, y], [rt - 0.008, y], [rt, y - 0.01], [rb, -y + 0.01], [rb - 0.01, -y], [0, -y]])
	if h >= 0.02: return K511.tube(rt, rb, h)
	var m := CylinderMesh.new(); m.top_radius = rt; m.bottom_radius = rb; m.height = h; m.radial_segments = 48; m.rings = 1      # a puddle
	return m

static func ball(s: SphereMesh) -> SphereMesh:
	if ON: s.radial_segments = maxi(s.radial_segments, 20); s.rings = maxi(s.rings, 10)
	return s

## The pieces of a knockable with a shape of its own, as react44_props lists them: [mesh, place, material]; [] for the rest.
## Each stays inside the old piece's outline.
static func knock(sub: String) -> Array:
	if not ON: return []
	var I := Transform3D.IDENTITY
	match sub:
		"can_red": return [[_can(0.13, 0.3), I, "can_red"], [_lid(0.13, 0.3), I, "can_steel"]]
		"can_blue": return [[_can(0.12, 0.34), I, "can_blue"], [_lid(0.12, 0.34), I, "can_steel"]]
		"bucket", "bucket_o":
			var parts := [[_tub("bucket", 0.235, 0.17, 0.36, 0.012, 0.03), I, sub], [_rim(0.236, 0.011), Transform3D(Basis.IDENTITY, Vector3(0, 0.183, 0)), "can_steel" if sub == "bucket" else "bucket"]]
			for x in [-1.0, 1.0]: parts.append([K511.tube(0.022, 0.022, 0.02), Transform3D(Basis.from_euler(Vector3(0, 0, PI / 2)), Vector3(x * 0.232, 0.13, 0)), "can_steel"])
			return parts
		"gear":
			var g: Mesh = preload("res://scripts/level/crank179/crank_prop.gd").gear_mesh(12, 0.23, 0.28, 0.045)
			return [[g, Transform3D(Basis.from_euler(Vector3(PI / 2, 0, 0)), Vector3.ZERO), "iron"], [K511.tube(0.12, 0.12, 0.066), I, "brass"], [K511.tube(0.05, 0.05, 0.08), I, "base_dark"]]
		"bottle": return [[_line("bottle", [[0, 0.19], [0.02, 0.19], [0.026, 0.185], [0.026, 0.165], [0.021, 0.16], [0.022, 0.12], [0.035, 0.095], [0.052, 0.07], [0.058, 0.04], [0.06, -0.085], [0.052, -0.1], [0, -0.1]]), I, "leaf_c"]]
		"cone": return [[_line("cone", [[0, 0.28], [0.014, 0.278], [0.024, 0.265], [0.169, -0.2], [0.172, -0.22], [0, -0.22]]), I, "cone"],
			[_line("cone_band", [[0.0985, 0.07], [0.102, 0.068], [0.124, -0.005], [0.122, -0.01]]), I, "cone_w"], [D505.box(Vector3(0.42, 0.04, 0.42)), Transform3D(Basis.IDENTITY, Vector3(0, -0.24, 0)), "base_dark"]]
	return []

## react73's flower pot (0.3 m high, centred): a hollow pot with a thick lip and the earth inside.
static func pot() -> Mesh:
	return _line("pot", [[0, 0.1], [0.165, 0.1], [0.172, 0.15], [0.195, 0.15], [0.2, 0.143], [0.2, 0.1], [0.186, 0.092], [0.135, -0.14], [0.128, -0.15], [0, -0.15]])

static func bottle73() -> Mesh:
	return _line("bottle73", [[0, 0.16], [0.02, 0.16], [0.026, 0.155], [0.026, 0.135], [0.02, 0.13], [0.022, 0.08], [0.045, 0.045], [0.064, 0.01], [0.07, -0.04], [0.07, -0.145], [0.06, -0.16], [0, -0.16]])

## react73's pumpkin (0.24 m round, 0.38 m high): ribs that run into a dimple at the stalk.
static func pumpkin() -> Mesh:
	if not _kept.has("pumpkin"):
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(0)
		var at := func(i: int, j: int) -> Vector3:
			var a := TAU * i / 48; var b := PI * j / 14
			var r := sin(b) * (0.24 - 0.022 * pow(0.5 - 0.5 * cos(a * 9.0), 3.0))
			return Vector3(sin(a) * r, cos(b) * 0.19 - 0.03 * pow(absf(cos(b)), 10.0) * signf(cos(b)), cos(a) * r)
		for i in 48:
			for j in 14:
				for v in [at.call(i, j), at.call(i + 1, j + 1), at.call(i, j + 1), at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1)]: st.add_vertex(v)
		st.generate_normals(); st.index(); _kept["pumpkin"] = st.commit()
	return _kept["pumpkin"]

static func _can(r: float, h: float) -> Mesh:
	var y := h * 0.5
	return _line("can%.2f" % r, [[0, y - 0.012], [r * 0.86, y - 0.012], [r, y - 0.045], [r, -y + 0.03], [r * 0.88, -y], [0, -y]])

static func _lid(r: float, h: float) -> Mesh:
	var y := h * 0.5
	return _line("lid%.2f" % r, [[0, y - 0.004], [r * 0.78, y - 0.004], [r * 0.8, y + 0.014], [r * 0.87, y + 0.014], [r * 0.89, y + 0.004], [r * 0.87, y - 0.014]])

## A hollow tub: `rt` and `rb` round, `h` high, `w` thick, its floor `f` up from the bottom.
static func _tub(id: String, rt: float, rb: float, h: float, w: float, f: float) -> Mesh:
	var y := h * 0.5
	return _line(id, [[0, -y + f], [rb - w, -y + f], [rt - w, y], [rt, y], [rb, -y + 0.01], [rb - 0.01, -y], [0, -y]])

static func _rim(r: float, thick: float) -> Mesh:
	var k := "rim%.3f" % r
	if not _kept.has(k): _kept[k] = K511.rim(r, thick)
	return _kept[k]

static func _line(id: String, p: Array) -> Mesh:
	if not _kept.has(id):
		var line: Array[Vector2] = []
		for q in p: line.append(Vector2(q[0], q[1]))
		_kept[id] = K511._lathe(line)
	return _kept[id]
