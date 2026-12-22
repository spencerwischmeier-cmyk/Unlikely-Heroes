extends RefCounted
## sph557's mesh work, apart from the level (sph557_check.gd runs it on its own)
const L511 := preload("res://scripts/level/lod511/lod511.gd")

const Cap584 := preload("res://scripts/level/cap584/cap584.gd")

static func key(m: PrimitiveMesh) -> Array: return Cap584.key(m) if not m is SphereMesh else [m.radius, m.height, m.radial_segments, m.rings, m.is_hemisphere]

## the vertices and far versions of one size of sphere (runs on worker threads)
static func make(k: Array) -> Array:
	if k[0] is String: return Cap584.make(k)      # a capsule or a ring
	var a := arrays(k[0], k[1], k[2], k[3], k[4])
	var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a); im.generate_lods(60.0, 25.0, [])
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var full := L511.area(v, a[Mesh.ARRAY_INDEX]); var lods := {}
	if (im.get_surface_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() == v.size():
		for l in im.get_surface_lod_count(0):
			var ix := im.get_surface_lod_indices(0, l)
			if L511.area(v, ix) < full * L511.KEEP: break
			lods[im.get_surface_lod_size(0, l)] = ix
	return [a, lods]

## fills `m` again with the vertices and far versions of its size; false when there are none worth having
static func fill(m: PrimitiveMesh, made: Array) -> bool:
	if made[1].is_empty(): return false
	var r := m.get_rid()       # builds a sphere that has not been drawn yet, so it isn't built over ours later
	RenderingServer.mesh_clear(r)
	RenderingServer.mesh_add_surface_from_arrays(r, RenderingServer.PRIMITIVE_TRIANGLES, made[0], [], made[1])
	RenderingServer.mesh_surface_set_material(r, 0, m.material.get_rid() if m.material else RID())
	return true

## SphereMesh's own vertices (sph557_check.gd compares them with the engine's)
static func arrays(rad: float, h: float, seg: int, rings: int, hemi: bool) -> Array:
	var V := PackedVector3Array(); var N := PackedVector3Array(); var T := PackedFloat32Array(); var U := PackedVector2Array(); var I := PackedInt32Array()
	var sc := h / rad * (1.0 if hemi else 0.5)
	var prev := 0; var row := 0
	for j in rings + 2:
		var v := float(j) / (rings + 1); var w := sin(PI * v); var y := cos(PI * v)
		for i in seg + 1:
			var u := float(i) / seg
			var x := sin(u * TAU) if i < seg else 0.0; var z := cos(u * TAU) if i < seg else 1.0
			if hemi and y < 0.0: V.append(Vector3(x * rad * w, 0, z * rad * w)); N.append(Vector3.DOWN)
			else: V.append(Vector3(x * w * rad, y * rad * sc, z * w * rad)); N.append(Vector3(x * w * sc, y, z * w * sc).normalized())
			T.append(z); T.append(0.0); T.append(-x); T.append(1.0); U.append(Vector2(u, v))
			if i > 0 and j > 0:
				for q in [prev + i - 1, prev + i, row + i - 1, prev + i, row + i, row + i - 1]: I.append(q)
		prev = row; row = V.size()
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = V; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_TANGENT] = T; a[Mesh.ARRAY_TEX_UV] = U; a[Mesh.ARRAY_INDEX] = I
	return a
