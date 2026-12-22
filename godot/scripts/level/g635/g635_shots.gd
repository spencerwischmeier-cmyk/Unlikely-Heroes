extends SceneTree
## g635 stills (dev only): a gantry leg, a portal, the arena crane's truck and the goliath on a bare bench under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/g635/g635_shots.gd -- --shots=<file.png> [--no-g635]
const W := 640
const H := 400

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var file := "/tmp/g635.png"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--shots="): file = a.get_slice("=", 1)
	root.size = Vector2i(W, H)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment()
	mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var K = load("res://scripts/level/yard/yard_kit.gd"); var G = load("res://scripts/level/g635/g635.gd"); var AL = load("res://scripts/level/yard/arena_look.gd")
	RenderingServer.render_loop_enabled = false
	K.bx(w, Vector3(0, -0.5, 0), Vector3(60, 1, 60), "deck")
	var yl: Material = AL.steel_mat("yellow", false); var dk: Material = AL.steel_mat("dark", false)
	K.bx(w, Vector3(0, 5.5, 0), Vector3(0.6, 11, 0.6), "yellow"); G.leg(w, Vector3.ZERO, 0.6, 11.0, 0.62, yl, dk)      # a Row gantry leg
	var S = load("res://scripts/level/yard/look52_kit.gd").Batch.new()
	G.knee(S, Vector3(0, 2.0, 0), Vector3(0, 4.5, -2.6), 0.2)
	for k in 8: G.rung(S, Vector3(0.38, 1.0 + k * 0.4, -0.2), Vector3(0.38, 1.0 + k * 0.4, 0.2))
	S.flush(w)
	K.bx(w, Vector3(8, 4.6, 0), Vector3(0.5, 9.2, 0.5), "yellow"); G.foot(K.bx(w, Vector3(8, 0.15, 0), Vector3(1.0, 0.3, 1.0), "dark")); G.leg(w, Vector3(8, 0, 0), 0.5, 9.1, 0.0, yl, dk)
	K.bx(w, Vector3(8, 4, 6), Vector3(7.8, 0.6, 0.8), "yellow"); G.beam(w, Vector3(8, 4, 6), Vector3(7.8, 0.6, 0.8), yl, dk)
	K.girder(w, Vector3(-10, 3.2, 10), Vector3(-10, 3.2, -10), 1.2, "yellow"); G.rail(w, Vector3(-10, 4.52, -10), Vector3(-10, 4.52, 10), K.mat("steel"), dk)
	G.truck(K.bx(w, Vector3(-10, 5.0, 0), Vector3(1.6, 1.8, 2.4), "dark")); K.girder(w, Vector3(-11, 4.4, 0), Vector3(-2, 4.4, 0), 1.4, "yellow")
	var L = load("res://scripts/level/yard/yard_look.gd").new(); w.add_child(L); L.goliath(Vector3(0, 0, -30)); L.flush(); print("[g635] sticks ", load("res://scripts/level/tower593/tower593.gd").stats)
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 55; cam.current = true; cam.near = 0.02
	var out := Image.create(W * 3, H * 3, false, Image.FORMAT_RGB8); var n := 0
	for v in [[Vector3(0, 0.6, 0), Vector3(0.6, 0.5, 1), 2.6], [Vector3(0, 2.8, 0), Vector3(1, 0.2, 0.6), 4.5], [Vector3(0, 5, 0), Vector3(1, 0.1, 0.8), 14.0],
			[Vector3(8, 0.7, 0), Vector3(-0.5, 0.4, 1), 2.8], [Vector3(6, 4, 6), Vector3(-0.6, -0.3, 1), 4.5], [Vector3(-10, 4.9, 0), Vector3(-1, 0.15, 0.6), 3.4],
			[Vector3(-10, 5, 0), Vector3(-0.7, -0.4, 1), 7.0], [Vector3(-9.5, 14, -30), Vector3(0.5, -0.2, 1), 8.0], [Vector3(0, 8, -30), Vector3(0.2, 0.05, 1), 32.0]]:
		cam.position = v[0] + (v[1] as Vector3).normalized() * v[2]; cam.look_at(v[0]); cam.reset_physics_interpolation()
		RenderingServer.render_loop_enabled = false
		for i in 3: await process_frame
		RenderingServer.render_loop_enabled = true; await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
		out.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(n % 3 * W, n / 3 * H)); n += 1; print('[g635] view ', n)
	out.save_png(file); print("[g635] saved ", file); quit()
