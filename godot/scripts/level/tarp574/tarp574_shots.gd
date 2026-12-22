extends SceneTree
## tarp574 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/tarp574/tarp574_shots.gd -- --shots=<prefix> [--no-tarp574]
## Writes <prefix>.png: tarp whole, a tie, a hem; planter, bracket; cable tray.
const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/c574"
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
	var Kit = load("res://scripts/level/env361/env361_kit.gd"); var WW = load("res://scripts/level/env361/env361_walls.gd")
	var B = Kit.CBatch.new(); var host := Node3D.new(); w.add_child(host)
	var pm := StandardMaterial3D.new(); pm.albedo_color = Color(0.72, 0.6, 0.5)
	var bm2 := BoxMesh.new(); bm2.size = Vector3(20, 1.1, 0.4); _mi(w, bm2, pm, Vector3(0, 0.55, 60.2))
	var W2 = Kit.Wall.new(Vector3(0, 0, 60), Vector3(0, 0, -1), 20.0, 1.1, 3)
	var tc := [Color(0.34, 0.45, 0.5), Color(0.55, 0.42, 0.26), Color(0.42, 0.5, 0.36), Color(0.5, 0.3, 0.26)]
	for i in 3: Kit.tarp(B, W2, -8.2 + i * 3.1, 0.0, 1.05, 2.1 + i * 0.4, tc[i], i)
	Kit.planter(B, W2, 2.2, 0.5, 1.3, 4)
	Kit.cable_tray(B, W2, 0.62, 4.0, 9.0)
	print("batches ", B.xfs.size())
	B.flush(host)
	await _skip(9)
	await _shot(Vector3(5.1, 0.5, 60), Vector3(-0.35, 0.3, -1), 3.6)
	await _shot(Vector3(5.1, 0.6, 60), Vector3(-0.7, 0.15, -1), 1.6)
	await _shot(Vector3(5.2, 0.98, 60), Vector3(0.4, 0.3, -1), 0.75)
	await _shot(Vector3(2, 0.2, 60), Vector3(0.6, 0.2, -1), 1.3)
	n = 0
	await _shot(Vector3(-2.2, 0.55, 60), Vector3(-0.5, 0.5, -1), 1.9, H)
	await _shot(Vector3(-2.4, 0.4, 60), Vector3(-0.6, -0.1, -1), 1.0, H)
	await _shot(Vector3(-6, 0.62, 60), Vector3(-0.6, 0.35, -1), 1.2, H)
	await _shot(Vector3(3, 0.6, 60), Vector3(-0.2, 0.25, -1), 9.0, H)
	out.save_png(pre + ".png"); print("[tarp574] saved ", pre, ".png")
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
