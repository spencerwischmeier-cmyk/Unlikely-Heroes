extends RefCounted
## g1028: the engine's simplifier takes the rounded edges off a plate, a roof or a box and lets the big face run out to the
## edge's corners, whose normals lean outwards. The face, flat up close, then shades like a cushion, in one step, from 3 to 8 m on.
## Where a lighter version's triangle lies in a face that is flat in the full shape (flat in its shading too), its corners get
## that face's normal: corners of their own behind the shape's, so nothing of the full shape changes.
## Runs on lod511's worker thread (lod511, o834, o834b) and touches only the arrays it is given.
const LEAN := 0.9976      # cos 4 degrees: less than this is not seen
const FLAT := 0.9995      # cos 1.8 degrees: a facet of a round shape (a blimp, a tank) is not a flat face
const SPREAD := 1.25      # a version's triangles may cover this much more than the flat face itself: beyond that they stand for a wide curve, and stay round
const SEEN := 200.0       # a triangle under about 10 x 10 pixels at the distance its version starts is left alone (twice its area, over the version's edge length squared)
const SMALL := 3000       # triangles: a small shape is gone through more finely (2 x 2 pixels), for discs and rings cut into many slices
const MOST := 9000       # triangles: denser shapes are sculpted ones, with no plain faces, and cost the most to go through
static var stats := { shapes = 0, corners = 0, us = 0 }      # (for the checks; rough, written by several threads)

static func _key(n: Vector3, d: float, size: float) -> Vector4i:
	return Vector4i(roundi(n.x * 12.0), roundi(n.y * 12.0), roundi(n.z * 12.0), roundi(d / size * 60.0))

static func mend(a: Array, lods: Dictionary) -> void:
	if a[Mesh.ARRAY_NORMAL] == null or lods.is_empty(): return
	if a[Mesh.ARRAY_INDEX].size() > MOST * 3: return
	var seen := SEEN if a[Mesh.ARRAY_INDEX].size() > SMALL * 3 else 8.0
	var t0 := Time.get_ticks_usec()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var no: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var planes := {}; var size := 0.0; var made := {}; var from := PackedInt32Array(); var new_n := PackedVector3Array(); var room := 65535 - v.size() if v.size() < 65536 else 1 << 30
	for e: float in lods:
		var ix: PackedInt32Array = lods[e]; var hit := false; var todo := []; var least := maxf(seen * e * e, 1e-9)
		for k in range(0, ix.size(), 3):
			var p0 := v[ix[k]]; var c := (v[ix[k + 2]] - p0).cross(v[ix[k + 1]] - p0)
			var len := c.length()
			if len < least: continue
			var f := c / len; var n0 := no[ix[k]]; var n1 := no[ix[k + 1]]; var n2 := no[ix[k + 2]]
			var s := 1.0 if (n0 + n1 + n2).dot(f) >= 0.0 else -1.0
			f *= s
			if n0.dot(f) > LEAN and n1.dot(f) > LEAN and n2.dot(f) > LEAN: continue
			if size == 0.0:
				size = maxf(_box(v).size.length(), 0.001); _planes(v, no, a[Mesh.ARRAY_INDEX], planes, size)
				if planes.is_empty(): stats.us += Time.get_ticks_usec() - t0; return
			var mid := (p0 + v[ix[k + 1]] + v[ix[k + 2]]) / 3.0; var r: Variant = _find(planes, f, mid.dot(f), size, len)
			if r == null: continue
			if r[2] != e: r[2] = e; r[3] = 0.0
			r[3] += len; todo.append([k, r])
		for t: Array in todo:
			var r: Array = t[1]; var k: int = t[0]
			if r[3] > r[0] * SPREAD: continue
			var nn := (r[1] as Vector3).normalized(); var nk := Vector3i((nn * 50.0).round())
			for j in 3:
				var i := ix[k + j]
				if no[i].dot(nn) > LEAN: continue
				var key := [i, nk]
				if not made.has(key):
					if from.size() >= room: continue
					made[key] = v.size() + from.size(); from.append(i); new_n.append(nn)
				ix[k + j] = made[key]; hit = true
		if hit: lods[e] = ix
	if not from.is_empty(): _grow(a, from, new_n); stats.shapes += 1; stats.corners += from.size()
	stats.us += Time.get_ticks_usec() - t0

static func _box(v: PackedVector3Array) -> AABB:
	var b := AABB(v[0], Vector3.ZERO)
	for p in v: b = b.expand(p)
	return b

## how much flat face the full shape has in each plane: [area, normals x area, version, that version's area over it]
static func _planes(v: PackedVector3Array, no: PackedVector3Array, ix: PackedInt32Array, out: Dictionary, size: float) -> void:
	if ix.size() > 1500:      # a round or sculpted shape has hardly any flat face: every 13th triangle tells
		var flat := 0.0; var all := 0.0
		for k in range(0, ix.size(), 39):
			var c := (v[ix[k + 2]] - v[ix[k]]).cross(v[ix[k + 1]] - v[ix[k]]); var len := c.length(); all += len
			if len > 1e-9 and absf(no[ix[k]].dot(c)) > FLAT * len and absf(no[ix[k + 1]].dot(c)) > FLAT * len and absf(no[ix[k + 2]].dot(c)) > FLAT * len: flat += len
		if flat < all * 0.1: return
	for k in range(0, ix.size(), 3):
		var p0 := v[ix[k]]; var c := (v[ix[k + 2]] - p0).cross(v[ix[k + 1]] - p0); var len := c.length()
		if len < 1e-9: continue
		var f := c / len
		if no[ix[k]].dot(f) < 0.0: f = -f
		if no[ix[k]].dot(f) < FLAT or no[ix[k + 1]].dot(f) < FLAT or no[ix[k + 2]].dot(f) < FLAT: continue
		var key := _key(f, p0.dot(f), size); var r: Array = out.get_or_add(key, [0.0, Vector3.ZERO, 0.0, 0.0])
		r[0] += len; r[1] += f * len

static func _find(planes: Dictionary, f: Vector3, d: float, size: float, area: float) -> Variant:
	var at := _key(f, d, size); var best: Variant = null; var own: Variant = planes.get(at)
	if own != null and own[0] > area * 0.9 and (own[1] as Vector3).normalized().dot(f) > 0.9995: return own      # the usual case
	for x in [0, -1, 1]: for y in [0, -1, 1]: for z in [0, -1, 1]: for w in [0, -1, 1]:
		var r: Variant = planes.get(at + Vector4i(x, y, z, w))
		if r == null or r[0] <= area * 0.9 or best != null and r[0] <= best[0]: continue
		if (r[1] as Vector3).normalized().dot(f) > 0.985: best = r
	return best

static func _grow(a: Array, from: PackedInt32Array, new_n: PackedVector3Array) -> void:
	var n: int = a[Mesh.ARRAY_VERTEX].size()
	for c in Mesh.ARRAY_INDEX:
		if a[c] == null: continue
		var x = a[c]
		if c == Mesh.ARRAY_NORMAL: x.append_array(new_n)
		else:
			var per: int = x.size() / n
			for i in from: for q in per: x.append(x[i * per + q])
		a[c] = x
