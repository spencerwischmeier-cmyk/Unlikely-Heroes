extends SceneTree
## heap691 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/heap691/heap691_shots.gd -- --shots=<prefix> [--no-heap691]
## Writes <prefix>.png: goods heap, close, stall front, counter close; rug, close, tea table, stall awning.
const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/h691"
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
	var TK = load("res://scripts/level/terrace/tkit.gd");
	var src := GDScript.new(); src.source_code = "extends Node3D\nvar debug_spots := {}\nvar bouncers := []\n"; src.reload()
	var L := Node3D.new(); L.set_script(src); w.add_child(L)
	TK.begin(L)
	TK.goods_heap(Vector3(-70, 0, 35), 0.4); TK.stall(Vector3(-64, 0, 35), 0.0, "crimson", "saffron", "", "fruit")
	TK.rug(Vector3(-70, 0, 41), 3.0, 2.0, "crimson", "saffron"); TK.rug(Vector3(-65, 0, 41), 3.4, 2.4, "teal", "cream", 0.3); TK.tea_table(Vector3(-65, 0, 41), 0.3)
	TK.flush()
	await _skip(9)
	await _shot(Vector3(-69.8, 0.5, 35.1), Vector3(0.6, 0.5, 1), 3.2)
	await _shot(Vector3(-69.9, 0.45, 35.3), Vector3(0.4, 0.45, 1), 1.3)
	await _shot(Vector3(-64, 1.5, 35), Vector3(0.5, 0.15, 1), 5.6)
	await _shot(Vector3(-64.7, 0.85, 35.6), Vector3(-0.4, 0.45, 1), 1.6)
	n = 0
	await _shot(Vector3(-70, 0, 41), Vector3(0.2, 0.9, 1), 4.2, H)
	await _shot(Vector3(-68.8, 0, 41.7), Vector3(0.4, 0.7, 0.8), 1.1, H)
	await _shot(Vector3(-65, 0.5, 41), Vector3(0.4, 0.55, 1), 3.4, H)
	await _shot(Vector3(-64, 2.9, 35.6), Vector3(0.5, 0.5, 1), 3.4, H)
	out.save_png(pre + ".png"); print("[heap691] saved ", pre, ".png")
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
