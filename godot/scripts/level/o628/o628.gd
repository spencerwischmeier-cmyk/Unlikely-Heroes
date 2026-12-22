extends RefCounted
## o628 (2026-12-22): fewer draws from the level's groups on PC. `--no-o628` = off.
##  1. The batcher joins again. market547 keeps every drawn piece of the level in a variable for its first second, and the
##     batcher leaves whatever a script holds alone: with a real renderer it joined 43 groups instead of about 600 (headless runs
##     never saw it, market547 is off there). A node that only reads others is now in the group "only_reads", which the batcher
##     passes over (zzz_batcher.gd _referenced_nodes, trim530/market547.gd).
##  2. draw498 draws the sun's shadows of small still pieces in groups, but only of the engine's plain shapes. The close-up shape
##     layers made most of those into meshes of their own, which went back to casting one by one. draw498 now takes them too: the
##     small ones made in code (this file says which), read once from the graphics card a few a frame, right after the batcher's own reads.
static var ON := not OS.get_cmdline_user_args().has("--no-o628")
const MAX_POINTS := 1000          # a heavier mesh stays on its own: little to win, and a group is drawn whole
const MAX_ALL := 8000             # points times pieces: a mesh used many times is one draw already
const A_FRAME := 3                # meshes read per frame at most

## may this piece's shadow go in a group once its mesh is read?
static func takes(t: MeshInstance3D) -> bool:
	var m := t.mesh as ArrayMesh
	if not ON or m == null or m.resource_path != "" or m.get_blend_shape_count() > 0 or m.get_surface_count() == 0: return false
	return points(m) <= MAX_POINTS

static func points(m: ArrayMesh) -> int:
	var n := 0
	for s in m.get_surface_count():
		if m.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES: return 1 << 30
		n += m.surface_get_array_len(s)
	return n

## all its surfaces' [points, indices], one after the other; [] = nothing to read (the headless renderer)
static func read(m: ArrayMesh) -> Array:
	var v := PackedVector3Array(); var ix := PackedInt32Array()
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		if a.size() <= Mesh.ARRAY_INDEX or not (a[Mesh.ARRAY_VERTEX] is PackedVector3Array): return []
		var from := v.size(); var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		v.append_array(p)
		if a[Mesh.ARRAY_INDEX] is PackedInt32Array and not (a[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
			for i: int in a[Mesh.ARRAY_INDEX]: ix.append(from + i)
		else:
			for i in p.size() - p.size() % 3: ix.append(from + i)
	return [] if ix.is_empty() else [v, ix]
