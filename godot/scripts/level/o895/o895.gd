extends RefCounted
## o895 (`--no-o895` = off; PC only): three of the shapes that were always drawn whole. Nothing changes up close.
##   lantern cords   the lantern bridge's two strings of hoops and caps were one piece of 72,672 triangles each, and the batcher threw
##                   their far version (o612) away. Now STRETCH lanterns a piece, with lighter hoops from 4 m and 12 m, and o612's from 30 m.
##   great trunks    the Sky Tree and the Lookout Tree: fewer of the same corners, from where the skin is off by less than a pixel
##                   (98 of 100 corners; the rest, down in the grooves, by up to two).
##   rope bridge     the laid ropes are plain round ones from where a strand is thinner than a pixel.
## A far version sits in the same mesh as a second index list, as lod511 and o612 do it. Report: /mnt/project-files/manager/o895/report.md
const O612 := preload("res://scripts/level/o612/o612.gd")
const STRETCH := 3
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o895") and preload("res://scripts/device.gd").tier() == "pc"

static func on() -> bool: return ON and O612.on()

## the static batcher leaves it as it is: a merge would lose the versions
static func own(n: Node) -> void: if on(): n.set_meta(&"o834", true)

static func _mesh(a: Array, lods: Dictionary, mat: Material) -> ArrayMesh:
	var out := ArrayMesh.new(); out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lods); out.surface_set_material(0, mat)
	return out

# ------------------------------------------------------------------ lantern cords
## the hoops, caps and hooks of one paper lantern: `seg` round a hoop, `wire` round its wire
static func hoops(seg: int, wire: int) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in range(1, 8):
		var a: float = PI * v / 8.0; var r := 0.22 * sin(a) + 0.002
		var t := TorusMesh.new(); t.inner_radius = r - 0.004; t.outer_radius = r + 0.004; t.rings = seg; t.ring_segments = wire
		st.append_from(t, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.25 * cos(a), 0)))
	for q: Array in [[0.07, 0.085, 0.045, 0.245, seg], [0.085, 0.06, 0.045, -0.245, seg], [0.008, 0.008, 0.08, 0.3, wire], [0.01, 0.01, 0.1, -0.31, wire]]:
		var c := CylinderMesh.new(); c.top_radius = q[0]; c.bottom_radius = q[1]; c.height = q[2]; c.radial_segments = q[4]; c.rings = 0
		st.append_from(c, 0, Transform3D(Basis.IDENTITY, Vector3(0, q[3], 0)))
	return st.commit()

## one stretch of cord: `near` in full, `mids` = [[mesh, metres], ...] nearest first, `far` from 30 m
static func cord(near: ArrayMesh, mids: Array, far: ArrayMesh) -> ArrayMesh:
	var a := near.surface_get_arrays(0); var lods := {}
	if a[Mesh.ARRAY_INDEX] == null: a[Mesh.ARRAY_INDEX] = PackedInt32Array(range((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()))
	for m: Array in mids: O612.join(a, lods, (m[0] as ArrayMesh).surface_get_arrays(0), O612.edge(m[1]))
	O612.join(a, lods, far.surface_get_arrays(0), O612.edge(30.0))
	return _mesh(a, lods, near.surface_get_material(0))

# ------------------------------------------------------------------ great trunks
## `m` is tree549's trunk: a skin of `cols` corners a row, then a cut face of `rings` rows. Thins out the rows first, then
## the corners round; each version starts where its skin is a pixel off. The growth rings of the cut face go with the second one.
static func trunk(m: ArrayMesh, cols: int, rings: int) -> ArrayMesh:
	if not on() or m.get_surface_count() != 1: return m
	var a := m.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var rows := v.size() / cols - rings
	if v.size() % cols != 0 or rows < 8: return m
	var lods := {}; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for q: Array in [[1, 2], [2, 2], [4, 4]]:      # every n-th corner, every n-th fine row
		var step: int = q[0]; var keep := _rows(v, cols, rows, q[1]); var ix := PackedInt32Array()
		_grid(ix, v, n, 0, cols, keep, step)
		_grid(ix, v, n, rows * cols, cols, PackedInt32Array(range(rings) if step == 1 else [0, rings - 1]), 4)
		lods[_off(v, cols, keep, step)] = ix
	return _mesh(a, lods, m.surface_get_material(0))

## coarse rows down in the clouds and the last ones under the crown stay; the fine ones between are thinned out
static func _rows(v: PackedVector3Array, cols: int, rows: int, step: int) -> PackedInt32Array:
	var out := PackedInt32Array(); var since := 0
	for r in rows:
		since += 1
		if r == 0 or r >= rows - 8 or since >= step or v[(r + 1) * cols].y - v[r * cols].y > 1.0: out.append(r); since = 0
	return out

static func _grid(ix: PackedInt32Array, v: PackedVector3Array, n: PackedVector3Array, from: int, cols: int, rows: PackedInt32Array, step: int) -> void:
	for i in rows.size() - 1:
		for c in range(0, cols - 1, step):
			var p := from + rows[i] * cols + c; var q := from + rows[i + 1] * cols + c
			for t: Array in [[p, p + step, q + step], [p, q + step, q]]:
				var f := (v[t[2]] - v[t[0]]).cross(v[t[1]] - v[t[0]])
				if f.length_squared() < 1e-14: continue
				ix.append(t[0])
				if f.dot(n[t[0]] + n[t[1]] + n[t[2]]) >= 0.0: ix.append(t[1]); ix.append(t[2])
				else: ix.append(t[2]); ix.append(t[1])

## metres between the skin and the version that keeps only `rows` and every `step`th corner, for all but 2 of 100 corners
static func _off(v: PackedVector3Array, cols: int, rows: PackedInt32Array, step: int) -> float:
	var all := PackedFloat32Array()
	for i in rows.size() - 1:
		for r in range(rows[i], rows[i + 1]):
			var w := inverse_lerp(v[rows[i] * cols].y, v[rows[i + 1] * cols].y, v[r * cols].y)
			for c in cols - 1:
				var c0 := c / step * step; var u := float(c - c0) / step
				var lo := v[rows[i] * cols + c0].lerp(v[rows[i] * cols + c0 + step], u); var hi := v[rows[i + 1] * cols + c0].lerp(v[rows[i + 1] * cols + c0 + step], u)
				all.append(lo.lerp(hi, w).distance_to(v[r * cols + c]))
	all.sort(); return all[all.size() * 98 / 100]

# ------------------------------------------------------------------ rope bridge
## `ropes` = [[points, radius, true for a coil], ...]: the laid ropes of `m`, plain and round
static func ropes(m: ArrayMesh, list: Array) -> ArrayMesh:
	if not on() or m.get_surface_count() != 1: return m
	var a := m.surface_get_arrays(0); var lods := {}
	for q: Array in [[8, 3, 2, 8.0], [5, 8, 4, 25.0]]:      # sides, points kept of a long rope and of a coil, metres
		var vs := PackedVector3Array(); var ns := PackedVector3Array(); var ix := PackedInt32Array()
		for r: Array in list: _tube(vs, ns, ix, r[0], r[1] * 0.95, q[0], q[2] if r[2] else q[1])
		var b := []; b.resize(Mesh.ARRAY_MAX); b[Mesh.ARRAY_VERTEX] = vs; b[Mesh.ARRAY_NORMAL] = ns; b[Mesh.ARRAY_INDEX] = ix
		O612.join(a, lods, b, O612.edge(q[3]))
	return _mesh(a, lods, m.surface_get_material(0))

static func _tube(vs: PackedVector3Array, ns: PackedVector3Array, ix: PackedInt32Array, all: PackedVector3Array, r: float, sides: int, step: int) -> void:
	var pts := PackedVector3Array()
	for i in range(0, all.size() - 1, step): pts.append(all[i])
	pts.append(all[all.size() - 1])
	for i in pts.size():
		var t := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var sd := t.cross(Vector3.UP).normalized(); var o := sd.cross(t); var at := vs.size()
		for k in sides:
			var d := sd * cos(TAU * k / sides) + o * sin(TAU * k / sides); vs.append(pts[i] + d * r); ns.append(d)
		if i == 0: continue
		for k in sides:
			var p := at - sides + k; var p1 := at - sides + (k + 1) % sides; var q := at + k; var q1 := at + (k + 1) % sides
			var out := (vs[p1] - vs[p]).cross(vs[q] - vs[p]).dot(ns[p]) < 0.0      # wound to be seen from outside
			ix.append_array([p, p1, q, p1, q1, q] if out else [p, q, p1, p1, q, q1])
