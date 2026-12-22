extends SceneTree
## works557 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/works557/works557_shots.gd -- --shots=<prefix> [--no-works557]
## Writes <prefix>.png: the crusher and belt, the belt end, a boom gate; the ram, the bridge leaf, the barge mooring.
const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/c557"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--shots="): pre = a.get_slice("=", 1)
	root.size = Vector2i(W, H)
	out = Image.create(W * 3, H * 2, false, Image.FORMAT_RGB8)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment()
	mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var fl := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(80, 1, 80); cs.shape = bx; fl.add_child(cs); fl.position.y = -0.5
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = bx.size; mi.mesh = bm; fl.add_child(mi); w.add_child(fl)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.42, 0.34); mi.material_override = gm
	cam = Camera3D.new(); w.add_child(cam); cam.fov = 40; cam.current = true; cam.near = 0.02
	var L: Node3D = load("res://scripts/level_skyharbor.gd").new()      # never enters the tree: only its builders are used
	var R = load("res://scripts/level/areas/w_routes.gd"); var rng := RandomNumberGenerator.new(); rng.seed = 4417
	R._sorting_works(L, rng); R._approach(L, rng); R._balloon_line(L, rng)
	for c in L.get_children(): L.remove_child(c); w.add_child(c)
	load("res://scripts/level/areas/y_junk_retrofit.gd").build(w)      # the area's worn finish, as in the game
	await _skip(9)
	await _shot(Vector3(-24.5, 3.2, 91), Vector3(-0.75, 0.2, 1), 9.0)
	await _shot(Vector3(-46.0, 0.9, 92), Vector3(-0.7, 0.45, 1), 3.4)
	await _shot(Vector3(-10.2, 0.9, -8.4), Vector3(0.6, 0.3, 1), 2.6)
	n = 0
	await _shot(Vector3(-23.5, 2.6, 91), Vector3(-1, 0.05, 0.5), 3.6, H)
	await _shot(Vector3(7.3, 3.8, -88), Vector3(1, 0.1, 0.7), 11.0, H)
	await _shot(Vector3(54.6, 3.4, -34.5), Vector3(-0.8, 0.5, 0.6), 1.9, H)
	out.save_png(pre + ".png"); print("[works557] saved ", pre, ".png")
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
