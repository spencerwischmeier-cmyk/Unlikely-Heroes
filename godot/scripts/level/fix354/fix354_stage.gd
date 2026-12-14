extends Node
## fix354 still / test stage (`--fix354-stage=x,z,yaw_deg[,secs];x,z,yaw_deg[,secs];... [--fix354-still=prefix] [--fix354-pc]`, with `--no-title --no-cutscenes
## --story-from=<zone>`): waits for fly339's map (`--fix354-prebuild`), stands Vesk on the ground at (x, z) facing yaw_deg (degrees, 0 = +z), points
## the game camera behind him, and for `secs` (default 8) counts the frames Dodger's body (0.3 m ball) is inside a cell of the map and,
## by ray, inside the real meshes at that spot (fly339_log's triangle copy is not used here: the map is the measure). Then saves a
## 1280x720 still of the game camera (when --fix354-still=) and quits. Run under xvfb with --fix354-pc so the PC-tier fixes are on under GL compat.
const F := preload("res://scripts/level/fly339/fly339.gd")
var spots: Array = []
var still := ""
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fix354-stage="):
			for sp in a.substr(15).split(";"):
				var f := sp.split_floats(",")
				if f.size() >= 3: spots.append({ at = Vector2(f[0], f[1]), yaw = deg_to_rad(f[2]), secs = f[3] if f.size() > 3 else 8.0 })
		if a.begins_with("--fix354-still="): still = a.substr(15)
	_run.call_deferred()

func _dodger() -> Node3D:
	var d = Game.main.get_node_or_null("Dodger") if Game.main else null
	return d.get("drone") if d != null else null

func _run() -> void:
	var t0 := Time.get_ticks_msec()
	while Game.player == null or F.me == null or not F.me.built:
		await get_tree().process_frame
		if Engine.get_process_frames() % 900 == 0: print("[fix354-stage] waiting: me %s started %s sorted %s todo %s queue %s" % [F.me != null, F.me._started if F.me else "-", F.me._sorted if F.me else "-", F.me.todo.size() if F.me else "-", F.me.queue.size() if F.me else "-"])
		if Time.get_ticks_msec() - t0 > 900000: print("[fix354-stage] map never built"); get_tree().quit(); return
	for i in 20: await get_tree().process_frame
	var pl: Node3D = Game.player
	var idx := 0
	var tot_f := 0; var tot_in := 0
	for sp in spots:
		idx += 1
		var at: Vector2 = sp.at
		var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, 30, at.y), Vector3(at.x, -10, at.y), 1)
		var hit := pl.get_world_3d().direct_space_state.intersect_ray(q)
		var gy: float = float(hit.position.y) if not hit.is_empty() else 0.0
		yaw_hint = sp.yaw
		_place(pl, at, sp.yaw, gy)
		var frames := 0; var in_map := 0
		var t := 0.0
		var worst := Vector3.INF
		while t < sp.secs:
			await get_tree().process_frame
			var dt := get_process_delta_time()
			t += dt
			if t < 1.2: _place(pl, at, sp.yaw, gy)    # hold him there while the camera settles
			var d := _dodger()
			if d == null: continue
			frames += 1
			if F.me.blocked_at(d.global_position, 0.3):
				in_map += 1; worst = d.global_position
		var d := _dodger()
		print("[fix354-stage] #%d at %s yaw %.0f: Dodger frames %d, inside the map %d; now at %s, Vesk %s" % [idx, str(at), rad_to_deg(sp.yaw), frames, in_map, str(d.global_position.snapped(Vector3.ONE * 0.1)) if d else "?", str(pl.global_position.snapped(Vector3.ONE * 0.1))])
		tot_f += frames; tot_in += in_map
		if still != "":
			var cam3 := _side_cam(d, pl)           # a view of Dodger from the side: the game camera sits under the cloth in a market
			for i in 4: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			var path := "%s_%d.png" % [still, idx]
			img.save_png(path)
			print("[fix354-stage] still ", path, " ", img.get_size())
			if cam3 != null: cam3.queue_free(); get_viewport().get_camera_3d()
	print("[fix354-stage] RESULT frames %d inside the map %d" % [tot_f, tot_in])
	get_tree().quit()

func _place(pl: Node3D, at: Vector2, yaw: float, gy: float) -> void:
	pl.global_position = Vector3(at.x, gy + 0.05, at.y); pl.velocity = Vector3.ZERO
	pl.set("face_yaw", yaw)
	if Game.cam != null:
		Game.cam.yaw = yaw; Game.cam.pitch = -0.08
		Game.cam.snap(pl)

## a camera at the side of Vesk and Dodger (3.4 m out along the line across the game camera's view, 1.2 m up; the other side if a collider is
## in the way), looking at the middle of the two: the game camera sits under the cloth in a market
func _side_cam(d: Node3D, pl: Node3D) -> Camera3D:
	if d == null: return null
	var mid := (d.global_position + pl.global_position + Vector3(0, 1.0, 0)) * 0.5
	var right := Vector3(cos(yaw_hint), 0, -sin(yaw_hint))
	var space := d.get_world_3d().direct_space_state
	var best := Vector3.INF
	for side in [1.0, -1.0, 0.0]:
		for dist in [3.4, 2.4]:
			var p: Vector3 = mid + right * side * dist + Vector3(0, 1.2, 0) + (Vector3(sin(yaw_hint), 0, cos(yaw_hint)) * -dist if side == 0.0 else Vector3.ZERO)
			var q := PhysicsRayQueryParameters3D.create(mid, p, 1)
			if space.intersect_ray(q).is_empty(): best = p; break
		if best != Vector3.INF: break
	if best == Vector3.INF: print("[fix354-stage] no clear side camera"); return null
	var c := Camera3D.new(); c.fov = 50.0
	get_tree().root.add_child(c)
	c.look_at_from_position(best, mid)
	c.current = true
	return c
var yaw_hint := 0.0
