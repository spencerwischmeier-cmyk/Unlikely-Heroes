extends SceneTree
## crow561 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/crow561/crow561_shots.gd -- --shots=<prefix> [--no-crow561]
## Writes <prefix>.png: car, radio, scarecrow, scrap Dodger; windmill, telescope, engine, oil tank.
const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/c561"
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
	var E = load("res://scripts/level/junkyard/env42.gd")
	var rng := RandomNumberGenerator.new(); rng.seed = 4242
	E._dirt(w, rng, false); E._chevrons(w, rng)
	var birds := []
	for i in 3:
		var c: Dictionary = E._make_crow(w, 1.0); c.node.position = Vector3(i * 1.2 - 1.2, 0.0, 60); birds.append(c)
	var C = load("res://scripts/level/crow561/crow561.gd")
	C.sit(birds[0], true)
	birds[1].node.position.y = 1.0; birds[1].wl.rotation.z = 0.3; birds[1].wr.rotation.z = -0.3
	birds[2].node.position.y = 1.4; birds[2].wl.rotation.z = -0.1; birds[2].wr.rotation.z = 0.1
	await _skip(9)
	await _shot(Vector3(-1.2, 0.13, 60), Vector3(-0.8, 0.35, -0.7), 1.3)
	await _shot(Vector3(0, 1.0, 60), Vector3(0.7, 0.5, 1), 1.6)
	await _shot(Vector3(1.2, 1.4, 60), Vector3(0.2, -1.2, 0.5), 1.6)
	await _shot(Vector3(0, 0.1, 76), Vector3(0, 0.35, 1), 7.0)
	n = 0
	await _shot(Vector3(-9, 0, 83), Vector3(0.3, 0.45, 1), 9.0, H)
	await _shot(Vector3(0, 0, 78.5), Vector3(0.4, 0.8, 1), 2.6, H)
	await _shot(Vector3(0, 0, 90), Vector3(0, 0.3, 1), 26.0, H)
	await _shot(Vector3(9.5, 0, 80), Vector3(-0.3, 0.35, 1), 4.0, H)
	out.save_png(pre + ".png"); print("[crow561] saved ", pre, ".png")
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
