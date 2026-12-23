extends RefCounted
## lod556 (2026-12-22): far versions for the level's merged pieces (systems/zzz_batcher.gd StaticBatches). `--no-lod556` = off. PC only.
## The batcher joins still pieces of one material into one mesh in code, and those had no simpler version for far away, even where
## the pieces they were made of did. They are made on the batcher's worker threads from the arrays it has just built, so nothing
## is read back from the graphics card and the main thread does no more work. Same rules as lod511: the full mesh is unchanged
## and is what is drawn up close; a version that lost more than a twentieth of the surface is left out, with all after it.
const L511 := preload("res://scripts/level/lod511/lod511.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-lod556")
const MIN_TRIS := 300

## {edge length: indices} for one surface's arrays, {} when there is nothing to gain. Runs on worker threads: touches only `arr`.
static func lods(arr: Array) -> Dictionary:
	if not ON or not L511.on(): return {}
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	if ix.size() < MIN_TRIS * 3: return {}
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var a := []; a.resize(Mesh.ARRAY_MAX)
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR, Mesh.ARRAY_INDEX]: a[k] = arr[k]
	var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	im.generate_lods(60.0, 25.0, [])
	if (im.get_surface_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() != v.size(): return {}   # the engine added corners: its indices don't fit ours
	var out := {}
	var full := L511.area(v, ix)
	for l in im.get_surface_lod_count(0):
		var li := im.get_surface_lod_indices(0, l)
		if L511.area(v, li) < full * L511.KEEP: break
		out[im.get_surface_lod_size(0, l)] = li
	if L511.G1028.on(): L511.Flat.mend(arr, out)      # g1028: flat faces stay flat
	return out
