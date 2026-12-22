extends SceneTree
## gull587 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/gull587/gull587_shots.gd -- --shots=<prefix> [--no-gull587]
## Writes <prefix>.png: garden gull from below, above, far; terrace gull; terrace gull above; garden gull front, side, top.
const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/c556"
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
	var GL = load("res://scripts/level/gardens/garden_life.gd").new(); w.add_child(GL); GL.set_process(false); GL.set_physics_process(false)
	var TL = load("res://scripts/level/terrace/terrace_life.gd").new(); w.add_child(TL); TL.set_process(false); TL.set_physics_process(false)
	var white := StandardMaterial3D.new(); white.albedo_color = Color(0.93, 0.9, 0.84); var grey := StandardMaterial3D.new(); grey.albedo_color = Color(0.55, 0.6, 0.66)
	GL.add_bird(Vector3.ZERO, 1.0); TL.add_gull(Vector3.ZERO, 1.0, 1.0, white, grey)
	GL.birds[0].n.position = Vector3(0, 3, 0); TL.gulls[0].node.position = Vector3(6, 3, 0)
	for b in [GL.birds[0].wings, TL.gulls[0].wings]: b[0].rotation.z = -0.25; b[1].rotation.z = 0.25
	await _skip(9)
	await _shot(Vector3(0, 3, 0), Vector3(-0.6, -0.55, -1), 2.6)
	await _shot(Vector3(0, 3, 0), Vector3(0.7, 0.8, 1), 2.6)
	await _shot(Vector3(0, 3, 0), Vector3(0.5, -0.25, 1), 9.0)
	await _shot(Vector3(6, 3, 0), Vector3(-0.6, -0.55, -1), 2.2)
	n = 0
	await _shot(Vector3(6, 3, 0), Vector3(0.7, 0.8, 1), 2.2, H)
	await _shot(Vector3(0, 3, 0), Vector3(0, 0.1, -1), 2.6, H)
	await _shot(Vector3(0, 3, 0), Vector3(1, 0.05, 0.1), 2.2, H)
	await _shot(Vector3(0, 3, 0), Vector3(0, 1, 0.01), 3.0, H)
	out.save_png(pre + ".png"); print("[gull587] saved ", pre, ".png")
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
