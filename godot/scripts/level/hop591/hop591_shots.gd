extends SceneTree
## hop591 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/hop591/hop591_shots.gd -- --shots=<prefix> [--no-hop591]
## Writes <prefix>.png: the long wall whole and three spots; the cross wall whole, two spots; the long wall's end.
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
	var L = load("res://scripts/level_skyharbor.gd").new(); var H = load("res://scripts/level/hop591/hop591.gd")      # not in the tree: nothing is built
	for e in [[Vector3(0, 0.4, 0), Vector3(9, 0.8, 0.8), 0], [Vector3(20, 0.5, 0), Vector3(0.8, 1.0, 7), 1]]:
		var bx2 := BoxMesh.new(); bx2.size = e[1]; H.wall(_mi(w, bx2, L.mat_rust, e[0]), e[2])
		var lip := BoxMesh.new(); lip.size = Vector3(e[1].x + 0.03, 0.05, e[1].z + 0.03); _mi(w, lip, L.glow_warm, e[0] + Vector3(0, e[1].y * 0.5 - 0.03, 0))
	load("res://scripts/level/areas/y_junk_retrofit.gd").build(w)
	await _skip(9)
	await _shot(Vector3(0, 0.4, 0), Vector3(0.5, 0.45, 1), 9.0)
	await _shot(Vector3(-2.6, 0.4, 0.4), Vector3(0.3, 0.35, 1), 3.0)
	await _shot(Vector3(2.6, 0.4, 0.4), Vector3(-0.3, 0.35, 1), 3.0)
	await _shot(Vector3(0, 0.4, 0.4), Vector3(0.2, 0.35, 1), 3.0)
	n = 0
	await _shot(Vector3(20, 0.5, 0), Vector3(1, 0.45, 0.6), 7.5, H_)
	await _shot(Vector3(20.4, 0.5, 2.0), Vector3(1, 0.35, 0.3), 3.0, H_)
	await _shot(Vector3(20.4, 0.5, -1.5), Vector3(1, 0.35, -0.3), 3.0, H_)
	await _shot(Vector3(4.3, 0.4, 0), Vector3(1, 0.4, 0.8), 2.4, H_)
	out.save_png(pre + ".png"); print("[hop591] saved ", pre, ".png")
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
