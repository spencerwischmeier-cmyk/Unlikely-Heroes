extends SceneTree
## `godot --headless --path . -s res://scripts/level/cap584/cap584_check.gd`: cap584's vertices against the engine's own, a refilled shape
## against an untouched one, how far each far version really is from the full shape, and a shape resized after being refilled.
func _init() -> void:
	var C = load("res://scripts/level/cap584/cap584.gd"); var W = load("res://scripts/level/sph557/sph557_mesh.gd"); var bad := 0
	for c in [["capsule", 0.5, 2.0, 64, 8, true], ["capsule", 0.025, 0.16, 64, 8, true], ["capsule", 0.3, 0.6, 20, 3, false], ["capsule", 1.0, 5.0, 33, 5, true],
			["torus", 0.5, 1.0, 64, 32, true], ["torus", 1.0, 1.05, 48, 12, true], ["torus", 0.17, 0.4, 30, 7, true], ["torus", 40.0, 42.0, 96, 8, true]]:
		var m: PrimitiveMesh
		if c[0] == "capsule": m = CapsuleMesh.new(); m.radius = c[1]; m.height = c[2]; m.radial_segments = c[3]; m.rings = c[4]
		else: m = TorusMesh.new(); m.inner_radius = c[1]; m.outer_radius = c[2]; m.rings = c[3]; m.ring_segments = c[4]
		var e := m.surface_get_arrays(0); var box := m.get_aabb(); var k: Array = C.make(C.key(m)); var filled: bool = W.fill(m, k); var f := m.surface_get_arrays(0)
		var worst := 0.0 if filled == (k[1].size() > 0) and filled == c[5] else 9.0
		for g in [k[0], f]:
			if e[0].size() != g[0].size() or e[Mesh.ARRAY_INDEX] != g[Mesh.ARRAY_INDEX]: worst = 9.0; print("size or order"); continue
			for q in e[0].size():
				worst = maxf(worst, e[0][q].distance_to(g[0][q]) / c[2]); worst = maxf(worst, e[1][q].distance_to(g[1][q])); worst = maxf(worst, e[Mesh.ARRAY_TEX_UV][q].distance_to(g[Mesh.ARRAY_TEX_UV][q]))
				for x in 4: worst = maxf(worst, absf(e[2][q * 4 + x] - g[2][q * 4 + x]))
		var ok := worst < 0.0005 and m.get_aabb().is_equal_approx(box); var s := ""
		for key in k[1]:                      # every triangle's middle and edge middles, against the true shape
			var ix: PackedInt32Array = k[1][key]; var off := 0.0; var err: float = key / C.STRICT
			for t in range(0, ix.size(), 3):
				var A: Vector3 = e[0][ix[t]]; var B: Vector3 = e[0][ix[t + 1]]; var D: Vector3 = e[0][ix[t + 2]]
				for p in [(A + B + D) / 3.0, (A + B) * 0.5, (B + D) * 0.5, (A + D) * 0.5]: off = maxf(off, absf(_dist(c, p)))
			s += "%d (off %.4f, allowed %.4f) " % [ix.size() / 3, off, err]
			if off > err * 1.02 + 1e-5: ok = false
		if c[0] == "capsule": m.radius = c[1] * 0.5
		else: m.outer_radius = c[2] * 2.0
		ok = ok and not m.get_aabb().is_equal_approx(box) and m.surface_get_arrays(0)[0].size() == e[0].size()
		if not ok: bad += 1
		print("[cap584] %s %s of %d: worst difference %.6f, far versions %s" % ["PASS" if ok else "FAIL", str(c), e[Mesh.ARRAY_INDEX].size() / 3, worst, s])
	print("[cap584] %s" % ("ALL PASS" if bad == 0 else "%d FAILED" % bad)); quit(bad)

func _dist(c: Array, p: Vector3) -> float:
	if c[0] == "capsule":
		var y := maxf(absf(p.y) - (c[2] * 0.5 - c[1]), 0.0); return Vector3(p.x, y, p.z).length() - c[1]
	var r: float = (c[2] - c[1]) * 0.5; return Vector2(Vector2(p.x, p.z).length() - c[1] - r, p.y).length() - r
