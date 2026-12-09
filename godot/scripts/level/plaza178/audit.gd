extends Node
## plaza178 dev tool (`--plaza178-audit=x0,z0,x1,z1[,minarea]` in final world coordinates): lists every visible mesh (and MultiMesh instance) in the rect
## whose flat top could be stood on (top 0.4..14 m up, at least 0.6 m each way) but has no collision under its centre or any of its
## four quarter points, so Vesk would fall through it. Prints "[p178-audit]" lines then quits.
var rect := Rect2()
var min_area := 0.6
var _f := 0
var flats := false
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--plaza178-audit=") or a.begins_with("--plaza178-flats="):
			flats = a.begins_with("--plaza178-flats=")
			var v := a.substr(17).split(",")
			rect = Rect2(float(v[0]), float(v[1]), float(v[2]) - float(v[0]), float(v[3]) - float(v[1]))
			if v.size() > 4: min_area = float(v[4])

func _process(_dt: float) -> void:
	if rect.size.x <= 0.0: return
	_f += 1
	if _f < 240: return
	set_process(false)
	var sp: PhysicsDirectSpaceState3D = (get_parent() as Node3D).get_world_3d().direct_space_state
	var items: Array = []     # [label, AABB(global), xf]
	var st := [get_tree().root]
	while not st.is_empty():
		var n: Node = st.pop_back()
		for c in n.get_children(): st.append(c)
		if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null:
			var mmi := n as MultiMeshInstance3D; var mm := mmi.multimesh
			if mm.mesh == null or not mmi.is_visible_in_tree() or mm.instance_count > 400: continue
			var ab := mm.mesh.get_aabb()
			for i in mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count:
				var xf: Transform3D = mmi.global_transform * mm.get_instance_transform(i)
				items.append(["%s#%d" % [mmi.get_path(), i], xf * ab, xf])
		elif n is MeshInstance3D and (n as MeshInstance3D).mesh != null and (n as MeshInstance3D).is_visible_in_tree():
			var mi := n as MeshInstance3D
			items.append([str(mi.get_path()), mi.global_transform * mi.mesh.get_aabb(), mi.global_transform])
	if flats:
		# thin flat things lying near the floor: path, size, colour (the cards on the plaza cobbles)
		for it in items:
			var fb: AABB = it[1]
			if fb.size.y > 0.08 or fb.size.x < 0.5 or fb.size.z < 0.5 or fb.end.y > 0.5 or fb.position.y < -0.3: continue
			var fc := fb.get_center()
			if not rect.has_point(Vector2(fc.x, fc.z)): continue
			var nd := get_node_or_null(NodePath(String(it[0]).get_slice("#", 0)))
			var col := ""
			if nd is MeshInstance3D:
				var mt: Material = (nd as MeshInstance3D).get_active_material(0)
				if mt is StandardMaterial3D: col = str((mt as StandardMaterial3D).albedo_color)
				elif mt != null: col = mt.get_class()
			print("[p178-flat] (%.1f, %.2f, %.1f) size (%.1f x %.2f x %.1f) %s  %s" % [fc.x, fc.y, fc.z, fb.size.x, fb.size.y, fb.size.z, col, String(it[0]).right(70)])
		print("[p178-flat] done")
		get_tree().quit(); return
	var seen := {}
	var out := 0
	for it in items:
		var ab: AABB = it[1]
		var top := ab.end.y
		if ab.size.x < 0.6 or ab.size.z < 0.6 or ab.size.x * ab.size.z < min_area or top < 0.4 or top > 14.0: continue
		if ab.size.y < 0.02 or ab.size.y > 6.0: continue
		var c := ab.get_center()
		if not rect.has_point(Vector2(c.x, c.z)): continue
		var key := "%d,%d,%d,%d" % [roundi(c.x * 4), roundi(c.z * 4), roundi(top * 4), roundi(ab.size.x * 4)]
		if seen.has(key): continue
		seen[key] = true
		var hits := 0
		for q in [Vector2(0, 0), Vector2(0.3, 0.3), Vector2(-0.3, 0.3), Vector2(0.3, -0.3), Vector2(-0.3, -0.3)]:
			var p := Vector3(c.x + q.x * ab.size.x, top + 0.6, c.z + q.y * ab.size.z)
			var r := PhysicsRayQueryParameters3D.create(p, p - Vector3(0, 0.6 + minf(ab.size.y, 0.6) + 0.15, 0))
			r.collision_mask = 1
			if not sp.intersect_ray(r).is_empty(): hits += 1
		if hits < 5:
			var nm: String = String(it[0])
			if nm.length() > 90: nm = "…" + nm.substr(nm.length() - 88)
			print("[p178-audit] top %.2f at (%.1f, %.1f) size (%.1f x %.1f x %.1f) hits %d/5  %s" % [top, c.x, c.z, ab.size.x, ab.size.z, ab.size.y, hits, nm])
			out += 1
	print("[p178-audit] %d meshes checked, %d standable-looking without collision" % [items.size(), out])
	get_tree().quit()
