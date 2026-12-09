extends Node
## look164 audit (--look164-props): glb props (small meshes from model files) that float above or sink into the floor under them.
## For each visible mesh of 0.3 to 6 m it casts rays down from 5 cm above its lowest point at five footprint spots (centre and four
## inner corners) onto the physics world (its own bodies excluded) and prints the median gap: + floats, - sinks. Dev tool, headless.
var _f := 0
func _process(_dt: float) -> void:
	_f += 1
	if _f < 240: return
	set_process(false)
	var space: PhysicsDirectSpaceState3D = get_parent().get_world_3d().direct_space_state
	var rows := []
	var st := [get_tree().root]
	var total := 0
	while not st.is_empty():
		var n: Node = st.pop_back()
		for c in n.get_children(): st.append(c)
		if not (n is MeshInstance3D): continue
		var mi := n as MeshInstance3D
		if not mi.is_visible_in_tree() or mi.mesh == null: continue
		var p := str(mi.get_path())
		if p.contains("Sign") or p.contains("Label") or p.contains("Sky") or p.contains("City") or p.contains("Far") or p.contains("MovieSet") or p.contains("Batch"): continue
		var rp := mi.mesh.resource_path
		if not (rp.contains(".glb") or mi.name == "Mesh_0" or p.contains("/Mesh_0")): continue
		var wa: AABB = mi.global_transform * mi.mesh.get_aabb()
		var mx := maxf(wa.size.x, maxf(wa.size.y, wa.size.z))
		if mx < 0.3 or mx > 6.0 or wa.size.y < 0.15: continue
		total += 1
		var root: Node = mi
		for k in 4:
			var pr := root.get_parent()
			if pr == null or pr.name == "Level" or String(pr.name).begins_with("Spread") or not (pr is Node3D) or pr is CollisionObject3D: break
			root = pr
		var ex: Array[RID] = []
		var sb := [root]
		while not sb.is_empty():
			var q: Node = sb.pop_back()
			for c in q.get_children(): sb.append(c)
			if q is CollisionObject3D: ex.append((q as CollisionObject3D).get_rid())
		var gaps := []
		var cx := wa.get_center()
		for o in [Vector2(0, 0), Vector2(-0.3, -0.3), Vector2(0.3, -0.3), Vector2(-0.3, 0.3), Vector2(0.3, 0.3)]:
			var from := Vector3(cx.x + o.x * wa.size.x, wa.position.y + 0.05, cx.z + o.y * wa.size.z)
			var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -3.0, 0))
			q.exclude = ex
			var h := space.intersect_ray(q)
			if h.is_empty(): continue
			gaps.append(wa.position.y - (h.position as Vector3).y)
		if gaps.size() < 3: continue
		gaps.sort()
		var med: float = gaps[gaps.size() / 2]
		if med > 0.12 or med < -0.3:
			rows.append({"g": med, "p": p, "c": cx, "sz": wa.size, "rp": rp.get_file()})
	rows.sort_custom(func(a, b): return absf(a.g) > absf(b.g))
	print("[look164-props] glb props ", total, " off ", rows.size())
	for i in mini(rows.size(), 70):
		var r: Dictionary = rows[i]
		print("[look164-props] gap %+.2f at (%.1f %.1f %.1f) size %s %s %s" % [r.g, r.c.x, r.c.y, r.c.z, r.sz.snapped(Vector3.ONE * 0.1), r.p.replace("/root/Main/Level/", ""), r.rp])
	get_tree().quit()
