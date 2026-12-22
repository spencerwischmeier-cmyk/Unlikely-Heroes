extends SceneTree
## row555 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/row555/row555_shots.gd -- --shots=<prefix> [--no-row555]
## Writes <prefix>.png: an open container (twice), a closed one, the gantry lamp and foot, a roof lamp.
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
	w.set_script(load("res://scripts/level/row555/row555_level.gd"))
	for z in [-68.0, -72.0, -76.0, -80.0]: K.container(w, Vector3(-50, 0, z), true, Color(0.25, 0.5, 0.62))
	for z in [-86.0, -92.0]: K.container(w, Vector3(-38, 0, z), true, Color(0.85, 0.36, 0.2)); K.container(w, Vector3(-44, 0, z), false, Color(0.9, 0.66, 0.2))
	K.girder(w, Vector3(-58.3, 10.2, -62), Vector3(-58.3, 10.2, -100), 1.0, "yellow")
	for z in [-62.6, -99.4]: K.bx(w, Vector3(-58.3, 5, z), Vector3(0.6, 10, 0.6), "yellow")
	var host := Node3D.new(); w.add_child(host)
	var t := Time.get_ticks_usec(); load("res://scripts/level/yard/row_look52.gd").build(w, host); print("build ms ", (Time.get_ticks_usec() - t) / 1000.0)
	var tris := 0; var open := []; var bars := []
	for m in host.find_children("*", "MultiMeshInstance3D", true, false):
		tris += m.multimesh.mesh.get_faces().size() / 3 * m.multimesh.instance_count
		for tf in m.get_meta("xforms"):
			if "cargo" in m.name: open.append(tf.origin)
			if "lockbar" in m.name: bars.append(tf.origin)
	print("batch tris ", tris, " cargo ", open, " bars ", bars.size())
	await _skip(9)
	var o: Vector3 = open[0]; var side := signf(o.x + 50.0) if absf(o.x + 50) < 4 else signf(o.x + 38.0)
	await _shot(Vector3(o.x, 1.2, roundf(o.z)), Vector3(side, 0.25, 0.7), 4.6)
	await _shot(Vector3(o.x, 1.2, roundf(o.z)), Vector3(side, 0.05, -0.1), 2.6)
	var d: Vector3 = bars[0]
	for q in bars: if open.all(func(e): return e.distance_to(q) > 2.5): d = q; break
	await _shot(d, Vector3(signf(d.x + (50.0 if d.x < -46 else 38.0)), 0.1, 0.5), 3.4)
	await _shot(Vector3(-58.1, 8.6, -62.6), Vector3(1, -0.35, -0.7), 4.6)
	await _shot(Vector3(-58.0, 1.5, -62.6), Vector3(1, 0.1, -0.6), 3.6)
	await _shot(Vector3(-49.1, 3.3, -85.5), Vector3(0.9, 0.1, 0.9), 3.0)
	out.save_png(pre + ".png"); print("[row555] saved ", pre, ".png")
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
