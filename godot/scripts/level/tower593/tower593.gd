extends RefCounted
## tower593: the cableway towers, their support pylons and the girder bridges (models/routes) hold up close. PC only; `--no-tower593` = off.
## Their legs and braces were eight-sided sticks and their beams plain blocks. The kit loader (routes/routes_look.gd kit)
## hands each model over once, and every separate piece in it is looked at:
##   rod    an eight-sided stick becomes a round tube of the same ends and width; legs get a foot ring and sleeves
##   stick  a long squarish block becomes a rolled H or channel (truss586's sections)
## Wheels, lamps, signs, plates and marks are left alone. No colliders here.
const T586 := preload("res://scripts/level/truss586/truss586.gd")
const P532 := preload("res://scripts/level/plot532/plot532.gd")
const MODELS := ["rt_cable_tower", "rt_cable_pylon", "rt_girder_bay"]
static var ON: bool = not OS.get_cmdline_user_args().has("--no-tower593") and preload("res://scripts/device.gd").tier() == "pc"
static var stats := {}

static func dress(path: String, am: ArrayMesh, models := MODELS, pitch := 1.6) -> ArrayMesh:
	var nm := path.get_file().get_basename()
	if not ON or am == null or not models.has(nm): return am
	var out := ArrayMesh.new(); var done := 0
	for s in am.get_surface_count():
		var a := am.surface_get_arrays(s); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		var k := P532.Kit532.new(); var keep := PackedInt32Array()
		for l: Array in _pieces(v, ix):
			var tris := PackedInt32Array(l)
			var b := _stick(v, tris)
			if b.is_empty() and _rod(k, v, tris, pitch): done += 1; continue
			if b.is_empty(): keep.append_array(tris); continue
			_put(k, b[0], b[1]); done += 1
		if k.p.has("a"):
			var base := v.size(); var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var kv: PackedVector3Array = k.p["a"]; var ki: PackedInt32Array = k.ix["a"]
			for i in ki: keep.append(base + i)
			v.append_array(kv); n.append_array(k.n["a"])
			var b := []; b.resize(Mesh.ARRAY_MAX); b[Mesh.ARRAY_VERTEX] = v; b[Mesh.ARRAY_NORMAL] = n; b[Mesh.ARRAY_INDEX] = keep
			for c in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR]:
				if a[c] == null: continue
				var x = a[c]; x.resize(v.size())
				if c == Mesh.ARRAY_COLOR:
					for i in kv.size(): x[base + i] = Color.WHITE
				b[c] = x
			a = b
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); out.surface_set_material(s, am.surface_get_material(s))
	stats[nm] = done
	return out if done > 0 else am

## the triangles of each separate piece (corners at the same spot belong together)
static func _pieces(v: PackedVector3Array, ix: PackedInt32Array) -> Array:
	var up: Array[int] = []; var at := {}; var id := PackedInt32Array(); id.resize(v.size())
	for i in v.size():
		var key := Vector3i((v[i] * 5000.0).round())
		if not at.has(key): at[key] = up.size(); up.append(up.size())
		id[i] = at[key]
	var root := func(i: int) -> int:
		while up[i] != i: up[i] = up[up[i]]; i = up[i]
		return i
	for t in range(0, ix.size(), 3):
		var r: int = root.call(id[ix[t]])
		for j in [1, 2]:
			var q: int = root.call(id[ix[t + j]])
			if q != r: up[q] = r
	var by := {}
	for t in range(0, ix.size(), 3):
		var r: int = root.call(id[ix[t]])
		if not by.has(r): by[r] = []
		for j in 3: (by[r] as Array).append(ix[t + j])
	return by.values()

## [transform of a unit box, section] for a long squarish block, else []
static func _stick(v: PackedVector3Array, tris: PackedInt32Array) -> Array:
	var faces := {}; var vol := 0.0
	var o := v[tris[0]]
	for t in range(0, tris.size(), 3):
		var a := v[tris[t]]; var b := v[tris[t + 1]]; var c := v[tris[t + 2]]
		var cr := (b - a).cross(c - a); vol += (a - o).dot(cr) / 6.0
		if cr.length() < 1e-9: continue
		var n := cr.normalized()
		if n[n.abs().max_axis_index()] < 0: n = -n
		var key := Vector3i((n * 50.0).round())
		if not faces.has(key): faces[key] = [0.0, n]
		faces[key][0] += cr.length()
	var l := faces.values(); l.sort_custom(func(x, y): return x[0] > y[0])
	if l.is_empty(): return []
	var ax: Array[Vector3] = [l[0][1]]
	for f in l:
		if absf((f[1] as Vector3).dot(ax[0])) < 0.05: ax.append((f[1] - ax[0] * (f[1] as Vector3).dot(ax[0])).normalized()); break
	if ax.size() < 2: return []
	ax.append(ax[0].cross(ax[1]))
	var lo := Vector3.INF; var hi := -Vector3.INF
	for i in tris:
		var q := Vector3(v[i].dot(ax[0]), v[i].dot(ax[1]), v[i].dot(ax[2])); lo = lo.min(q); hi = hi.max(q)
	var sz := hi - lo; var y := sz.max_axis_index(); var x := (y + 1) % 3; var z := (y + 2) % 3
	var w := maxf(sz[x], sz[z]); var thin := minf(sz[x], sz[z])
	if thin < 0.07 or thin > 0.32 or w > thin * 2.2 or sz[y] < w * 4.0 or absf(vol) < sz.x * sz.y * sz.z * 0.9: return []
	var mid := (lo + hi) * 0.5
	var c := ax[0] * mid.x + ax[1] * mid.y + ax[2] * mid.z
	if sz[z] > sz[x]: var h := x; x = z; z = h      # the web runs along the wider side
	var bz := ax[x].cross(ax[y])
	return [Transform3D(Basis(ax[x] * sz[x], ax[y] * sz[y], bz * sz[z]), c), "h" if thin > 0.15 else "c"]

## an eight-sided stick with flat ends (28 triangles), straight or tapered: put its round tube into `k`
static func _rod(k, v: PackedVector3Array, tris: PackedInt32Array, pitch := 1.6) -> bool:
	if tris.size() != 28 * 3: return false
	var a := v[tris[0]]; var b := a
	for _i in 2:      # the two points furthest apart lie on opposite ends
		for i in tris:
			if v[i].distance_squared_to(a) > b.distance_squared_to(a): b = v[i]
		var h := a; a = b; b = h
	var ax := (b - a).normalized(); var mid := (a + b) * 0.5; var ends := [{}, {}]
	for i in tris: ends[int((v[i] - mid).dot(ax) > 0.0)][Vector3i((v[i] * 5000.0).round())] = v[i]
	if ends[0].size() != 8 or ends[1].size() != 8: return false
	var c: Array[Vector3] = []; var r: Array[float] = []
	for e in ends:
		var m := Vector3.ZERO
		for q in e.values(): m += q / 8.0
		var far := 0.0; var near := INF
		for q in e.values(): far = maxf(far, m.distance_to(q)); near = minf(near, m.distance_to(q))
		if far > near * 1.05: return false
		c.append(m); r.append(far)
	var len := c[0].distance_to(c[1])
	if len < maxf(r[0], r[1]) * 6.0: return false
	if c[0].y > c[1].y: c.reverse(); r.reverse()
	var up := (c[1] - c[0]) / len; var h := len / 2.0; var w := maxf(r[0], r[1])
	var prof := [[0.0, -h], [r[0], -h]]
	if len > 3.0 and w > 0.07:
		prof = [[0.0, -h], [w * 1.75, -h], [w * 1.75, -h + 0.03], [w * 1.2, -h + 0.045], [r[0], -h + 0.16]]
		for i in range(1, int(len / pitch)):      # sleeves where the lengths of tube join
			var u := float(i) / int(len / pitch); var q := lerpf(r[0], r[1], u); var y := lerpf(-h, h, u)
			prof.append_array([[q, y - 0.07], [q * 1.12, y - 0.06], [q * 1.12, y + 0.06], [q, y + 0.07]])
	prof.append_array([[r[1], h], [0.0, h]])
	k.turn("a", prof, Transform3D(Basis(Quaternion(Vector3.UP, up)), (c[0] + c[1]) * 0.5), 20 if w > 0.07 else 12)
	return true

static func _put(k, t: Transform3D, kind: String) -> void:
	var m := T586._mesh(kind); var a := m.surface_get_arrays(0); var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	if not k.p.has("a"): k.p["a"] = PackedVector3Array(); k.n["a"] = PackedVector3Array(); k.ix["a"] = PackedInt32Array()
	var base: int = k.p["a"].size(); var nb := t.basis.inverse().transposed()
	var pv: PackedVector3Array = k.p["a"]; var pn: PackedVector3Array = k.n["a"]; var pi: PackedInt32Array = k.ix["a"]
	for i in vs.size(): pv.append(t * vs[i]); pn.append((nb * ns[i]).normalized())
	for i: int in a[Mesh.ARRAY_INDEX]: pi.append(base + i)
	k.p["a"] = pv; k.n["a"] = pn; k.ix["a"] = pi
