extends Node
## cam325 test helper (`--cam325-drop=x,z`, world metres on the arena floor): 3 s in, puts one landed crane-drop crate there, built like
## yard_life's (1.3 m painted box + hazard plate, no collider) and listed in its drops so cam187 / cam325 treat it as the real thing. It
## stays (life 999 s) and prints how many frames it stayed drawn after landing (lens placed by a --cam293-case beside it).
func _ready() -> void:
	var at := Vector3.ZERO
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cam325-drop="):
			var p := a.substr(14).split(","); at = Vector3(float(p[0]), 0.65, float(p[1]))
	var want = null                            # with a --cam293-case, wait until its lens is in place (rig settled) first
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cam293-case="):
			var l := a.substr(14).split(":")[2].split(","); want = Vector3(float(l[0]), float(l[1]), float(l[2]))
	await get_tree().create_timer(3.0).timeout
	if want != null:
		var ok := 0
		while ok < 20:
			await get_tree().process_frame
			var cam := get_viewport().get_camera_3d()
			ok = ok + 1 if cam != null and cam.global_position.distance_to(want) < 1.0 else 0
	var life: Node3D = Game.level.get_node_or_null("Spread_yard/YardLife")
	if life == null: print("[cam325-drop] no YardLife"); return
	var reps := 1
	for a in OS.get_cmdline_user_args(): if a.begins_with("--cam325-drop-n="): reps = int(a.substr(16))
	var old: Dictionary = {}
	var times: Array = []
	for r in reps:
		# a new crate where the last one was, made the same frame the last one is freed (as when a drop expires while the next
		# is made: the YardLife child count stays the same)
		if not old.is_empty(): life.drops.erase(old); (old.node as Node).queue_free()
		var n := Node3D.new(); life.add_child(n); n.global_position = at
		var c := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(1.3, 1.3, 1.3); c.mesh = bm
		var mt := StandardMaterial3D.new(); mt.albedo_color = Color(0.9, 0.65, 0.18); mt.roughness = 0.6; c.material_override = mt; n.add_child(c)
		var h := MeshInstance3D.new(); var hm := BoxMesh.new(); hm.size = Vector3(1.0, 0.25, 0.02); h.mesh = hm; h.position = Vector3(0, 0, 0.66)
		var ht := StandardMaterial3D.new(); ht.albedo_color = Color(0.1, 0.1, 0.1); h.material_override = ht; n.add_child(h)
		old = { node = n, vel = 0.0, target = life.to_local(at), landed = true, life = 999.0, ring = null }
		life.drops.append(old)
		var t0 := Time.get_ticks_msec(); var hid := -1.0
		var span := 3.0 + 0.37 * r              # stagger against the 2 s relist
		while (Time.get_ticks_msec() - t0) / 1000.0 < span:
			await get_tree().process_frame
			if hid < 0.0 and c.layers == 0: hid = (Time.get_ticks_msec() - t0) / 1000.0
		times.append(hid)
		print("[cam325-drop] crate %d at %s: %s" % [r + 1, at, ("hidden after %.2f s" % hid) if hid >= 0.0 else "NEVER hidden (%.1f s)" % span])
	print("[cam325-drop] RESULT ", times)
