extends SceneTree
## truss550 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/truss550/truss550_shots.gd -- --shots=<prefix> [--no-truss550]
## Writes <prefix>.png: a tower and girder, the loudspeaker, a work light, a poster board.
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
	var K = load("res://scripts/level/yard/yard_kit.gd")
	K.lattice(w, Vector3(0, 0, 0), 1.4, 9.0); K.girder(w, Vector3(0, 9.0, 0), Vector3(12, 9.0, 0), 1.0, "yellow")
	K.loudspeaker(w, Vector3(20, 0, 0), 0.4); K.work_light(w, Vector3(30, 0, 0), 0.0)
	K.poster(w, Vector3(40, 0, 0), 0.0, "SAFETY THIRD!", "res://textures/yard/poster.png", Vector2(3.2, 2.2), "(FIRST AND SECOND ARE PRODUCTIVITY)")
	await _skip(9); await _shot(Vector3(1.6, 4.6, 0), Vector3(0.6, -0.35, 1), 9.0)
	await _shot(Vector3(20, 5.1, 0), Vector3(0.1, -0.12, 1), 4.0)
	await _shot(Vector3(30, 3.9, 0.45), Vector3(0.9, -0.45, 0.9), 2.4)
	await _shot(Vector3(40, 2.1, 0), Vector3(0.55, 0.0, 1), 5.4)
	out.save_png(pre + ".png"); print("[truss550] saved ", pre, ".png")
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
