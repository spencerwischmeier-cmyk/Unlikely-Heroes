extends Node
## clean140 audit (--clean140-floor): walks a 1.5 m grid over every walkable collider top (normal up) and compares the physics floor
## height with the highest visible surface within 60 cm of it (triangle ray against the meshes). Where the two disagree by more than
## 3 cm the player's feet float above or sink into what you see. Prints clusters (with the meshes involved). Dev tool only.
const STEP := 1.5
var _f := 0
var _tm := {}

func _process(_dt: float) -> void:
	_f += 1
	if _f < 200: return
	set_process(false)
	_run()
	get_tree().quit()

func _run() -> void:
	var space: PhysicsDirectSpaceState3D = get_parent().get_world_3d().direct_space_state
	var cells := {}
	var st := [get_tree().root]
	var n_inst := 0
	while not st.is_empty():
		var n: Node = st.pop_back()
		for c in n.get_children(): st.append(c)
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.is_visible_in_tree(): continue
		if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		var p := str(mi.get_path())
		if p.contains("Skeleton") or p.contains("Crowd") or p.contains("WorldBeyond") or p.contains("SkyWorld") or p.contains("Grass") or p.contains("Water"): continue
		var wa: AABB = mi.global_transform * mi.mesh.get_aabb()
		if wa.size.x > 500.0 or wa.size.y < 0.0: continue
		n_inst += 1
		for cx in range(int(floor(wa.position.x / 4.0)), int(floor(wa.end.x / 4.0)) + 1):
			for cz in range(int(floor(wa.position.z / 4.0)), int(floor(wa.end.z / 4.0)) + 1):
				var k := Vector2i(cx, cz)
				if not cells.has(k): cells[k] = []
				cells[k].append(mi)
	print("[clean140-floor] instances ", n_inst, " cells ", cells.size())
	var bad := []
	var samples := 0
	for xi in range(-90, 120):
		for zi in range(-130, 130):
			var x := xi * STEP; var z := zi * STEP
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, 60, z), Vector3(x, -10, z))
			q.collision_mask = 1
			var hit := space.intersect_ray(q)
			if hit.is_empty() or hit.normal.y < 0.95: continue
			var yc: float = hit.position.y
			samples += 1
			var best := 1e9
			var bestmi: MeshInstance3D = null
			for mi: MeshInstance3D in cells.get(Vector2i(int(floor(x / 4.0)), int(floor(z / 4.0))), []):
				if not is_instance_valid(mi): continue
				var tm: TriangleMesh = _tm.get(mi.mesh)
				if tm == null:
					tm = mi.mesh.generate_triangle_mesh(); _tm[mi.mesh] = tm
				if tm == null: continue
				var inv: Transform3D = mi.global_transform.affine_inverse()
				var a: Vector3 = inv * Vector3(x, yc + 0.6, z); var b: Vector3 = inv * Vector3(x, yc - 0.6, z)
				var r := tm.intersect_segment(a, b)
				if r.is_empty(): continue
				var wp: Vector3 = mi.global_transform * r.position
				var wn: Vector3 = (mi.global_transform.basis * r.normal).normalized()
				if wn.y < 0.5: continue
				if absf(wp.y - yc) < absf(best - yc) or bestmi == null: best = wp.y; bestmi = mi
			if bestmi == null: bad.append([9.0, x, z, yc, "NOVISUAL " + str((hit.collider as Node).get_path())]); continue
			var d := best - yc
			if absf(d) > 0.03: bad.append([absf(d), x, z, yc, "%+.3f %s  COL %s" % [d, str(bestmi.get_path()), str((hit.collider as Node).get_path()) + (" shape" + str(hit.shape))]])
	print("[clean140-floor] samples ", samples, " mismatches ", bad.size())
	var nov := bad.filter(func(r): return String(r[4]).begins_with("NOVISUAL"))
	bad = bad.filter(func(r): return not String(r[4]).begins_with("NOVISUAL"))
	print("[clean140-floor] novisual ", nov.size())
	var ng := {}
	for r in nov:
		var key := String(r[4]).get_slice(" ", 1)
		var g: Array = ng.get(key, [0, r, 1e9, -1e9, 1e9, -1e9, 1e9, -1e9])
		g[0] += 1
		g[2] = minf(g[2], r[1]); g[3] = maxf(g[3], r[1]); g[4] = minf(g[4], r[2]); g[5] = maxf(g[5], r[2]); g[6] = minf(g[6], r[3]); g[7] = maxf(g[7], r[3])
		ng[key] = g
	var nl := ng.values()
	nl.sort_custom(func(a, b): return a[0] > b[0])
	for g in nl.slice(0, 60): print("[clean140-floor] NOVIS x%d x[%.1f..%.1f] z[%.1f..%.1f] y[%.2f..%.2f] %s" % [g[0], g[2], g[3], g[4], g[5], g[6], g[7], String(g[1][4]).get_slice(" ", 1)])
	bad.sort_custom(func(a, b): return a[0] > b[0])
	var groups := {}
	for r in bad:
		var key: String = String(r[4]).get_slice(" ", 1)
		var sg := "+" if String(r[4]).begins_with("+") else "-"
		var g: Array = groups.get(sg + key, [0, r])
		g[0] += 1
		groups[sg + key] = g
	var gl := groups.values()
	gl.sort_custom(func(a, b): return a[0] > b[0])
	for g in gl.slice(0, 70): print("[clean140-floor] x%d first (%.1f, %.2f, %.1f) %s" % [g[0], g[1][1], g[1][3], g[1][2], g[1][4]])
