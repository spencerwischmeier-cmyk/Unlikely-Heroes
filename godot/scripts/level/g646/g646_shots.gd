extends Node
## `--g646-shots=<dir>` (dev; xvfb, --no-title --no-bots --no-cutscenes --no-capture --quality=pc): docks puddles with something standing
## behind them, each twice from the same spot in the same run: <n>_0 without the mirror, <n>_1 with it. Then quits.
const W := preload("res://scripts/level/water351/water351.gd")
const X := preload("res://scripts/level/wet502/wet502.gd")
var dir := ""

func _ready() -> void: process_mode = Node.PROCESS_MODE_ALWAYS; _run.call_deferred()

func _run() -> void:
	var tree := get_tree()
	get_viewport().disable_3d = true
	while W.inst == null or not W.inst.ready_done or X.inst == null or not X.inst.done: await tree.process_frame
	var t := 0.0
	while t < 14.0: await tree.process_frame; t += get_process_delta_time()
	print("[g646-shots] level ready")
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":      # a software renderer takes minutes to prepare these
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
		for l in tree.root.find_children("*", "Light3D", true, false): if not l is DirectionalLight3D: (l as Light3D).shadow_enabled = false
	if FileAccess.file_exists(dir + ".tsv"): await _views()
	if OS.get_cmdline_user_args().has("--g646-views"): tree.quit(); return
	var g: Node = X.inst.get_node("G646")
	for c in tree.root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	DirAccess.make_dir_recursive_absolute(dir)
	var cam := Camera3D.new(); cam.fov = 60.0; cam.far = 2000.0; Game.level.add_child(cam)
	Game.player.set_physics_process(false)
	var sp := (Game.level as Node3D).get_world_3d().direct_space_state
	var best: Array = []
	for s in W.spots:
		if not s.src in ["look64", "react"] or s.c.x < 45.0: continue        # the Cargo Docks
		for i in 16:                                                          # the nearest wall or crate on one side, open floor on the other
			var d := Vector3(cos(TAU * i / 16.0), 0, sin(TAU * i / 16.0))
			var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(s.c + Vector3(0, 0.7, 0), s.c + Vector3(0, 0.7, 0) + d * 5.0))
			var eye: Vector3 = s.c + Vector3(0, 1.7, 0) - d * 3.8
			if h.is_empty() or not sp.intersect_ray(PhysicsRayQueryParameters3D.create(s.c + Vector3(0, 0.3, 0), eye)).is_empty(): continue
			best.append([(h.position as Vector3).distance_to(s.c), s, eye])
	best.sort_custom(func(a, b): return a[0] < b[0])
	var used := {}
	var n := 0
	for b in best:
		if n >= 5: break
		if used.has(b[1].c) or b[0] < 1.3: continue      # nearer than that a crate hides it
		used[b[1].c] = true
		cam.global_position = b[2]; cam.look_at(b[1].c + Vector3(0, 0.35, 0)); cam.make_current()
		Game.player.global_position = b[2] + (b[2] - b[1].c) * Vector3(1.5, 0, 1.5)      # the level is drawn round the player
		for on in 2:
			g.show_twins(on == 1)
			get_viewport().disable_3d = false
			for i in 7: await tree.process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/%d_%d.jpg" % [dir, n, on], 0.92)
			get_viewport().disable_3d = true
		print("[g646-shots] %d %s at %s wall %.1f" % [n, b[1].src, (b[1].c as Vector3).snapped(Vector3.ONE * 0.1), b[0]])
		n += 1
	tree.quit()

## <dir>.tsv, if there is one (lines of name, x, y, z, yaw, pitch as visual495's points): plain stills from those spots first.
## `--g646-views`: only those
func _views() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	var cam := Camera3D.new(); cam.fov = 60.0; cam.far = 2000.0; Game.level.add_child(cam)
	Game.player.set_physics_process(false)
	for line in FileAccess.get_file_as_string(dir + ".tsv").split("\n", false):
		var c := line.split("\t")
		cam.global_position = Vector3(float(c[1]), float(c[2]), float(c[3])); cam.rotation = Vector3(deg_to_rad(float(c[5])), deg_to_rad(float(c[4])) + PI, 0); cam.make_current()
		Game.player.global_position = cam.global_position + cam.global_basis.z * 5.0
		get_viewport().disable_3d = false
		for i in 7: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, c[0]], 0.92)
		get_viewport().disable_3d = true
		print("[g646-shots] ", c[0])
