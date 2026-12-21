extends Node
## cam495 dev stills (`--cam495-shots=<dir>`, `--cam495-shots-at=x,y,z,yaw_deg,pitch_deg;...`, `--cam495-shots-tag=`): Vesk stood at
## each spot, the rig given 1.5 s, one picture saved. Under xvfb (headless draws nothing and can't read multimeshes). With
## `--cam495-fight` the stalls are passed as in a fight. Prints "[c495s]" lines and quits.
func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return d

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().create_timer(12.0, true, false, true).timeout
	RenderingServer.render_loop_enabled = false        # (software drawing is slow: only the saved frames are drawn)
	var U := preload("res://scripts/level/cam495/cam495_units.gd")
	for k in 1200:
		if U._state == 2 or not U.ON: break
		await get_tree().process_frame
	var dir := _arg("--cam495-shots", "/tmp")
	var i := 0
	for s in _arg("--cam495-shots-at", "-73,0.1,46.9,0,0").split(";"):
		var v := s.split_floats(",")
		var pl: Node3D = Game.player
		pl.global_position = Vector3(v[0], v[1], v[2]); pl.set("velocity", Vector3.ZERO)
		var rig = Game.cam
		for k in 200:
			rig.yaw = deg_to_rad(v[3]); rig.pitch = deg_to_rad(v[4])
			await get_tree().physics_frame
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		var c: Vector3 = rig.camera.global_position
		var hid: Array = []
		var d: Node = Game.level.get_node_or_null("Cam187")
		if d: for k in d.hid: hid.append(String(d.hid[k].u.name) + str((d.hid[k].u.box as AABB).get_center().snapped(Vector3.ONE * 0.1)))
		print("[c495s] %d at %s boom %.2f lens %s hidden %s" % [i, s, rig._boom_len, c.snapped(Vector3.ONE * 0.01), hid])
		get_viewport().get_texture().get_image().save_jpg("%s/%s_%d.jpg" % [dir, _arg("--cam495-shots-tag", "s"), i], 0.88)
		RenderingServer.render_loop_enabled = false
		if OS.get_cmdline_user_args().has("--cam495-shots-what"):          # what is still drawn between the lens and him
			var ax: Vector3 = pl.global_position + Vector3(0, 1.0, 0)
			for n in Game.level.find_children("*", "GeometryInstance3D", true, false):
				if n.layers == 0 or not n.is_visible_in_tree(): continue
				var bs: Array = []
				if n is MeshInstance3D and n.mesh: bs.append(n.global_transform * n.get_aabb())
				elif n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh and n.multimesh.instance_count < 2000:
					for k in n.multimesh.instance_count: bs.append(n.global_transform * n.multimesh.get_instance_transform(k) * n.multimesh.mesh.get_aabb())
				for b in bs:
					if b.size.length() > 0.3 and b.size.length() < 60.0 and b.grow(0.5).intersects_segment(c, ax) != null and b.get_center().distance_to(ax) > 0.8: print("[c495s]    %s/%s n%d box %s %s" % [n.get_parent().name, n.name, bs.size(), b.get_center().snapped(Vector3.ONE * 0.1), b.size.snapped(Vector3.ONE * 0.1)])
		i += 1
	get_tree().quit()
