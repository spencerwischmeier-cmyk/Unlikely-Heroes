extends SceneTree
## truss721 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/truss721/truss721_shots.gd -- --shots=<prefix> [--no-truss721]
## Writes <prefix>.png: a bay from the walk, the top of a post, a brace's foot, a bay from outside.
const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/truss721"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--shots="): pre = a.get_slice("=", 1)
	root.size = Vector2i(W, H)
	out = Image.create(W * 4, H, false, Image.FORMAT_RGB8)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment()
	mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var fl := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(80, 1, 80); cs.shape = bx; fl.add_child(cs); fl.position.y = -0.5
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = bx.size; mi.mesh = bm; fl.add_child(mi); w.add_child(fl)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.42, 0.34); mi.material_override = gm
	cam = Camera3D.new(); w.add_child(cam); cam.fov = 40; cam.current = true; cam.near = 0.02
	var K = load("res://scripts/level/yard/yard_kit.gd"); var M = load("res://scripts/mats.gd"); var T = load("res://scripts/level/truss721/truss721.gd")
	var RL = load("res://scripts/level/routes/routes_look.gd"); var yellow: Material = M.paint(Color(0.93, 0.7, 0.18))
	fl.position = Vector3(40, -0.5, 30); bm.size = Vector3(36, 1, 8); bx.size = bm.size
	for s in [26.0, 34.0]:      # the same calls as areas/w_routes.gd
		var posts := []; var braces := []
		for x in range(24, 58, 6): posts.append(K.part(w, K.box_mesh(Vector3(0.25, 3.6, 0.25)), yellow, Vector3(x, 1.8, s)))
		var top: MeshInstance3D = K.part(w, K.box_mesh(Vector3(36, 0.3, 0.3)), yellow, Vector3(40, 3.7, s))
		for k in 6: braces.append(K.beam(w, Vector3(24 + k * 6, 3.6, s), Vector3(27 + k * 6, 0.9, s), 0.12, "yellow"))
		T.dress(posts, top, braces, signf(s - 30.0))
		for x in range(23, 58, 2):
			for f in ["rt_rail_freight", "rt_freight_post"]:
				var n: Node3D = load("res://models/routes/%s.glb" % f).instantiate(); n.position = Vector3(x + (0 if f == "rt_rail_freight" else 1), 0, s); w.add_child(n)
	await _skip(9)
	await _shot(Vector3(32, 1.9, 26), Vector3(-0.5, 0.1, 1), 6.0)
	await _shot(Vector3(30, 3.2, 26), Vector3(0.6, -0.25, 1), 2.4)
	await _shot(Vector3(33.4, 0.4, 25.9), Vector3(-0.4, 0.5, 1), 2.4)
	await _shot(Vector3(33, 1.6, 34), Vector3(0.7, 0.25, 1), 5.5)
	out.save_png(pre + ".png"); print("[truss721] saved ", pre, ".png")
	quit()

func _mi(w: Node3D, m: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = mat; mi.position = at; w.add_child(mi); return mi

func _skip(k: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in k: await process_frame
	RenderingServer.render_loop_enabled = true
	await process_frame

func _shot(at: Vector3, from: Vector3, d: float, y := 0) -> void:
	cam.position = at + from.normalized() * d; cam.look_at(at); cam.reset_physics_interpolation()
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
	out.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(n * W, y)); n += 1
