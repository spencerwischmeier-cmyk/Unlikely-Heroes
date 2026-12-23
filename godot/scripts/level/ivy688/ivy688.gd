extends RefCounted
## ivy688 (`--no-ivy688` leaves it out; PC only): the leaves of leaf502 up close (house ivy, trellises, window boxes, wall
## planters, hanging pots, trailing vines and their blooms, in every area). Each was four flat triangles round a ridge,
## so a plant beside you showed big hard-edged facets. Ivy now has lobed leaves, a quarter more and a little smaller;
## pot plants have leaves that widen and narrow in steps; petals end round. All arch to the tip and are shaded smoothly
## across a raised vein. Same plants in the same places, sizes, colours and painted shade.
## Once the difference is under a pixel, each leaf is the four triangles again.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-ivy688") and preload("res://scripts/device.gd").tier() == "pc"
const LEAF := [[0.0, 0.2, 0.0, 0.5], [0.27, 1.0, 0.115, 0.25], [0.6, 0.72, 0.09, -0.35], [1.0, 0.0, -0.1, -0.55]]      # how far along, how wide, how high, how steep
const PETAL := [[0.0, 0.25, 0.0, 0.4], [0.45, 1.0, 0.1, 0.1], [0.84, 0.8, 0.03, -0.3], [1.0, 0.0, -0.03, -0.4]]
const LOBES := [[-0.06, 0.5], [0.34, 1.3], [0.5, 0.62], [1.0, 0.0]]      # ivy, half a leaf's edge: shoulder, side lobe, notch, tip
const IVY_LEAVES := 68; const IVY_LONG := 0.33      # for leaf502's pad, which had 54 of 0.36
const POT_LEAVES := 60; const POT_LONG := 0.36      # and its dome: 48 of 0.38
enum {POT, IVY, BLOOM}
static var kind := POT      # what the next leaves are for
const FAR := 0.03      # in the mesh's own size, a ball 1 across that stands 0.3 to 0.6 m wide

static var _v := PackedVector3Array(); static var _n := PackedVector3Array(); static var _c := PackedColorArray()
static var _near := PackedInt32Array(); static var _far := PackedInt32Array()

## One leaf for the mesh being made; the same arguments as leaf502's own.
static func leaf(root: Vector3, t: Vector3, o: Vector3, ln: float, hw: float, shade: float, vol: Vector3) -> void:
	if kind == IVY: _lobed(root, t, o, ln, hw, shade, vol); return
	var ROWS: Array = PETAL if kind == BLOOM else LEAF
	var b := o.cross(t).normalized(); var up := t.cross(b).normalized(); var at := _v.size()
	for i in ROWS.size():
		var r: Array = ROWS[i]
		for k: float in ([-1.0, 0.0, 1.0] if i < ROWS.size() - 1 else [0.0]):
			_v.append(root + t * ln * r[0] + b * hw * r[1] * k + up * ln * (r[2] - 0.1 * absf(k) * r[1]))
			_n.append((up - t * r[3] * 0.7 + b * k * 0.5 * r[1] + vol * (0.9 if kind == BLOOM else 0.4)).normalized())
			var g: float = shade * ((0.62 if kind == BLOOM else 0.45) if i == 0 else (0.84 if k == 0.0 and i < ROWS.size() - 1 else [0.0, 0.92, 1.05, 1.12][i])); _c.append(Color(g, g, g))
	# rows of three corners (left, vein, right), then the tip
	for i in 2:
		for h in 2:
			var a := at + i * 3 + h
			for q in [a, a + 4, a + 3, a, a + 1, a + 4]: _near.append(q)
	for q in [6, 7, 9, 7, 8, 9]: _near.append(at + q)
	for q in [1, 4, 3, 1, 5, 4, 3, 4, 9, 4, 5, 9]: _far.append(at + q)

## An ivy leaf: a fan from the middle of its vein round the two halves of its edge.
static func _lobed(root: Vector3, t: Vector3, o: Vector3, ln: float, hw: float, shade: float, vol: Vector3) -> void:
	var b := o.cross(t).normalized(); var up := t.cross(b).normalized(); var at := _v.size()
	var pts := [[0.0, 0.0, 0.02, 0.3, 0.4], [0.36, 0.0, 0.13, 0.0, 0.8]]      # along, across, height, slope, shade
	for k: float in [-1.0, 1.0]:
		for i in 3: pts.append([LOBES[i][0], LOBES[i][1] * k, [0.02, -0.02, 0.07][i], [0.4, 0.0, -0.3][i], [0.62, 1.1, 0.95][i]])
	pts.append([1.0, 0.0, -0.1, -0.55, 1.2])
	for p in pts:
		_v.append(root + t * ln * p[0] + b * hw * p[1] + up * ln * p[2])
		_n.append((up - t * p[3] * 0.7 + b * clampf(p[1], -1.0, 1.0) * 0.5 + vol * 0.4).normalized())
		var g: float = shade * p[4]; _c.append(Color(g, g, g))
	for q in [1, 2, 0, 1, 3, 2, 1, 4, 3, 1, 8, 4, 1, 0, 5, 1, 5, 6, 1, 6, 7, 1, 7, 8]: _near.append(at + q)
	for q in [1, 3, 0, 1, 8, 3, 1, 0, 6, 1, 6, 8]: _far.append(at + q)

## The finished mesh: what `st` already holds (the dark core, a calyx) and the leaves.
static func mesh(st: SurfaceTool) -> ArrayMesh:
	var a := preload("res://scripts/level/f755/f755.gd").arrays(st); var ids := PackedInt32Array(); var less := PackedInt32Array(); var at := 0
	if a[Mesh.ARRAY_VERTEX] == null or a[Mesh.ARRAY_VERTEX].is_empty():
		a = []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = _v; a[Mesh.ARRAY_NORMAL] = _n; a[Mesh.ARRAY_COLOR] = _c
	else:
		at = a[Mesh.ARRAY_VERTEX].size(); ids = a[Mesh.ARRAY_INDEX]; less = ids.duplicate()
		a[Mesh.ARRAY_VERTEX] += _v; a[Mesh.ARRAY_NORMAL] += _n; a[Mesh.ARRAY_COLOR] += _c
	for q in _near: ids.append(q + at)
	for q in _far: less.append(q + at)
	a[Mesh.ARRAY_INDEX] = ids
	_v = PackedVector3Array(); _n = PackedVector3Array(); _c = PackedColorArray(); _near = PackedInt32Array(); _far = PackedInt32Array()
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {FAR: less}); return m
