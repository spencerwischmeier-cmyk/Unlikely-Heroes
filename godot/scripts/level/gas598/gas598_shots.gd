extends SceneTree
## gas598 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/gas598/gas598_shots.gd -- --shots=<prefix> [--no-gas598]
## Writes <prefix>.png: from behind and below, tail, nose, beam; from the deck, side, a beam end, from far.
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
	var m := MeshInstance3D.new(); m.mesh = load("res://scripts/level/routes/routes_look.gd").kit("rt_barge_envelope").mesh; w.add_child(m); m.position = Vector3(0, 1, 0)
	await _skip(9)
	var c := Vector3(0, 16, 0)
	await _shot(c, Vector3(0.9, -0.25, 1), 17.0)
	await _shot(c + Vector3(0, 0, 5), Vector3(1, 0.3, 0.8), 7.0)
	await _shot(c + Vector3(0, 0, -5), Vector3(0.7, -0.3, -1), 7.0)
	await _shot(c + Vector3(0, -3.8, 2.2), Vector3(1, -0.25, 0.7), 4.2)
	n = 0
	await _shot(c + Vector3(0, -3, 0), Vector3(0.35, -0.9, 0.6), 10.0, H_)
	await _shot(c, Vector3(1, 0.05, 0), 17.0, H_)
	await _shot(c + Vector3(0, -3.9, -4), Vector3(0.8, -0.1, -0.8), 2.4, H_)
	await _shot(c, Vector3(-1, -0.2, -1), 45.0, H_)
	out.save_png(pre + ".png"); print("[gas598] saved ", pre, ".png")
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
