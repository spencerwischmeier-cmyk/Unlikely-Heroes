extends SceneTree
## gun506 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/gun506/gun506_shots.gd -- --shots=<prefix> [--no-gun506]
## Writes <prefix>.png: the Arc Lancer, Scatter Bloom, Thump Lobber and Seeker as they sit in Vesk's hand, from over his
## shoulder (top) and from the play camera's distance (bottom).
const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/g506"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--shots="): pre = a.get_slice("=", 1)
	root.size = Vector2i(W, H)
	out = Image.create(W * 4, H * 2, false, Image.FORMAT_RGB8)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment()
	mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var fl := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(80, 1, 80); cs.shape = bx; fl.add_child(cs); fl.position.y = -0.5
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = bx.size; mi.mesh = bm; fl.add_child(mi); w.add_child(fl)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.42, 0.34); mi.material_override = gm
	cam = Camera3D.new(); w.add_child(cam); cam.fov = 40; cam.current = true; cam.near = 0.02
	var F := load("res://scripts/level/gun506/gun506.gd")
	for id in ["lancer", "scatter", "lobber", "seeker"]:
		var g: Node3D = load("res://models/wpn_%s.glb" % id).instantiate(); w.add_child(g)
		g.position = Vector3(0, 1.2, 0); g.scale = Vector3.ONE * 1.35
		if F.ON: F.finish(g)
		await _shot(Vector3(0, 1.22, 0.15), Vector3(-0.9, 0.5, -0.7), 1.3)
		await _shot(Vector3(0, 1.22, 0.15), Vector3(-0.75, 0.35, -0.9), 3.6, H)
		g.free(); n += 1
	out.save_png(pre + ".png"); print("[gun506] saved ", pre, ".png")
	quit()

func _shot(at: Vector3, from: Vector3, d: float, y := 0) -> void:
	cam.position = at + from.normalized() * d; cam.look_at(at); cam.reset_physics_interpolation()
	for i in 2: await process_frame
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
	out.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(n * W, y))
