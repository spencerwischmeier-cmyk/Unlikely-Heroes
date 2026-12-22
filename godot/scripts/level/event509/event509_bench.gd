extends "res://scripts/level_skyharbor.gd"
## event509 bench (dev, event509_bench.tscn): event78's seven moments from its own builders, in a row. On lavapipe Forward+:
## ... -- --quality=pc --event509-out=<prefix> [--no-event509]
func _physics_process(_dt: float) -> void: pass
func _ready() -> void:
	var Mn = load("res://scripts/main.gd").new()
	Mn._build_environment()
	for c in Mn.get_children(): Mn.remove_child(c); add_child(c)
	(Mn.env as Environment).sdfgi_enabled = false; (Mn.env as Environment).volumetric_fog_enabled = false
	Mn.free()
	Game.level = self
	box(Vector3(0, -0.1, 0), Vector3(90, 0.2, 40), M.std(Color(0.5, 0.45, 0.4)))
	islands = { x = Rect2(-45, -20, 90, 40) }
	var E = load("res://scripts/level/event78/event78.gd").new(); add_child(E); E.plan = []; E.set_physics_process(false); E.set_process(false)
	await get_tree().physics_frame; await get_tree().physics_frame
	var at := { fruit = -30.0, valve = -22.0, bell = -14.0, lamps = -6.0, lift = 14.0, kite = 22.0, pinwheel = 30.0 }
	for id in at:
		var root := Node3D.new(); E.add_child(root); root.position = Vector3(at[id], 0, 0)
		var m := { id = id, pos = root.position, root = root, yaw = 0.0, fired = false, cd = 0.0, island = "x" }
		E.M[id] = m; E.call("_build_" + id, m)
		if E.get("E509") != null: E.E509.refit(m)
	E.M.lift.car.position.y = 0.6; E.M.lift.car.rotation = Vector3.ZERO; E.M.lift.worker.visible = true; E.M.lift.arm.rotation.z = -2.3
	E.M.bell.tug.visible = true; E.M.bell.tug.position = Vector3(4.2, 1.8, 0)
	(E.M.lamps.lamps[0] as MeshInstance3D).material_override = E.mat(Color(1.0, 0.85, 0.5), 2.6, 0.3)
	var cam := Camera3D.new(); cam.fov = 45; add_child(cam); cam.current = true
	get_viewport().disable_3d = true
	for k in 30: await get_tree().process_frame
	print("[event509] built, hat ", E.M.lift.hat.global_transform if E.M.lift.has("hat") else null)
	var n := 0
	for v in [[Vector3(-28.0, 2.6, 5.4), Vector3(-30, 3.0, 1.2)], [Vector3(-20.6, 1.9, 2.8), Vector3(-22, 0.8, 0)], [Vector3(-11.4, 2.4, 6.4), Vector3(-11.7, 1.9, 0)], [Vector3(-4.6, 1.8, 4.6), Vector3(-4.8, 1.5, 0)], [Vector3(15.4, 2.0, 4.6), Vector3(14, 1.7, 0)], [Vector3(22.9, 2.6, 3.6), Vector3(22, 2.7, 0.5)], [Vector3(30.6, 1.7, 3.0), Vector3(30, 0.9, 0)]]:
		cam.global_position = v[0]; cam.look_at(v[1])
		get_viewport().disable_3d = false
		for k in 6: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--event509-out="): get_viewport().get_texture().get_image().save_png("%s_%d.png" % [a.substr(15), n])
		n += 1
	get_tree().quit()
