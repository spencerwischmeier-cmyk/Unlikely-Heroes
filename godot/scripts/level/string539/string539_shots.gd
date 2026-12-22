extends SceneTree
## string539 stills (dev only), on a bare floor under the game's own sky, sun and grade:
##   xvfb-run -a godot --path godot --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/string539/string539_shots.gd -- --shots=<prefix> [--no-string539]
## Writes <prefix>.png: plaza lanterns and flags, an arch lamp, the lantern bridge string, a Roof Gardens glow pod.
const W := 480
const H := 400
var cam: Camera3D
var out: Image
var n := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/s539"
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
	var S = load("res://scripts/level/string539/string539.gd"); var M = load("res://scripts/mats.gd")
	var dark := StandardMaterial3D.new(); dark.albedo_color = Color(0.13, 0.14, 0.17); dark.metallic = 0.4; dark.roughness = 0.6
	# plaza strings, as plaza.gd hangs them
	var seg := CylinderMesh.new(); seg.top_radius = 0.025; seg.bottom_radius = 0.025; seg.height = 1.0; seg.radial_segments = 5
	var lan := CylinderMesh.new(); lan.top_radius = 0.13; lan.bottom_radius = 0.16; lan.height = 0.34; lan.radial_segments = 8
	var fl2 := PrismMesh.new(); fl2.size = Vector3(0.45, 0.55, 0.02)
	var mms: Array = []
	for m in [seg, lan, fl2]: var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = m == fl2; mm.mesh = m; mms.append(mm)
	var segs: Array = []; var lans: Array = []; var flags: Array = []
	var cols := [Color(0.9, 0.3, 0.22), Color(0.98, 0.8, 0.25), Color(0.2, 0.62, 0.85), Color(0.3, 0.75, 0.45)]
	for row in 2:
		var pts: Array = []
		for i in 9: var u := i / 8.0; pts.append(Vector3(-3.6 + i * 0.9, 3.0 + row * 0.9 - 4.0 * 0.7 * u * (1.0 - u), 0))
		for i in 8:
			var d: Vector3 = pts[i + 1] - pts[i]; var mid: Vector3 = (pts[i] + pts[i + 1]) / 2
			segs.append(Transform3D(Basis.looking_at(d.normalized(), Vector3.UP) * Basis(Vector3.RIGHT, PI / 2) * Basis.from_scale(Vector3(1, d.length(), 1)), mid))
			if row == 0 and i % 2 == 1: lans.append(Transform3D(Basis(), mid + Vector3(0, -0.28, 0)))
			elif row == 1: flags.append([Transform3D(Basis(Vector3.UP, atan2(-d.z, d.x)) * Basis(Vector3.RIGHT, PI), mid + Vector3(0, -0.3, 0)), cols[i % 4]])
	S.plaza(w, mms[0], mms[1], mms[2], segs, lans, flags, dark)
	mms[0].instance_count = segs.size(); mms[1].instance_count = lans.size(); mms[2].instance_count = flags.size()
	for i in segs.size(): mms[0].set_instance_transform(i, segs[i])
	for i in lans.size(): mms[1].set_instance_transform(i, lans[i])
	for i in flags.size(): mms[2].set_instance_transform(i, flags[i][0]); mms[2].set_instance_color(i, flags[i][1])
	var fm: StandardMaterial3D = M.cloth(Color.WHITE); fm.vertex_color_use_as_albedo = true
	var glow: Material = M.glow(Color(1.0, 0.5, 0.16), 2.2)
	for p in [[mms[0], M.std(Color(0.12, 0.12, 0.14), 0.3, 0.6)], [mms[1], glow], [mms[2], fm]]:
		var mmi := MultiMeshInstance3D.new(); mmi.multimesh = p[0]; mmi.material_override = p[1]; w.add_child(mmi)
	await _skip(9); await _shot(Vector3(0, 2.9, 0), Vector3(0.25, -0.15, 1), 5.5)
	# the arch lamp
	var b1 := CylinderMesh.new(); b1.top_radius = 0.18; b1.bottom_radius = 0.14; b1.height = 0.45; b1.radial_segments = 8
	var h1 := CylinderMesh.new(); h1.top_radius = 0.0; h1.bottom_radius = 0.22; h1.height = 0.2; h1.radial_segments = 8
	var at := Vector3(12, 3, 0)
	S.arch(_mi(w, b1, glow, at), _mi(w, h1, dark, at + Vector3(0, 0.3, 0)))
	await _shot(at, Vector3(0.3, -0.2, 1), 1.9)
	# the lantern bridge's string
	var lm := [M.glow(Color(1.0, 0.55, 0.25), 2.5), M.glow(Color(1.0, 0.8, 0.35), 2.5)]; var balls: Array = []
	for k in 15:
		var s := SphereMesh.new(); s.radius = 0.22; s.height = 0.5
		balls.append(_mi(w, s, lm[k % 2], Vector3(24 + k * 18.0 / 14.0, 5.0 - sin(k / 14.0 * PI) * 1.2, 0)))
	S.paper(w, balls, dark)
	await _shot(Vector3(30.5, 4.0, 0), Vector3(0.6, -0.25, 1), 4.2)
	# a glow pod under its pad
	var p0 := Vector3(-14, 4, 0)
	var c1 := CylinderMesh.new(); c1.top_radius = 1.65; c1.bottom_radius = 1.45; c1.height = 0.5; c1.radial_segments = 14
	var pad := _mi(w, c1, M.std(Color(0.42, 0.28, 0.18), 0.0, 0.9), p0 - Vector3(0, 0.25, 0)); S.disc(pad)
	var ps := SphereMesh.new(); ps.radius = 0.22; ps.height = 0.5
	S.pod(_mi(w, ps, M.glow(Color(0.6, 1.0, 0.5), 3.0), p0 + Vector3(0.6, -1.3, 0.4)), M.leaf(Color(0.24, 0.5, 0.22)))
	await _shot(p0 + Vector3(0.3, -0.8, 0), Vector3(0.3, -0.12, 1), 4.0)
	out.save_png(pre + ".png"); print("[string539] saved ", pre, ".png")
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
