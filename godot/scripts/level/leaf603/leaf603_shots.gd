extends SceneTree
## leaf603 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/leaf603/leaf603_shots.gd -- --shots=<prefix> [--no-leaf603]
## Writes <prefix>.png: small balls, one near, from behind, from far; tree crowns whole, from below, blossom, from far.
const W := 480
const H_ := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/c556"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--shots="): pre = a.get_slice("=", 1)
	root.size = Vector2i(W, H_)
	out = Image.create(W * 4, H_ * 2, false, Image.FORMAT_RGB8)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment()
	mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var fl := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(80, 1, 80); cs.shape = bx; fl.add_child(cs); fl.position.y = -0.5
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = bx.size; mi.mesh = bm; fl.add_child(mi); w.add_child(fl)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.42, 0.34); mi.material_override = gm
	cam = Camera3D.new(); w.add_child(cam); cam.fov = 40; cam.current = true; cam.near = 0.02
	var M5 = load("res://scripts/level/mat500/mat500.gd"); var TK = load("res://scripts/level/terrace/tkit.gd")
	var put := func(big: bool, kind: String, at: Vector3, size: Vector3) -> void:
		_mi(w, M5.puff(big), M5.leafy(TK.mat(kind), "shots_" + kind), at).scale = size
	put.call(false, "leaf", Vector3(0, 0.62, 0), Vector3(0.8, 0.72, 0.8)); put.call(true, "leaf", Vector3(8, 2.6, 0), Vector3(2.2, 1.8, 2.2))
	put.call(true, "leaf_dark", Vector3(9.3, 2.2, 0.4), Vector3(1.5, 1.2, 1.5)); put.call(true, "blossom", Vector3(6.4, 2.3, 0.5), Vector3(1.6, 1.3, 1.6))
	put.call(false, "blossom", Vector3(1.1, 0.5, 0), Vector3(0.5, 0.45, 0.5)); put.call(false, "leaf_dark", Vector3(-1.1, 0.5, 0), Vector3(0.6, 0.5, 0.6))
	await _skip(9)
	await _shot(Vector3(0, 0.6, 0), Vector3(0.3, 0.35, 1), 3.4)
	await _shot(Vector3(0, 0.65, 0), Vector3(0.5, 0.5, 1), 1.35)
	await _shot(Vector3(0, 0.6, 0), Vector3(0.6, 0.2, -1), 1.5)
	await _shot(Vector3(0, 0.6, 0), Vector3(0.3, 0.2, 1), 11.0)
	n = 0
	await _shot(Vector3(8, 2.3, 0), Vector3(0.2, 0.05, 1), 6.5, H_)
	await _shot(Vector3(8, 2.4, 0), Vector3(-0.3, -0.35, 1), 2.6, H_)
	await _shot(Vector3(6.4, 2.3, 0.4), Vector3(0.0, 0.2, 1), 2.2, H_)
	await _shot(Vector3(8, 2.3, 0), Vector3(0.2, 0.1, 1), 24.0, H_)
	out.save_png(pre + ".png"); print("[leaf603] saved ", pre, ".png")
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
	out.blit_rect(im, Rect2i(0, 0, W, H_), Vector2i(n * W, y)); n += 1
