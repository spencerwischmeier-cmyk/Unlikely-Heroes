extends RefCounted
## close499: the citizens' low-poly bodies came out of the decimator with a hard edge along most triangles (half of the
## corners had normals split by 20 to 80 degrees), so faces, and coats shone like cut glass up close. smooth() joins the
## normals of corners at one point that lie within `limit` degrees of each other, weighted by triangle area; real edges (brims,
## collars, panels, the two sides of a thin sheet) stay sharp. Same points, triangles, UVs, weights and distance levels.
const LIMIT := 90.0

static func arrays(arr: Array, limit := LIMIT) -> void:
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var area := PackedFloat32Array(); area.resize(v.size())
	var face := PackedVector3Array(); face.resize(v.size())
	for t in range(0, idx.size(), 3):
		var c := (v[idx[t + 2]] - v[idx[t]]).cross(v[idx[t + 1]] - v[idx[t]])
		var l := c.length()
		for k in 3: area[idx[t + k]] += l
	var at := {}
	for i in v.size():
		var q := Vector3i((v[i] * 20000.0).round())
		if at.has(q): at[q].append(i)
		else: at[q] = [i]
	var cl := cos(deg_to_rad(limit))
	var out := n.duplicate()
	var tg = arr[Mesh.ARRAY_TANGENT]
	for q in at:
		var g: Array = at[q]
		if g.size() < 2: continue
		for i: int in g:
			var s := Vector3.ZERO
			for j: int in g:
				if n[i].dot(n[j]) >= cl: s += n[j] * maxf(area[j], 1e-9)
			if s.length_squared() > 0.0: out[i] = s.normalized()
	if tg != null:
		for i in v.size():
			var t := Vector3(tg[i * 4], tg[i * 4 + 1], tg[i * 4 + 2])
			t = (t - out[i] * t.dot(out[i])).normalized()
			if t.length_squared() < 0.5: continue
			tg[i * 4] = t.x; tg[i * 4 + 1] = t.y; tg[i * 4 + 2] = t.z
		arr[Mesh.ARRAY_TANGENT] = tg
	arr[Mesh.ARRAY_NORMAL] = out

## swaps surface `s` of a one-surface mesh in place (everything that uses the mesh gets it), distance levels kept
static func replace(m: ArrayMesh, s: int, arr: Array) -> void:
	var lods := {}
	for l in RenderingServer.mesh_get_surface(m.get_rid(), s).get("lods", []):
		var data: PackedByteArray = l.index_data
		var li := PackedInt32Array()
		if (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() <= 65536:
			li.resize(data.size() / 2)
			for i in li.size(): li[i] = data.decode_u16(i * 2)
		else: li = data.to_int32_array()
		lods[float(l.edge_length)] = li
	var flags := m.surface_get_format(s) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
	var mat := m.surface_get_material(s); var nm := m.surface_get_name(s); var sh := m.shadow_mesh
	m.clear_surfaces()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], lods, flags)
	m.surface_set_material(0, mat); m.surface_set_name(0, nm); m.shadow_mesh = sh
