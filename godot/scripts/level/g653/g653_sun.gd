extends Node
## g653 (dev only, `--g653-sun=<file>`): writes every solid triangle of the built level that throws a shadow, with whether its material is
## one-sided, for g653_sun.c, which looks down the sun's rays for places where only the back of a one-sided face is in the way: the engine
## leaves such faces out of the shadow, so light falls through the roof. Needs a real renderer (GL is fine) to read the MultiMeshes.
var t := 0.0
var done := false
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; get_viewport().disable_3d = true
func _process(dt: float) -> void:
	if done: return
	t += dt
	var b = Game.main.get_node_or_null("ZzzBatcher") if Game.main else null
	if t < 14.0 or (b != null and "done" in b and not b.done and t < 240.0): return
	done = true
	var path := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--g653-sun="): path = a.get_slice("=", 1)
	var f := FileAccess.open(path, FileAccess.WRITE); var names := FileAccess.open(path + ".txt", FileAccess.WRITE)
	var s: Vector3 = Game.main.sun.global_basis.z.normalized(); var up: Vector3 = Game.main.sun.global_basis.y.normalized(); var rt := up.cross(s)
	for v: Vector3 in [rt, up, s]: f.store_float(v.x); f.store_float(v.y); f.store_float(v.z)
	var st: Array = [Game.level]; var id := 0; var tris := 0
	while not st.is_empty():
		var n: Node = st.pop_back()
		if n is CollisionObject3D and not (n is StaticBody3D or n is AnimatableBody3D): continue
		if n.is_in_group("bots") or String(n.scene_file_path).get_file().begins_with("cit_"): continue
		for c in n.get_children(): st.append(c)
		if not (n is MeshInstance3D or n is MultiMeshInstance3D) or not n.is_visible_in_tree(): continue
		var g := n as GeometryInstance3D
		if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or n.has_meta(&"g653_skip"): continue
		var m: Mesh = null; var xfs: Array[Transform3D] = []
		if n is MeshInstance3D: m = n.mesh; xfs = [g.global_transform]
		elif n.multimesh:
			m = n.multimesh.mesh
			var c: int = n.multimesh.visible_instance_count if n.multimesh.visible_instance_count >= 0 else n.multimesh.instance_count
			for i in c: xfs.append(g.global_transform * n.multimesh.get_instance_transform(i))
		if m == null: continue
		for i in m.get_surface_count():
			if m is ArrayMesh and m.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES: continue
			var mt: Material = g.material_override
			if mt == null and n is MeshInstance3D: mt = n.get_surface_override_material(i)
			if mt == null: mt = m.surface_get_material(i)
			var one := true
			if mt is BaseMaterial3D:
				if mt.transparency == 1 or mt.transparency == 4 and false: continue
				one = mt.cull_mode == BaseMaterial3D.CULL_BACK
			elif mt is ShaderMaterial and mt.shader:
				var c: String = mt.shader.code
				if c.contains("ALPHA") and not c.contains("ALPHA_SCISSOR"): continue
				one = not c.contains("cull_disabled")
			if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED: one = false
			var a := m.surface_get_arrays(i); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ix = a[Mesh.ARRAY_INDEX]
			if ix == null or ix.is_empty(): ix = PackedInt32Array(range(v.size()))
			for xf in xfs:
				f.store_32(id); f.store_32(int(one)); f.store_32(int(xf.basis.determinant() < 0.0)); f.store_32(v.size()); f.store_32(ix.size())
				f.store_buffer((xf * v).to_byte_array()); f.store_buffer(ix.to_byte_array()); tris += ix.size() / 3
			names.store_line("%d\t%s\t%d\t%s\t%d\t%s" % [id, Game.level.get_path_to(n), i, mt.resource_name if mt else "-", xfs.size(), m.resource_path.get_file()])
			id += 1
	f.close(); names.close()
	print("[g653] %d surfaces, %d triangles" % [id, tris]); get_tree().quit()
