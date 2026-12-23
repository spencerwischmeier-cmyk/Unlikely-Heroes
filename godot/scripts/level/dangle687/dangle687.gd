extends Node
## dangle687 (`--no-dangle687` leaves it out; PC only): what hangs under the rims of the raised areas (below84's _under),
## seen from a few metres on the terraces and piers. The rock spikes were smooth cones, the roots four-sided needles, the
## pipes plain six-sided sticks and the lamps faceted beads. Now chipped, layered rock with smaller teeth beside it, three
## roots twined together with rootlets, a pipe with sleeves, and a round bulb in a socket behind a wire guard. Same places,
## counts, sizes, colours and light; every mesh keeps the old one's box, because chunka and vis190 hide pieces by it.
## Each kind was one batch over the whole level, which Godot always draws in full: once those two are done, a batch is cut
## into 32 m squares, so what is far off or out of view is drawn simply or not at all. The lamps keep their own material
## where below84 put it, and their wire guards are batches of their own: with both in one mesh glow170 found the lamp's
## material and turned it down to under half.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-dangle687") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")
const P596 := preload("res://scripts/level/posy596/posy596.gd")
const L572 := preload("res://scripts/level/lod572/lod572.gd")
const M507 := preload("res://scripts/level/metal507/metal507.gd")
const Flake := preload("res://scripts/level/flake265/flake265.gd")
const CELL := 32.0
const O732 := preload("res://scripts/level/o732/o732.gd")      # far squares are drawn together
static var _log := OS.get_cmdline_user_args().has("--dangle687-log")
static var _spike: ArrayMesh      # kept over a reload

## below84's roots, pipes and lamps, once they are in `at` (the spikes get theirs from sky171, which dresses them later)
static func dress(at: Node) -> void:
	if not ON: return
	var roots := at.get_node_or_null("UnderRoots") as MultiMeshInstance3D
	if roots: roots.multimesh.mesh = _done(_roots(), roots.multimesh.mesh, null, [[_roots(true), 0.004], [roots.multimesh.mesh, 0.02]])
	var pipes := at.get_node_or_null("UnderPipes") as MultiMeshInstance3D
	if pipes:
		pipes.multimesh.mesh = _done(_pipe(), pipes.multimesh.mesh, null, [[pipes.multimesh.mesh, 0.04]], true)
		var m := pipes.material_override as StandardMaterial3D; m.metallic = 0.25; m.roughness = 0.7
		M507.wear(m, 1.6)
		if m.albedo_texture: m.albedo_color = Color(0.7, 0.7, 0.7)      # the worn paint is paler than the bare pipe was
	var lamps := at.get_node_or_null("UnderLamps") as MultiMeshInstance3D
	if lamps: lamps.multimesh.mesh = _done(_bulb(), lamps.multimesh.mesh)
	if at.is_inside_tree(): var n := new(); n.name = "Dangle687"; at.add_child(n)

func _ready() -> void:
	if not await Flake.wait(self, 2.5): return
	for nm in ["UnderSpikes", "UnderRoots", "UnderPipes", "UnderLamps"]:
		var mmi := get_parent().get_node_or_null(nm) as MultiMeshInstance3D
		if mmi and mmi.multimesh and mmi.visible: _cut(mmi)

func _cut(mmi: MultiMeshInstance3D) -> void:
	var mm := mmi.multimesh; var cells := {}; var n := 0
	for i in mm.instance_count:
		var t := mm.get_instance_transform(i)
		if t.basis.y.length_squared() < 0.0001: continue      # hidden by chunka or vis190
		var c := Vector2i((Vector2(t.origin.x, t.origin.z) / CELL).floor()); n += 1
		if not cells.has(c): cells[c] = []
		cells[c].append([t, mm.get_instance_color(i)])
	if n == 0: return
	var parts: Array[MultiMeshInstance3D] = []
	for c: Vector2i in cells:
		var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.use_colors = true
		m.mesh = mm.mesh; m.instance_count = cells[c].size()
		for i in m.instance_count: m.set_instance_transform(i, cells[c][i][0]); m.set_instance_color(i, cells[c][i][1])
		var part := MultiMeshInstance3D.new(); part.multimesh = m; part.material_override = mmi.material_override
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; part.name = "%s_%d_%d" % [mmi.name, c.x, c.y]
		mmi.add_sibling(part); parts.append(part)
		if mmi.name == "UnderLamps":      # their wire guards, too thin to see from further off
			var g := MultiMeshInstance3D.new(); var gm := preload("res://scripts/level/f755/f755.gd").copy(m); g.multimesh = gm; gm.mesh = _caged(mm.mesh)
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.name = "UnderGuards_%d_%d" % [c.x, c.y]
			g.visibility_range_end = 70.0; mmi.add_sibling(g)
	mmi.visible = false
	var bufs: Array[PackedFloat32Array] = []
	for p in parts: bufs.append(p.multimesh.buffer)      # (just written one by one, so the engine still has it at hand)
	O732.join(parts, bufs)
	if _log: print("[dangle687] ", mmi.name, " ", n, " of ", mm.instance_count, " in ", cells.size(), " squares")

## the old mesh's box, which chunka and vis190 pick by (a mesh's own get_aabb() does not answer with a custom one)
static func box(m: Mesh) -> AABB:
	return m.custom_aabb if m is ArrayMesh and m.custom_aabb.has_volume() else m.get_aabb()

static var _cage: ArrayMesh
static func _caged(old: Mesh) -> ArrayMesh:
	if _cage == null:
		_cage = _done(_guard(), old, null, [[_guard(false), 0.012]])
		var iron := StandardMaterial3D.new(); iron.albedo_color = Color(0.2, 0.22, 0.26); iron.metallic = 0.6; iron.roughness = 0.5
		_cage.surface_set_material(0, iron)
	return _cage

static func spike(old: Mesh) -> Mesh:
	if not ON: return old
	if _spike == null: _spike = _done(_rock(), old, null, [[_rock(1), 0.006], [_rock(2), 0.02], [old, 0.05]])
	return _spike

## `st` as a mesh with far versions, answering with the old mesh's box. `plain` holds far versions made by hand, or the
## old mesh itself, each used once so many metres are under a pixel (Godot finds none for the rock and the roots); with
## `both` they come on top of the ones Godot finds.
static func _done(st: SurfaceTool, old: Mesh, more: SurfaceTool = null, plain := [], both := false) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s: SurfaceTool in ([st, more] if more else [st]):
		s.index(); s.generate_tangents(); var a := s.commit_to_arrays()
		var far := {}
		if plain.is_empty() or both: far = L572.lods(a)
		for p in plain:
			var b: Array
			if p[0] is Mesh: b = _filled(p[0])
			else: p[0].index(); p[0].generate_tangents(); b = p[0].commit_to_arrays()
			var ids := PackedInt32Array(); var at: int = a[Mesh.ARRAY_VERTEX].size()
			for i: int in b[Mesh.ARRAY_INDEX]: ids.append(i + at)
			for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV]: a[k] += b[k]
			for e in far.keys(): if e >= p[1]: far.erase(e)
			far[p[1]] = ids
		# corners painted white: without them the places' own colours came out paler in Forward+
		var white := PackedColorArray(); white.resize(a[Mesh.ARRAY_VERTEX].size()); white.fill(Color.WHITE); a[Mesh.ARRAY_COLOR] = white
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], far)
	out.custom_aabb = old.get_aabb()
	return out

## the old mesh's corners, with whatever it had none of filled in
static func _filled(m: Mesh) -> Array:
	var b := m.surface_get_arrays(0); var n: int = b[Mesh.ARRAY_VERTEX].size()
	if b[Mesh.ARRAY_INDEX] == null: b[Mesh.ARRAY_INDEX] = PackedInt32Array(range(n))
	if b[Mesh.ARRAY_TEX_UV] == null: var uv := PackedVector2Array(); uv.resize(n); b[Mesh.ARRAY_TEX_UV] = uv
	if b[Mesh.ARRAY_TANGENT] == null:
		var t := PackedFloat32Array(); t.resize(n * 4)
		for i in n:
			var x: Vector3 = Vector3.UP.cross(b[Mesh.ARRAY_NORMAL][i]); x = x.normalized() if x.length() > 0.01 else Vector3.RIGHT
			t[i * 4] = x.x; t[i * 4 + 1] = x.y; t[i * 4 + 2] = x.z; t[i * 4 + 3] = 1.0
		b[Mesh.ARRAY_TANGENT] = t
	return b

## One tooth of rock, 1 high and 0.5 wide at the top: beds that stand out in turn, broken along flat faces.
static func _tooth(st: SurfaceTool, xf: Transform3D, seed_: int, sides: int, rows: int) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_
	var beds := []; var y := 0.0
	while y < 1.0:      # each bed: where it ends, how far it stands out, its own broken faces
		var faces := []; var turn := rng.randf() * TAU
		for i in 7: faces.append([turn + TAU * (i + rng.randf_range(-0.28, 0.28)) / 7.0, rng.randf_range(0.8, 1.02)])
		y += rng.randf_range(0.07, 0.17); beds.append([y, rng.randf_range(0.86, 1.1), faces])
	var lean := Vector2(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.12, 0.12))
	var ys := [0.0]; var last := 0.0      # rows sit just above and below each joint, so the ledges are sharp
	for b in beds:
		var to := minf(b[0], 1.0); var n := maxi(1, int(round((to - last) * rows)))
		for i in n: ys.append(lerpf(last, to, float(i + 1) / n) - (0.012 if i == n - 1 and to < 1.0 else 0.0))
		if to < 1.0: ys.append(to + 0.004)
		last = to
	var pts := []
	for t: float in ys:
		var b: Array = beds[0]
		for q in beds: b = q; if t < q[0]: break
		var r0: float = 0.5 * pow(1.0 - t, 0.72) * (1.0 if t < 0.02 else b[1]); var ring := []
		for k in sides:
			var a := TAU * k / sides; var r := 1.0
			for f in b[2]:
				var c := cos(a - f[0]); if c > 0.05: r = minf(r, f[1] * 0.92 / c)
			r = clampf(r, 0.7, 1.12) * maxf(r0, 0.006)
			ring.append(Vector3(cos(a) * r + lean.x * t * t, 0.5 - t, sin(a) * r + lean.y * t * t))
		pts.append(ring)
	var one := J535._tool()
	for j in pts.size() - 1:
		for k in sides:
			var a: Vector3 = pts[j][k]; var b: Vector3 = pts[j][(k + 1) % sides]; var c: Vector3 = pts[j + 1][k]; var d: Vector3 = pts[j + 1][(k + 1) % sides]
			for tri in [[a, c, b], [b, c, d]]:
				if (tri[1] - tri[0]).cross(tri[2] - tri[0]).length_squared() < 1e-14: continue
				for v: Vector3 in tri: one.set_uv(Vector2(float(k) / sides, float(j) / pts.size())); one.set_smooth_group(j); one.add_vertex(v)
	one.generate_normals(); one.index()
	st.append_from(one.commit(), 0, xf)

## `far` 1 and 2 are the simpler versions for further off.
static func _rock(far := 0) -> SurfaceTool:
	var st := J535._tool()
	_tooth(st, Transform3D.IDENTITY, 687, [26, 12, 9][far], 1 if far else 20)
	for t in [[0.36, 0.5, 0.42, 1, 0.2], [2.5, 0.42, 0.6, 2, 0.24], [4.4, 0.46, 0.33, 3, 0.18]]:      # where round it, how wide, how long
		if far == 2 and t[3] == 1: continue
		_tooth(st, Transform3D(Basis.from_scale(Vector3(t[1], t[2], t[1])), Vector3(cos(t[0]) * t[4] * 1.5, 0.5 - t[2] * 0.5, sin(t[0]) * t[4] * 1.5)), 687 + t[3], [16, 6, 4][far], 1 if far else 14)
	return st

## Three roots twined round each other, thinning out at different heights, with short rootlets.
static func _roots(far := false) -> SurfaceTool:
	var s := P596.Parts.new(1, 687)
	for k in 3:
		var pts := []; var rad := []; var n := 11 if far else 21; var to: float = [1.0, 0.82, 0.66][k]; var ph := TAU * k / 3.0
		for i in n:
			var t := float(i) / (n - 1); var a := ph + t * to * 9.0; var r := 0.05 * (1.0 - 0.2 * t) + 0.025 * sin(t * 19.0 + k * 1.7)
			pts.append(Vector3(cos(a) * r, 0.5 - t * to, sin(a) * r)); rad.append(lerpf(0.034, 0.005, pow(t, 0.8)) * (1.0 + 0.18 * sin(t * 23.0 + k * 2.0)))
		s.stem(0, pts, rad, 3 if far else 6)
		if far: continue
		for i in range(4, n, 4):
			var a := s.rng.randf() * TAU; var o := Vector3(cos(a), 0, sin(a)); var p: Vector3 = pts[i]
			s.stem(0, [p, p + o * 0.06 - Vector3(0, 0.012, 0), p + o * 0.1 - Vector3(0, 0.035, 0), p + o * 0.12 - Vector3(0, 0.065, 0)], [0.009, 0.007, 0.005, 0.002], 4)
	return s.solid[0]

## The pipe, 1 high (its places stretch it to 1.2 to 3.4 m): two sleeves and a lip round its open end.
static func _pipe() -> SurfaceTool:
	var st := J535._tool(); var line := [Vector2(0, 0.5), Vector2(0.16, 0.5)]
	for y: float in [0.08, -0.3]:
		for p: Vector2 in [Vector2(0.16, 0.034), Vector2(0.188, 0.028), Vector2(0.194, 0.02), Vector2(0.194, -0.02), Vector2(0.188, -0.028), Vector2(0.16, -0.034)]: line.append(p + Vector2(0, y))
	line.append_array([Vector2(0.16, -0.455), Vector2(0.186, -0.462), Vector2(0.19, -0.475), Vector2(0.186, -0.49), Vector2(0.172, -0.5), Vector2(0, -0.5)])
	J535._put(st, P596._lathe(line)); return st

## The bulb: as big and as bright as the bead was.
static func _bulb() -> SurfaceTool:
	var st := J535._tool()
	J535._put(st, P596._lathe([Vector2(0, 0.1), Vector2(0.09, 0.1), Vector2(0.11, 0.07), Vector2(0.165, 0.035), Vector2(0.196, -0.015), Vector2(0.2, -0.06), Vector2(0.182, -0.115), Vector2(0.138, -0.165), Vector2(0.077, -0.197), Vector2(0, -0.208)]))
	return st

## The socket it sits in, and a guard of six wires and two rings (thin, or they would eat the lamp's glow; not there at
## all once a wire is under a pixel).
static func _guard(wires := true) -> SurfaceTool:
	var s := P596.Parts.new(1, 1); var st: SurfaceTool = s.solid[0]
	if not wires: s.stem(0, [Vector3(0, 0.2, 0), Vector3(0, 0.12, 0), Vector3(0, 0.085, 0), Vector3(0, 0.068, 0)], [0.145, 0.145, 0.212, 0.212], 10); return st
	J535._put(st, P596._lathe([Vector2(0, 0.2), Vector2(0.14, 0.2), Vector2(0.15, 0.19), Vector2(0.15, 0.13), Vector2(0.135, 0.12), Vector2(0.135, 0.1), Vector2(0.215, 0.085), Vector2(0.22, 0.075), Vector2(0.215, 0.065), Vector2(0.1, 0.075), Vector2(0, 0.075)]))
	for i in 6:
		var a := TAU * i / 6.0; var o := Vector3(cos(a), 0, sin(a)); var pts := []
		for q: Vector2 in [Vector2(0.205, 0.075), Vector2(0.215, 0.0), Vector2(0.215, -0.08), Vector2(0.19, -0.16), Vector2(0.12, -0.215), Vector2(0.0, -0.235)]: pts.append(o * q.x + Vector3(0, q.y, 0))
		s.stem(0, pts, [0.006, 0.006, 0.006, 0.006, 0.006, 0.006], 5)
	for q: Vector2 in [Vector2(0.216, -0.04), Vector2(0.168, -0.182)]:
		var pts := []; var rad := []
		for i in 17: var a := TAU * i / 16.0; pts.append(Vector3(cos(a) * q.x, q.y, sin(a) * q.x)); rad.append(0.006)
		s.stem(0, pts, rad, 4)
	return st
