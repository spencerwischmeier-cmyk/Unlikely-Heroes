extends SceneTree
## bale604 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/bale604/bale604_shots.gd -- --shots=<prefix> [--no-bale604]
## Writes <prefix>.png: a Junkyard stack, nearer, very near, from far; the arena cover, its lid, from behind; the stack in shade.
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
	var JK = load("res://scripts/level/junkyard/junk_kit.gd")
	var put := func(at: Vector3, turn: float, size: Vector3) -> void:
		var m := MeshInstance3D.new(); m.mesh = JK.mesh("bale"); m.transform = JK.xform(at, Vector3(0, turn, 0), size); w.add_child(m)
	for k in 6: put.call(Vector3((k % 2) * 2.3 + (k / 2) * 0.1, 0.6 + (k / 2) * 1.2, 0), (k % 2) * PI / 2 + 0.03 * k, Vector3(2.26, 1.17, 2.26))
	put.call(Vector3(12, 0.39, 0), 0.0, Vector3(1.17, 0.78, 2.36)); put.call(Vector3(13.2, 0.39, 0), 0.02, Vector3(1.17, 0.78, 2.36)); put.call(Vector3(12.6, 1.17, 0), PI / 2, Vector3(1.17, 0.78, 2.36))
	await _skip(9)
	await _shot(Vector3(1.2, 1.7, 0), Vector3(0.5, 0.2, 1), 8.0)
	await _shot(Vector3(1.2, 1.4, 1.1), Vector3(0.3, 0.1, 1), 2.4)
	await _shot(Vector3(0.5, 1.2, 1.1), Vector3(-0.2, 0.0, 1), 0.9)
	await _shot(Vector3(1.2, 1.7, 0), Vector3(0.4, 0.1, 1), 30.0)
	n = 0
	await _shot(Vector3(12.6, 0.8, 0), Vector3(0.6, 0.5, 1), 4.6, H_)
	await _shot(Vector3(12.6, 1.5, 0), Vector3(-0.4, 0.9, 1), 2.2, H_)
	await _shot(Vector3(12.6, 0.8, 0), Vector3(-0.8, 0.3, -1), 3.2, H_)
	await _shot(Vector3(1.2, 1.7, 0), Vector3(-0.7, 0.2, -1), 7.0, H_)
	out.save_png(pre + ".png"); print("[bale604] saved ", pre, ".png")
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
