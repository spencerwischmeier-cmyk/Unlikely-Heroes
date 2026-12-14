extends Node
## marker369 still tool (test only; xvfb, gl_compatibility + --draw309-pc). HUD shown. Each still is <dir>/<name>.png.
##   --marker369-look=name:vx,vz:gx,gy,gz[:pan]   Vesk stands at (vx, floor, vz), the camera faces the point g (the current
##       goal's spot, from --story-from=<zone>), the HUD objective marker forced on. With `pan` the camera sways like the
##       probe's brisk mouse pan (peak 2 rad/s) and the still is taken at the fastest moment of the sway (where a marker
##       that trails its target is furthest off).
##   --marker369-stills=<dir>   --marker369-wait=s (default 30)
var looks: Array = []
var dir := "/tmp"
var gtime := 0.0

func _physics_process(dt: float) -> void: gtime += dt

func _ready() -> void:
	var wait := 30.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--marker369-stills="): dir = a.substr(19)
		if a.begins_with("--marker369-wait="): wait = float(a.substr(17))
		if a.begins_with("--marker369-look="):
			var p := a.substr(17).split(":")
			var v := p[1].split(","); var g := p[2].split(",")
			looks.append({ name = p[0], at = Vector2(float(v[0]), float(v[1])), g = Vector3(float(g[0]), float(g[1]), float(g[2])), pan = p.size() > 3 and p[3] == "pan" })
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().disable_3d = true
	while gtime < wait: await get_tree().physics_frame
	get_viewport().disable_3d = false
	var wf: Node = Game.main.get_node_or_null("Wayfinding")
	if wf: wf.hud_always = true
	var cam := get_viewport().get_camera_3d()
	for l in looks:
		var pl: Node3D = Game.player
		var space := pl.get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(Vector3(l.at.x, l.g.y + 30.0, l.at.y), Vector3(l.at.x, l.g.y - 30.0, l.at.y), 1); q.exclude = [pl.get_rid()]
		var h := space.intersect_ray(q)
		pl.global_position = (h.position if not h.is_empty() else Vector3(l.at.x, l.g.y, l.at.y)) + Vector3(0, 0.1, 0)
		pl.velocity = Vector3.ZERO; pl.reset_physics_interpolation()
		# the yaw that puts the goal nearest the middle of the screen
		var best := INF; var y0 := 0.0
		for i in 24:
			Game.cam.yaw = TAU * i / 24.0
			for k in 3: await get_tree().process_frame
			var gp: Vector3 = l.g + Vector3(0, 2.0, 0)
			if cam.is_position_behind(gp): continue
			var d := (cam.unproject_position(gp) - get_viewport().get_visible_rect().size * Vector2(0.5, 0.45)).length()
			if d < best: best = d; y0 = Game.cam.yaw
		Game.cam.yaw = y0
		var t := 0.0
		while t < 3.0:
			await get_tree().process_frame
			t += get_process_delta_time()
		if l.pan:
			# software GL draws a frame in about a second: scale game time so each frame is ~1/60 s of play, as on a 60 Hz
			# screen (the HUD's glide is per frame time)
			t = 0.0
			var last := Time.get_ticks_usec()
			while t < PI / 2.0:       # one full sway; the still at its fastest moment (sin crossing zero, going right)
				await get_tree().process_frame
				var now := Time.get_ticks_usec()
				Engine.time_scale = clampf((1.0 / 60.0) / maxf((now - last) / 1e6, 1e-4), 0.001, 1.0)
				last = now
				t += get_process_delta_time()
				Game.cam.yaw = y0 + 0.5 * sin(4.0 * t)
			Engine.time_scale = 1.0
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join(l.name + ".png"))
		print("[marker369] still ", l.name)
	get_tree().quit()
