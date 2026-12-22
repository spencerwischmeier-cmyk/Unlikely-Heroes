extends Node
## `--find526-shots=<dir>` (xvfb, --no-title --no-bots --no-cutscenes --no-capture --quality=pc --draw309-pc): stills of the props the
## small finds hang on, the same views with and without --no-find526, then quits. `_duck` = the topiary once clipped.
var dir := ""
var _body: Node

func _ready() -> void: _run.call_deferred()

func _run() -> void:
	RenderingServer.render_loop_enabled = false
	await get_tree().create_timer(24.0).timeout
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	var cam := Camera3D.new(); cam.fov = 50.0; cam.far = 2000.0; Game.level.add_child(cam)
	DirAccess.make_dir_recursive_absolute(dir)
	Game.player.set_physics_process(false)
	var T: Node = Game.level.get_node_or_null("TerracePolish"); var P: Node = Game.level.get_node_or_null("PlazaPolish"); var J: Node = Game.level.get_node_or_null("JunkOpening")
	var top: Node3D; var steam: Node3D; var bus: Node3D; var clank: Node3D
	for n in T.find_children("*", "StaticBody3D", true, false):
		if "duck" in n: top = n
		if "lid_flying" in n: steam = n
	for n in P.find_children("*", "StaticBody3D", true, false): if "crank" in n: bus = n
	for n in J.find_children("*", "StaticBody3D", true, false): if "balls" in n: clank = n
	var views := []            # name, centre, distance, front
	if steam: views.append(["steamer", steam.global_position + Vector3(0, 0.85, 0), 2.4, steam.global_basis.z])
	if T._sack: views.append(["sack", T._sack.global_position + Vector3(0, 0.55, 0), 2.8, Vector3(0, 0, 1)])
	if top: views.append(["topiary", top.global_position + Vector3(0, 1.1, 0), 3.4, top.global_basis.z])
	if top: views.append(["topiary_duck", top.global_position + Vector3(0, 1.0, 0), 3.4, top.global_basis.z])
	if T._pedal: views.append(["feeder", T.feeder_at + Vector3(0, 0.9, 0), 2.6, -(T._pedal as Node3D).global_basis.z])
	if P._needle: views.append(["scale", P.scale_at + Vector3(0, 1.1, 0), 3.0, (P._scale_post as Node3D).global_basis.z])
	if P._tin: views.append(["tin", P._tin.global_position, 1.1, Vector3(0, 0, 1)])
	if bus: views.append(["organ", bus.global_position + Vector3(0, 0.8, 0), 2.7, bus.global_basis.z])
	if clank: views.append(["clank", clank.global_position + Vector3(0, 1.0, 0), 2.8, clank.global_basis.z])
	if steam: views.append(["steamer_open", steam.global_position + Vector3(0, 1.1, 0), 1.7, steam.global_basis.z])
	if bus: views.append(["organ_hat", bus.global_position + Vector3(0, 1.3, 0), 1.3, bus.global_basis.z])
	if clank: views.append(["clank_near", clank.global_position + Vector3(0, 1.2, 0), 1.7, clank.global_basis.z])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--find526-only="): views = views.filter(func(v): return v[0] in a.substr(15).split(","))
	var bodies := {topiary = top, topiary_duck = top, steamer = steam, steamer_open = steam, organ = bus, organ_hat = bus, clank = clank, clank_near = clank}
	RenderingServer.frame_pre_draw.connect(func():     # the game hides a prop that stands between Vesk and its camera: put it back for the still
		if _body:
			for m in _body.find_children("*", "MeshInstance3D", true, false): (m as MeshInstance3D).layers = 1)
	for v in views:
		_body = bodies.get(v[0])
		RenderingServer.render_loop_enabled = false
		var c: Vector3 = v[1]; var d: float = v[2]; var f: Vector3 = v[3]; f.y = 0.0; f = f.normalized()
		Game.player.global_position = c + f * 14.0 + Vector3(0, 6, 0)
		if v[0] == "topiary_duck": top.roller.visible = false; top.duck.visible = true
		if v[0] == "steamer_open": steam.lid.visible = false
		await get_tree().create_timer(3.0).timeout
		var best := Vector3.ZERO; var bs := -99.0
		for i in 16:                                  # the clearest side, best a little off the front
			var a := TAU * i / 16.0
			var to := f.rotated(Vector3.UP, a) * d + Vector3(0, d * (0.7 if v[0] in ["steamer_open", "organ_hat"] else 0.28), 0)
			var h: Dictionary = (Game.level as Node3D).get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(c + to, c))
			var s := 6.0 if h.is_empty() or (h.position as Vector3).distance_to(c) < 1.0 else 0.0
			s -= absf(absf(wrapf(a, -PI, PI)) - 0.5) * 1.4
			if s > bs: bs = s; best = to
		RenderingServer.render_loop_enabled = true
		cam.global_position = c + best; cam.look_at(c, Vector3.UP); cam.make_current()
		for i in 5: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, v[0]])
		print("[find526-shots] ", v[0], " ", c, " from ", best)
	get_tree().quit()
