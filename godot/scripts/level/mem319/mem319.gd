extends RefCounted
## mem319: memory footprint (`--no-mem319` turns its fixes off).
##  FACES  Mesh.get_faces() builds the mesh's TriangleMesh (triangles plus a BVH) and Godot keeps it inside the Mesh for
##         good (it is the editor's picking cache). clip231's crowd-grid check reads the faces of every still mesh near a
##         crowd layer once, so every one of those meshes kept its TriangleMesh for the rest of the game: about 460 MB
##         after the grid was done. faces() reads the same triangles straight from the surface arrays and keeps nothing.
##         TriangleMesh snaps every point to 0.0001 m, so faces() does too: the result is the same array, point for point
##         (`--mem319-faces-check` proves it on every mesh in the level).
static var ON := not OS.get_cmdline_user_args().has("--no-mem319")

## the mesh's triangles as a flat list (3 points a triangle, in mesh space), like Mesh.get_faces(), without the cache
static func faces(mesh: Mesh) -> PackedVector3Array:
	var out := PackedVector3Array()
	if mesh == null: return out
	for s in mesh.get_surface_count():
		if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES: continue
		if mesh is PointMesh: continue
		var a := mesh.surface_get_arrays(s)
		if a.is_empty(): continue
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx = a[Mesh.ARRAY_INDEX]
		if idx is PackedInt32Array and (idx as PackedInt32Array).size() > 0:
			var ix := idx as PackedInt32Array
			var n := ix.size() - ix.size() % 3
			var base := out.size()
			out.resize(base + n)
			for i in n: out[base + i] = v[ix[i]].snappedf(0.0001)
		else:
			var n := v.size() - v.size() % 3
			var base := out.size()
			out.resize(base + n)
			for i in n: out[base + i] = v[i].snappedf(0.0001)
	return out
