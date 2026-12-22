extends Node
## env361 dev stills: `--env361-shots=<prefix> --env361-views=<file>`; each line of the file is `name x y z tx ty tz [fov]`
## (camera position, look target, world metres). Saves <prefix>_<name>.png at the window size. `--env361-dump` prints
## islands and debug spots. Quits when done.
var prefix := ""
var norender := OS.get_cmdline_user_args().has("--env361-norender")
var views_path := ""
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--env361-shots="): prefix = a.substr(15)
		if a.begins_with("--env361-views="): views_path = a.substr(15)
	_run.call_deferred()
func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
func _run() -> void:
	while Game.player == null or Game.level == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var warm := OS.get_environment("ENV361_WARM")      # frames before the first shot, undrawn (default 200, drawn)
	get_viewport().disable_3d = warm != ""
	await _frames(int(warm) if warm != "" else 200)
	get_viewport().disable_3d = false
	var L = Game.level
	if OS.get_cmdline_user_args().has("--env361-dump"):
		for k in L.islands: print("[env361] island ", k, " ", L.islands[k], " y=", L.heights.get(k, 0))
		for k in L.debug_spots: print("[env361] spot ", k, " ", L.debug_spots[k])
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	var cam := Camera3D.new(); cam.fov = 60.0; cam.far = 1500.0; L.add_child(cam); cam.current = true
	Game.player.visible = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--env361-rays="):   # lines `name x y z dx dy dz`: first physics hit, printed
			var rf := FileAccess.open(a.substr(14), FileAccess.READ)
			var sp0 := L.get_world_3d().direct_space_state
			while rf and not rf.eof_reached():
				var rl := rf.get_line().strip_edges().split(" ", false)
				if rl.size() < 7: continue
				var o0 := Vector3(float(rl[1]), float(rl[2]), float(rl[3])); var d0 := Vector3(float(rl[4]), float(rl[5]), float(rl[6])).normalized()
				var q0 := PhysicsRayQueryParameters3D.create(o0, o0 + d0 * 40.0); q0.collision_mask = 0xFFFFF
				var h0 := sp0.intersect_ray(q0)
				if h0.is_empty(): print("[env361] ray %s none" % rl[0])
				else: print("[env361] ray %s pos %s n %s %s <- %s" % [rl[0], (h0.position as Vector3).snapped(Vector3.ONE * 0.05), (h0.normal as Vector3).snapped(Vector3.ONE * 0.1), (h0.collider as Node).name, (h0.collider as Node).get_parent().name])
	var f := FileAccess.open(views_path, FileAccess.READ)
	if f:
		while not f.eof_reached():
			var ln := f.get_line().strip_edges()
			if ln == "" or ln.begins_with("#"): continue
			var p := ln.split(" ", false)
			if p.size() < 7: continue
			if not norender and FileAccess.file_exists("%s_%s.png" % [prefix, p[0]]) and not OS.get_cmdline_user_args().has("--env361-force"): continue
			cam.fov = float(p[7]) if p.size() > 7 else 60.0
			cam.global_position = Vector3(float(p[1]), float(p[2]), float(p[3]))
			cam.look_at(Vector3(float(p[4]), float(p[5]), float(p[6])))
			if OS.get_environment("ENV361_MOVE") != "":   # park Vesk (hidden) at the camera so the follow-me air is around it
				Game.player.global_position = cam.global_position - Vector3(0, 1.0, 0)
				Game.player.velocity = Vector3.ZERO
				Game.player.set_physics_process(false)
			await _frames(int(OS.get_environment("ENV361_WAIT")) if OS.get_environment("ENV361_WAIT") != "" else 40)
			if not norender:
				await RenderingServer.frame_post_draw
				var img := get_viewport().get_texture().get_image()
				img.save_png("%s_%s.png" % [prefix, p[0]])
				print("[env361] saved ", prefix, "_", p[0])
			var sp := L.get_world_3d().direct_space_state
			for u in [0.1, 0.3, 0.5, 0.7, 0.9]:
				for v in [0.15, 0.35, 0.55, 0.75, 0.92]:
					var o := cam.project_ray_origin(Vector2(1280 * u, 720 * v)); var d := cam.project_ray_normal(Vector2(1280 * u, 720 * v))
					var q := PhysicsRayQueryParameters3D.create(o, o + d * 90.0); q.collision_mask = 0xFFFFF
					var h := sp.intersect_ray(q)
					if not h.is_empty(): print("[env361] hit %s u%.1f v%.1f pos %s n %s %s" % [p[0], u, v, (h.position as Vector3).snapped(Vector3.ONE * 0.1), (h.normal as Vector3).snapped(Vector3.ONE * 0.1), (h.collider as Node).name])
	get_tree().quit()
