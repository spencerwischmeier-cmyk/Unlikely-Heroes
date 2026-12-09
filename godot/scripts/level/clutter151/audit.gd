extends Node
## clutter151 audit (--clutter151-audit): lists every visible mesh near the Depot bays (grouped by owner node) and the pairs of
## chunky props whose boxes interpenetrate. Prints then quits. Dev tool only.
const REG := {
	"bay1": AABB(Vector3(94, -2, 31), Vector3(34, 14, 18)),
	"bay2": AABB(Vector3(94, -2, 11), Vector3(34, 14, 18)),
	"bay3": AABB(Vector3(130, -2, 20), Vector3(26, 14, 20)),
}
var _f := 0

func _process(_dt: float) -> void:
	_f += 1
	if _f < 200: return
	set_process(false)
	var L := get_parent()
	var items := []
	var st := [get_tree().root]
	while not st.is_empty():
		var n: Node = st.pop_back()
		for c in n.get_children(): st.append(c)
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.is_visible_in_tree(): continue
		var p := str(mi.get_path())
		if p.contains("Sign") or p.contains("Label") or p.contains("Sky") or p.contains("Far") or p.contains("City"): continue
		var wa: AABB = mi.global_transform * mi.mesh.get_aabb()
		var owner_n := mi as Node
		while owner_n.get_parent() != null and owner_n.get_parent() != L and owner_n.get_parent() != get_tree().root: owner_n = owner_n.get_parent()
		var on := String(owner_n.name)
		if on.begins_with("Spread_") and owner_n != mi:
			var q := mi as Node
			while q.get_parent() != owner_n: q = q.get_parent()
			on += "/" + String(q.name)
			owner_n = q
		var sub := String(mi.name)
		if owner_n != mi:
			var names := []
			var q2 := mi as Node
			while q2 != owner_n and q2 != null: names.append(String(q2.name)); q2 = q2.get_parent()
			sub = "/".join(names.slice(0, 3))
		var scn := ""
		var q3 := mi as Node
		while q3 != null and q3 != L:
			if q3.scene_file_path != "": scn = q3.scene_file_path.get_file(); break
			q3 = q3.get_parent()
		if scn == "" and mi.mesh.resource_path != "": scn = mi.mesh.resource_path.get_file()
		sub += " scn=" + scn + " mesh=" + mi.mesh.get_class()
		items.append({"mi": mi, "a": wa, "p": p, "o": on, "oc": owner_n.get_class(), "sub": sub, "own": owner_n})
	var live := []
	var st2 := [get_tree().root]
	while not st2.is_empty():
		var n2: Node = st2.pop_back()
		for c in n2.get_children(): st2.append(c)
		var n3 := n2 as Node3D
		if n3 == null or not n3.is_visible_in_tree(): continue
		if n3 is MeshInstance3D or n3 is MultiMeshInstance3D or n3 is CollisionShape3D: continue
		if n3.get_script() != null or n3 is CharacterBody3D or n3 is GPUParticles3D or n3 is CPUParticles3D or n3 is OmniLight3D or n3 is SpotLight3D:
			live.append(n3)
	for m0 in get_tree().root.find_children("Chaos_*", "MultiMeshInstance3D", true, false):
		var m1 := m0 as MultiMeshInstance3D
		var xf: Array = m1.get_meta("xfs", [])
		var near := []
		for t in xf:
			var wp: Vector3 = m1.global_transform * (t as Transform3D).origin
			if wp.x > 90 and wp.x < 170 and wp.z > 8 and wp.z < 52: near.append(wp.snapped(Vector3.ONE * 0.1))
		if not near.is_empty(): print("[clutter151] CHAOS ", m1.get_parent().name, "/", m1.name, " n=", xf.size(), " near ", near)
	for d0 in get_tree().root.find_children("*", "Decal", true, false):
		var d1 := d0 as Decal
		for k0 in REG:
			if (REG[k0] as AABB).has_point(d1.global_position):
				print("[clutter151] ", k0, " DECAL ", d1.name, " ", d1.texture_albedo.resource_path.get_file() if d1.texture_albedo else "", " ", d1.global_position.snapped(Vector3.ONE * 0.1), " size ", d1.size, " modulate ", d1.modulate)
	var mms := []
	for m in get_tree().root.find_children("*", "MultiMeshInstance3D", true, false):
		var mm := m as MultiMeshInstance3D
		if mm.multimesh == null or not mm.is_visible_in_tree(): continue
		var vis := mm.multimesh.visible_instance_count if mm.multimesh.visible_instance_count >= 0 else mm.multimesh.instance_count
		for i in vis:
			mms.append([mm, mm.global_transform * mm.multimesh.get_instance_transform(i).origin])
	for k in REG:
		var r: AABB = REG[k]
		var mmc := {}
		for e in mms:
			if r.has_point(e[1]):
				var kk: String = str(e[0].get_path()).get_slice("/", 3) + "/" + String(e[0].name) + " mesh " + (e[0].multimesh.mesh.resource_name if e[0].multimesh.mesh else "")
				if not mmc.has(kk): mmc[kk] = []
				mmc[kk].append((e[1] as Vector3).snapped(Vector3.ONE * 0.1))
		for kk in mmc: print("[clutter151] ", k, " MM ", kk, " n=", mmc[kk].size(), " ", mmc[kk].slice(0, 12))
		for n3 in live:
			if r.has_point(n3.global_position):
				var sc: Script = n3.get_script()
				print("[clutter151] ", k, " LIVE ", n3.get_class(), " ", str(n3.get_path()).get_slice("/", 3), "/", n3.name, " ", (n3.global_position).snapped(Vector3.ONE * 0.1), " ", sc.resource_path.get_file() if sc else "")
		var groups := {}
		var pieces := []
		for it in items:
			if not r.intersects(it.a): continue
			var key: String = it.o + " {" + String(it.own.get_child(0).name if it.own.get_child_count() > 0 else "") + ";" + it.sub + "}"
			key = it.o
			if not groups.has(key): groups[key] = {"n": 0, "box": it.a, "cls": it.oc, "sub": it.sub}
			groups[key].n += 1
			groups[key].box = groups[key].box.merge(it.a)
			pieces.append(it)
		print("[clutter151] === ", k, " meshes ", pieces.size(), " owners ", groups.size())
		var keys := groups.keys(); keys.sort()
		for g in keys:
			var b: AABB = groups[g].box
			print("[clutter151] ", k, " owner ", g, " (", groups[g].cls, ") sub ", groups[g].sub, " n=", groups[g].n, " box ", b.position.snapped(Vector3.ONE * 0.1), " ", b.size.snapped(Vector3.ONE * 0.1))
		# interpenetrating chunky props (0.5..9 m) from different owners
		var chunk := pieces.filter(func(it): var m := maxf(it.a.size.x, maxf(it.a.size.y, it.a.size.z)); return m >= 0.5 and m <= 9.0 and it.a.size.y > 0.3)
		var out := []
		for i in chunk.size():
			for j in range(i + 1, chunk.size()):
				var A: AABB = chunk[i].a; var B: AABB = chunk[j].a
				if chunk[i].o == chunk[j].o: continue
				var ov := A.intersection(B)
				if ov.size.x > 0.25 and ov.size.y > 0.25 and ov.size.z > 0.25:
					out.append([ov.get_volume(), "%s | %s  overlap %s at %s" % [chunk[i].o, chunk[j].o, ov.size.snapped(Vector3.ONE * 0.1), (ov.position + ov.size * 0.5).snapped(Vector3.ONE * 0.1)]])
		out.sort_custom(func(a, b): return a[0] > b[0])
		print("[clutter151] ", k, " interpenetrations ", out.size())
		for o in out.slice(0, 60): print("[clutter151] ", k, " X ", o[1])
	get_tree().quit()
