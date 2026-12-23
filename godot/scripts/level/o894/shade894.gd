extends RefCounted
## o894 (`--no-o894` = off): lighter versions for draw498's joined sun shadows. Those 133 shapes hold 1.2 million triangles, the most in the level
## still drawn in full at any distance, in every part of the sun shadow that touches them.
## A joined shape can't go through the simplifier whole: it would tie pieces together that fold away on their own. So each piece gets its own
## versions, and the joined shape's version for a step is made of every piece's lightest one that is off by no more than that step. All use the
## same corners, so folding a piece away works in every version. A piece smaller than the step casts nothing there. aa280's lines stay whole.
const L511 := preload("res://scripts/level/lod511/lod511.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o894")
const STEPS := [0.01, 0.02, 0.04, 0.08]      # metres a version may be off
const HALF := 2.0                            # the engine changes over at one pixel: twice the error makes it half a pixel

## on a worker thread. pieces: [mesh id, points, indices, first corner in the joined shape, scale, mirrored, a line]; the versions go into `out`
static func build(pieces: Array, out: Dictionary) -> void:
	var known := {}; var last := 0
	for p: Array in pieces: last += p[2].size()
	for step: float in STEPS:
		var all := PackedInt32Array()
		for p: Array in pieces:
			if not p[6] and not known.has(p[0]): known[p[0]] = _versions(p[1], p[2])
			var ix: PackedInt32Array = p[2]
			if not p[6]:
				var k: Array = known[p[0]]
				if k[0] * p[4] < step: continue
				for v: Array in k[1]:
					if v[0] * p[4] > step: break
					ix = v[1]
			ix = ix.duplicate()
			if p[5]: ix.reverse()
			for i in ix.size(): ix[i] += p[3]
			all.append_array(ix)
		if all.is_empty(): return
		if all.size() < last * 0.8: out[step * HALF] = all; last = all.size()

## [the shape's size, [[how far off, indices], ...]]. The same normal everywhere, so that only the outline counts, as in a shadow.
static func _versions(pts: PackedVector3Array, ix: PackedInt32Array) -> Array:
	var box := AABB(pts[0], Vector3.ZERO)
	for v in pts: box = box.expand(v)
	var out := []
	if ix.size() > 36:
		var a := []; a.resize(Mesh.ARRAY_MAX)
		var up := PackedVector3Array(); up.resize(pts.size()); up.fill(Vector3.UP)
		a[Mesh.ARRAY_VERTEX] = pts; a[Mesh.ARRAY_NORMAL] = up; a[Mesh.ARRAY_INDEX] = ix
		var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a); im.generate_lods(60.0, 25.0, [])
		if im.get_surface_arrays(0)[Mesh.ARRAY_VERTEX] == pts:
			var full := L511.area(pts, ix)
			for l in im.get_surface_lod_count(0):
				var x := im.get_surface_lod_indices(0, l)
				if L511.area(pts, x) < full * L511.KEEP: break
				out.append([im.get_surface_lod_size(0, l), x])
	return [box.size.length(), out]
