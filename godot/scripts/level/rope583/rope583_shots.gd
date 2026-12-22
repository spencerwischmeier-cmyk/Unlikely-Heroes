extends SceneTree
## rope583 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/rope583/rope583_shots.gd -- --shots=<prefix> [--no-rope583]
## Writes <prefix>.png: plank bridge, its end, two tarps; string bulbs (far, near), chain, third tarp.
const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/c556"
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
	var L: Node3D = load("res://scripts/level_skyharbor.gd").new()      # never enters the tree: only its builders are used
	var J = load("res://scripts/level/areas/junkyard.gd"); var JK = load("res://scripts/level/junkyard/junk_kit.gd")
	var life: Node3D = load("res://scripts/level/junkyard/junk_life.gd").new(); L.add_child(life)
	var B = JK.Batch.new(); var rng := RandomNumberGenerator.new(); rng.seed = 4417
	J._home(L, B, rng, life); J._heap(L, B, rng, life); J._hull_dock(L, B, rng, life); J._lookout(L, B, rng, life); B.flush(L, JK)
	for c in L.get_children():
		if c != life: L.remove_child(c); w.add_child(c)
	load("res://scripts/level/areas/y_junk_retrofit.gd").build(w)      # the area's worn finish, as in the game
	await _skip(9)
	await _shot(Vector3(-21.5, 0.4, 78.8), Vector3(1, 0.5, 0.75), 5.6)
	await _shot(Vector3(-23.6, 0.35, 77.6), Vector3(0.8, 0.8, 0.9), 2.2)
	await _shot(Vector3(4.4, 0.7, 108.6), Vector3(-0.5, 0.5, 1), 4.6)
	await _shot(Vector3(6.6, 0.5, 103.4), Vector3(-0.7, 0.5, 1), 3.0)
	n = 0
	await _shot(Vector3(0.0, 2.85, 91.0), Vector3(0.15, -0.1, -1), 2.6, H)
	await _shot(Vector3(0.0, 2.72, 91.0), Vector3(0.3, 0.0, -1), 0.8, H)
	await _shot(Vector3(38.75, 3.7, 78.0), Vector3(0.4, 0.1, -1), 1.1, H)
	await _shot(Vector3(27.4, 0.8, 72.6), Vector3(0.6, 0.5, -1), 4.6, H)
	out.save_png(pre + ".png"); print("[rope583] saved ", pre, ".png")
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
