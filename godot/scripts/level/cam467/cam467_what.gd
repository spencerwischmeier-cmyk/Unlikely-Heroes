extends Node
## cam467 census (`--cam467-what`, with --enemy-test=boss): every static body in the boss arena rect (shape boxes), its
## top over the arena floor, its drawn meshes near it, and whether a cam187 unit box holds it (can hide). Quits.
var RECT := Rect2(-23, -115, 46, 36)
var _t := 0.0
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cam467-what-rect="):          # x,z,w,d
			var v := a.substr(19).split_floats(",")
			RECT = Rect2(v[0], v[1], v[2], v[3])
func _process(dt: float) -> void:
	_t += dt
	if _t < 8.0: return
	set_process(false)
	var L: Node = Game.level
	var c187: Node = L.get_node_or_null("Cam187")
	var ub: Array = []
	if c187: for u in c187.get("_units"): ub.append([preload("res://scripts/level/perf193/perf193.gd").unit_box(u), String(u.get("name", "?"))])
	for b in L.find_children("*", "StaticBody3D", true, false):
		var sb := b as StaticBody3D
		if not (sb.collision_layer & 1) or not sb.is_inside_tree(): continue
		for ab in preload("res://scripts/level/cam444/cam444.gd")._shape_boxes(sb):
			var c: Vector3 = (ab as AABB).get_center()
			if not RECT.has_point(Vector2(c.x, c.z)): continue
			if ab.size.y < 0.3 and maxf(ab.size.x, ab.size.z) > 3.0: continue
			var unit := ""
			for e in ub: if (e[0] as AABB).size != Vector3.ZERO and (e[0] as AABB).grow(0.3).has_point(c): unit = e[1]; break
			print("[cam467-what] %s box %s..%s top %.2f unit '%s'" % [String(sb.get_path()).right(70), (ab as AABB).position.snapped(Vector3.ONE * 0.1), (ab as AABB).end.snapped(Vector3.ONE * 0.1), (ab as AABB).end.y, unit])
	for nm in ["8860", "8872"]:
		for n in L.find_child("Spread_yard", false, false).get_children():
			if String(n.name).contains(nm):
				for m in n.find_children("*", "GeometryInstance3D", true, false):
					var gi := m as GeometryInstance3D
					var mb: AABB = gi.global_transform * gi.get_aabb()
					print("[cam467-mesh] %s %s %s..%s layers %d meta %s" % [n.name, gi.name, mb.position.snapped(Vector3.ONE * 0.1), mb.end.snapped(Vector3.ONE * 0.1), gi.layers, gi.get_meta_list()])
					if gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh:
						var mm := (gi as MultiMeshInstance3D).multimesh
						var ma: AABB = mm.mesh.get_aabb() if mm.mesh else AABB()
						print("[cam467-mm] count %d mesh aabb %s" % [mm.instance_count, ma.size.snapped(Vector3.ONE * 0.01)])
						for i in mini(mm.instance_count, 6):
							var bx: AABB = (gi.global_transform * mm.get_instance_transform(i)) * ma
							print("[cam467-mm]   %d %s..%s" % [i, bx.position.snapped(Vector3.ONE * 0.1), bx.end.snapped(Vector3.ONE * 0.1)])
				print("[cam467-node] %s children %d script %s" % [n.name, n.get_child_count(), n.get_script()])
	get_tree().quit()
