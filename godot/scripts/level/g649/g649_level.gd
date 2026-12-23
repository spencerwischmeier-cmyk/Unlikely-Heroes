extends Node
## g649 (dev only): Dodger in the level. `--g649-level=<dir>` stands Vesk at a few spots and saves two stills a spot: the player's own
## view, and a camera 1.6 m in front of Dodger. Run as visual495_shots.gd says (xvfb, gl_compatibility, --quality=pc --draw309-pc).
const Flake := preload("res://scripts/level/flake265/flake265.gd")
const SPOTS := [["junk", Vector3(-3.7, 0.1, 137.0), 0.0], ["plaza", Vector3(-6, 0.1, 30), 2.4], ["docks", Vector3(63, 0.1, 38), 0.4]]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _wait(s: float) -> bool:
	var t := 0.0
	while t < s:
		if not await Flake.frame(self): return false
		t += get_process_delta_time()
	return true

func _shot(f: String) -> void:
	get_viewport().disable_3d = false
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false): (l as CanvasLayer).visible = false
	for k in 2: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(f, 0.92); print("[g649] ", f)
	get_viewport().disable_3d = true

func _run() -> void:
	var dir := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--g649-level="): dir = a.substr(13)
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().disable_3d = true
	if not await _wait(30.0): return
	var fc := Camera3D.new(); fc.fov = 45.0; fc.near = 0.03; fc.far = 3000.0; add_child(fc)
	for e in SPOTS:
		var pl = Game.player
		pl.global_position = e[1]; pl.velocity = Vector3.ZERO; pl.reset_physics_interpolation(); pl.face_yaw = e[2]
		Game.cam.yaw = e[2]; Game.cam.pitch = -0.1; Game.cam.snap(pl)
		if not await _wait(4.0): return
		await _shot("%s/%s_play.jpg" % [dir, e[0]])
		var body := get_tree().root.find_child("DodgerBody", true, false) as Node3D
		var own := get_viewport().get_camera_3d()
		var m := body.get_parent() as Node3D
		fc.global_position = m.global_transform * (Vector3(0.45, 0.15, 1).normalized() * 1.6); fc.look_at(m.global_position); fc.reset_physics_interpolation(); fc.current = true
		await _shot("%s/%s_near.jpg" % [dir, e[0]])
		own.current = true
	get_tree().quit()
