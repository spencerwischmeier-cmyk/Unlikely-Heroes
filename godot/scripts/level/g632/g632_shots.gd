extends SceneTree
## g632 stills (dev only): the plaza's cobbles on a bare floor under the game's own sky, sun and grade.
##   xvfb-run -a godot --path godot --rendering-driver vulkan --rendering-method forward_plus --fixed-fps 60 \
##     -s res://scripts/level/g632/g632_shots.gd -- --no-load246 --shots=<prefix> [--no-g632]
## Writes <prefix>.png: from Vesk's camera, at arm's length, low along the floor, and straight down.
const W := 800
const H := 500
const VIEWS := [[Vector3(0, 2.3, 0), Vector3(0, 0.6, -5)], [Vector3(6, 1.2, 0), Vector3(6, 0, -1.6)],
	[Vector3(-7, 0.45, 3), Vector3(-7, 0.1, 0)], [Vector3(12, 2.2, 6), Vector3(12, 0, 5.6)]]

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/g632"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--shots="): pre = a.get_slice("=", 1)
	root.size = Vector2i(W, H)
	var out := Image.create(W * 2, H * 2, false, Image.FORMAT_RGB8)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment()
	mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	load("res://scripts/level/aniso366/aniso366.gd").patch_files()
	var g: Node3D = load("res://scripts/level/ground/ground.gd").new()
	g._make_arrays(); g._make_mats()
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(90, 1, 90); mi.mesh = bm
	mi.position.y = -0.5; mi.material_override = g.mats[2]; w.add_child(mi)
	var post := MeshInstance3D.new(); post.mesh = CylinderMesh.new(); post.mesh.height = 3.0; post.mesh.top_radius = 0.25; post.mesh.bottom_radius = 0.25
	post.position = Vector3(-1.5, 1.5, -4); w.add_child(post)
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 60; cam.current = true; cam.near = 0.05
	for i in VIEWS.size():
		cam.position = VIEWS[i][0]; cam.look_at(VIEWS[i][1]); cam.reset_physics_interpolation()
		for k in 6: await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
		out.blit_rect(im, Rect2i(0, 0, W, H), Vector2i((i % 2) * W, (i / 2) * H))
	out.save_png(pre + ".png"); print("[g632] saved ", pre, ".png")
	g.free(); quit()
