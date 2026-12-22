extends SceneTree
## crown577 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/crown577/crown577_shots.gd -- --shots=<prefix> [--no-crown577]
## Writes <prefix>.png: parasols and crown, flower cart, cart wheel, pots; trough, floor star, tiles, rooftop crates and ladder.
const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/c577"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--shots="): pre = a.get_slice("=", 1)
	root.size = Vector2i(W, H)
	out = Image.create(W * 4, H * 2, false, Image.FORMAT_RGB8)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment()
	mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var fl := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(80, 1, 80); cs.shape = bx; fl.add_child(cs); fl.position = Vector3(-70, -0.5, 35)
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = bx.size; mi.mesh = bm; fl.add_child(mi); w.add_child(fl)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.42, 0.34); mi.material_override = gm
	cam = Camera3D.new(); w.add_child(cam); cam.fov = 40; cam.current = true; cam.near = 0.02
	var TK = load("res://scripts/level/terrace/tkit.gd"); var RR = load("res://scripts/level/terrace/rooftop_run.gd")
	var src := GDScript.new(); src.source_code = "extends Node3D\nvar debug_spots := {}\nvar bouncers := []\n"; src.reload()
	var L := Node3D.new(); L.set_script(src); w.add_child(L)
	TK.begin(L); load("res://scripts/level/terrace/terrace_look.gd").build(L); RR._spring_awning(L); RR._ladder(); TK.flush()
	await _skip(9)
	await _shot(Vector3(-69.5, 5.6, 33.5), Vector3(0.75, -0.2, -0.75), 6.5)
	await _shot(Vector3(-77.2, 1.1, 37.4), Vector3(0.5, 0.35, 1), 4.2)
	await _shot(Vector3(-77.0, 1.2, 37.6), Vector3(0.7, 0.6, 1), 1.9)
	await _shot(Vector3(-59.9, 0.5, 27.7), Vector3(-0.5, 0.6, 1), 2.0)
	n = 0
	await _shot(Vector3(-75.9, 0.55, 24.35), Vector3(-0.4, 0.55, 1), 1.9, H)
	await _shot(Vector3(-67.5, 0, 32.2), Vector3(-0.1, 0.8, 1), 5.2, H)
	await _shot(Vector3(-65.4, 0, 32.2), Vector3(-0.3, 0.7, 1), 1.1, H)
	await _shot(Vector3(-65.1, 0.9, 26.0), Vector3(-0.45, 0.35, 1), 3.4, H)
	out.save_png(pre + ".png"); print("[crown577] saved ", pre, ".png")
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
