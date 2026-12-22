extends RefCounted
## truss586: the Signal Mast's and the Relay Pylon's steel holds up close (mast/mast_build.gd strut, lattice, flush). PC only;
## `--no-truss586` = off. Every leg, brace and rung was the same square stick, scaled.
##   sections  the sticks stay where they are, batched as before, but share a rolled section instead of a box: H legs,
##             channel braces, round rungs and conduits. A section only stretches along its length, so its corners stay true
##   joints    plates with bolts where the braces meet a leg, on the inside so the light strips stay clear
##   feet      bolted feet with ribs under the tower's and the lift deck's legs
## Same places, sizes, colours and colliders; joints and feet have none.
const P532 := preload("res://scripts/level/plot532/plot532.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-truss586") and preload("res://scripts/device.gd").tier() == "pc"
static var _cache := {}
static var _extra := {}      # material -> { "joint" / "foot": [Transform3D] }

const H := [[-0.5, -0.5], [-0.34, -0.5], [-0.34, -0.07], [0.34, -0.07], [0.34, -0.5], [0.5, -0.5],
	[0.5, 0.5], [0.34, 0.5], [0.34, 0.07], [-0.34, 0.07], [-0.34, 0.5], [-0.5, 0.5]]
const C := [[-0.5, -0.5], [0.5, -0.5], [0.5, 0.5], [0.3, 0.5], [0.3, -0.28], [-0.3, -0.28], [-0.3, 0.5], [-0.5, 0.5]]

## the batch `list` of sticks (a unit box each: thickness on x and z, length on y) as [mesh, sticks] by thickness
static func parts(box: Mesh, list: Array) -> Array:
	if not ON: return [[box, list]]
	var by := { "h": [], "c": [], "r": [] }
	for x: Transform3D in list:
		var t := x.basis.x.length()
		by["h" if t > 0.19 else ("c" if t > 0.095 else "r")].append(x)
	var out := []
	for s in by:
		if not by[s].is_empty(): out.append([_mesh(s), by[s]])
	return out

static func _mesh(s: String) -> Mesh:
	if _cache.has(s): return _cache[s]
	var k := P532.Kit532.new()
	match s:
		"h": _section(k, H)
		"c": _section(k, C)
		"r": k.turn("a", [[0.0, -0.5], [0.5, -0.5], [0.5, 0.5], [0.0, 0.5]], Transform3D.IDENTITY, 10)
		"joint":      # in leg widths: from the leg's middle in along +x, tapering, 4 bolts out along the braces and 2 on the leg
			var y := [1.7, 1.15, 0.45]; var x := [0.0, 1.5, 2.7]
			for z: float in [-0.04, 0.04]:
				var vs := PackedVector3Array(); var ns := PackedVector3Array()
				for i in 3:
					for g: float in [-1.0, 1.0]: vs.append(Vector3(x[i], y[i] * g, z)); ns.append(Vector3(0, 0, signf(z)))
				k._grid("a", vs, ns, 2)
			for g: float in [-1.0, 1.0]:
				var vs := PackedVector3Array(); var ns := PackedVector3Array()
				for i in 3:
					for z: float in [-0.04, 0.04]: vs.append(Vector3(x[i], y[i] * g, z)); ns.append(Vector3(0.38, 0.92 * g, 0))
				k._grid("a", vs, ns, 2)
			k._grid("a", PackedVector3Array([Vector3(2.7, -0.45, -0.04), Vector3(2.7, -0.45, 0.04), Vector3(2.7, 0.45, -0.04), Vector3(2.7, 0.45, 0.04)]),
				PackedVector3Array([Vector3.RIGHT, Vector3.RIGHT, Vector3.RIGHT, Vector3.RIGHT]), 2)
			for z: float in [-1.0, 1.0]:
				for q in [[0.85, 1.1], [1.35, 0.8], [0.85, -1.1], [1.35, -0.8], [1.9, 0.0], [2.4, 0.0]]:
					k.turn("a", [[0.09, 0.0], [0.09, 0.06], [0.07, 0.08], [0.0, 0.08]],
						Transform3D(Basis(Quaternion(Vector3.UP, Vector3(0, 0, z))), Vector3(q[0], q[1], z * 0.04)), 6)
		"foot":      # in leg widths, standing on y = 0
			k.box("a", Vector3(0, 0.06, 0), Vector3(2.3, 0.12, 2.3), 0.03, 1)
			for i in 4:
				var b := Basis(Vector3.UP, PI / 2 * i); var a := Vector3(0.45, 0.12, 0); var e := Vector3(1.05, 0.12, 0); var e2 := Vector3(1.05, 0.24, 0); var c := Vector3(0.45, 1.3, 0)
				for g: float in [-1.0, 1.0]:
					var o := Vector3(0, 0, 0.05 * g); var n := b * Vector3(0, 0, g)
					k._grid("a", PackedVector3Array([b * (a + o), b * (e + o), b * (c + o), b * (e2 + o)]), PackedVector3Array([n, n, n, n]), 2)
				var w := Vector3(0, 0, 0.05); var sl := b * Vector3(1.06, 0.6, 0).normalized()
				k._grid("a", PackedVector3Array([b * (e2 - w), b * (e2 + w), b * (c - w), b * (c + w)]), PackedVector3Array([sl, sl, sl, sl]), 2)
				k._grid("a", PackedVector3Array([b * (e - w), b * (e + w), b * (e2 - w), b * (e2 + w)]), PackedVector3Array([b.x, b.x, b.x, b.x]), 2)
				k.turn("a", [[0.13, 0.0], [0.13, 0.09], [0.1, 0.12], [0.0, 0.12]], Transform3D(Basis.IDENTITY, b * Vector3(0.88, 0.12, 0.88)), 6)
	_cache[s] = k.meshes().a
	return _cache[s]

## a closed outline (x, z; anticlockwise seen from +y down the page) drawn out along y, its corners taken off a little
static func _section(k, pts: Array) -> void:
	var o := PackedVector2Array(); var n := pts.size()
	for i in n:
		var p := Vector2(pts[i][0], pts[i][1])
		var a := (Vector2(pts[(i + n - 1) % n][0], pts[(i + n - 1) % n][1]) - p).normalized()
		var b := (Vector2(pts[(i + 1) % n][0], pts[(i + 1) % n][1]) - p).normalized()
		o.append(p + a * 0.03); o.append(p + b * 0.03)
	for i in o.size():
		var a := o[i]; var b := o[(i + 1) % o.size()]; var d := (b - a).normalized(); var nn := Vector3(d.y, 0, -d.x)
		k._grid("a", PackedVector3Array([Vector3(a.x, -0.5, a.y), Vector3(b.x, -0.5, b.y), Vector3(a.x, 0.5, a.y), Vector3(b.x, 0.5, b.y)]),
			PackedVector3Array([nn, nn, nn, nn]), 2)
	var tr := Geometry2D.triangulate_polygon(o)
	for y: float in [-0.5, 0.5]:
		var u := Vector3(0, signf(y), 0)
		for i in range(0, tr.size(), 3):
			var q := []
			for j in 3: q.append(Vector3(o[tr[i + j]].x, y, o[tr[i + j]].y))
			k._grid("a", PackedVector3Array([q[0], q[1], q[2], q[2]]), PackedVector3Array([u, u, u, u]), 2)

static func _add(kind: String, mat: Material, t: Transform3D) -> void:
	if not _extra.has(mat): _extra[mat] = {}
	if not _extra[mat].has(kind): _extra[mat][kind] = []
	_extra[mat][kind].append(t)

## a plate at the leg joint `at`, reaching toward `next` (the neighbouring leg's joint); `mid` = the tower's axis there
static func joint(parent: Node3D, at: Vector3, next: Vector3, mid: Vector3, leg_t: float, brace_t: float, mat: Material) -> void:
	if not ON or leg_t < 0.2: return
	var x := (next - at).normalized(); var z := x.cross(Vector3.UP)
	var inward := signf((mid - at).dot(z))
	var g := parent.global_transform if parent.is_inside_tree() else Transform3D.IDENTITY
	_add("joint", mat, g * Transform3D(Basis(x * leg_t, Vector3.UP * leg_t, z * leg_t), at + z * inward * (brace_t * 0.65 + 0.05 * leg_t)))

static func foot(parent: Node3D, at: Vector3, leg_t: float, mat: Material) -> void:
	if not ON: return
	var g := parent.global_transform if parent.is_inside_tree() else Transform3D.IDENTITY
	_add("foot", mat, g * Transform3D(Basis.from_scale(Vector3.ONE * leg_t), at))

static func flush(L: Node3D) -> void:
	for mat in _extra:
		for kind in _extra[mat]:
			var list: Array = _extra[mat][kind]
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = _mesh(kind); mm.instance_count = list.size()
			for i in list.size(): mm.set_instance_transform(i, list[i])
			var n := MultiMeshInstance3D.new(); n.name = "Truss586"; n.multimesh = mm; n.material_override = mat; L.add_child(n)
	_extra.clear()
