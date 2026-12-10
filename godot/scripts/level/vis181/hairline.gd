extends RefCounted
## vis181: drops the hairline rods from a baked route-kit mesh (the thin black lines hanging down from the Market Terrace gate and the
## freight sign gantry, Spencer's "black lines on the two bridges"): triangles that stand more than 0.8 m tall and under 0.15 m wide
## both ways. Called from routes_look.gd kit() for those two kits only. `--no-vis181` keeps them.
static func strip(mesh: ArrayMesh) -> ArrayMesh:
	if OS.get_cmdline_user_args().has("--no-vis181"): return mesh
	var out := ArrayMesh.new()
	var dropped := 0
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			idx.resize(v.size())
			for i in v.size(): idx[i] = i
		var keep := PackedInt32Array()
		for t in range(0, idx.size() - 2, 3):
			var p0 := v[idx[t]]; var p1 := v[idx[t + 1]]; var p2 := v[idx[t + 2]]
			var lo := p0.min(p1).min(p2); var hi := p0.max(p1).max(p2)
			var d := hi - lo
			if d.y > 0.8 and d.x < 0.15 and d.z < 0.15: dropped += 1; continue
			keep.append(idx[t]); keep.append(idx[t + 1]); keep.append(idx[t + 2])
		a[Mesh.ARRAY_INDEX] = keep
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(s, mesh.surface_get_material(s))
	if OS.get_cmdline_user_args().has("--vis181-log"): print("[vis181] hairline triangles dropped ", dropped)
	return out
