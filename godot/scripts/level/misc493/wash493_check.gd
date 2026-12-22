extends Node
## wash493 check (`--wash493-check`): at 40 s (cam254 done), every washer ring (TorusMesh 0.16 / 0.42) and page sheet
## (QuadMesh 0.55 x 0.75) in the level, and whether it is still under its find's root (washer_<id> / page_<id>). Then quits.
var t := 0.0
func _process(dt: float) -> void:
	t += dt
	if t < 40.0: return
	var ok := 0; var lost: Array = []
	for m in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var is_find := (mi.mesh is TorusMesh and is_equal_approx((mi.mesh as TorusMesh).inner_radius, 0.16) and is_equal_approx((mi.mesh as TorusMesh).outer_radius, 0.42)) \
				or (mi.mesh is QuadMesh and (mi.mesh as QuadMesh).size.is_equal_approx(Vector2(0.55, 0.75)))
		if not is_find: continue
		var p: Node = mi; var under := false
		while p != null:
			if String(p.name).begins_with("washer_") or String(p.name).begins_with("page_"): under = true; break
			p = p.get_parent()
		if under: ok += 1
		else: lost.append("%s at %s" % [mi.get_path(), mi.global_position])
	print("[wash493] find meshes with their find: %d, moved away: %d %s" % [ok, lost.size(), str(lost)])
	get_tree().quit()
