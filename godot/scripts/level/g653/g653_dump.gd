extends Node
## g653 (dev only, `--g653-dump=<dir>`): saves every different code-made or model mesh of the built level that is lit, solid and casts, with
## where it stands, for g653_bench.gd to draw one by one on Forward+. Headless, best with `--no-batch` so pieces keep their names.
var dir := ""
var t := 0.0
var done := false
func _ready() -> void: process_mode = Node.PROCESS_MODE_ALWAYS
func _process(dt: float) -> void:
	if done: return
	t += dt
	var b = Game.main.get_node_or_null("ZzzBatcher") if Game.main else null
	if t < 14.0 or (b != null and "done" in b and not b.done and t < 240.0): return
	done = true
	for a in OS.get_cmdline_user_args(): if a.begins_with("--g653-dump="): dir = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(dir)
	var ids := {}; var list := []
	var st: Array = [Game.level]
	while not st.is_empty():
		var n: Node = st.pop_back()
		if n is CollisionObject3D and not (n is StaticBody3D): continue
		if n.is_in_group("bots") or String(n.scene_file_path).get_file().begins_with("cit_"): continue
		for c in n.get_children(): st.append(c)
		if not (n is MeshInstance3D or n is MultiMeshInstance3D) or not n.is_visible_in_tree(): continue
		var g := n as GeometryInstance3D
		var m: Mesh = null; var cnt := 1; var xf := g.global_transform
		if n is MeshInstance3D: m = n.mesh
		elif n.multimesh:
			m = n.multimesh.mesh; cnt = n.multimesh.instance_count
			if n.has_meta("xfs") and n.get_meta("xfs").size() > 0: xf = xf * (n.get_meta("xfs")[0] as Transform3D)
		if not (m is ArrayMesh) or m.get_surface_count() == 0: continue
		var id := m.get_instance_id()
		if ids.has(id): list[ids[id]].n += cnt; continue
		var solid := []; var cull := []
		for i in m.get_surface_count():
			var mt: Material = g.material_override
			if mt == null and n is MeshInstance3D: mt = n.get_surface_override_material(i)
			if mt == null: mt = m.surface_get_material(i)
			var ok := true; var two := false
			if mt is BaseMaterial3D: ok = mt.transparency == 0 and mt.shading_mode != 0; two = mt.cull_mode == BaseMaterial3D.CULL_DISABLED
			elif mt is ShaderMaterial and mt.shader:
				var c: String = mt.shader.code; ok = not c.contains("unshaded") and not (c.contains("ALPHA") and not c.contains("ALPHA_SCISSOR")); two = c.contains("cull_disabled")
			solid.append(ok); cull.append(two)
		if not solid.has(true): continue
		ids[id] = list.size()
		var am := ArrayMesh.new(); var tris := 0
		for i in m.get_surface_count():
			if m.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES: solid[i] = false; continue
			if solid[i]: tris += (m.surface_get_array_index_len(i) if m.surface_get_array_index_len(i) > 0 else m.surface_get_array_len(i)) / 3
		am = m.duplicate()
		for i in am.get_surface_count(): am.surface_set_material(i, null)
		ResourceSaver.save(am, "%s/%d.res" % [dir, list.size()])
		var ab := m.get_aabb()
		list.append({ id = list.size(), n = cnt, tris = tris, solid = solid, two = cull, cast = g.cast_shadow, shadow = m.shadow_mesh != null, path = String(Game.level.get_path_to(n)), res = m.resource_path, name = m.resource_name,
			mats = range(m.get_surface_count()).map(func(i): return m.surface_get_material(i).resource_name if m.surface_get_material(i) else ""),
			xf = var_to_str(xf), size = var_to_str(ab.size * xf.basis.get_scale()) })
	var f := FileAccess.open(dir + "/list.json", FileAccess.WRITE); f.store_string(JSON.stringify(list)); f.close()
	print("[g653] %d meshes saved" % list.size()); get_tree().quit()
