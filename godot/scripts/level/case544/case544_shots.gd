extends SceneTree
## case544 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/case544/case544_shots.gd -- --shots=<prefix> [--no-case544]
## Writes <prefix>.png: the suitcases in a row, close from two sides, and from 10 m.
const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/c544"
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
	# the bags crowd.gd hands out, one of each colour
	var cr = load("res://scripts/level/panic/crowd.gd").new(); cr.rng = RandomNumberGenerator.new(); cr.rng.seed = 3
	for i in 4:
		var h := Node3D.new(); h.position = Vector3(i * 0.95 - 1.4, -0.35, 0); w.add_child(h); cr._luggage(h, 1.7)
	await _skip(9); await _shot(Vector3(0, 0.62, 0.4), Vector3(0.25, 0.45, 1), 4.6); await _shot(Vector3(-0.45, 0.62, 0.4), Vector3(0.5, 0.5, 1), 1.9)
	await _shot(Vector3(0.5, 0.62, 0.4), Vector3(-0.4, 0.8, 1), 1.9); await _shot(Vector3(0, 0.62, 0.4), Vector3(0.2, 0.3, 1), 10.0)
	cr.free()
	out.save_png(pre + ".png"); print("[case544] saved ", pre, ".png")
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
