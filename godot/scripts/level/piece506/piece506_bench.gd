extends "res://scripts/level_skyharbor.gd"
## piece506 bench (dev, piece506_bench.tscn): the runaway drum and the Tow Line's barge, winch, chains and claws from
## setpieces.gd's own builders, held still. On lavapipe Forward+: ... -- --quality=pc --piece506-out=<prefix> [--no-piece506]
func _physics_process(_dt: float) -> void: pass
func _ready() -> void:
	var Mn = load("res://scripts/main.gd").new()
	Mn._build_environment()
	for c in Mn.get_children(): Mn.remove_child(c); add_child(c)
	(Mn.env as Environment).sdfgi_enabled = false; (Mn.env as Environment).volumetric_fog_enabled = false
	Mn.free()
	Game.level = self
	box(Vector3(0, -0.1, 0), Vector3(30, 0.2, 30), M.std(Color(0.5, 0.45, 0.4)), false)
	var S = load("res://scripts/systems/setpieces.gd"); var sp = S.new()
	var d: Node3D = sp._drum_build(); d.position = Vector3(0, S.DRUM_R, 0)
	moving_platform(Vector3(100, 4, 0), Vector3(60, 4, 40), 30.0, Vector3(5, 0.6, 5))
	sp.lift_m = movers[0]
	sp.run = { id = "lift", t = 0.0, off = 0.0, u = S.U_HOOK, clamps = [], chains = [], barge_mode = "in" }
	sp._barge_spawn(); sp.run.barge_k = 1.0
	var bd: Node3D = movers[0].body; bd.sync_to_physics = false; bd.position = sp._lift_path(S.U_HOOK)
	var side: Vector3 = sp._lift_side()
	for o in [Vector3(2.1 * signf(side.x), 0.3, -1.6 * signf(side.z)), Vector3(-1.6 * signf(side.x), 0.3, 2.1 * signf(side.z))]:
		var c = S.Clamp.new(); c.owner_node = sp; bd.add_child(c); c.position = o; c.rotation.y = atan2(side.x, side.z); sp.run.clamps.append(c); c.set_process(false)
	var lk = S.Clamp.new(); lk.owner_node = sp; lk.on_barge = true; lk.big = true
	sp.run.winch.add_child(lk); lk.position = Vector3(0, -0.2, 0); sp.run.clamps.append(lk)
	sp._barge_tick(0.0)
	var cam := Camera3D.new(); cam.fov = 40; add_child(cam); cam.current = true
	get_viewport().disable_3d = true
	for k in 30: await get_tree().process_frame
	print("[piece506] built, chains ", sp.run.chains.size())
	var w: Vector3 = sp.run.winch.global_position; var cl: Vector3 = sp.run.clamps[0].global_position; var up := Vector3.UP
	var n := 0
	for v in [[Vector3(6.5, 3.0, 9.0), Vector3(0, S.DRUM_R, 0)], [Vector3(1.6, 2.6, S.DRUM_W * 0.5 + 3.0), Vector3(0.2, S.DRUM_R * 1.2, S.DRUM_W * 0.5)],
			[cl + side * 2.0 + side.cross(up) * 2.4 + up * 1.2, cl + up * 0.2], [w - side * 6.0 + side.cross(up) * 3.0 + up * 1.5, w], [bd.position - side * 7.0 + up * 4.0 + side.cross(up) * 3.0, bd.position.lerp(w, 0.5)]]:
		cam.global_position = v[0]; cam.look_at(v[1])
		get_viewport().disable_3d = false
		for k in 6: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--piece506-out="): get_viewport().get_texture().get_image().save_png("%s_%d.png" % [a.substr(15), n])
		n += 1
	sp.free(); get_tree().quit()
