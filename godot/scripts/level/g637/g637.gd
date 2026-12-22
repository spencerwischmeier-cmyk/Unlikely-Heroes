extends RefCounted
## g637: the viaduct's and the Lantern Bridge's stonework up close (PC only; `--no-g637` = as before).
## Every stone part of the routes' kit wore one world-wide picture of a brick wall: its joints ran across arch stones, copings, posts
## and buttresses wherever they fell. Now each part is cut as a mason would: walls in courses, copings and string courses in
## lengths, arch stones and posts one stone each, with worn edges, chips and mortar (shaders/g637_stone.gdshader).
## The parts are found in the kit's own meshes and marked: same places, colours, surfaces and colliders. Only the arch stones change shape.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g637") and Device.tier() == "pc" and not Device.lite()
static var LOG: bool = OS.get_cmdline_user_args().has("--g637-log")

## routes_look's stone material `old`, dressed
static func stone(old: ShaderMaterial) -> ShaderMaterial:
	if not ON: return old
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/g637_stone.gdshader")
	for p in ["albedo_tex", "tint", "tex_scale", "rough_v", "moss", "grime"]: m.set_shader_parameter(p, old.get_shader_parameter(p))
	return m

## routes_look.kit(): the kit's mesh with its stone surfaces marked (a new mesh, or the same one if it has no stone)
static func shape(path: String, old: ArrayMesh) -> ArrayMesh:
	if not ON or old == null: return old
	var t0 := Time.get_ticks_usec(); var any := false; var parts := 0
	for s in old.get_surface_count(): any = any or _is_stone(old.surface_get_material(s))
	if not any: return old
	var out := ArrayMesh.new()
	for s in old.get_surface_count():
		var a := old.surface_get_arrays(s)
		if _is_stone(old.surface_get_material(s)): parts += _mark(a, s, path.get_file() == "rt_arch.glb")
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(s, old.surface_get_material(s)); out.surface_set_name(s, old.surface_get_name(s))
	# draw506 joins a kit's shadows from the corners it was given, which are the same ones
	var D = load("res://scripts/level/draw506/draw506.gd")
	if D._kept.has(old): D._kept[out] = D._kept[old]; D._kept.erase(old)
	if LOG: print("[g637] %s: %d parts, %.1f ms" % [path.get_file(), parts, (Time.get_ticks_usec() - t0) / 1000.0])
	return out

static func _is_stone(m: Material) -> bool:
	return m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.resource_path.ends_with("g637_stone.gdshader")

## finds the separate blocks of a surface and writes into its UV, UV2 and COLOR where each corner is in its block, and what the block is
static func _mark(a: Array, seed_: int, arch := false) -> int:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
	# corners at one place belong together
	var at := {}; var up := PackedInt32Array(); up.resize(v.size())
	for i in v.size():
		var k := Vector3i((v[i] * 2000.0).round())
		if not at.has(k): at[k] = i
		up[i] = at[k]
	for t in range(0, ix.size(), 3):
		var r := up[ix[t]]
		while up[r] != r: r = up[r]
		for j in 2:
			var q := up[ix[t + 1 + j]]
			while up[q] != q: q = up[q]
			up[q] = r
	for i in v.size():
		var r := up[i]
		while up[r] != r: r = up[r]
		up[i] = r
	var blocks := {}      # root corner -> [corners, triangles]
	for i in v.size():
		var r := up[i]
		if not blocks.has(r): blocks[r] = [PackedInt32Array(), PackedInt32Array()]
		blocks[r][0].append(i)
	for t in range(0, ix.size(), 3): blocks[up[ix[t]]][1].append(t)
	var uv := PackedVector2Array(); uv.resize(v.size()); var uv2 := PackedVector2Array(); uv2.resize(v.size()); var col := PackedColorArray(); col.resize(v.size())
	for r in blocks:
		# its axes: the way its largest face looks, then the largest one square to that
		var face := {}
		for t: int in blocks[r][1]:
			var c := (v[ix[t + 1]] - v[ix[t]]).cross(v[ix[t + 2]] - v[ix[t]]); var n := c.normalized()
			if n.x + n.y * 0.01 + n.z * 0.0001 < 0.0: n = -n
			var k := Vector3i((n * 50.0).round())
			if not face.has(k): face[k] = [n, 0.0]
			face[k][1] += c.length()
		var x := Vector3.RIGHT; var best := 0.0
		for k in face: if face[k][1] > best: best = face[k][1]; x = face[k][0]
		var y := Vector3.ZERO; best = 0.0
		for k in face: if absf((face[k][0] as Vector3).dot(x)) < 0.05 and face[k][1] > best: best = face[k][1]; y = face[k][0]
		if y == Vector3.ZERO: y = x.cross(Vector3.UP if absf(x.y) < 0.9 else Vector3.RIGHT).normalized()
		y = (y - x * x.dot(y)).normalized(); var z := x.cross(y)
		var lo := Vector3.INF; var hi := -Vector3.INF
		for i: int in blocks[r][0]:
			var p := Vector3(v[i].dot(x), v[i].dot(y), v[i].dot(z)); lo = lo.min(p); hi = hi.max(p)
		var c := (lo + hi) * 0.5; var h := ((hi - lo) * 0.5).max(Vector3.ONE * 0.001)
		var sorted := [h.x, h.y, h.z]; sorted.sort()
		var tall := absf(x.y) * h.x + absf(y.y) * h.y + absf(z.y) * h.z      # half its height
		var kind := 0.0
		if sorted[1] > 0.45 and sorted[2] > 1.0 and tall > 0.4: kind = 2.0
		elif sorted[2] > 0.75: kind = 1.0
		var mid := x * c.x + y * c.y + z * c.z
		kind += fposmod(sin(mid.dot(Vector3(12.99, 78.23, 37.7)) + seed_) * 43758.5, 1.0) * 0.9
		var size := Color(sqrt(h.x / 18.0), sqrt(h.y / 18.0), sqrt(h.z / 18.0))
		for i: int in blocks[r][0]:
			var p: Vector3 = (Vector3(v[i].dot(x), v[i].dot(y), v[i].dot(z)) - c) / h
			uv[i] = Vector2(p.x, p.y); uv2[i] = Vector2(p.z, kind); col[i] = size
		if arch and blocks[r][0].size() < 40 and absf(Vector2(mid.y + 8.0, mid.z).length() - 4.2) < 0.15: _wedge(v, blocks[r][0], mid)
	if arch: a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = uv2; a[Mesh.ARRAY_COLOR] = col
	return blocks.size()

## an arch stone was a plain block, with a gap like a wedge to the next one: its sides now lean to the arch's middle (y -8, one each
## 12 degrees), a finger's width from its neighbours
static func _wedge(v: PackedVector3Array, c: PackedInt32Array, mid: Vector3) -> void:
	var out := Vector2(mid.y + 8.0, mid.z).normalized(); var along := Vector2(-out.y, out.x); var half := 0.0
	for i in c: half = maxf(half, absf(Vector2(v[i].y + 8.0, v[i].z).dot(along)))
	for i in c:
		var p := Vector2(v[i].y + 8.0, v[i].z); var r := p.dot(out)
		p = out * r + along * p.dot(along) / half * (r * tan(PI / 30.0) - 0.012)
		v[i].y = p.x - 8.0; v[i].z = p.y

## the stones left hanging at the broken span: a cut block with its corners broken off, in place of a cube
static func rubble(box: Mesh) -> Mesh:
	if not ON: return box
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)
	var n := 5      # a lattice on the cube, pushed in by a fixed noise, more at the corners
	for f in 6:
		var o := Vector3.ZERO; o[f / 2] = 1.0 if f % 2 == 0 else -1.0
		var u := Vector3.ZERO; u[(f / 2 + 1) % 3] = 1.0; var w := o.cross(u)
		for i in n:
			for j in n:
				var q := []
				for c in [[0, 0], [1, 0], [1, 1], [0, 1]]:
					var p: Vector3 = (o + u * (2.0 * (i + c[0]) / n - 1.0) + w * (2.0 * (j + c[1]) / n - 1.0)) * 0.5
					var e := 0.0      # how near an edge or corner
					for d in 3: e += 1.0 if absf(p[d]) > 0.49 else 0.0
					var k := Vector3i((p * 10.0).round()); var r := fposmod(sin(k.x * 12.99 + k.y * 78.23 + k.z * 37.7) * 43758.5, 1.0)
					q.append(p * (1.0 - r * [0.0, 0.03, 0.1, 0.24][int(e)]))
				for k: int in [0, 2, 1, 0, 3, 2]: st.add_vertex(q[k])
	st.generate_normals()
	return st.commit()
