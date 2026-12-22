extends SceneTree
## fork566 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/fork566/fork566_shots.gd -- --shots=<prefix> [--no-fork566]
## Writes <prefix>.png: the forklift with and without its crate, near and far.
const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/c566"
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
	var life = load("res://scripts/level/life70/life70.gd").new()
	for i in 2:
		var h := Node3D.new(); h.position = Vector3(i * 6.0, 0, 0); w.add_child(h)
		var f: MeshInstance3D = life._forklift(); f.scale = Vector3.ONE * 1.1; h.add_child(f)
		var c := MeshInstance3D.new(); var cb := BoxMesh.new(); cb.size = Vector3(0.9, 0.8, 0.9); c.mesh = cb
		c.material_override = life._mat("crate70", Color(0.85, 0.62, 0.2)); c.position = Vector3(0, 0.5 + 0.02 * i, 1.45); h.add_child(c)
		var t0 := Time.get_ticks_usec(); load("res://scripts/level/fork566/fork566.gd").dress(f, c)
		c.visible = i == 0
		print("[fork566] built in ", (Time.get_ticks_usec() - t0) / 1000.0, " ms, box ", f.mesh.get_aabb(), " crate ", c.mesh.get_aabb(), " tris ", f.mesh.get_faces().size() / 3, " ", c.mesh.get_faces().size() / 3)
	await _skip(9)
	await _shot(Vector3(0, 0.95, 0.5), Vector3(0.9, 0.35, 0.7), 5.0)
	await _shot(Vector3(6, 0.95, 0.3), Vector3(0.8, 0.4, 0.8), 4.4)
	await _shot(Vector3(6, 0.95, 0), Vector3(-0.8, 0.35, -0.8), 4.4)
	await _shot(Vector3(0, 0.55, 1.2), Vector3(0.9, 0.25, 0.4), 2.2)
	n = 0
	await _shot(Vector3(0, 0.5, 1.45), Vector3(0.5, 0.6, 1), 2.4, H)
	await _shot(Vector3(6, 1.2, -0.2), Vector3(1, 0.3, 0.1), 2.2, H)
	await _shot(Vector3(6, 0.4, 0), Vector3(1, 0.15, 0.3), 2.0, H)
	await _shot(Vector3(3, 0.8, 0), Vector3(0.6, 0.25, 1), 14.0, H)
	out.save_png(pre + ".png"); print("[fork566] saved ", pre, ".png")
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
