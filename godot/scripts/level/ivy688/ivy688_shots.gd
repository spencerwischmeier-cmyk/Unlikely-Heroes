extends SceneTree
## ivy688 stills (dev only), under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/ivy688/ivy688_shots.gd -- --shots=<prefix> [--no-ivy688]
## Writes <prefix>.png: a wall with ivy, a window box and a vine, then each up close.
const W := 640
const H_ := 480
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/dg"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--shots="): pre = a.get_slice("=", 1)
	root.size = Vector2i(W, H_)
	out = Image.create(W * 3, H_ * 2, false, Image.FORMAT_RGB8)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment()
	mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(12, 4, 0.4); mi.mesh = bm; mi.position = Vector3(0, 2, 0.2); w.add_child(mi)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.62, 0.52, 0.42); mi.material_override = gm
	cam = Camera3D.new(); w.add_child(cam); cam.fov = 40; cam.current = true; cam.near = 0.02
	var L = load("res://scripts/level/leaf502/leaf502.gd"); var TK = load("res://scripts/level/terrace/tkit.gd"); var tris := 0
	var at := Node3D.new(); w.add_child(at); at.rotation.y = PI      # the side the sun is on
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var put := func(m: Mesh, mat: Material, p: Vector3, sz: Vector3, roll := 0.0) -> void:
		var q := MeshInstance3D.new(); q.mesh = m; q.material_override = mat; q.transform = Transform3D(Basis.from_euler(Vector3(0, 0, roll)).scaled_local(sz), p); at.add_child(q)
	var tint := StandardMaterial3D.new(); tint.albedo_color = Color(1, 0.5, 0.6); tint.vertex_color_use_as_albedo = true; tint.vertex_color_is_srgb = true
	for i in 13:      # house ivy, as look46 grows it
		var u := rng.randf(); var s := rng.randf_range(0.28, 0.5) * (1.0 - u * 0.3)
		var p := Vector3(-2.0 + rng.randf_range(-0.55, 0.55) * (1.1 - u * 0.6), 0.1 + u * u * 2.4, 0.02 + s * 0.2)
		put.call(L.pad(i), L.shaded(TK.mat(["leaf", "leaf_dark", "moss"][i % 3])), p, Vector3(s * 1.3, s, s * 0.5), rng.randf() * 0.9 - 0.45)
		if i % 5 == 0: put.call(L.bloom(), tint, p + Vector3(0.1, 0.05, 0.12), Vector3.ONE * 0.13)
	for i in 6:      # a window box
		put.call(L.dome(i), L.shaded(TK.mat("leaf")), Vector3(0.1 + i * 0.2, 1.25, 0.2), Vector3(0.3, 0.28, 0.26))
		put.call(L.bloom(), tint, Vector3(0.15 + i * 0.2, 1.4, 0.28), Vector3.ONE * 0.13)
	for i in 14: put.call(L.leaf(i), L.shaded(TK.mat("leaf")), Vector3(2.4 + (0.05 if i % 2 else -0.05), 2.4 - i * 0.11, 0.05), Vector3(0.13, 0.13, 0.05))
	for m in [L.pad(0), L.dome(0), L.leaf(0), L.bloom()]: print("[ivy688] tris ", (m.surface_get_array_index_len(0) if m.surface_get_array_index_len(0) else m.surface_get_array_len(0)) / 3)
	await _skip(9)
	await _shot(Vector3(0, 1.4, 0), Vector3(0.15, 0.05, 1), 6.0)
	await _shot(Vector3(-2.0, 0.9, 0), Vector3(0.3, 0.1, 1), 2.4)
	await _shot(Vector3(-2.0, 0.4, 0.1), Vector3(-0.5, 0.3, 1), 1.1)
	n = 0
	await _shot(Vector3(0.6, 1.3, 0.2), Vector3(-0.2, 0.3, 1), 1.6, H_)
	await _shot(Vector3(0.3, 1.35, 0.2), Vector3(0.4, 0.5, 1), 0.8, H_)
	await _shot(Vector3(2.4, 1.7, 0), Vector3(-0.2, 0.0, 1), 1.6, H_)
	out.save_png(pre + ".png"); print("[ivy688] saved ", pre, ".png")
	quit()

func _skip(k: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in k: await process_frame
	RenderingServer.render_loop_enabled = true
	await process_frame

func _shot(at: Vector3, from: Vector3, d: float, y := 0) -> void:
	at *= Vector3(-1, 1, -1); from *= Vector3(-1, 1, -1)
	cam.position = at + from.normalized() * d; cam.look_at(at); cam.reset_physics_interpolation()
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
	out.blit_rect(im, Rect2i(0, 0, W, H_), Vector2i(n * W, y)); n += 1
