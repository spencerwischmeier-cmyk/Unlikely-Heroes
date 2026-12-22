extends SceneTree
## turb563 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/turb563/turb563_shots.gd -- --shots=<prefix> [--no-turb563]
## Writes <prefix>.png: car, radio, scarecrow, scrap Dodger; windmill, telescope, engine, oil tank.
const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/c563"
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
	var L: Node3D = load("res://scripts/level_skyharbor.gd").new(); w.add_child(Node3D.new())
	var LK = load("res://scripts/level/look47/look47.gd")
	var hold := Node3D.new(); w.add_child(hold)
	L.islands = {"gallery": LK.GAL, "pier_b": Rect2(40, 0, 20, 14)}; L.heights = {"pier_b": 6.0}
	L.turbine(Vector3(0, 0, 60), PI)
	var tb: Node3D = L.turbines[0].node; tb.get_parent().remove_child(tb); hold.add_child(tb)
	var k: Node3D = LK.new(); k.set_script(LK); w.add_child(k)
	k.phone = false; k._meshes(); k.cables.begin(Mesh.PRIMITIVE_TRIANGLES)
	k._mast(L); k._turbines(L); k._piers(L); k.flush()
	print("rotor ", L.turbines[0].rotor.position, " ", L.turbines[0].rotor.name)
	await _skip(9)
	var hub: Vector3 = (L.turbines[0].rotor as Node3D).global_position
	await _shot(hub, Vector3(0.5, -0.1, -1), 11.0)
	await _shot(hub, Vector3(-0.8, -0.2, -1), 6.0)
	await _shot(Vector3(0, 0.6, 60), Vector3(-0.6, 0.35, -1), 4.0)
	await _shot(Vector3(LK.P2.end.x, 24.0, LK.P2.end.y), Vector3(0.6, 0.2, 1), 4.0)
	n = 0
	await _shot(Vector3(LK.C1.get_center().x, 11.6, LK.C1.end.y), Vector3(0.3, -0.2, 1), 6.0, H)
	await _shot(Vector3(50, 0, 14), Vector3(0.5, -0.1, 1), 22.0, H)
	await _shot(Vector3(41.4, 3.0, 12.6), Vector3(-0.5, 0.0, 1), 5.0, H)
	await _shot(Vector3(LK.P2.position.x - 0.3, 22.8, LK.P2.end.y + 0.3), Vector3(-0.6, -0.1, 1), 3.0, H)
	out.save_png(pre + ".png"); print("[turb563] saved ", pre, ".png")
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
