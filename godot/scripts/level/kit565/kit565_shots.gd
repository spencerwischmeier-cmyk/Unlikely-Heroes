extends SceneTree
## kit565 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/kit565/kit565_shots.gd -- --shots=<prefix> [--no-kit565]
## Writes <prefix>.png: car, radio, scarecrow, scrap Dodger; windmill, telescope, engine, oil tank.
const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/c565"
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
	var Kit = load("res://scripts/level/env361/env361_kit.gd"); var K6 = load("res://scripts/level/env396/env396_kit.gd")
	var K2 = load("res://scripts/level/env402/env402_kit.gd"); var K4 = load("res://scripts/level/env422/env422_kit.gd")
	var B = Kit.CBatch.new(); var host := Node3D.new(); w.add_child(host)
	var pm := StandardMaterial3D.new(); pm.albedo_color = Color(0.72, 0.6, 0.5)
	var bm2 := BoxMesh.new(); bm2.size = Vector3(9, 4, 0.4); _mi(w, bm2, pm, Vector3(0, 2, -0.2))
	var W2 = Kit.Wall.new(Vector3(0, 0, 0), Vector3(0, 0, 1), 9.0, 4.0, 3)
	K6.crate(B, host, W2, -3.4, 0.68, 0.62, 0.12); K6.crate(B, host, W2, -3.4, 0.66, 0.42, -0.2, 0.62); K6.bin(B, host, W2, -2.4, 0.66)
	K2.gauge(B, W2, 0.0, 1.95, 0.34); K2.control_box(B, W2, 0.0, 1.2); K2.warn_lamp(B, W2, 0.9, 1.6)
	var rng := RandomNumberGenerator.new(); rng.seed = 402
	K4.basket(B, Vector3(2.4, 1.7, 0.5), rng); K4.standpipe(B, Vector3(3.4, 0, 0.6), -1.2)
	for i in 14:
		var p := Vector3(-60 + (i % 7) * 12.0, 0, -60 - (i / 7) * 14)
		if i % 6 == 5: K2.tree(B, rng, p)
		else: K2.house(B, rng, p, rng.randf_range(-0.3, 0.3), rng.randf_range(5.0, 8.5), rng.randf_range(4.5, 7.0), rng.randf_range(4.5, 9.0))
	var L := Node3D.new(); w.add_child(L); var sw := Node3D.new(); sw.name = "SkyWorld"; L.add_child(sw)
	w.remove_child(host); host.name = "Env402_sky"; sw.add_child(host)
	B.flush(host, false, 0.0)
	var at = load("res://scripts/level/atmos496/atmos496.gd").new(); at.set("L", L); at._sw = sw; at._host = Node3D.new(); sw.add_child(at._host)
	var hs: Array = at._houses(); print("houses seen by atmos496: ", hs.size())
	var B2 = Kit.CBatch.new(); at._build_facades(B2, hs); B2.flush(at._host, false, 0.0)
	await _skip(9)
	await _shot(Vector3(-3.0, 0.6, 0.6), Vector3(0.4, 0.4, 1), 2.4)
	await _shot(Vector3(0.1, 1.55, 0.1), Vector3(0.45, 0.1, 1), 1.7)
	await _shot(Vector3(2.4, 1.45, 0.5), Vector3(0.3, 0.45, 1), 1.0)
	await _shot(Vector3(3.4, 0.6, 0.6), Vector3(0.6, 0.3, 1), 1.4)
	n = 0
	await _shot(Vector3(-36, 4, -60), Vector3(0.4, 0.35, 1), 34.0, H)
	await _shot(Vector3(-24, 5, -60), Vector3(-0.5, 0.5, 1), 18.0, H)
	await _shot(Vector3(-30, 4, -65), Vector3(0.1, 0.12, 1), 120.0, H)
	await _shot(Vector3(0, 4, -60), Vector3(-0.4, 0.2, 1), 20.0, H)
	out.save_png(pre + ".png"); print("[kit565] saved ", pre, ".png")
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
