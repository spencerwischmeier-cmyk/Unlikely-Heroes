extends SceneTree
## grit575 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/grit575/grit575_shots.gd -- --shots=<prefix> [--no-grit575]
## Writes <prefix>.png: every kind in rows; pebble, nut, offcut; leaves, paper, weed and rope, bolt.
const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/c575"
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
	var g = load("res://scripts/level/ground/ground.gd").new(); g.rng = RandomNumberGenerator.new(); g.rng.seed = 5
	var kinds := ["pebble", "nut", "scrap", "leaf", "petal", "paper", "tuft", "rope"]
	for k in kinds.size():
		for i in 6:
			var xc: Array = g._clutter_xf(kinds[k], Vector3(k * 0.62, 0, i * 0.4))
			var m := StandardMaterial3D.new(); m.albedo_color = Color.WHITE
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = g._mesh(kinds[k]); mm.instance_count = 1
			mm.set_instance_transform(0, xc[0]); mm.set_instance_color(0, xc[1])
			var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.material_override = g._cmat(kinds[k]); w.add_child(mmi)
	for i in 4:                # the bolts along the steel plates, as _thresholds sets them
		var b := MeshInstance3D.new(); var ub := BoxMesh.new(); ub.size = Vector3.ONE
		b.mesh = load("res://scripts/level/grit575/grit575.gd").mesh("bolt", ub); b.material_override = load("res://scripts/mats.gd").metal(Color(0.3, 0.32, 0.35))
		b.scale = Vector3(0.07, 0.025, 0.07); b.position = Vector3(0.62, 0.0125, 0.62 + 0.09 * i); w.add_child(b)
	await _skip(9)
	await _shot(Vector3(2.2, 0, 1.0), Vector3(0.1, 1.0, -1), 3.6)
	await _shot(Vector3(0, 0.02, 0.4), Vector3(0.3, 0.8, -1), 0.8)
	await _shot(Vector3(0.62, 0.02, 0.6), Vector3(0.2, 0.8, -1), 0.6)
	await _shot(Vector3(1.24, 0.02, 0.6), Vector3(0.3, 0.7, -1), 1.1)
	n = 0
	await _shot(Vector3(2.15, 0.02, 0.6), Vector3(0.2, 0.8, -1), 1.0, H)
	await _shot(Vector3(3.1, 0.02, 0.6), Vector3(0.3, 0.9, -1), 0.8, H)
	await _shot(Vector3(3.72, 0.1, 0.6), Vector3(0.3, 0.35, -1), 1.2, H)
	await _shot(Vector3(4.34, 0.02, 0.6), Vector3(0.3, 0.7, -1), 1.0, H)
	out.save_png(pre + ".png"); print("[grit575] saved ", pre, ".png")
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
