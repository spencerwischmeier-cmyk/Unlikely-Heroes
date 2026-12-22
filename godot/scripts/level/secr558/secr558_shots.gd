extends SceneTree
## secr558 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/secr558/secr558_shots.gd -- --shots=<prefix> [--no-secr558]
## Writes <prefix>.png: the tool crate, the brick faces, a signal lamp; the fallen billboard, a parapet, the whole flue.
const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/c558"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--shots="): pre = a.get_slice("=", 1)
	root.size = Vector2i(W, H)
	out = Image.create(W * 3, H * 2, false, Image.FORMAT_RGB8)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment()
	mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var fl := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(80, 1, 80); cs.shape = bx; fl.add_child(cs); fl.position.y = -0.5
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = bx.size; mi.mesh = bm; fl.add_child(mi); w.add_child(fl)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.42, 0.34); mi.material_override = gm
	cam = Camera3D.new(); w.add_child(cam); cam.fov = 40; cam.current = true; cam.near = 0.02
	var L: Node3D = load("res://scripts/level_skyharbor.gd").new()      # never enters the tree: only its builders are used
	var R = load("res://scripts/level/areas/w_secrets.gd"); var live := Node3D.new(); live.set_script(load("res://scripts/level/secr558/secr558_live.gd"))
	var M = load("res://scripts/mats.gd"); var deck: Material = M.deck(Color(0.84, 0.84, 0.86)); var brick: Material = M.std(Color(0.62, 0.42, 0.36), 0.0, 0.85)
	R._flue(L, live, brick, L.mat_dark, deck); R._tram_sign(L, live, L.mat_dark, M.paint(Color(0.93, 0.7, 0.18))); R._pop_line(L, live, L.mat_dark, deck)
	for c in L.get_children(): L.remove_child(c); w.add_child(c)
	await _skip(9)
	await _shot(Vector3(3.0, 6.6, -26.5), Vector3(1, 0.5, 0.6), 2.3)
	await _shot(Vector3(3.0, 2.6, -23.7), Vector3(-1.0, 0.1, 0.35), 4.6)
	await _shot(Vector3(5.0, 9.2, -21.5), Vector3(0.5, 0.2, -1), 2.2)
	n = 0
	await _shot(Vector3(-2.15, 1.0, 61.3), Vector3(0.7, -0.12, 1), 5.0, H)
	await _shot(Vector3(-41.65, 5.3, 56.2), Vector3(0.4, 0.4, -1), 4.0, H)
	await _shot(Vector3(3.0, 5.2, -26.2), Vector3(1.0, 0.35, 0.7), 11.0, H)
	out.save_png(pre + ".png"); print("[secr558] saved ", pre, ".png")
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
