extends SceneTree
## guard609 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/guard609/guard609_shots.gd -- --shots=<prefix> [--no-guard609]
## Writes <prefix>.png: the freight checkpoint's booth, its window close by, the yard gate's booth from two sides.
const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/guard609"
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
	var K = load("res://scripts/level/yard/yard_kit.gd"); var G = load("res://scripts/level/guard609/guard609.gd")
	var one := Node3D.new(); w.add_child(one); one.rotation.y = 2.6
	G.dress(K.bx(one, Vector3(0, 1.4, 0), Vector3(3.0, 2.8, 3.0), "yellow", true), K.bx(one, Vector3(0, 2.9, 0), Vector3(3.6, 0.3, 3.6), "dark"), [K.bx(one, Vector3(1.55, 1.7, 0), Vector3(0.06, 1.0, 2.2), "glass")], Vector3.FORWARD)
	var two := Node3D.new(); w.add_child(two); two.position = Vector3(20, 0, 0); two.rotation.y = 1.2
	G.dress(K.bx(two, Vector3(0, 1.3, 0), Vector3(2.4, 2.6, 2.2), "cream", true), K.bx(two, Vector3(0, 2.75, 0), Vector3(2.8, 0.3, 2.6), "red"), [K.bx(two, Vector3(-1.22, 1.6, 0), Vector3(0.05, 0.9, 1.6), "glass"), K.bx(two, Vector3(0, 1.6, -1.12), Vector3(1.8, 0.9, 0.05), "glass")], Vector3.RIGHT, true)
	K.omni(two, Vector3(0, 2.0, 0), Color(1, 0.8, 0.5), 1.2, 5.0)
	await _skip(9)
	await _shot(Vector3(0, 1.5, 0), one.basis * Vector3(1, 0.12, -0.8), 7.5)
	await _shot(one.basis * Vector3(1.4, 1.6, 0), one.basis * Vector3(1, 0.05, 0.3), 2.2)
	await _shot(two.position + Vector3(0, 1.4, 0), two.basis * Vector3(-1, 0.12, -0.8), 7.0)
	await _shot(two.position + Vector3(0, 1.4, 0), two.basis * Vector3(1, 0.12, -0.7), 6.8)
	out.save_png(pre + ".png"); print("[guard609] saved ", pre, ".png")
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
