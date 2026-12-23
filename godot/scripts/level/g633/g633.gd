extends RefCounted
## g633 (`--no-g633` leaves it out; PC only): the cargo containers up close (the mesh every container shares, see
## sharp182/container_mesh.gd). The ribs were razor sharp, the frame plain boxes, the door end a flat wall with its lock
## rods, handles and pressings painted on. Now the ribs have rolled edges, rails and posts rounded ones, the corner
## castings real slots, the bottom rails forklift pockets, the roof shallow ribs, and the doors sit back in their frame
## with pressed panels, hinges, round lock rods, cams and handles.
## Same bounds, places, colours and colliders. Far off, the old mesh with its painted doors is drawn (the mesh's own LOD).
## COLOR tells container_crisp.gdshader what a part is: r 1 paint, 0.5 lock rod, 0 dark steel; g shade; b 0 = this mesh.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g633") and preload("res://scripts/device.gd").tier() == "pc" and not preload("res://scripts/device.gd").lite()
const D505 := preload("res://scripts/level/debris505/debris505.gd")

const H := Vector3(2.5, 1.2, 1.2)      # built in metres for a 5 x 2.4 x 2.4 m container, then shrunk to the mesh's own space
const F := 0.12                        # frame thickness
const IN := 0.006                      # rails and posts sit this much behind the castings
const CAST := 0.15
const PAINT := Color(1, 1, 0)
const SHADE := Color(1, 0.8, 0)
const ROD := Color(0.5, 1, 0)
const DARK := Color(0, 0.8, 0)
const HOLE := Color(0, 0.25, 0)
## how far the old shape is off, in the mesh's own units: swaps at roughly 15 to 20 m, with g1028 at about 60 m, where a rib is
## a pixel wide (the ribs and door bars used to vanish in one step, while still 4 pixels wide)
static var LOD_ERR := 0.02 if preload("res://scripts/level/g1028/g1028.gd").on() else 0.007

## `half` is the mesh space's half size, `far` the old mesh.
static func make(half: Vector3, far: ArrayMesh) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_walls(st); _frame(st); _doors(st)
	st.index()
	var a := st.commit_to_arrays()
	var k := H / half
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in v.size(): v[i] = v[i] / k; n[i] = (n[i] * k).normalized()
	var fs := SurfaceTool.new(); fs.create_from(far, 0); fs.index()
	var o := fs.commit_to_arrays()
	var base := v.size()
	v.append_array(o[Mesh.ARRAY_VERTEX]); n.append_array(o[Mesh.ARRAY_NORMAL])
	while c.size() < v.size(): c.append(Color.WHITE)
	var low := PackedInt32Array()
	for i: int in o[Mesh.ARRAY_INDEX]: low.append(base + i)
	var out := []; out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = v; out[Mesh.ARRAY_NORMAL] = n; out[Mesh.ARRAY_COLOR] = c; out[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], { LOD_ERR: low })
	return m

# ------------------------------------------------------------------ sheet walls, roof and floor
static func _walls(st: SurfaceTool) -> void:
	for s: float in [-1.0, 1.0]: _sheet(st, Vector3(0, 0, s), Vector3.RIGHT, Vector3.UP, _ribs(H.x - F, 16, H.z - 0.01, 0.03, 0.012), H.y - F)
	_sheet(st, Vector3.LEFT, Vector3.BACK, Vector3.UP, _ribs(H.z - F, 7, H.x - 0.01, 0.03, 0.012), H.y - F)
	_sheet(st, Vector3.UP, Vector3.RIGHT, Vector3.BACK, _ribs(H.x - F, 14, H.y - 0.01, 0.012, 0.0), H.z - F)
	_sheet(st, Vector3.DOWN, Vector3.RIGHT, Vector3.BACK, [[Vector2(-H.x + F, H.y - 0.012), PAINT], [Vector2(H.x - F, H.y - 0.012), PAINT]], H.z - F)

## The outline of a ribbed sheet: [(along, out), shade] points. `roll` cuts each bend in two so light runs round it.
static func _ribs(half: float, count: int, out: float, deep: float, roll: float) -> Array:
	var p := half * 2.0 / count
	var line: Array[Vector2] = []
	for i in count:
		var u := -half + i * p
		if i == 0: line.append(Vector2(u, out))
		line.append(Vector2(u + p * 0.34, out)); line.append(Vector2(u + p * 0.46, out - deep))
		line.append(Vector2(u + p * 0.88, out - deep)); line.append(Vector2(u + p, out))
	return _rolled(line, out, deep, roll)

static func _rolled(line: Array[Vector2], out: float, deep: float, roll: float) -> Array:
	var pts := []
	for i in line.size():
		var q := line[i]
		var c := PAINT.lerp(SHADE, clampf((out - q.y) / maxf(deep, 0.001), 0.0, 1.0))
		if roll <= 0.0 or i == 0 or i == line.size() - 1: pts.append([q, c]); continue
		pts.append([q + (line[i - 1] - q).normalized() * roll, c]); pts.append([q + (line[i + 1] - q).normalized() * roll, c])
	return pts

## Pulls an outline along `b` (+-hb). `n` points out of the sheet, `a` runs along the outline. With rolled bends, every
## second strip is a bend and takes its neighbours' normals.
static func _sheet(st: SurfaceTool, n: Vector3, a: Vector3, b: Vector3, pts: Array, hb: float, at := 0.0) -> void:
	var flat: Array[Vector3] = []
	for i in pts.size() - 1:
		var d: Vector2 = pts[i + 1][0] - pts[i][0]
		flat.append((n * d.x - a * d.y).normalized())
	var bent := pts.size() > 2 and (pts[1][0] as Vector2).distance_to(pts[2][0]) < 0.03
	for i in pts.size() - 1:
		var n0 := flat[i]; var n1 := flat[i]
		if bent and i % 2 == 1: n0 = flat[i - 1]; n1 = flat[mini(i + 1, flat.size() - 1)]
		var p0: Vector3 = a * pts[i][0].x + n * pts[i][0].y + b * at; var p1: Vector3 = a * pts[i + 1][0].x + n * pts[i + 1][0].y + b * at
		_quad(st, [p0 - b * hb, p1 - b * hb, p1 + b * hb, p0 + b * hb], [n0, n1, n1, n0], [pts[i][1], pts[i + 1][1], pts[i + 1][1], pts[i][1]])

# ------------------------------------------------------------------ rails, posts, corner castings
static func _frame(st: SurfaceTool) -> void:
	var c := F * 0.5 + IN
	st.set_color(PAINT)
	for sz: float in [-1.0, 1.0]:
		_bar(st, Vector3(0, H.y - c, sz * (H.z - c)), Vector3((H.x - CAST) * 2.0, F, F))
		# the bottom rail, with two pockets for a forklift
		_bar(st, Vector3(0, -H.y + c, sz * (H.z - c)), Vector3(0.9, F, F))
		for sx: float in [-1.0, 1.0]:
			_bar(st, Vector3(sx * (0.75 + H.x - CAST) * 0.5, -H.y + c, sz * (H.z - c)), Vector3(H.x - CAST - 0.75, F, F))
			_bar(st, Vector3(sx * (H.x - c), 0, sz * (H.z - c)), Vector3(F, (H.y - CAST) * 2.0, F))
			var x := sx * 0.6; var z := sz * (H.z - F)
			_quad(st, [Vector3(x - 0.16, -H.y + 0.01, z), Vector3(x + 0.16, -H.y + 0.01, z), Vector3(x + 0.16, -H.y + F + 0.01, z), Vector3(x - 0.16, -H.y + F + 0.01, z)], [Vector3(0, 0, sz)], [HOLE])
			var y := -H.y + F
			_quad(st, [Vector3(x - 0.16, y, z), Vector3(x + 0.16, y, z), Vector3(x + 0.16, y, sz * (H.z - 0.02)), Vector3(x - 0.16, y, sz * (H.z - 0.02))], [Vector3.DOWN], [HOLE])
			st.set_color(PAINT)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			st.set_color(PAINT)
			_bar(st, Vector3(sx * (H.x - c), sy * (H.y - c), 0), Vector3(F, F, (H.z - CAST) * 2.0))
			for sz: float in [-1.0, 1.0]: _casting(st, Vector3(sx, sy, sz))

static func _bar(st: SurfaceTool, at: Vector3, sz: Vector3, bev := 0.012) -> void:
	D505._add_box(st, sz, Transform3D(Basis.IDENTITY, at), bev)

## One corner block: a slot in each side you can see, rounded edges between them.
static func _casting(st: SurfaceTool, s: Vector3) -> void:
	var r := CAST * 0.5; var bev := 0.008
	var o := s * (H - Vector3.ONE * r)
	for ax in 3:
		var u := (ax + 1) % 3; var w := (ax + 2) % 3
		var n := Vector3.ZERO; n[ax] = s[ax]
		var pu := Vector3.ZERO; pu[u] = 1.0
		var pw := Vector3.ZERO; pw[w] = 1.0
		_quad(st, [o - n * r - pu * r - pw * r, o - n * r + pu * r - pw * r, o - n * r + pu * r + pw * r, o - n * r - pu * r + pw * r], [-n], [DARK])
		var e := r - bev; var f := o + n * r
		if ax == 1 and s.y < 0.0:
			_quad(st, [f - pu * e - pw * e, f + pu * e - pw * e, f + pu * e + pw * e, f - pu * e + pw * e], [n], [DARK])
		else:
			for k in 8:
				var q := []
				for j: int in [k, k + 1]:
					var t := TAU * j / 8.0; var d := Vector2(cos(t), sin(t))
					var sq := d / maxf(absf(d.x), absf(d.y)) * e
					q.append([f + pu * sq.x + pw * sq.y, f + pu * d.x * 0.03 + pw * d.y * 0.045, -(pu * d.x + pw * d.y)])
				_quad(st, [q[0][0], q[1][0], q[1][1], q[0][1]], [n], [DARK])
				_quad(st, [q[0][1], q[1][1], q[1][1] - n * 0.035, q[0][1] - n * 0.035], [q[0][2], q[1][2], q[1][2], q[0][2]], [DARK, DARK, HOLE, HOLE])
				_tri(st, [f - n * 0.035, q[0][1] - n * 0.035, q[1][1] - n * 0.035], [n], [HOLE])
		# the edge towards the next side, all along the block
		var m := Vector3.ZERO; m[u] = s[u]
		var a := f + m * e; var b := o + n * e + m * r
		_quad(st, [a - pw * r, a + pw * r, b + pw * r, b - pw * r], [n, n, m, m], [DARK])
		for back: float in [-1.0, 1.0]:      # the slivers beside the flats, where a side meets the block's back edges
			if back == s[u]: continue
			_quad(st, [f + pu * back * e - pw * e, f + pu * back * e + pw * e, f + pu * back * r + pw * e, f + pu * back * r - pw * e], [n], [DARK])
		var bw := -s[w]
		_quad(st, [f - pu * r + pw * bw * e, f + pu * r + pw * bw * e, f + pu * r + pw * bw * r, f - pu * r + pw * bw * r], [n], [DARK])

# ------------------------------------------------------------------ the door end (+x)
static func _doors(st: SurfaceTool) -> void:
	var hz := H.z - F - IN; var hy := H.y - F - IN
	# what shows in the gaps round the doors
	_quad(st, [Vector3(2.4, -hy, -hz), Vector3(2.4, hy, -hz), Vector3(2.4, hy, hz), Vector3(2.4, -hy, hz)], [Vector3.RIGHT], [HOLE])
	var line: Array[Vector2] = [Vector2(-hy + 0.012, 2.445)]
	for i in 3:      # three pressings across each door, where they were painted
		var y := -hy + (i + 0.5) * hy * 2.0 / 3.0
		for q: Vector2 in [Vector2(-0.085, 2.445), Vector2(-0.055, 2.422), Vector2(0.055, 2.422), Vector2(0.085, 2.445)]: line.append(Vector2(y + q.x, q.y))
	line.append(Vector2(hy - 0.012, 2.445))
	var pts := _rolled(line, 2.445, 0.023, 0.01)
	for s: float in [-1.0, 1.0]:
		var mid := s * (hz + 0.0) * 0.5; var wide := hz * 0.5 - 0.055
		_sheet(st, Vector3.RIGHT, Vector3.UP, Vector3.BACK, pts, wide, mid)
		st.set_color(PAINT)      # the leaf's stiles
		for z: float in [s * 0.034, s * (hz - 0.034)]: _bar(st, Vector3(2.435, 0, z), Vector3(0.05, hy * 2.0 - 0.02, 0.048), 0.008)
		for z: float in [0.3, 0.8]:
			var rod := Vector3(2.472, 0, s * z)
			st.set_color(ROD)
			_pole(st, rod, 0.018, hy * 2.0 - 0.02)
			_bar(st, rod + Vector3(0.008, -0.25, s * 0.09), Vector3(0.012, 0.034, 0.24), 0.004)      # handle
			st.set_color(DARK)
			for y: float in [-hy + 0.045, hy - 0.045]: _bar(st, rod + Vector3(-0.002, y, 0), Vector3(0.048, 0.07, 0.085), 0.008)   # cams
			for y: float in [-0.55, 0.0, 0.55]: _block(st, rod + Vector3(-0.004, y, 0), Vector3(0.046, 0.04, 0.075))               # guides
			_block(st, rod + Vector3(-0.004, -0.25, 0), Vector3(0.05, 0.06, 0.05))
			_block(st, rod + Vector3(-0.004, -0.25, s * 0.185), Vector3(0.05, 0.055, 0.03))
		st.set_color(PAINT)
		for y: float in [-0.85, -0.3, 0.3, 0.85]: _pole(st, Vector3(2.472, y, s * (hz - 0.004)), 0.02, 0.13, true)     # hinges

static func _block(st: SurfaceTool, at: Vector3, sz: Vector3) -> void:
	var h := sz * 0.5
	for f: Array in [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.UP, Vector3.RIGHT, Vector3.BACK], [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK], [Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.RIGHT, Vector3.UP]]:
		var n: Vector3 = f[0]; var a: Vector3 = f[1] * h; var b: Vector3 = f[2] * h; var o := at + n * h
		_quad(st, [o - a - b, o + a - b, o + a + b, o - a + b], [n], [DARK])

static func _pole(st: SurfaceTool, at: Vector3, r: float, tall: float, caps := false) -> void:
	var c := PAINT if caps else ROD
	var up := Vector3(0, tall * 0.5, 0)
	for i in 8:
		var n0 := Vector3(cos(TAU * i / 8.0), 0, sin(TAU * i / 8.0)); var n1 := Vector3(cos(TAU * (i + 1) / 8.0), 0, sin(TAU * (i + 1) / 8.0))
		_quad(st, [at + n0 * r - up, at + n1 * r - up, at + n1 * r + up, at + n0 * r + up], [n0, n1, n1, n0], [c])
		if caps: for s: float in [-1.0, 1.0]: _tri(st, [at + up * s, at + n0 * r + up * s, at + n1 * r + up * s], [Vector3.UP * s], [c])

# ------------------------------------------------------------------ corners (one normal or colour stands for all)
static func _quad(st: SurfaceTool, p: Array, n: Array, c: Array) -> void:
	var g := func(l: Array, i: int) -> Variant: return l[i] if l.size() > 1 else l[0]
	_tri(st, [p[0], p[1], p[2]], [g.call(n, 0), g.call(n, 1), g.call(n, 2)], [g.call(c, 0), g.call(c, 1), g.call(c, 2)])
	_tri(st, [p[0], p[2], p[3]], [g.call(n, 0), g.call(n, 2), g.call(n, 3)], [g.call(c, 0), g.call(c, 2), g.call(c, 3)])

static func _tri(st: SurfaceTool, p: Array, n: Array, c: Array) -> void:
	var order := [0, 1, 2]
	var out: Vector3 = n[0] if n.size() == 1 else n[0] + n[1] + n[2]
	if (p[1] - p[0]).cross(p[2] - p[0]).dot(out) > 0.0: order = [0, 2, 1]
	for i: int in order:
		st.set_normal(n[i] if n.size() > 1 else n[0]); st.set_color(c[i] if c.size() > 1 else c[0]); st.set_uv(Vector2.ZERO); st.add_vertex(p[i])
