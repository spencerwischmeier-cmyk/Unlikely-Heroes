extends SceneTree
## Bakes crease746's joined normals: godot --headless --path . -s res://scripts/level/crease746/crease746_bake.gd
## It checks that points, triangles, UVs and distance levels stay as they were.
const C := preload("res://scripts/level/crease746/crease746.gd")
const S500 := preload("res://scripts/level/smooth500/smooth500.gd")
const S := preload("res://scripts/level/close499/smooth499.gd")
func _initialize() -> void:
	for k: String in C.MODELS:
		var m := S500.mesh_of(k)
		var old: Dictionary = m.get("_surfaces")[0]
		var was := m.surface_get_arrays(0)
		var arr := m.surface_get_arrays(0)
		S.arrays(arr, C.LIMIT)
		var t := ArrayMesh.new()
		t.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, int(old.format) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		var new: Dictionary = t.get("_surfaces")[0]
		var r := Resource.new()
		r.set_meta("print", hash(old.vertex_data)); r.set_meta("data", new.vertex_data)
		var ok: bool = int(old.format) == int(new.format) and old.vertex_data.size() == new.vertex_data.size() and (old.aabb as AABB).is_equal_approx(new.aabb)
		var lods: int = old.get("lods", []).size()
		if ok: ok = S500.apply(m, r)
		var now := m.surface_get_arrays(0)
		var off := 0.0; var turned := 0; var err := 0.0
		for i in was[0].size():
			off = maxf(off, was[0][i].distance_to(now[0][i]))
			err = maxf(err, arr[1][i].angle_to(now[1][i]))
			if was[1][i].angle_to(now[1][i]) > 0.09: turned += 1
		ok = ok and off < 0.0005 * (old.aabb as AABB).size.length() and was[Mesh.ARRAY_INDEX] == now[Mesh.ARRAY_INDEX] and was[Mesh.ARRAY_TEX_UV] == now[Mesh.ARRAY_TEX_UV] and m.get("_surfaces")[0].get("lods", []).size() == lods
		print("%-18s %s points moved at most %.6f, corners turned over 5 deg %d%%, normal error %.2f deg, levels %d" % [k, "ok " if ok else "BAD", off, 100 * turned / was[0].size(), rad_to_deg(err), lods])
		if ok: ResourceSaver.save(r, C.DIR % k.get_file(), ResourceSaver.FLAG_COMPRESS)
	quit()
