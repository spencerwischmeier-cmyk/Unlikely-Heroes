extends Node
## fix354 test helper (`--fix354-who=x,y,z[,x,y,z...]`): 14 s in, lists the visible meshes whose box holds each point, with what fly339's map
## builder makes of them (skipped by name / material, or marked: how many map cells lie within 1.5 m of the point), then quits.
const F := preload("res://scripts/level/fly339/fly339.gd")
func _ready() -> void:
	_run.call_deferred()
func _run() -> void:
	await get_tree().create_timer(14.0).timeout
	var pts: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fix354-who="):
			var f := a.substr(13).split_floats(",")
			for i in range(0, f.size() - 2, 3): pts.append(Vector3(f[i], f[i + 1], f[i + 2]))
	var m = F.me
	for p: Vector3 in pts:
		print("[fix354-who] point ", p)
		var st: Array = [Game.main]
		while not st.is_empty():
			var n: Node = st.pop_back()
			for c in n.get_children(): st.append(c)
			if not (n is GeometryInstance3D) or not (n as GeometryInstance3D).is_visible_in_tree(): continue
			var g := n as GeometryInstance3D
			var mesh: Mesh = null
			var xfs: Array = [g.global_transform]
			if g is MeshInstance3D: mesh = (g as MeshInstance3D).mesh
			elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
				mesh = (g as MultiMeshInstance3D).multimesh.mesh
				xfs = []
				var kept = g.get_meta("xfs") if g.has_meta("xfs") else (g.get_meta("xforms") if g.has_meta("xforms") else null)
				if kept is Array: for xf in kept: if xf is Transform3D: xfs.append(g.global_transform * (xf as Transform3D))
			if mesh == null: continue
			for xf: Transform3D in xfs:
				if not (xf * mesh.get_aabb()).grow(0.6).has_point(p): continue
				var mats := []
				for i in mesh.get_surface_count():
					var mt := mesh.surface_get_material(i)
					mats.append("%s/%s" % [mt.get_class() if mt else "-", ("tr%d" % (mt as BaseMaterial3D).transparency) if mt is BaseMaterial3D else (String((mt as ShaderMaterial).shader.resource_path).get_file() if mt is ShaderMaterial and (mt as ShaderMaterial).shader else "")])
				var box: AABB = xf * mesh.get_aabb()
				print("[fix354-who]   %s  node=%s  mesh=%s  box=%s..%s  mats=%s  skip=%s  mm=%s" % [n.get_path(), n.name, mesh.resource_name, str(box.position.snapped(Vector3.ONE * 0.1)), str(box.end.snapped(Vector3.ONE * 0.1)), str(mats), str(m._skip(g, mesh)) if m else "?", str(g is MultiMeshInstance3D)])
	get_tree().quit()
