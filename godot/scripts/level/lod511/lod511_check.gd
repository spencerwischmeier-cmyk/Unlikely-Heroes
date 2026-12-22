extends SceneTree
## `godot --headless --path . -s res://scripts/level/lod511/lod511_check.gd -- --quality=pc`: far() gives back the same object, and once settled it
## has the same surfaces, names, materials, box and full triangles; a material set meanwhile stays; a mesh added to meanwhile is left alone.
func _init() -> void:
	var F = load("res://scripts/level/lod511/lod511.gd"); var bad := 0; var n := 0
	for r in [8, 16, 32, 64]:
		var am := ArrayMesh.new(); var src: Array = []
		for k in 2:
			var s := SphereMesh.new(); s.radius = 1.0 + k; s.height = 2.0 + 2.0 * k; s.radial_segments = r; s.rings = r / 2
			var a := s.get_mesh_arrays(); src.append(a); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			am.surface_set_material(k, StandardMaterial3D.new()); am.surface_set_name(k, "s%d" % k)
		var box := am.get_aabb(); var late := StandardMaterial3D.new()
		var ok: bool = F.far(am) == am
		am.surface_set_material(1, late)
		if r == 32: am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src[0])
		var expect: bool = r != 32 and r != 8
		F.settle(0, true)
		ok = ok and F.made.has(am.get_instance_id()) == expect and am.surface_get_material(1) == late and am.surface_get_name(0) == "s0" and am.get_aabb().is_equal_approx(box)
		ok = ok and am.get_surface_count() == (3 if r == 32 else 2) and am.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() == src[0][Mesh.ARRAY_INDEX].size() and am.surface_get_arrays(1)[Mesh.ARRAY_VERTEX] == src[1][Mesh.ARRAY_VERTEX]
		n += 1; if not ok: bad += 1; print("[lod511] FAIL %d" % r)
	load("res://scripts/level/g630/g630.gd").clear()      # far() hands its meshes on to g630
	print("[lod511] %s" % ("ALL PASS" if bad == 0 else "%d of %d FAILED" % [bad, n])); quit(bad)
