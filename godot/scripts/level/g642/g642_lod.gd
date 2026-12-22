extends SceneTree
## g642 step check (dev only): how much of a prop changes in the one frame when it swaps to a lighter version, on real Forward+:
##   xvfb-run -a godot --path godot --rendering-method forward_plus -s res://scripts/level/g642/g642_lod.gd -- --quality=pc [--g642-shots=<dir>] [--g642-only=<name>] [--g642-from=<m>]
## Every new close-up shape stands on a bare floor under the game's own sky. For each lighter version the camera goes to where the
## engine takes it, and three pictures are compared: just before, just after, and one frame of running (15 cm) later with no swap.
## `step` over `move` = the swap shows more than the player's own movement does. Pixels are those of a 1080p screen at 70 degrees.
const L511 := preload("res://scripts/level/lod511/lod511.gd")
const SZ := Vector2i(640, 360)
var cam: Camera3D
var props := {}      # name -> [mesh, scale, multimesh]
var dir := ""
var from := 2.0     # `--g642-from=<m>`: start walking out here (to split a long check)

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g642-shots="): dir = a.get_slice("=", 1)
		if a.begins_with("--g642-from="): from = float(a.get_slice("=", 1))
		if a.begins_with("--g642-only="): only = a.get_slice("=", 1)
	root.size = SZ
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment()
	mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var fl := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(400, 1, 400); fl.mesh = bm; fl.position.y = -0.5; w.add_child(fl)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.42, 0.34); fl.material_override = gm
	cam = Camera3D.new(); w.add_child(cam); cam.current = true
	cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(35.0)) / 3.0))      # a third of a 1080p picture, same pixels per degree
	root.use_taa = false; root.msaa_3d = Viewport.MSAA_2X; root.mesh_lod_threshold = 1.0
	var RL = load("res://scripts/level/routes/routes_look.gd"); var CH = load("res://scripts/level/layout/chaos.gd")
	for k in ["rt_garden_lamp", "rt_flowers_a", "rt_flowers_b", "rt_lantern_gate", "rt_lamp_twin", "rt_flood_mast", "rt_poster_board", "rt_sign_gantry"]: props[k] = [RL.kit(k).mesh, 1.0]
	for k in ["rubble", "sandbags"]: props[k] = [CH.mesh_of(k), 1.0]
	var M5 = load("res://scripts/level/mat500/mat500.gd")
	var green := StandardMaterial3D.new(); green.albedo_color = Color(0.3, 0.45, 0.18); green.vertex_color_use_as_albedo = true; green.vertex_color_is_srgb = true; green.roughness = 0.85
	props["leaf_small"] = [M5.puff(false), 0.8, green]; props["leaf_big"] = [M5.puff(true), 1.8, green]
	L511.settle(0, true)
	for i in 6: await process_frame
	print("[g642] %-16s %5s %7s %6s | %8s %8s | %8s %8s | ratio" % ["prop", "step", "dist", "tris", "swap>8", "swap>40", "move>8", "move>40"])
	for k in props:
		if only != "" and not String(k).contains(only): continue
		await _one(k, w)
	quit()

func _one(k: String, w: Node3D) -> void:
	var m: Mesh = props[k][0]; var sc: float = props[k][1]
	if m == null: print("[g642] %s: no mesh" % k); return
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.scale = Vector3.ONE * sc; w.add_child(mi); mi.rotation.y = 0.5
	if props[k].size() > 2: mi.material_override = props[k][2]
	var ab := m.get_aabb(); mi.position.y = -ab.position.y * sc
	var ctr := mi.transform * ab.get_center()
	var edges := {}
	var full := 0
	for i in m.get_surface_count():
		var s := RenderingServer.mesh_get_surface(m.get_rid(), i)
		full += int(s.get("index_count", s.vertex_count)) / 3
		for l in s.get("lods", []): edges[float(l.edge_length)] = true
	if edges.is_empty(): print("[g642] %-16s one version, %d triangles" % [k, full]); mi.queue_free(); return
	var es := edges.keys(); es.sort()
	# walk out and look at the picture where the engine's own pick changes: count of triangles drawn tells when
	var last := -1; var d := from; var n := 0
	while d < 160.0 and n < 8:
		_cam(ctr, d); await _draw()
		var t := _tris()
		if last >= 0 and t < last:
			var lo := d / 1.06; var hi := d
			for j in 7:      # the exact spot, to a few mm
				var mid := (lo + hi) * 0.5; _cam(ctr, mid); await _draw()
				if _tris() < last: hi = mid
				else: lo = mid
			_cam(ctr, lo); await _draw(); var a := await _pic()
			_cam(ctr, hi); await _draw(); var b := await _pic(); t = _tris()
			_cam(ctr, lo - 0.15); await _draw(); var c := await _pic()
			var area := maxf(1.0, _cover(ctr, ab, sc, lo))
			var s := _diff(a, b); var mv := _diff(a, c); n += 1
			print("[g642] %-16s %5d %5.1f m %6d | %7.1f%% %7.1f%% | %7.1f%% %7.1f%% | %.2f" % [k, n, hi, t, 100.0 * s[0] / area, 100.0 * s[1] / area, 100.0 * mv[0] / area, 100.0 * mv[1] / area, s[2] / maxf(1.0, mv[2])])
			if dir != "":
				var o := Image.create(SZ.x * 2, SZ.y, false, Image.FORMAT_RGB8); o.blit_rect(a, Rect2i(Vector2i.ZERO, SZ), Vector2i.ZERO); o.blit_rect(b, Rect2i(Vector2i.ZERO, SZ), Vector2i(SZ.x, 0)); o.save_png("%s/%s_%d.png" % [dir, k, n])
		last = t; d *= 1.06
	mi.queue_free(); await process_frame

func _cam(at: Vector3, d: float) -> void:
	cam.position = at + Vector3(0.35, 0.12, 1.0).normalized() * d; cam.look_at(at); cam.reset_physics_interpolation()

func _draw() -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw

func _tris() -> int: return root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)

func _pic() -> Image:
	var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); return im

## pixels the prop's box covers
func _cover(ctr: Vector3, ab: AABB, sc: float, d: float) -> float:
	var px := SZ.y * 0.5 / tan(deg_to_rad(cam.fov * 0.5)) / d
	return ab.size.x * sc * px * ab.size.y * sc * px

func _diff(a: Image, b: Image) -> Array:
	var x := a.get_data(); var y := b.get_data(); var d8 := 0; var d40 := 0; var sum := 0.0
	for q in range(0, x.size(), 3):
		var d := maxi(absi(x[q] - y[q]), maxi(absi(x[q + 1] - y[q + 1]), absi(x[q + 2] - y[q + 2])))
		d8 += int(d > 8); d40 += int(d > 40); sum += d
	return [d8, d40, sum]
