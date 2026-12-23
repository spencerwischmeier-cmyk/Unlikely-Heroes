extends RefCounted
## o894: the corners of the engine's own round shapes, worked out here from their settings, the same as the engine's to the last corner
## (`--o894-check` compares every one in the level). Reading a mesh back from the graphics card would stop the frame until it is idle.

## The engine never gives these shapes lighter versions, and o834's pass left them out, so each was drawn in full at any distance.
## o834_late.gd makes the versions now (its rules, its worker threads) and writes them into the shape's own place on the card: the mesh object,
## its settings and its nodes stay as they are. A script that changes a setting later gets the engine's full shape back.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o894")
static var CHECK: bool = OS.get_cmdline_user_args().has("--o894-check")

## what a SphereMesh, CylinderMesh or TorusMesh is made from; [] = left as it is
static func recipe(m: Mesh) -> Array:
	if not m is PrimitiveMesh or m.flip_faces or m.add_uv2: return []
	if m is SphereMesh: return [0, m.radius, m.height, m.radial_segments, m.rings, m.is_hemisphere]
	if m is CylinderMesh: return [1, m.top_radius, m.bottom_radius, m.height, m.radial_segments, m.rings, m.cap_top, m.cap_bottom]
	if m is TorusMesh: return [2, m.inner_radius, m.outer_radius, m.rings, m.ring_segments]
	return []

## how many triangles a recipe makes
static func count(r: Array) -> int:
	match r[0]:
		0: return r[3] * (r[4] + 1) * 2
		1: return r[4] * (r[5] + 1) * 2 + (r[4] if r[6] and r[1] > 0.0 else 0) + (r[4] if r[7] and r[2] > 0.0 else 0)
	return r[3] * r[4] * 2

static func make(r: Array) -> Array:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var t := PackedFloat32Array(); var u := PackedVector2Array(); var ix := PackedInt32Array()
	match r[0]:
		0: _sphere(r, v, n, t, u, ix)
		1: _cylinder(r, v, n, t, u, ix)
		2: _torus(r, v, n, t, u, ix)
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_TANGENT] = t; a[Mesh.ARRAY_TEX_UV] = u; a[Mesh.ARRAY_INDEX] = ix
	return a

## the job's shape with its versions into the mesh's own place on the card
static func fill(m: PrimitiveMesh, j: Dictionary) -> void:
	if CHECK: _same(m, j.arrs[0])
	var r := m.get_rid()
	RenderingServer.mesh_clear(r)
	RenderingServer.mesh_add_surface_from_arrays(r, RenderingServer.PRIMITIVE_TRIANGLES, j.arrs[0], [], j.lods[0], 0)
	RenderingServer.mesh_surface_set_material(r, 0, m.material.get_rid() if m.material else RID())

## `--o894-check`: the furthest corner from the engine's own
static func _same(m: PrimitiveMesh, a: Array) -> void:
	var b := m.surface_get_arrays(0); var w := 0.0
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV]:
		if a[k].size() != b[k].size(): w = INF; break
		for i in a[k].size(): w = maxf(w, (a[k][i] - b[k][i]).length())
	print("[o894] check %s: %s, %d triangles, furthest %.5f" % [m.get_class(), "same" if w < 0.001 and a[Mesh.ARRAY_INDEX] == b[Mesh.ARRAY_INDEX] else "DIFFERS", a[Mesh.ARRAY_INDEX].size() / 3, w])

static func _quads(ix: PackedInt32Array, rows: int, cols: int) -> void:
	for j in range(1, rows + 1):
		var a := (j - 1) * (cols + 1); var b := j * (cols + 1)
		for i in range(1, cols + 1): ix.append_array([a + i - 1, a + i, b + i - 1, a + i, b + i, b + i - 1])

static func _sphere(r: Array, v: PackedVector3Array, n: PackedVector3Array, t: PackedFloat32Array, u: PackedVector2Array, ix: PackedInt32Array) -> void:
	var rad: float = r[1]; var seg: int = r[3]; var rings: int = r[4]; var half: bool = r[5]
	var s: float = r[2] / rad * (1.0 if half else 0.5)
	for j in rings + 2:
		var k := float(j) / (rings + 1); var w := sin(PI * k); var y := cos(PI * k)
		for i in seg + 1:
			var q := float(i) / seg; var x := sin(q * TAU); var z := cos(q * TAU)
			if half and y < 0.0: v.append(Vector3(x * rad * w, 0, z * rad * w)); n.append(Vector3.DOWN)
			else: v.append(Vector3(x * w, y * s, z * w) * rad); n.append(Vector3(x * w * s, y, z * w * s).normalized())
			t.append_array([z, 0.0, -x, 1.0]); u.append(Vector2(q, k))
	_quads(ix, rings + 1, seg)

static func _cylinder(r: Array, v: PackedVector3Array, n: PackedVector3Array, t: PackedFloat32Array, u: PackedVector2Array, ix: PackedInt32Array) -> void:
	var top: float = r[1]; var low: float = r[2]; var h: float = r[3]; var seg: int = r[4]; var rings: int = r[5]; var ny := (low - top) / h
	for j in rings + 2:
		var k := float(j) / (rings + 1); var rad := top + (low - top) * k
		for i in seg + 1:
			var q := float(i) / seg; var x := sin(q * TAU); var z := cos(q * TAU)
			v.append(Vector3(x * rad, h * 0.5 - h * k, z * rad)); n.append(Vector3(x, ny, z).normalized())
			t.append_array([z, 0.0, -x, 1.0]); u.append(Vector2(q, k * 0.5))
	_quads(ix, rings + 1, seg)
	for e in 2:
		var rad: float = [top, low][e]
		if not r[6 + e] or rad <= 0.0: continue
		var y := h * (0.5 - e); var c := v.size()
		v.append(Vector3(0, y, 0)); n.append(Vector3(0, 1 - 2 * e, 0)); t.append_array([1.0, 0.0, 0.0, 1.0]); u.append(Vector2(0.25 + 0.5 * e, 0.75))
		for i in seg + 1:
			var q := float(i) / seg; var x := sin(q * TAU); var z := cos(q * TAU)
			v.append(Vector3(x * rad, y, z * rad)); n.append(Vector3(0, 1 - 2 * e, 0)); t.append_array([1.0, 0.0, 0.0, 1.0])
			u.append(Vector2((x + 1.0) * 0.25, 0.5 + (z + 1.0) * 0.25) if e == 0 else Vector2(0.5 + (x + 1.0) * 0.25, 1.0 - (z + 1.0) * 0.25))
			if i > 0: ix.append_array([c, c + i + 1, c + i] if e == 0 else [c, c + i, c + i + 1])

static func _torus(r: Array, v: PackedVector3Array, n: PackedVector3Array, t: PackedFloat32Array, u: PackedVector2Array, ix: PackedInt32Array) -> void:
	var a: float = minf(r[1], r[2]); var rad: float = absf(r[2] - r[1]) * 0.5; var rings: int = r[3]; var seg: int = r[4]
	for i in rings + 1:
		var q := float(i) / rings; var g := Vector2(0, -1) if i == rings else Vector2(-sin(q * TAU), -cos(q * TAU))
		for j in seg + 1:
			var k := float(j) / seg; var h := Vector2(-1, 0) if j == seg else Vector2(-cos(k * TAU), sin(k * TAU)); var p := h * rad + Vector2(a + rad, 0)
			v.append(Vector3(g.x * p.x, p.y, g.y * p.x)); n.append(Vector3(g.x * h.x, h.y, g.y * h.x)); t.append_array([g.y, 0.0, -g.x, 1.0]); u.append(Vector2(q, k))
			if i > 0 and j > 0:
				var o := (i - 1) * (seg + 1); var b := i * (seg + 1)
				ix.append_array([b + j - 1, o + j, o + j - 1, b + j - 1, b + j, o + j])
