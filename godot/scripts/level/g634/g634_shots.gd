extends SceneTree
## g634 stills (dev only): a pylon deck, a catwalk end and some steps on a bare bench under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/g634/g634_shots.gd -- --shots=<file.png> [--no-g634]
const W := 640
const H := 400

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var file := "/tmp/g634.png"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--shots="): file = a.get_slice("=", 1)
	root.size = Vector2i(W, H)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment()
	mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var B = load("res://scripts/level/mast/mast_build.gd"); var G = load("res://scripts/level/g634/g634.gd")
	RenderingServer.render_loop_enabled = false
	B._make_mats()
	var r := Rect2(-3, -3, 6, 6)
	B.boxm(w, Vector3(0, -0.3, 0), Vector3(6, 0.6, 6), B.mats.grate); B._edges(w, r, 0.0)
	G.deck(Transform3D.IDENTITY, 6.0, 6.0, 0.6, { joists = 1.25, beam = 0.24, kerb = 0.25, plate = 2.05 })
	B.boxm(w, Vector3(6, -0.18, 0), Vector3(3, 0.36, 2.4), B.mats.grate)
	for s in [-1, 1]: B.boxm(w, Vector3(6, -0.1, s * 1.2), Vector3(3, 0.22, 0.2), B.mats.hazard)
	G.deck(Transform3D(Basis.IDENTITY, Vector3(6, 0, 0)), 3.0, 2.4, 0.36, { joists = 1.3, beam = 0.16, kerb = 0.2, rim_y = 0.01, rim = [[0, 1.0, 3.0], [0, -1.0, 3.0]], grate = [Rect2(-1.48, -0.95, 2.96, 1.9)] })
	for i in 4:
		var b := Basis(Vector3.UP, i * 0.3) * Basis(Vector3.RIGHT, -0.25)
		var at := Vector3(10 + i * 0.12, i * 0.25, -i * 0.95)
		B.obox(w, b, Vector3(1.15, 0.16, 1.0), at - b.y * 0.08, B.mats.grate, false); G.step(b, at, 1.15, 1.0)
	G.flush(w, B.mats.steel)
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 55; cam.current = true; cam.near = 0.02
	var out := Image.create(W * 3, H * 3, false, Image.FORMAT_RGB8); var n := 0
	for v in [[Vector3(2, 0, 2), Vector3(0.5, 0.45, 1), 3.4], [Vector3(2.6, -0.2, 3), Vector3(0.5, 0.1, 1), 1.8], [Vector3(1, -0.7, 1.5), Vector3(0.4, -0.6, 1), 3.5],
			[Vector3(6, 0, 0), Vector3(0.2, 1, 0.8), 1.4], [Vector3(6, 0, 0), Vector3(-0.3, 0.45, 1), 4.0], [Vector3(6, 0, 0), Vector3(1, 0.35, 0.3), 9.0],
			[Vector3(10.2, 0.4, -1.4), Vector3(0.4, 0.6, 1), 3.4], [Vector3(6, 0, 0), Vector3(0.1, 0.4, 1), 18.0], [Vector3(0, 0, 0), Vector3(0.6, 0.35, 1), 11.0]]:
		cam.position = v[0] + (v[1] as Vector3).normalized() * v[2]; cam.look_at(v[0]); cam.reset_physics_interpolation()
		RenderingServer.render_loop_enabled = false
		for i in 3: await process_frame
		RenderingServer.render_loop_enabled = true; await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
		out.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(n % 3 * W, n / 3 * H)); n += 1; print('[g634] view ', n)
	out.save_png(file); print("[g634] saved ", file); quit()
