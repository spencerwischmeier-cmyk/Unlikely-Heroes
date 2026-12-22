extends Node
## shadow613 census (`--shadow613-probe`, dev; xvfb + --draw309-pc --pop222-force --shadow498-force): what casts in each batch
## shadow498 switched on: batch, pieces, triangles a piece, reach, how wide the batch is, piece size, pieces the sun never reaches.
var _t := 0.0
func _process(dt: float) -> void:
	_t += dt
	if _t < 75.0: return
	set_process(false)
	var S: Node = get_parent().get_node_or_null("Shadow498")
	if S == null: print("[shadow613] no Shadow498"); get_tree().quit(); return
	var sun: DirectionalLight3D = Game.main.sun
	var to_sun := sun.global_transform.basis.z
	var sp := (get_parent() as Node3D).get_world_3d().direct_space_state
	var tot := 0
	for g: MultiMeshInstance3D in S.changed:
		if not is_instance_valid(g): print("[shadow613] gone"); continue
		var mm := g.multimesh; var m := mm.mesh; var tris := 0
		for s in m.get_surface_count():
			var a := m.surface_get_arrays(s); var ix = a[Mesh.ARRAY_INDEX]
			tris += (ix.size() if ix != null and not ix.is_empty() else a[Mesh.ARRAY_VERTEX].size()) / 3
		var dark := 0; var ab := m.get_aabb(); var sz := Vector3.ZERO
		for i in mm.instance_count:
			var b: AABB = g.global_transform * mm.get_instance_transform(i) * ab; sz += b.size
			var all := true
			for k in 9:
				var p := b.get_center() if k == 8 else b.get_endpoint(k).lerp(b.get_center(), 0.05)
				var q := PhysicsRayQueryParameters3D.create(p + to_sun * 0.3, p + to_sun * 150.0, 1)
				if sp.intersect_ray(q).is_empty(): all = false; break
			if all: dark += 1
		sz /= maxi(1, mm.instance_count)
		var tw: Node = g.get_node_or_null("P222Shadow")
		var w := (g.global_transform * g.get_aabb()).size
		tot += tris * mm.instance_count
		print("[shadow613]\t%d\t%d\t%d\t%s\t%d\t%s\t%.0fx%.0f\t%.2f,%.2f,%.2f\t%d\t%s" % [tris * mm.instance_count, mm.instance_count, tris, m.get_class(), g.visibility_range_end, "twin" if tw else ("cast" if g.cast_shadow == 1 else "off%d" % g.cast_shadow), w.x, w.z, sz.x, sz.y, sz.z, dark, str(get_parent().get_path_to(g)).right(60)])
	print("[shadow613] total ", tot, " in ", S.changed.size())
	get_tree().quit()
