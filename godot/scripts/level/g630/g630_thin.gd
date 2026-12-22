extends RefCounted
## g630: finds the thin rods welded into a joined mesh and notes for each of their corners the way out from the rod's
## middle and half its thickness (CUSTOM0, read by g630_thin.gdshaderinc). Touches plain arrays only, so it can run on a worker.
const R_MIN := 0.0095      # thinner than 19 mm (lantern hoops, trim) flickered more when widened: gate at 30 m 0.91 against 1.29
const R_MAX := 0.075       # half of aa280's 15 cm
const LIGHT := 0.15        # metres (one cell): the cage round a lamp's glass is left alone, or widening it would dim the lamp
const LONG := 16.0         # at least this many half-thicknesses long (8 times as long as thick)

## [CUSTOM0 as half floats, corners on thin rods, area of the thin rods, area of everything]; [] = no thin rod in it.
## glow: cells() of the prop's glowing surfaces
static func find(v: PackedVector3Array, ix: PackedInt32Array, glow := {}) -> Array:
	var id := PackedInt32Array(); id.resize(v.size())      # corners at the same spot are one point
	var seen := {}; var pts := PackedVector3Array()
	for i in v.size():
		var key := Vector3i((v[i] * 10000.0).round())
		var k: int = seen.get(key, -1)
		if k < 0: k = pts.size(); seen[key] = k; pts.append(v[i])
		id[i] = k
	var up := PackedInt32Array(range(pts.size()))
	for t in range(0, ix.size(), 3):
		var a := id[ix[t]]
		while up[a] != a: up[a] = up[up[a]]; a = up[a]
		for j in [1, 2]:
			var b := id[ix[t + j]]
			while up[b] != b: up[b] = up[up[b]]; b = up[b]
			up[b] = a
	var by := {}      # piece -> its triangles
	for t in range(0, ix.size(), 3):
		var a := id[ix[t]]
		while up[a] != a: a = up[a]
		if not by.has(a): by[a] = PackedInt32Array()
		by[a].append(t)
	var way := PackedVector3Array(); way.resize(pts.size()); var half := PackedFloat32Array(); half.resize(pts.size())
	var thin := 0.0; var all := 0.0
	for ts: PackedInt32Array in by.values():
		var o := pts[id[ix[ts[0]]]]; var area := 0.0; var vol := 0.0; var open := {}
		for t in ts:
			var q := [id[ix[t]], id[ix[t + 1]], id[ix[t + 2]]]
			var a := pts[q[0]] - o; var b := pts[q[1]] - o; var c := pts[q[2]] - o
			area += (b - a).cross(c - a).length() * 0.5; vol += a.dot(b.cross(c)) / 6.0
			for j in 3:
				var e := Vector2i(q[j], q[(j + 1) % 3])
				if not open.erase(Vector2i(e.y, e.x)): open[e] = true
		all += area
		if area < 1e-8: continue
		vol += _caps(open, pts, o)
		var r := 2.0 * absf(vol) / area      # a rod's volume over its skin is half its radius
		if r < R_MIN or r > R_MAX or area < TAU * r * r * LONG: continue
		if not glow.is_empty() and _by_light(ts, ix, v, glow): continue
		thin += area
		for t in ts:
			var n := Vector3.ZERO; var q := [id[ix[t]], id[ix[t + 1]], id[ix[t + 2]]]
			n = (pts[q[2]] - pts[q[0]]).cross(pts[q[1]] - pts[q[0]]).normalized()      # Godot's front faces run clockwise
			for j in 3:
				var p := pts[q[j]]
				way[q[j]] += n * (pts[q[(j + 1) % 3]] - p).angle_to(pts[q[(j + 2) % 3]] - p); half[q[j]] = r
	if thin <= 0.0: return []
	var least := PackedFloat32Array(); least.resize(pts.size()); least.fill(1.0)
	for i in pts.size(): way[i] = way[i].normalized()
	for ts: PackedInt32Array in by.values():      # a square bar's corner has further to go than its faces
		if half[id[ix[ts[0]]]] <= 0.0: continue
		for t in ts:
			var q := [id[ix[t]], id[ix[t + 1]], id[ix[t + 2]]]
			var n := (pts[q[2]] - pts[q[0]]).cross(pts[q[1]] - pts[q[0]]).normalized()
			if n != Vector3.ZERO: for j in q: least[j] = minf(least[j], way[j].dot(n))
	var out := PackedByteArray(); out.resize(v.size() * 8); var corners := 0
	for i in v.size():
		var k := id[i]
		if half[k] <= 0.0: continue
		corners += 1
		var w := way[k] / clampf(least[k], 0.58, 1.0)
		out.encode_half(i * 8, w.x); out.encode_half(i * 8 + 2, w.y); out.encode_half(i * 8 + 4, w.z); out.encode_half(i * 8 + 6, half[k])
	return [out, corners, thin, all]

## which cells of space hold these corners, and their neighbours
static func cells(v: PackedVector3Array, into: Dictionary) -> void:
	for p in v:
		var c := Vector3i((p / LIGHT).floor())
		if into.get(c, 0) == 2: continue
		for x in [-1, 0, 1]: for y in [-1, 0, 1]: for z in [-1, 0, 1]: into[c + Vector3i(x, y, z)] = maxi(1, into.get(c + Vector3i(x, y, z), 0))
		into[c] = 2

static func _by_light(ts: PackedInt32Array, ix: PackedInt32Array, v: PackedVector3Array, glow: Dictionary) -> bool:
	for t in ts: if glow.has(Vector3i((v[ix[t]] / LIGHT).floor())): return true
	return false

## the volume the missing ends of an open tube would add
static func _caps(open: Dictionary, pts: PackedVector3Array, o: Vector3) -> float:
	var vol := 0.0; var next := {}
	for e: Vector2i in open: next[e.x] = e.y
	while not next.is_empty():
		var a: int = next.keys()[0]; var loop := [a]
		while next.has(a):
			var b: int = next[a]; next.erase(a); a = b; loop.append(a)
		var c := Vector3.ZERO
		for i in loop: c += (pts[i] - o) / loop.size()
		for i in loop.size() - 1: vol += c.dot((pts[loop[i + 1]] - o).cross(pts[loop[i]] - o)) / 6.0
	return vol
