extends RefCounted
## truss721 (PC only, `--no-truss721` = off): the yellow frames along both sides of the Freight Gangway (areas/w_routes.gd).
## They were plain square bars, and every brace stopped in mid-air at the railing. Now: steel columns on bolted feet, box
## girders with ribs and two bolted splices, and braces that run on past the outside of the railing down to a bracket on the
## deck's edge. Same places, paint and outline; as before nothing here has a collider. From about 32 m only the bars are drawn.
const P532 := preload("res://scripts/level/plot532/plot532.gd")
const B574 := preload("res://scripts/level/berth574/berth574.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-truss721") and preload("res://scripts/device.gd").tier() == "pc"
const FAR := 0.04          # the far version's step, as an edge length in metres
const RUN := Vector3(3.0, -2.7, 0.0)      # a brace's slope
## g744 (`--no-g744` = off): four of the six posts a side stood in a railing post or its foot, and four brackets in a post's foot.
## The railing's posts now stand between the frames' feet, and the last brace is steeper, so that it lands before the railing ends.
static var G744: bool = ON and not OS.get_cmdline_user_args().has("--no-g744")
const RUN_LAST := Vector3(2.36, -2.7, 0.0)

static var _made := {}

## one side: its posts (0.25 x 3.6 x 0.25), its top beam (36 x 0.3 x 0.3) and its braces. out = +1 or -1, away from the walk along z
static func dress(posts: Array, top: MeshInstance3D, braces: Array, out: float) -> void:
	if not ON: return
	if not _made.has("post"): _made.post = _post(); _made.top = _girder(top.mesh.size.x); _made.mat = _paint(posts[0].material_override)
	var bk := "brace%d" % int(out)
	if not _made.has(bk): _made[bk] = _brace(out, RUN)
	if G744 and not _made.has(bk + "last"): _made[bk + "last"] = _brace(out, RUN_LAST)
	top.mesh = _made.top; top.material_override = _made.mat
	for i in posts.size():
		posts[i].mesh = _made.post; posts[i].material_override = _made.mat; braces[i].material_override = _made.mat
		braces[i].mesh = _made[bk + "last" if G744 and i == posts.size() - 1 else bk]
		braces[i].transform = Transform3D(Basis.IDENTITY, posts[i].position - Vector3(0, 1.8, 0))

## where the posts of the gangway's railing a-b stand, in metres from a; empty = evenly spaced as everywhere else.
## The frames' posts stand on the even metres of x (24, 30 ...) and the brackets 3.67 m on, so the odd metres are clear.
static func railing_posts(a: Vector2, b: Vector2) -> Array:
	if not G744 or a.y != b.y or a.x != 22.5 or b.x != 57.5: return []
	var at := [0.0]
	for x in range(25, 56, 2): at.append(x - a.x)
	return at + [b.x - a.x]

## the same yellow, on steel: the old paint had a dark seam printed across it that looked like plywood
static func _paint(old: StandardMaterial3D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.93, 0.7, 0.18) if old == null else old.albedo_color
	m.roughness = 0.5; m.metallic = 0.1
	var c := m.albedo_color
	preload("res://scripts/level/metal507/metal507.gd").wear(m, 1.3)
	m.albedo_texture = null; m.albedo_color = c; m.normal_scale = 0.35      # its sheen and dents only: chipped paint this large looked like spots
	return m

## a flat plate with sharp edges
static func _plate(k: P532.Kit532, xf: Transform3D, size: Vector3) -> void:
	var h := size * 0.5
	for ax in 3:
		for sg in [-1.0, 1.0]:
			var vs := PackedVector3Array(); var n := Vector3.ZERO; n[ax] = sg; n = (xf.basis * n).normalized()
			for a in [-1.0, 1.0]:
				for b in [-1.0, 1.0]:
					var q := Vector3.ZERO; q[ax] = sg * h[ax]; q[(ax + 1) % 3] = a * h[(ax + 1) % 3]; q[(ax + 2) % 3] = b * h[(ax + 2) % 3]
					vs.append(xf * q)
			k._grid("a", vs, PackedVector3Array([n, n, n, n]), 2)

static func _at(p: Vector3, rot := Vector3.ZERO) -> Transform3D: return Transform3D(Basis.from_euler(rot), p)

## the mesh; the first `core` corners' worth of triangles are what is left of it far away
static func _mesh(k: P532.Kit532, core: int) -> ArrayMesh:
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = k.p.a; a[Mesh.ARRAY_NORMAL] = k.n.a; a[Mesh.ARRAY_INDEX] = k.ix.a
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {FAR: (k.ix.a as PackedInt32Array).slice(0, core)})
	return m

## from the middle of the old bar; the wide faces look at the walk
static func _post() -> ArrayMesh:
	var k := P532.Kit532.new(); var y0 := -1.8; var y1 := 1.75
	for z in [-0.11, 0.11]: k.box("a", Vector3(0, (y0 + y1) / 2, z), Vector3(0.25, y1 - y0, 0.026), 0.006, 1)
	_plate(k, _at(Vector3(0, (y0 + y1) / 2, 0)), Vector3(0.018, y1 - y0, 0.2))
	var core: int = k.ix.a.size()
	k.box("a", Vector3(0, y0 + 0.016, 0), Vector3(0.38, 0.032, 0.38), 0.007, 1)
	k.box("a", Vector3(0, y1 - 0.012, 0), Vector3(0.3, 0.024, 0.3), 0.006, 1)
	for y in [-0.62, 0.55, 1.42]:
		for x in [-1.0, 1.0]: _plate(k, _at(Vector3(x * 0.066, y, 0)), Vector3(0.114, 0.014, 0.196))
	for s in [-1.0, 1.0]:
		for x in [-0.07, 0.07]:
			for y in [1.46, 1.64]: B574._bolt(k, "a", Vector3(x, y, s * 0.123), Vector3(0, 0, s), 0.016)
		B574._gusset(k, _at(Vector3(0, y0 + 0.032, s * 0.123), Vector3(0, 0.0 if s > 0 else PI, 0)), 0.06, 0.22, 0.014)
		B574._gusset(k, _at(Vector3(s * 0.009, y0 + 0.032, 0), Vector3(0, s * PI / 2, 0)), 0.17, 0.26, 0.014)
		for x in [-1.0, 1.0]:
			B574._bolt(k, "a", Vector3(x * 0.155, y0 + 0.032, s * 0.155), Vector3.UP, 0.02)
			B574._bolt(k, "a", Vector3(x * 0.07, y1 - 0.024, s * 0.05), Vector3.DOWN, 0.016)
	return _mesh(k, core)

static func _girder(len: float) -> ArrayMesh:
	var k := P532.Kit532.new()
	for y in [-0.137, 0.137]: k.box("a", Vector3(0, y, 0), Vector3(len, 0.026, 0.3), 0.006, 1)
	_plate(k, _at(Vector3.ZERO), Vector3(len, 0.25, 0.2))      # closed: the big sign's lower edge stands inside it
	var core: int = k.ix.a.size()
	var ribs := []
	for i in 6:      # a rib over each post, three between two posts; the two splices take the place of the middle one
		ribs.append(-16.0 + i * 6.0)
		for j in 3: if not (j == 1 and i in [1, 3]): ribs.append(-16.0 + i * 6.0 + 1.5 * (j + 1))
	for x: float in ribs + [-len / 2 + 0.01, len / 2 - 0.01]:
		if absf(x) > len / 2: continue
		for z in [-1.0, 1.0]: _plate(k, _at(Vector3(x, 0, z * 0.12)), Vector3(0.014, 0.248, 0.042))
	for x: float in [-7.0, 5.0]:
		_plate(k, _at(Vector3(x, -0.156, 0)), Vector3(0.56, 0.012, 0.25))
		for z in [-1.0, 1.0]:
			_plate(k, _at(Vector3(x, 0, z * 0.105)), Vector3(0.56, 0.2, 0.012))
			for u in [-0.21, -0.08, 0.08, 0.21]:
				for y in [-0.06, 0.06]: B574._bolt(k, "a", Vector3(x + u, y, z * 0.111), Vector3(0, 0, z), 0.016)
				B574._bolt(k, "a", Vector3(x + u, -0.162, z * 0.085), Vector3.DOWN, 0.016)
	return _mesh(k, core)

## from the foot of its post: a channel bolted to a plate on the post's outer face, and to a bracket on the deck's edge
static func _brace(o: float, run: Vector3) -> ArrayMesh:
	var k := P532.Kit532.new()
	var d := run.normalized(); var b := Basis(d, Vector3(-d.y, d.x, 0.0), Vector3.BACK)
	var a := Vector3(0.04, 3.4, 0); var e := a + run * ((3.4 - 0.13) / 2.7)
	var mid := (a + e) / 2 ; var len := a.distance_to(e) + 0.16; var z := 0.147 * o
	k.boxt("a", Transform3D(b, mid + Vector3(0, 0, z)), Vector3(len, 0.13, 0.014), 0.004)
	for s in [-1.0, 1.0]: _plate(k, Transform3D(b, mid + b.y * s * 0.058 + Vector3(0, 0, z + 0.034 * o)), Vector3(len, 0.014, 0.056))
	var core: int = k.ix.a.size()
	_plate(k, _at(Vector3(0.05, 3.34, 0.1315 * o)), Vector3(0.32, 0.34, 0.016))
	for u in [0.0, 0.14]: B574._bolt(k, "a", a + d * u + Vector3(0, 0, z + 0.007 * o), Vector3(0, 0, o), 0.02)
	for y in [3.22, 3.46]: B574._bolt(k, "a", Vector3(-0.07, y, 0.139 * o), Vector3(0, 0, o), 0.016)
	# the bracket: a shelf out from the deck's edge, a lug the channel is bolted to, two gussets underneath
	k.box("a", Vector3(e.x, 0.015, 0.11 * o), Vector3(0.36, 0.03, 0.3), 0.006, 1)
	_plate(k, _at(e + Vector3(0, -0.02, 0.1315 * o)), Vector3(0.24, 0.17, 0.016))
	for u in [0.0, -0.12]: B574._bolt(k, "a", e + d * u + Vector3(0, 0, z + 0.007 * o), Vector3(0, 0, o), 0.02)
	for x in [-0.13, 0.13]:
		B574._bolt(k, "a", Vector3(e.x + x, 0.03, 0.085 * o), Vector3.UP, 0.018)
		B574._gusset(k, _at(Vector3(e.x + x, 0.0, 0.0), Vector3(0, 0.0 if o > 0 else PI, 0)) * Transform3D(Basis(Vector3.RIGHT, Vector3.DOWN, Vector3.BACK), Vector3.ZERO), 0.25, 0.3, 0.014)
	return _mesh(k, core)
