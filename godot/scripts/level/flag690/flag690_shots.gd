extends SceneTree
## flag690 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/flag690/flag690_shots.gd -- --shots=<prefix> [--no-flag690]
## Writes <prefix>.png: a flag whole, the cloth close, the top, the foot; from behind against the sky, another colour, cloths on a line, from far.
const W := 480
const H_ := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/c689"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--shots="): pre = a.get_slice("=", 1)
	root.size = Vector2i(W, H_)
	out = Image.create(W * 4, H_ * 2, false, Image.FORMAT_RGB8)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment()
	mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(80, 1, 80); mi.mesh = bm; mi.position.y = -0.5; w.add_child(mi)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.42, 0.34); mi.material_override = gm
	cam = Camera3D.new(); w.add_child(cam); cam.fov = 40; cam.current = true; cam.near = 0.02
	var P = load("res://scripts/level/life/life_props.gd")
	var x := 0.0
	for c: Color in [Color(0.9, 0.32, 0.28), Color(0.2, 0.62, 0.78)]:
		var r := Node3D.new(); w.add_child(r); r.position.x = x; r.rotation.y = P.F690.yaw() + 1.2; x += 6.0
		r.add_child(P.pole()); var fl: Node3D = P.flag(c); fl.position = Vector3(0.68, 3.2, 0); r.add_child(fl)
	for i in 3:
		var cl: Node3D = P.flag([Color(0.95, 0.72, 0.2), Color(0.95, 0.95, 0.9), Color(0.2, 0.62, 0.78)][i], true); w.add_child(cl); cl.scale = Vector3(0.65, 0.9, 1.0); cl.position = Vector3(12.0 + i * 1.1, 1.7, 0)
	await _skip(9)
	await _shot(Vector3(0.4, 2.1, 0), Vector3(0.2, 0.05, 1), 6.2)
	await _shot(Vector3(0.7, 3.2, 0), Vector3(0.3, 0.0, 1), 1.9)
	await _shot(Vector3(0.05, 3.45, 0), Vector3(-0.5, 0.1, 1), 1.0)
	await _shot(Vector3(0, 0.6, 0), Vector3(-0.9, 0.35, 0.7), 1.9)
	n = 0
	await _shot(Vector3(0.7, 3.2, 0), Vector3(0.1, -0.5, -1), 2.6, H_)
	await _shot(Vector3(6.7, 3.2, 0), Vector3(-0.4, -0.2, 1), 2.4, H_)
	await _shot(Vector3(13.1, 1.7, 0), Vector3(0.2, 0.0, 1), 4.2, H_)
	await _shot(Vector3(3.0, 2.0, 0), Vector3(0.2, 0.1, 1), 22.0, H_)
	out.save_png(pre + ".png"); print("[flag690] saved ", pre, ".png")
	quit()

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
