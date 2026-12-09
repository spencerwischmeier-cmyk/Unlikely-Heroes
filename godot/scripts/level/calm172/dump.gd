extends Node
## calm172 dev dump (--calm172-dump): lists loose floor litter within 6 m of the plaza / terrace route points, then quits.
const Spread := preload("res://scripts/level/layout/spread.gd")
const PTS := {"plaza_cp": Vector3(0, 0.1, 40), "plaza_mid": Vector3(8, 0.1, 30), "terr_cp": Vector3(-36, 0.1, 37), "terr_mid": Vector3(-46, 0.1, 44)}
var _f := 0
func _process(_dt: float) -> void:
	_f += 1
	if _f < 1500: return
	set_process(false)
	var L := get_parent()
	for k in PTS:
		var c: Vector3 = Spread.at(PTS[k])
		print("== ", k, " ", c)
		for n in L.find_children("React_*", "Node3D", true, false):
			var p := (n as Node3D).global_position
			if Vector2(p.x - c.x, p.z - c.z).length() < 6.0: print("  react ", n.name, " ", p.snapped(Vector3.ONE * 0.1))
		for m in L.find_children("Chaos_*", "MultiMeshInstance3D", true, false):
			var mmi := m as MultiMeshInstance3D
			for x in mmi.get_meta("xfs", []):
				var p: Vector3 = mmi.global_transform * (x as Transform3D).origin
				if Vector2(p.x - c.x, p.z - c.z).length() < 6.0: print("  chaosmm ", m.name, " ", p.snapped(Vector3.ONE * 0.1))
		for ch in L.find_children("Chaos_*", "Node3D", true, false):
			if ch is MultiMeshInstance3D or ch.get_parent() != L: continue
			for g in ch.get_children():
				if g is Node3D and Vector2(g.global_position.x - c.x, g.global_position.z - c.z).length() < 6.0: print("  chaosnode ", ch.name, "/", g.name, " ", g.global_position.snapped(Vector3.ONE * 0.1))
		for mi in L.find_children("*", "MeshInstance3D", true, false):
			var a: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			var q := a.get_center()
			if Vector2(q.x - c.x, q.z - c.z).length() < 6.0 and a.position.y < c.y + 0.6 and a.size.y < 1.4 and mi.mesh != null and maxf(a.size.x, a.size.z) < 4.0 and mi.is_visible_in_tree() and not String(mi.get_path()).contains("Chaos_"):
				print("  mesh ", mi.get_path(), " ", q.snapped(Vector3.ONE * 0.1), " ", a.size.snapped(Vector3.ONE * 0.1), " ", mi.mesh.get_class(), " ", (mi.mesh as Mesh).get_aabb().size.snapped(Vector3.ONE * 0.01), " ", mi.global_transform.basis.get_scale().snapped(Vector3.ONE * 0.01), " ", mi.get_active_material(0))
	var pa := Spread.at(Vector3(40, 0, 36))
	print("== pierA ", pa)
	for sk in L.find_children("*", "Skeleton3D", true, false):
		var n: Node = sk
		while n.get_parent() != null and n.get_parent() != L and n.get_parent().get_parent() != L: n = n.get_parent()
		var top: Node = n
		var w := (sk as Node3D).global_position
		if Vector2(w.x - pa.x, w.z - pa.z).length() < 12.0: print("  char ", top.get_path(), " ", w.snapped(Vector3.ONE * 0.1), " ", top.get_script().resource_path if top.get_script() else "-")
	var seen := {}
	for ap in L.find_children("*", "AnimationPlayer", true, false):
		var n: Node = ap
		while n.get_parent() != null and n.get_parent() != L and n.get_parent().get_parent() != L: n = n.get_parent()
		var w := (ap.get_parent() as Node3D).global_position if ap.get_parent() is Node3D else Vector3(1e6, 0, 0)
		if Vector2(w.x - pa.x, w.z - pa.z).length() < 12.0: print("  anim ", ap.get_parent().get_path(), " ", w.snapped(Vector3.ONE * 0.1))
	for b in get_tree().root.find_children("*", "CharacterBody3D", true, false):
		var w := (b as Node3D).global_position
		if Vector2(w.x - pa.x, w.z - pa.z).length() < 12.0: print("  body ", b.get_path(), " ", w.snapped(Vector3.ONE * 0.1))
	var st: Array = [get_tree().root]
	while not st.is_empty():
		var n: Node = st.pop_back()
		for c in n.get_children(): st.append(c)
		var n3 := n as Node3D
		if n3 == null or n3 is MeshInstance3D or n3 is CollisionShape3D or n3 is MultiMeshInstance3D: continue
		if n3.get_script() == null and not (n3 is CharacterBody3D or n3 is RigidBody3D): continue
		var w := n3.global_position
		if Vector2(w.x - pa.x, w.z - pa.z).length() < 10.0 and absf(w.y) < 3.0: if n3.get_parent() != null and n3.get_parent().get_parent() == get_tree().root.get_node("Main"):
			print("   parent ", n3.get_parent().get_script().resource_path if n3.get_parent().get_script() else "-", " n=", n3.get_parent().get_child_count(), " this:", n3.get_child_count(), " ", n3.get_children().map(func(k): return str(k.name) + ":" + k.get_class()), " meta:", n3.get_meta_list())
		print("  node ", n3.get_path(), " ", n3.get_script().resource_path.get_file() if n3.get_script() else n3.get_class(), " ", w.snapped(Vector3.ONE * 0.1))
	get_tree().quit()
