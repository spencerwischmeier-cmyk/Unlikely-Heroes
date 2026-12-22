extends SceneTree
## o612 stills (dev only): every new far version at the distance it takes over, on a bare floor under the game's own sky and sun,
## 1920x1080 at the game's 75 degrees, cut out and enlarged. Left the full mesh, right what the game draws there.
##   xvfb-run -a godot --path godot --rendering-method forward_plus -s res://scripts/level/o612/o612_shots.gd -- --quality=pc --shots=<prefix>
const O := preload("res://scripts/level/o612/o612.gd")
const L511 := preload("res://scripts/level/lod511/lod511.gd")
const CUT := 150
func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/o612"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--shots="): pre = a.get_slice("=", 1)
	root.size = Vector2i(1920, 1080)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment(); mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var fl := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(300, 1, 300); fl.mesh = bm; fl.position.y = -0.5; w.add_child(fl)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.42, 0.34); fl.material_override = gm
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 75; cam.current = true
	var RL = load("res://scripts/level/routes/routes_look.gd")
	var rows := []
	for k: String in O.SWAP: rows.append([k, RL.kit("res://models/kit/planter.glb" if k == "planter" else k).mesh, O.SWAP[k]])
	var R44 = load("res://scripts/level/react/react44_props.gd")
	rows.append(["shrub", R44.shrub_mesh(0), 15.0])
	var balls := []
	for i in 3:
		var b := MeshInstance3D.new(); b.mesh = SphereMesh.new(); b.mesh.radius = 0.22; b.mesh.height = 0.5; b.position = Vector3(i * 1.6 - 1.6, 2.6, 0); b.material_override = StandardMaterial3D.new(); w.add_child(b); balls.append(b)
	var dark := StandardMaterial3D.new(); dark.albedo_color = Color(0.1, 0.1, 0.1)
	load("res://scripts/level/string539/string539.gd").paper(w, balls, dark)
	var cord := w.get_node("String539Cord") as MeshInstance3D; cord.visible = false
	rows.append(["cord", cord.mesh, 30.0])
	L511.settle(0, true)
	for b in balls: b.visible = false
	var out := Image.create(CUT * 4 * 2, CUT * 2 * 5, false, Image.FORMAT_RGB8)
	var mi := MeshInstance3D.new(); w.add_child(mi)
	for i in rows.size():
		var r: Array = rows[i]
		mi.mesh = r[1]; mi.material_override = dark if r[0] == "cord" else null
		for b in balls: b.visible = r[0] == "cord"
		var box: AABB = r[1].get_aabb(); var c := box.get_center()
		var dir := Vector3(0.45, 0.12, 1).normalized()
		cam.position = c + dir * (float(r[2]) + 0.6 + box.size.length() * 0.5); cam.look_at(c)
		var im := []
		for bias in [128.0, 1.0]:
			mi.lod_bias = bias
			for k in 2: await RenderingServer.frame_post_draw
			var p := root.get_texture().get_image(); p.convert(Image.FORMAT_RGB8); im.append(p.get_region(Rect2i(960 - CUT / 2, 540 - CUT / 2, CUT, CUT)))
		var d8 := 0; var d40 := 0
		for y in CUT:
			for x in CUT:
				var p: Color = im[0].get_pixel(x, y); var q: Color = im[1].get_pixel(x, y)
				var d := maxf(absf(p.r - q.r), maxf(absf(p.g - q.g), absf(p.b - q.b))) * 255.0; d8 += int(d > 8); d40 += int(d > 40)
		print("[o612] %-16s at %.0f m: %d pixels differ by more than 8, %d by more than 40" % [r[0], r[2], d8, d40])
		for j in 2:
			(im[j] as Image).resize(CUT * 2, CUT * 2, Image.INTERPOLATE_NEAREST)
			out.blit_rect(im[j], Rect2i(0, 0, CUT * 2, CUT * 2), Vector2i((i % 2) * CUT * 4 + j * CUT * 2, i / 2 * CUT * 2))
	out.save_png(pre + ".png"); quit()
