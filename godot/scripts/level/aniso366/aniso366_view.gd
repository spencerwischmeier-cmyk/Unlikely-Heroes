extends Node
## aniso366 still tool (test only; xvfb, gl_compatibility + --draw309-pc for the PC lights, or Forward+ where it runs):
##   --aniso366-look=name:x,y,z[:dist[:az_deg[:el_deg]]]   (repeatable) a camera `dist` m (default 6) from the point,
##                                                            at azimuth az and elevation el (default 45 / 30), looking at it
##   --aniso366-stills=<dir>   --aniso366-wait=s (default 34: after the late look passes)
## HUD hidden, Vesk frozen; each still is <dir>/<name>.png. Quits when done.
var looks: Array = []
var dir := "/tmp"
var gtime := 0.0

func _physics_process(dt: float) -> void: gtime += dt

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var wait := 34.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--aniso366-stills="): dir = a.substr(18)
		if a.begins_with("--aniso366-wait="): wait = float(a.substr(16))
		if a.begins_with("--aniso366-walk="):     # name:x,z:az[:len] eye 1.7 m over the floor at x,z, looking along az at the floor len m on
			var q := a.substr(16).split(":")
			var w := q[1].split(",")
			looks.append({ name = q[0], walk = Vector2(float(w[0]), float(w[1])), az = float(q[2]) if q.size() > 2 else 0.0, d = float(q[3]) if q.size() > 3 else 25.0, el = 0.0, at = Vector3.ZERO })
		if a.begins_with("--aniso366-look="):
			var p := a.substr(16).split(":")
			var v := p[1].split(",")
			looks.append({ name = p[0], at = Vector3(float(v[0]), float(v[1]), float(v[2])), d = float(p[2]) if p.size() > 2 else 6.0,
				az = float(p[3]) if p.size() > 3 else 45.0, el = float(p[4]) if p.size() > 4 else 30.0 })
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().disable_3d = true          # nothing to look at until the stills: don't pay for drawing the wait
	while gtime < wait: await get_tree().physics_frame
	get_viewport().disable_3d = false
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	var cam := Camera3D.new(); cam.fov = 65.0; cam.far = 3000.0
	add_child(cam); cam.current = true
	if Game.player: Game.player.set_physics_process(false); Game.player.visible = false
	for v in looks:
		var az := deg_to_rad(v.az); var el := deg_to_rad(v.el)
		if v.has("walk"):
			var space := (Game.level as Node3D).get_world_3d().direct_space_state
			var from := Vector3(v.walk.x, 80.0, v.walk.y)
			var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 160.0); q.collision_mask = 1
			var h := space.intersect_ray(q)
			var fy: float = h.position.y if h else 0.0
			var dir := Vector3(sin(az), 0, cos(az))
			cam.global_position = Vector3(v.walk.x, fy + 1.7, v.walk.y)
			cam.look_at(Vector3(v.walk.x, fy, v.walk.y) + dir * v.d, Vector3.UP)
			print("[aniso366] walk %s floor %.1f" % [v.name, fy])
		else:
			var eye: Vector3 = v.at + Vector3(cos(el) * sin(az), sin(el), cos(el) * cos(az)) * v.d
			cam.global_position = eye
			cam.look_at(v.at, Vector3.UP)
		cam.reset_physics_interpolation()
		for f in 10: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, v.name])
		print("[aniso366] still ", v.name)
	get_tree().quit()
