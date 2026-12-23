extends Node
## Count and pictures for o895 (dev only): `--o895-look` counts (headless will do), `--o895-look=<dir>` also takes pictures (xvfb).
## Count: triangles a view (34 checkpoints, four directions, no shadows) of every mesh in the three places, with or without `--no-o895`.
## Pictures: `<kind>_<metres>.png` as it is, and `_f` with everything there in full; run both ways to compare the near ones.
const LK := preload("res://scripts/level/o834/o834_look.gd")
const PLACES := {
	cords = [AABB(Vector3(-49.8, 3.3, 29.2), Vector3(19.4, 2.5, 7.6))],
	trunks = [AABB(Vector3(-93.6, -32, -46), Vector3(5.5, 52, 6)), AABB(Vector3(-93.6, -32, -64.2), Vector3(5, 52, 5))],
	ropes = [AABB(Vector3(-93.0, 18.3, -60.2), Vector3(4, 1.9, 15.2))],
}
## camera from, to
const VIEWS := {
	cords_2 = [Vector3(-43.6, 2.0, 31.2), Vector3(-41.0, 4.0, 29.5)], cords_8 = [Vector3(-37, 1.8, 35), Vector3(-42, 4.2, 29.6)], cords_16 = [Vector3(-56, 1.8, 33), Vector3(-40, 4.2, 31)], cords_35 = [Vector3(-14, 1.8, 33), Vector3(-40, 4.5, 33)],
	trunks_5 = [Vector3(-86, 9.5, -40), Vector3(-90.8, 13, -43)], trunks_20 = [Vector3(-72, 11, -38), Vector3(-90.8, 12, -43)], trunks_45 = [Vector3(-52, 11, -30), Vector3(-90.8, 10, -52)],
	ropes_3 = [Vector3(-91.0, 20.3, -48.0), Vector3(-90.4, 19.0, -51)], ropes_12 = [Vector3(-80, 20, -50), Vector3(-91, 19, -52.6)], ropes_30 = [Vector3(-64, 18, -50), Vector3(-91, 19, -52.6)],
}
var dir := ""
var _t := 0.0
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args(): if a.begins_with("--o895-look="): dir = a.get_slice("=", 1)

func _process(dt: float) -> void:
	_t += dt; get_viewport().disable_3d = true
	var late: Node = Game.level.get_node_or_null("O834Late") if Game.level else null
	if _t < 40.0 or (late != null and not late.done): return
	set_process(false); _run()

func _run() -> void:
	get_tree().paused = true
	var cam := Camera3D.new(); cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(cam); cam.fov = 75.0; cam.far = 4000.0
	var rows := []; var sums := {}
	for n: MeshInstance3D in Game.level.find_children("*", "MeshInstance3D", true, false):
		if n.mesh == null or not n.is_visible_in_tree() or n.cast_shadow == 3: continue
		var bb := n.global_transform * n.get_aabb()
		for k: String in PLACES:
			if not PLACES[k].any(func(b: AABB) -> bool: return b.encloses(bb)): continue
			var su := range(n.mesh.get_surface_count()).map(func(i: int) -> Dictionary: return RenderingServer.mesh_get_surface(n.mesh.get_rid(), i))
			rows.append([n, k, su, bb]); if not sums.has(k): sums[k] = [0.0, 0.0, 0]
			sums[k][2] += 1
			if n.has_meta(&"o834"): for s: Dictionary in su: print("[o895] %s %s: %d triangles, %s" % [k, n.name, LK.pick(s, 0.0, 1.0, 1.0).x, s.get("lods", []).map(func(l: Dictionary) -> String: return "%.1f m %d" % [l.edge_length / LK.MULT * 1920.0, (l.index_data as PackedByteArray).size() / (2 if int(s.vertex_count) <= 65536 else 4) / 3])])
			break
	var views := 0
	for c in Game.level.checkpoints:
		for y in 4:
			views += 1; cam.global_transform = Transform3D(Basis.from_euler(Vector3(-0.08, y * PI / 2, 0)), c.pos + Vector3(0, 2.6, 0)); var fr := cam.get_frustum(); var o := cam.global_position
			for r: Array in rows:
				var bb: AABB = r[3]
				if LK._out(fr, bb.get_center(), bb.size.length() * 0.5) or r[0].visibility_range_end > 0.0 and o.distance_to(bb.get_center()) > r[0].visibility_range_end: continue
				sums[r[1]][1] += 1
				for su: Dictionary in r[2]: sums[r[1]][0] += LK.pick(su, o.clamp(bb.position, bb.end).distance_to(o), 1.0 / r[0].lod_bias, 1.0).x
	for k: String in sums: print("[o895] %s: %d meshes, %.2f k triangles and %.2f draws a view" % [k, sums[k][2], sums[k][0] / 1000.0 / views, sums[k][1] / views])
	if dir != "": await _pictures(cam, rows)
	get_tree().quit()

func _pictures(cam: Camera3D, rows: Array) -> void:
	get_viewport().mesh_lod_threshold = get_tree().root.size.x / 1920.0      # versions as at 1920 wide
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): c.visible = false
	cam.make_current(); get_viewport().disable_3d = false
	for k: String in VIEWS:
		cam.global_transform = Transform3D(Basis.IDENTITY, VIEWS[k][0]).looking_at(VIEWS[k][1]); var pics := []
		for p in 3:
			for r: Array in rows: if r[1] == k.get_slice("_", 0): r[0].lod_bias = 128.0 if p == 1 else 1.0
			for n in 3: await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGB8); pics.append(im.get_data())
			if p < 2: im.save_png("%s/%s%s.png" % [dir, k, "_f" if p == 1 else ""])
		print("[o895] %s: %d pixels now to full, %d now to now, of %d" % [k, LK._diff(pics[0], pics[1]), LK._diff(pics[0], pics[2]), pics[0].size() / 3])
