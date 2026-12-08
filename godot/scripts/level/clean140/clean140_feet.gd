extends Node
## clean140 audit (--clean140-feet): for every skeleton in the level (citizens, crews, bots, pigeons) finds the lowest bone, casts
## a ray down onto the world and prints how far that foot sits above (+) or below (-) the floor it stands on. Dev tool only.
var _f := 0

func _process(_dt: float) -> void:
	_f += 1
	if _f < 400: return
	set_process(false)
	var space: PhysicsDirectSpaceState3D = get_parent().get_world_3d().direct_space_state
	var rows := []
	var st := [get_tree().root]
	while not st.is_empty():
		var n: Node = st.pop_back()
		for c in n.get_children(): st.append(c)
		var sk := n as Skeleton3D
		if sk == null or not sk.is_visible_in_tree(): continue
		var low := 1e9; var lowp := Vector3.ZERO
		for b in sk.get_bone_count():
			var p := (sk.global_transform * sk.get_bone_global_pose(b)).origin
			if p.y < low: low = p.y; lowp = p
		var q := PhysicsRayQueryParameters3D.create(lowp + Vector3(0, 1.0, 0), lowp + Vector3(0, -3.0, 0))
		q.collision_mask = 1
		var hit := space.intersect_ray(q)
		if hit.is_empty(): rows.append([99.0, "NOFLOOR (%.1f %.1f %.1f) %s" % [lowp.x, lowp.y, lowp.z, str(sk.get_path())]]); continue
		var gap: float = lowp.y - hit.position.y
		rows.append([absf(gap), "gap %+.3f at (%.1f %.1f %.1f) %s" % [gap, lowp.x, lowp.y, lowp.z, str(sk.get_path())]])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	print("[clean140-feet] skeletons ", rows.size())
	for r in rows.slice(0, 60): print("[clean140-feet] ", r[1])
	get_tree().quit()
