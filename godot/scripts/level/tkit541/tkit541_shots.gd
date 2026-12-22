extends SceneTree
## tkit541 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/tkit541/tkit541_shots.gd -- --shots=<prefix> [--no-tkit541]
## Writes <prefix>.png: boulders, a cliff spike, pipes, pots and a ball, the gear emblem.
const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/t541"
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
	var T = load("res://scripts/level/terrace/tkit.gd")
	for x in [[0, -2.6, Vector3(3, 1.8, 2.6)], [1, 0.4, Vector3(2.4, 1.4, 2.2)], [2, 2.9, Vector3(2.2, 2.0, 2.0)]]: _mi(w, T.rock_mesh(x[0]), T.mat("rock" if x[0] != 1 else "rock_dark"), Vector3(x[1], x[2].y * 0.35, 0)).scale = x[2]
	await _skip(9); await _shot(Vector3(0, 0.7, 0), Vector3(0.2, 0.4, 1), 8.0)
	_mi(w, T.rock_mesh(3), T.mat("rock"), Vector3(20, 5, 0)).scale = Vector3(5.2, 8.4, 5.2)
	await _shot(Vector3(20, 5, 0), Vector3(0.3, 0.05, 1), 14.0)
	var x0 := -20.0
	for e in [[8, "brass", Vector3(0.16, 1.6, 0.16)], [10, "teal", Vector3(0.5, 0.9, 0.5)], [12, "terracotta", Vector3(0.74, 0.7, 0.74)], [6, "wood_dark", Vector3(0.18, 1.3, 0.18)], [5, "rope", Vector3(0.05, 1.4, 0.05)]]:
		_mi(w, T.cyl_mesh(e[0]), T.mat(e[1]), Vector3(x0, e[2].y * 0.5, 0)).scale = e[2]; x0 += 0.62
	_mi(w, T.sphere_mesh(), T.mat("brass"), Vector3(-19.4, 1.15, 0)).scale = Vector3.ONE * 0.5
	_mi(w, T.cone_mesh(), T.mat("terracotta"), Vector3(-18.75, 0.95, 0)).scale = Vector3(0.8, 0.5, 0.8)
	await _shot(Vector3(-18.8, 0.75, 0), Vector3(0.15, 0.35, 1), 3.4)
	_mi(w, T.sprocket_mesh(), T.mat("brass"), Vector3(-40, 1, 0))
	await _shot(Vector3(-40, 1, 0), Vector3(0.4, 0.3, 1), 1.3)
	out.save_png(pre + ".png"); print("[tkit541] saved ", pre, ".png")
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
