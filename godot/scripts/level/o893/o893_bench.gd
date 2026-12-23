extends SceneTree
## Forward+ pictures of the far versions beside the full models, each at the distance where the engine changes over (dev only):
## `godot --path . -s res://scripts/level/o893/o893_bench.gd --resolution 640x640 -- --o893-out=/tmp/x --o893-model=docks/truss`
## Left of each pair the full model, right the far version. One picture a distance: <out>_<metres>.png, cut out and enlarged.
const O893 := preload("res://scripts/level/o893/o893.gd")
const S500 := preload("res://scripts/level/smooth500/smooth500.gd")
const AT := { "docks/dock_bot": [0.75, 0.5, [12.0, 19.0, 24.0, 34.0, 44.0, 70.0]], "docks/truss": [17.5, 0.0, [50.0, 72.0, 95.0, 150.0, 190.0, 260.0]] }
const O954 := preload("res://scripts/level/o954/o954.gd")      # o954's models: the size each is mostly used at
const SIZE := { "docks/airship": 4.1, "docks/island": 9.5, "docks/freighter": 13.8, "docks/jib_crane": 8.2, "yard/smelter": 8.2, "docks/crates": 1.4, "docks/forklift": 1.6,
	"docks/floodlight": 3.7, "terrace/tea_house": 4.3, "docks/pipes": 2.3, "plaza/fountain": 3.9, "docks/fuel_tanks": 2.2 }
func _init() -> void: _run()
func _run() -> void:
	var out := "/tmp/o893"; var k := "docks/dock_bot"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--o893-out="): out = a.substr(11)
		if a.begins_with("--o893-model="): k = a.substr(13)
	await process_frame
	var m := S500.mesh_of(k); var baked := S500.baked_path(k)
	if ResourceLoader.exists(baked): S500.apply(m, load(baked))
	var plain := m.duplicate() as ArrayMesh
	print("[o893] added: ", O893.add(m, load(O893.path(k)), O893.OFF.merged(O954.OFF)[k], O954.OFF.has(k)))
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.62, 0.72, 0.85)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.75, 0.82, 1.0); e.ambient_light_energy = 0.7; e.tonemap_mode = Environment.TONE_MAPPER_ACES
	we.environment = e; root.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.6, 0.7, 0); sun.light_energy = 1.6; root.add_child(sun)
	var cam := Camera3D.new(); cam.fov = rad_to_deg(2.0 * atan(320.0 / 960.0)); cam.far = 2000.0; root.add_child(cam); cam.current = true      # (640x640: a piece of a 1920 wide picture, 90 degrees across)
	root.use_taa = true
	var at: Array = AT.get(k, [])
	if at.is_empty():      # o954: just past each change-over, and 1.6 times that
		at = [SIZE[k], 0.0, []]
		for o: float in O954.OFF[k]: for w in [1.0, 1.6]: at[2].append(o * float(SIZE[k]) * 960.0 * w + m.get_aabb().size.length() * float(SIZE[k]) * 0.52)
	var s: float = at[0]; var pair: Array = []
	for x in [plain, m]:
		var mi := MeshInstance3D.new(); mi.mesh = x; mi.scale = Vector3.ONE * s; mi.rotation.y = 0.5; root.add_child(mi); pair.append(mi)
	var box := m.get_aabb().size * s; var wide := maxf(box.x, box.z)
	for d: float in at[2]:
		cam.position = Vector3(0, 0, d); var tr := []
		var w := mini(320, int(wide * 0.75 * 960.0 / d)); var h := mini(320, int(box.y * 0.6 * 960.0 / d))
		var both := Image.create(w * 4, h * 2, false, Image.FORMAT_RGB8)
		for n in 2:      # (one after the other on the same spot, so both are seen and lit from the same side)
			for y in 2: pair[y].visible = y == n
			for f in 8: await process_frame
			tr.append(root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image(); img.convert(Image.FORMAT_RGB8)
			both.blit_rect(img, Rect2i(320 - w, 320 - h, w * 2, h * 2), Vector2i(n * w * 2, 0))
		var off := 0.0; var sum := [Vector3.ZERO, Vector3.ZERO]
		for y in h * 2: for x in w * 2:
			var p := both.get_pixel(x, y); var q := both.get_pixel(x + w * 2, y); var a := Vector3(p.r, p.g, p.b); var b := Vector3(q.r, q.g, q.b)
			sum[0] += a; sum[1] += b; off += a.distance_to(b)
		var z := maxi(1, int(700.0 / both.get_width())); both.resize(both.get_width() * z, both.get_height() * z, Image.INTERPOLATE_NEAREST); both.save_png("%s_%d.png" % [out, d])
		var px := w * h * 4.0
		print("[o893] %s at %.0f m: %s triangles, picture %d px high, a pixel differs by %.4f, the whole by %s" % [k, d, tr, h * 2, off / px, (sum[1] - sum[0]) / px])
	quit()
