extends Node
## blob262: `--blob262-float`: for every scattered react44/react73 prop, what it stands on. A prop on a raised
## surface (more than 0.3 m over the ground below it) is listed with the body under it and whether that body
## draws anything (a collider with no mesh = the prop floats in the air). Prints then quits.

func _ready() -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 8.0): return
	var ss := get_viewport().get_world_3d().direct_space_state
	var n_all := 0; var n_raised := 0; var n_bad := 0
	for rn in ["React44", "React73", "React71"]:
		var R = get_parent().get_node_or_null(rn)
		if R == null or not ("items" in R): continue
		for it in R.items:
			var nd = it.get("node")
			if not (nd is Node3D) or not is_instance_valid(nd): continue
			if str(it.get("sub", "")) in ["lamp", "bell", "banner", "sheet", "chime", ""] and it.get("kind") == "swing" and not str(it.get("sub", "")) in ["tuft", "shrub", "drum", "vend"]: continue   # hanging things
			n_all += 1
			var p: Vector3 = (nd as Node3D).global_position
			var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.3, 0), p + Vector3(0, -0.4, 0))
			var h := ss.intersect_ray(q)
			if h.is_empty(): print("[blob262] %s %s/%s %s %s: nothing under it" % [rn, it.get("kind"), it.get("sub"), nd.name, p]); n_bad += 1; continue
			var col: Object = h.collider
			var ex: Array = [h.rid]
			var g: float = h.position.y
			var lower: float = g
			for k in 4:
				var q2 := PhysicsRayQueryParameters3D.create(Vector3(p.x, g - 0.05, p.z), Vector3(p.x, g - 30.0, p.z)); q2.exclude = ex
				var h2 := ss.intersect_ray(q2)
				if h2.is_empty(): break
				lower = h2.position.y; break
			if g - lower < 0.3: continue
			n_raised += 1
			var draws: bool = _draws(col as Node)
			if not draws:
				n_bad += 1
				var b := col as Node
				for c in b.get_children(): if c is CollisionShape3D: print("   shape ", (c as CollisionShape3D).shape, " at ", (c as Node3D).global_position, " ", (c as CollisionShape3D).shape.get("size"))
				for c in b.get_parent().get_children(): print("   sibling ", c.name, " ", c.get_class(), " meta ", c.get_meta_list())
				for c in get_tree().root.find_children("*", "MeshInstance3D", true, false):
					if (c as Node3D).global_position.distance_to(p) < 1.2: print("   mesh near ", c.get_path(), " ", (c as Node3D).global_position, " vis ", (c as Node3D).is_visible_in_tree())
			print("[blob262] %s %s/%s %s %s on %s (%.2f m over the ground below) draws=%s layer=%d" % [rn, it.get("kind"), it.get("sub"), nd.name, p.snapped(Vector3.ONE * 0.01), (col as Node).get_path() if col is Node else str(col), g - lower, draws, (col as CollisionObject3D).collision_layer if col is CollisionObject3D else -1])
	_mm_check(ss)
	print("[blob262] float check: %d props, %d on raised surfaces, %d with nothing drawn under them" % [n_all, n_raised, n_bad])
	get_tree().quit()

static func _draws(b: Node) -> bool:
	if b == null: return false
	if b.has_meta("cam254"): return true
	for c in b.get_children():
		if c is GeometryInstance3D and (c as GeometryInstance3D).visible: return true
	var p := b.get_parent()
	if p is GeometryInstance3D: return true
	if p != null and p.get_child_count() <= 12:
		for c in p.get_children():
			if c is GeometryInstance3D and (c as GeometryInstance3D).visible: return true
	return false

## scattered multimesh pieces (needs a real renderer to read instance transforms): instances with no floor within
## 0.6 m under their origin, per multimesh, with a few sample spots
func _mm_check(ss: PhysicsDirectSpaceState3D) -> void:
	if DisplayServer.get_name() == "headless": return
	var tot := 0; var miss := 0
	for m in get_parent().find_children("*", "MultiMeshInstance3D", true, false):
		var mi := m as MultiMeshInstance3D
		if mi.multimesh == null or not mi.is_visible_in_tree(): continue
		var mm := mi.multimesh
		var c := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		if c > 20000: continue
		var bad: Array = []
		for i in c:
			var t := mi.global_transform * mm.get_instance_transform(i)
			if t.basis.get_scale().x < 0.01: continue
			tot += 1
			var q := PhysicsRayQueryParameters3D.create(t.origin + Vector3(0, 0.4, 0), t.origin + Vector3(0, -0.6, 0))
			if ss.intersect_ray(q).is_empty(): bad.append(t.origin.snapped(Vector3.ONE * 0.1))
		miss += bad.size()
		if bad.size() > 0: print("[blob262] mm %s: %d of %d with no floor under them, e.g. %s" % [get_parent().get_path_to(mi), bad.size(), c, bad.slice(0, 4)])
	print("[blob262] multimesh check: %d instances, %d with no floor within 0.6 m" % [tot, miss])
