extends Node
## dev only: `--look183-scan=x0,x1,y0,y1,z0,z1[,minw]` lists every visual (mesh, multimesh, decal, sprite, label, CSG) whose world AABB
## touches that box and is at least minw metres wide on x or z (default 0). Writes /tmp/look183_scan.txt, then quits.
func _ready() -> void:
	var f := FileAccess.open("/tmp/look183_scan.txt", FileAccess.WRITE)
	var spec := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--look183-scan="): spec = a.substr(15)
	var p := spec.split(",")
	var box := AABB(Vector3(float(p[0]), float(p[2]), float(p[4])), Vector3(float(p[1]) - float(p[0]), float(p[3]) - float(p[2]), float(p[5]) - float(p[4])))
	var minw := float(p[6]) if p.size() > 6 else 0.0
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 10.0): return
	for n in get_tree().root.find_children("*", "VisualInstance3D", true, false):
		var v := n as VisualInstance3D
		if not v.is_visible_in_tree(): continue
		var bb := v.global_transform * v.get_aabb()
		if not bb.intersects(box): continue
		if maxf(bb.size.x, bb.size.z) < minw: continue
		var info := v.get_class()
		if v is MeshInstance3D and (v as MeshInstance3D).mesh:
			var mi := v as MeshInstance3D
			info += " " + mi.mesh.get_class() + " " + mi.mesh.resource_path.get_file()
			var m: Material = mi.material_override
			if m == null and mi.mesh.get_surface_count() > 0: m = mi.get_active_material(0)
			if m is StandardMaterial3D:
				var sm := m as StandardMaterial3D
				info += " alb=%s unsh=%s tex=%s emi=%s" % [sm.albedo_color.to_html(), sm.shading_mode == 0, sm.albedo_texture != null, sm.emission_enabled]
			elif m is ShaderMaterial: info += " shader=" + str((m as ShaderMaterial).shader.resource_path.get_file())
		elif v is MultiMeshInstance3D and (v as MultiMeshInstance3D).multimesh:
			var mm := (v as MultiMeshInstance3D).multimesh
			info += " n=%d mesh=%s" % [mm.instance_count, mm.mesh.get_class() if mm.mesh else "-"]
		elif v is Decal:
			var d := v as Decal
			info += " tex=%s size=%s" % [d.texture_albedo.resource_path if d.texture_albedo else "gen", str(d.size)]
		f.store_line("%s  bb=%s+%s  %s  path=%s" % [v.name, str(bb.position.snapped(Vector3.ONE * 0.1)), str(bb.size.snapped(Vector3.ONE * 0.1)), info, str(v.get_path())])
	f.store_line("-- level children"); var kids := []
	for c in get_parent().get_children(): kids.append(c.name)
	f.store_line(",".join(kids))
	f.store_line("-- root children"); kids = []
	for c in get_tree().root.get_children(): kids.append(c.name)
	f.store_line(",".join(kids))
	f.store_line("done"); f.close(); get_tree().quit()
