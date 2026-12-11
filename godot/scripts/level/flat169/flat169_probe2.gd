extends Node
## dev only: `--flat169-scan=cx,cz,r` lists TorusMesh/Decal/large unshaded things near a world point.
func _ready() -> void:
	var f := FileAccess.open("/tmp/flat169_scan.txt", FileAccess.WRITE)
	var spec := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--flat169-scan="): spec = a.substr(15)
	var p := spec.split(",")
	var c := Vector3(float(p[0]), 0, float(p[1])); var r := float(p[2])
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 8.0): return
	for n in get_tree().root.find_children("*", "Node3D", true, false):
		if n.get_class() in ["MeshInstance3D", "StaticBody3D", "CollisionShape3D", "Node3D", "Skeleton3D", "BoneAttachment3D", "AnimatableBody3D"] and not (n is MeshInstance3D and false): continue
		var pos: Vector3 = (n as Node3D).global_position
		if Vector2(pos.x - c.x, pos.z - c.z).length() > r: continue
		var isw := false
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			isw = true
		isw = true
		if isw:
			var info := ""
			if n is MeshInstance3D:
				var mi := n as MeshInstance3D
				info = mi.mesh.get_class()
				if mi.mesh is TorusMesh: info += " in=%.2f out=%.2f" % [mi.mesh.inner_radius, mi.mesh.outer_radius]
				if mi.mesh is QuadMesh or mi.mesh is PlaneMesh: info += " size=%s" % str(mi.mesh.size)
				var m: Material = mi.material_override
				if m == null and mi.mesh.get_surface_count() > 0: m = mi.get_active_material(0)
				if m is StandardMaterial3D: info += " alb=%s unsh=%s tex=%s" % [(m as StandardMaterial3D).albedo_color.to_html(), (m as StandardMaterial3D).shading_mode == 0, (m as StandardMaterial3D).albedo_texture != null]
				elif m is ShaderMaterial: info += " shader=" + (m as ShaderMaterial).shader.resource_path.get_file()
				info += " scale=%s" % str((mi.global_transform.basis.get_scale()).snapped(Vector3.ONE * 0.01))
			f.store_line("%s %s pos=%s %s path=%s" % [n.name, n.get_class(), pos.snapped(Vector3.ONE * 0.1), info, str(n.get_path())]); f.flush()
	f.store_line("done"); f.flush(); get_tree().quit()
