extends SceneTree
## `godot --headless --path . -s res://scripts/level/sph557/sph557_check.gd`: sph557's vertices against the engine's own, a refilled
## sphere against an untouched one, and a sphere resized after being refilled.
func _init() -> void:
	var S = load("res://scripts/level/sph557/sph557_mesh.gd"); var bad := 0
	for c in [[0.5, 1.0, 64, 32, false], [0.2, 0.7, 20, 20, false], [0.9, 0.9, 12, 5, true], [3.0, 2.0, 32, 16, false], [40.0, 80.0, 64, 32, false]]:
		var m := SphereMesh.new(); m.radius = c[0]; m.height = c[1]; m.radial_segments = c[2]; m.rings = c[3]; m.is_hemisphere = c[4]
		var e := m.surface_get_arrays(0); var box := m.get_aabb(); var a: Array = S.arrays(c[0], c[1], c[2], c[3], c[4])
		var k: Array = S.make(S.key(m)); S.fill(m, k); var f := m.surface_get_arrays(0)
		var lods: Dictionary = k[1]
		var worst := 0.0
		for g in [a, f]:
			if e[Mesh.ARRAY_VERTEX].size() != g[Mesh.ARRAY_VERTEX].size() or e[Mesh.ARRAY_INDEX] != g[Mesh.ARRAY_INDEX]: worst = 9.0; continue
			for q in e[Mesh.ARRAY_VERTEX].size():
				worst = maxf(worst, e[Mesh.ARRAY_VERTEX][q].distance_to(g[Mesh.ARRAY_VERTEX][q]) / c[0]); worst = maxf(worst, e[Mesh.ARRAY_NORMAL][q].distance_to(g[Mesh.ARRAY_NORMAL][q])); worst = maxf(worst, e[Mesh.ARRAY_TEX_UV][q].distance_to(g[Mesh.ARRAY_TEX_UV][q]))
		var ok := worst < 0.0005 and m.get_aabb().is_equal_approx(box)
		m.radius = c[0] * 2.0; ok = ok and is_equal_approx(m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX][c[2] * 3 + 3].x, e[Mesh.ARRAY_VERTEX][c[2] * 3 + 3].x * 2.0)
		if not ok: bad += 1
		print("[sph557] %s %s: worst difference %.6f, far versions of %s triangles" % ["PASS" if ok else "FAIL", str(c), worst, str(lods.values().map(func(x): return x.size() / 3))])
	print("[sph557] %s" % ("ALL PASS" if bad == 0 else "%d FAILED" % bad)); quit(bad)
