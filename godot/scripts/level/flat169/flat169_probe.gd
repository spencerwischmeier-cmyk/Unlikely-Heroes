extends Node
## dev only: `--flat169-probe=px,pz,fx,fz;sx,sy|sx,sy...` puts the audit camera at (px,pz) facing (fx,fz) and lists meshes whose AABB the screen-pixel rays cross.
var _f: FileAccess
func _out(t: String) -> void:
	_f.store_line(t); _f.flush()
func _ready() -> void:
	_f = FileAccess.open("/tmp/flat169_probe.txt", FileAccess.WRITE); _out("start")
	var spec := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--flat169-probe="): spec = a.substr(16)
	var parts := spec.split(";")
	var pp := parts[0].split(",")
	var ph := Vector3(float(pp[0]), float(pp[1]), float(pp[2])); var fc := Vector3(float(pp[3]), float(pp[1]), float(pp[4]))
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 8.0): return
	var game := get_tree().root.get_node("Game")
	game.player.global_position = ph
	var d := Vector3(fc.x - ph.x, 0, fc.z - ph.z).normalized()
	var cam := Camera3D.new(); get_parent().add_child(cam); cam.fov = 65.0; cam.current = true
	cam.global_position = ph - d * 6.0 + Vector3(0, 3.0, 0); cam.look_at(ph + d * 4.0 + Vector3(0, 1.0, 0))
	await get_tree().process_frame; await get_tree().process_frame
	for i in 25:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/flat169_probe.png")
	if parts.size() > 2:
		for nm in parts[2].split(","):
			if nm == "SHADOWS_OFF":
				for l in get_tree().root.find_children("*", "Light3D", true, false): (l as Light3D).shadow_enabled = false
				for i in 6:
					if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("/tmp/flat169_hide_SHADOWS_OFF.png"); _out("hid shadows"); continue
			var nd := get_parent().get_node_or_null(nm)
			if nd == null: nd = get_tree().root.find_child(nm, true, false)
			if nd == null: _out("no node " + nm); continue
			nd.visible = false
			for i in 6:
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/flat169_hide_%s.png" % nm)
			nd.visible = true
			_out("hid " + nm)
	var meshes := get_tree().root.find_children("*", "MeshInstance3D", true, false)
	for pix in parts[1].split("|"):
		var q := pix.split(",")
		var sp := Vector2(float(q[0]), float(q[1]))
		var o := cam.project_ray_origin(sp); var n := cam.project_ray_normal(sp)
		var hits := []
		var sps: PhysicsDirectSpaceState3D = cam.get_world_3d().direct_space_state
		var rq := PhysicsRayQueryParameters3D.create(o, o + n * 80.0)
		var rh := sps.intersect_ray(rq)
		if not rh.is_empty():
			var co: Node = rh.collider
			_out("  PHYS %s at %s path=%s" % [co.name, str(rh.position), str(co.get_path())])
			for ch in co.get_children(): _out("     child %s %s" % [ch.name, ch.get_class()])
		for m in meshes:
			var mi := m as MeshInstance3D
			if mi.mesh == null or not mi.is_visible_in_tree(): continue
			var bb := mi.global_transform * mi.get_aabb()
			bb = bb.grow(0.05)
			var h = bb.intersects_ray(o, n)
			if h != null:
				var mat: Material = mi.material_override
				if mat == null and mi.mesh.get_surface_count() > 0: mat = mi.get_active_material(0)
				var s := "-"
				if mat is StandardMaterial3D: s = "std alb=%s unsh=%s" % [(mat as StandardMaterial3D).albedo_color.to_html(), (mat as StandardMaterial3D).shading_mode == 0]
				elif mat is ShaderMaterial: s = "shader " + (mat as ShaderMaterial).shader.resource_path.get_file()
				hits.append([o.distance_to(h), "%s %s size=%s ctr=%s %s par=%s/%s" % [mi.name, mi.mesh.get_class(), bb.size.snapped(Vector3.ONE * 0.1), bb.get_center().snapped(Vector3.ONE * 0.1), s, mi.get_parent().name, mi.get_parent().get_parent().name]])
		hits.sort_custom(func(a, b): return a[0] < b[0])
		_out("PIXEL %s" % pix)
		for i in mini(hits.size(), 12): _out("  %.1f %s" % [hits[i][0], hits[i][1]])
	_out("done"); get_tree().quit()
