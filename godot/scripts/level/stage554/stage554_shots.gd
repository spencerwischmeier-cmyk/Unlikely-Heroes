extends SceneTree
## stage554 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/stage554/stage554_shots.gd -- --shots=<prefix> [--no-stage554]
## Writes <prefix>.png: the backdrop, a pylon, the chains, the cab, a cable reel, a junction box.
const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/c550"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--shots="): pre = a.get_slice("=", 1)
	root.size = Vector2i(W, H)
	out = Image.create(W * 6, H, false, Image.FORMAT_RGB8)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment()
	mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var fl := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(80, 1, 80); cs.shape = bx; fl.add_child(cs); fl.position.y = -0.5
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = bx.size; mi.mesh = bm; fl.add_child(mi); w.add_child(fl)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.42, 0.34); mi.material_override = gm
	cam = Camera3D.new(); w.add_child(cam); cam.fov = 40; cam.current = true; cam.near = 0.02
	var K = load("res://scripts/level/yard/yard_kit.gd")
	var br: Node3D = K.node(w, Vector3(0, 14.4, 0), 0.0, "ArenaBridge"); br.owner = w
	K.girder(br, Vector3(-25.5, 0, 0), Vector3(25.5, 0, 0), 1.4, "yellow"); var tr: Node3D = K.node(br, Vector3.ZERO, 0.0, "Trolley"); tr.owner = w
	var host := Node3D.new(); w.add_child(host)
	var t := Time.get_ticks_usec(); load("res://scripts/level/yard/arena_look52.gd").build(w, host); print("build ms ", (Time.get_ticks_usec() - t) / 1000.0)
	var tris := 0
	for m in host.find_children("*", "MultiMeshInstance3D", true, false): tris += m.multimesh.mesh.get_faces().size() / 3 * m.multimesh.instance_count
	print("batch tris ", tris)
	await _skip(9); await _shot(Vector3(0, 10.0, -27), Vector3(-0.3, -0.1, 1), 38.0)
	await _shot(Vector3(-11.0, 18.0, -27), Vector3(0.35, -0.25, 1), 13.0)
	await _shot(Vector3(7.5, 16.5, -26.4), Vector3(-0.2, -0.1, 1), 8.0)
	await _shot(Vector3(15, 13.1, 0), Vector3(-0.8, -0.1, 0.7), 5.6)
	await _shot(Vector3(8, 14.8, 1.5), Vector3(-0.8, 0.1, 0.8), 3.6)
	await _shot(Vector3(23.5, 2.0, -7.0), Vector3(-1, 0.1, 0.5), 2.8)
	out.save_png(pre + ".png"); print("[stage554] saved ", pre, ".png")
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
