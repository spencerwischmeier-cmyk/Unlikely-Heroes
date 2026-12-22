extends RefCounted
## lod572 (2026-12-22): far versions for draw506's shadow-only copies of the prop kits. `--no-lod572` = off. PC only.
## Those copies are joined in code from full meshes, so the sun drew them in full at any distance, also where the prop itself has
## simpler versions for far away (lod511). They now get versions by the same rules (1 px, at most a twentieth of the surface
## lost), worked out on the worker threads that join them.
## Measured and left out: draw498's batches of many pieces. Each piece can fold away on its own, so no triangle may join two
## of them, and made piece by piece the versions save only 4%.
const L511 := preload("res://scripts/level/lod511/lod511.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-lod572")
const MIN_TRIS := 200

## {edge length: indices} for one joined shadow mesh (arrays with points and indices), as add_surface_from_arrays() wants them
static func lods(a: Array) -> Dictionary:
	var out := {}
	if not ON or not L511.on() or a[Mesh.ARRAY_INDEX] == null: return out
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	if ix.size() < MIN_TRIS * 3: return out
	var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a); im.generate_lods(60.0, 25.0, [])
	if (im.get_surface_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() != v.size(): return out
	var full := L511.area(v, ix)
	for l in im.get_surface_lod_count(0):
		var li := im.get_surface_lod_indices(0, l)
		if L511.area(v, li) < full * L511.KEEP: break
		out[im.get_surface_lod_size(0, l)] = li
	return out
