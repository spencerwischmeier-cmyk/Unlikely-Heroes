extends SceneTree
## g633 stills (dev only): containers on a bare floor under the game's own sky, sun and grade.
##   xvfb-run -a godot --path godot --rendering-driver vulkan --rendering-method forward_plus --fixed-fps 60 \
##     -s res://scripts/level/g633/g633_shots.gd -- --no-load246 --shots=<prefix> [--no-g633]
## Writes <prefix>.png: the whole box, the doors, a corner casting, the ribs, the roof, and one 30 m off.
const W := 640
const H := 440
const VIEWS := [[Vector3(6.2, 2.4, 5.2), Vector3(0.4, 1.1, 0)], [Vector3(4.6, 1.5, 0.9), Vector3(2.5, 1.2, 0)], [Vector3(3.3, 2.75, 1.9), Vector3(2.4, 2.2, 1.0)],
	[Vector3(0.9, 1.0, 2.6), Vector3(-0.3, 0.75, 1.2)], [Vector3(2.9, 3.7, 1.6), Vector3(0, 2.4, 0)], [Vector3(26, 2, 16), Vector3(0, 2, 0)]]

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/g633"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--shots="): pre = a.get_slice("=", 1)
	root.size = Vector2i(W, H)
	var out := Image.create(W * 3, H * 2, false, Image.FORMAT_RGB8)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment()
	mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var fl := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(80, 1, 80); fl.mesh = bm; fl.position.y = -0.5; w.add_child(fl)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.42, 0.34); fl.material_override = gm
	var mesh: ArrayMesh = load("res://scripts/level/sharp182/container_mesh.gd").get_mesh()
	print("[g633] triangles ", mesh.surface_get_array_index_len(0) / 3, " vertices ", mesh.surface_get_array_len(0), " box ", mesh.get_aabb())
	for q in [[Vector3(0, 1.2, 0), 0.0, Color(0.25, 0.5, 0.62)], [Vector3(-1, 1.2, -4.5), 0.3, Color(0.85, 0.36, 0.2)]]:
		var src := StandardMaterial3D.new(); src.albedo_color = q[2]
		var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.set_surface_override_material(0, load("res://scripts/level/sharp182/sharp182.gd").crisp(src))
		mi.position = q[0]; mi.rotation.y = q[1]; mi.scale = Vector3(2.5 / 0.952, 1.2 / 0.53, 1.2 / 0.515); w.add_child(mi)
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 50; cam.current = true; cam.near = 0.05
	for i in VIEWS.size():
		cam.position = VIEWS[i][0]; cam.look_at(VIEWS[i][1]); cam.fov = 14.0 if i == 5 else 50.0; cam.reset_physics_interpolation()
		for k in 5: await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
		out.blit_rect(im, Rect2i(0, 0, W, H), Vector2i((i % 3) * W, (i / 3) * H))
	out.save_png(pre + ".png"); print("[g633] saved ", pre, ".png")
	quit()
