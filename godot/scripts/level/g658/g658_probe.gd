extends "res://scripts/level/lightsrc356/lightsrc356_probe.gd"
## g658 census (dev only, `--g658-probe=<file>`; needs a real renderer for the MultiMeshes, GL with --draw309-pc is fine): every glowing
## surface point, light and light-pool decal of the built level, for g658_census.py, which gathers the points into lamps and tells which
## lamps light nothing round them, and which lights and pools have no lamp.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; get_viewport().disable_3d = true
	var path := _arg("--g658-probe")
	while gtime < float(_arg("--g658-wait", "30")): await get_tree().physics_frame
	var L: Node = Game.level; var f := FileAccess.open(path, FileAccess.WRITE)
	for g in L.find_children("*", "GeometryInstance3D", true, false):
		if not (g is MeshInstance3D or g is MultiMeshInstance3D) or not g.is_visible_in_tree(): continue
		var mesh: Mesh = null; var xfs: Array[Transform3D] = []
		if g is MeshInstance3D: mesh = g.mesh; xfs = [g.global_transform]
		elif g.multimesh:
			mesh = g.multimesh.mesh
			for i in (g.multimesh.visible_instance_count if g.multimesh.visible_instance_count >= 0 else g.multimesh.instance_count): xfs.append(g.global_transform * g.multimesh.get_instance_transform(i))
		if mesh == null: continue
		for i in mesh.get_surface_count():
			var m: Material = g.material_override
			if m == null and g is MeshInstance3D: m = g.get_surface_override_material(i)
			if m == null: m = mesh.surface_get_material(i)
			var ab := mesh.get_aabb()
			if m is BaseMaterial3D and m.transparency != 0 and (ab.size.y < 0.05) and (m.blend_mode == BaseMaterial3D.BLEND_MODE_ADD or m.emission_enabled or m.shading_mode == 0) or (m is ShaderMaterial and m.shader and m.shader.code.contains("blend_add") and ab.size.y < 0.05):
				for xf in xfs:
					var s := ab.size * xf.basis.get_scale(); f.store_line("POOL\t%s\t%.2f %.2f %.2f\t%.2f\t%.2f" % [L.get_path_to(g), xf.origin.x, xf.origin.y, xf.origin.z, maxf(s.x, s.z), xf.basis.y.normalized().y])
				continue
			var c := _emission(m)
			if m is ShaderMaterial and m.shader and c == Color.BLACK and m.shader.code.contains("EMISSION"): f.store_line("SHADER\t%s\t%s\t%d" % [L.get_path_to(g), m.shader.resource_path.get_file(), xfs.size()])
			if c.get_luminance() < 0.4: continue
			var v: PackedVector3Array = mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]; var step := maxi(1, v.size() / (600 if g is MeshInstance3D else 150))
			for k in xfs.size():
				var ln := PackedStringArray()
				for j in range(0, v.size(), step): var w := xfs[k] * v[j]; ln.append("%.2f %.2f %.2f" % [w.x, w.y, w.z])
				f.store_line("GLOW\t%s#%d:%d\t%s\t%.2f %.2f %.2f\t%s" % [L.get_path_to(g), i, k, m.resource_name if m.resource_name != "" else m.resource_path.get_file(), c.r, c.g, c.b, ",".join(ln)])
	for l: Light3D in L.find_children("*", "Light3D", true, false):
		if l is DirectionalLight3D: continue
		var p := l.global_position
		f.store_line("LIGHT\t%s\t%.2f %.2f %.2f\t%.2f\t%.1f\t%s\t%s\t%s\t%s" % [L.get_path_to(l), p.x, p.y, p.z, l.light_energy, l.omni_range if l is OmniLight3D else l.spot_range, l.is_visible_in_tree(), "%.0f" % (l.distance_fade_begin + l.distance_fade_length) if l.distance_fade_enabled else "-", _hex(l.light_color), "omni" if l is OmniLight3D else "spot"])
	f.close(); print("[g658] census written"); get_tree().quit()
