extends SceneTree
## plate515 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/plate515/plate515_shots.gd -- --shots=<prefix> [--no-plate515]
## Writes <prefix>.png: the blast shutter, then a rivet buzzer, near and far.
const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/c515p"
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
	var F = load("res://scripts/chars/crane_finale.gd"); var P = load("res://scripts/level/plate515/plate515.gd"); var K = load("res://scripts/level/hazards/look.gd")
	var t0 := Time.get_ticks_usec(); P.warm(); print("[plate515] built in ", (Time.get_ticks_usec() - t0) / 1000.0, " ms")
	var sh := Node3D.new(); w.add_child(sh); sh.position = Vector3(0, 1.4, 0)
	if P.ON: P.shutter(sh)
	else:                                    # as crane_finale._build_shutter has it
		K.piece(sh, K.box(Vector3(2.3, 1.5, 0.16)), K.mat("metal:#5b6068"))
		for y in [-0.55, 0.55]: K.piece(sh, K.box(Vector3(2.34, 0.16, 0.2)), K.mat("hazard"), Vector3(0, y, 0))
		for x in [-0.9, -0.3, 0.3, 0.9]:
			for y in [-0.3, 0.3]: K.piece(sh, K.ball(0.06), K.mat("metal:#2a2e34"), Vector3(x, y, 0.09), false)
		K.piece(sh, K.box(Vector3(1.2, 0.08, 0.04)), K.mat("glow:#ff3a2a:6"), Vector3(0, 0.25, 0.09), false)
	var bz: Array = []
	for i in 2:
		var h := Node3D.new(); w.add_child(h); h.position = Vector3(8 + i * 3.0, 2.0, 0); bz.append(h)
		var ro := Node3D.new(); ro.position = Vector3(0, 0.3, 0); ro.rotation.y = 0.5; h.add_child(ro)
		if P.ON: P.buzzer(h, ro)
		else:
			K.piece(h, K.cyl(0.36, 0.3, 0.2, 14), K.mat("paint:#e2b12c")); K.piece(h, K.ball(0.2), K.mat("metal:#3a3f48"), Vector3(0, 0.12, 0))
			K.piece(h, K.box(Vector3(0.26, 0.08, 0.06)), K.mat("glow:#ff3a2a:4"), Vector3(0, 0.0, 0.32), false)
			K.piece(h, K.cyl(0.05, 0.02, 0.22, 6), K.mat("metal:#20242a"), Vector3(0, -0.2, 0), false)
			K.piece(ro, K.box(Vector3(0.95, 0.02, 0.09)), K.mat("metal:#20242a"), Vector3.ZERO, false)
	await _skip(9)
	await _shot(Vector3(0, 1.4, 0), Vector3(0.1, 0.1, 1), 3.4)
	await _shot(Vector3(0, 1.4, 0), Vector3(0.8, 0.25, 0.8), 3.2)
	await _shot(Vector3(0.6, 1.5, 0.05), Vector3(0.4, 0.2, 1), 1.4)
	await _shot(Vector3(0, 1.4, 0), Vector3(0.3, -0.05, 1), 14.0)
	n = 0
	await _shot(Vector3(8, 2.05, 0), Vector3(0.45, 0.2, 1), 1.7, H)
	await _shot(Vector3(8, 2.05, 0), Vector3(0.5, -0.45, 1), 1.7, H)
	await _shot(Vector3(8, 2.05, 0), Vector3(-0.7, 0.5, -0.8), 1.7, H)
	await _shot(Vector3(9.5, 2.0, 0), Vector3(0.2, -0.25, 1), 9.0, H)
	out.save_png(pre + ".png"); print("[plate515] saved ", pre, ".png")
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
