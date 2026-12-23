extends Node
## Count and pictures for o834b (dev only, xvfb): `--o834b-look=<dir>`. Once the late pass is done: what its meshes draw a view in full and with
## their versions (34 checkpoints, four directions), then the eight views that change most, each in full (a), as it is (b) and in full again (c).
## Shadows are off in the pictures. Printed after a view: pixels that differ by more than 8 of 255.
const LK := preload("res://scripts/level/o834/o834_look.gd")
var SHADE := OS.get_cmdline_user_args().has("--o894-shade")      # o894: only its shapes (the engine's own, and those that only cast shadows), with the sun's shadows on
var dir := ""
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args(): if a.begins_with("--o834b-look="): dir = a.get_slice("=", 1)

func _process(_dt: float) -> void:
	get_viewport().disable_3d = true
	var late: Node = Game.level.get_node_or_null("O834Late") if Game.level else null
	if late != null and late.done: set_process(false); _run(late)

func _run(late: Node) -> void:
	get_tree().paused = true
	var cam := Camera3D.new(); cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(cam); cam.fov = 75.0; cam.far = 4000.0
	var info := {}
	for w: WeakRef in late.given:
		var m: Mesh = w.get_ref()
		if m: info[m] = range(m.get_surface_count()).map(func(i): return RenderingServer.mesh_get_surface(m.get_rid(), i))
	var rows := []
	for n: GeometryInstance3D in Game.level.find_children("*", "GeometryInstance3D", true, false):
		var m: Mesh = n.mesh if n is MeshInstance3D else (n.multimesh.mesh if n is MultiMeshInstance3D and n.multimesh else null)
		if m == null or not info.has(m) or not n.is_visible_in_tree() or n.cast_shadow == 3 and not SHADE: continue
		if SHADE and not (m is PrimitiveMesh or n.cast_shadow == 3): continue
		var k: int = 1 if n is MeshInstance3D else (n.multimesh.visible_instance_count if n.multimesh.visible_instance_count >= 0 else n.multimesh.instance_count)
		var gb := n.global_basis; rows.append([n, info[m], k, n.global_transform * n.get_aabb(), maxf(gb.x.length(), maxf(gb.y.length(), gb.z.length())), n.lod_bias])
	var all := []; var sa := 0.0; var sb := 0.0
	for c in Game.level.checkpoints:
		for y in 4:
			var v := Transform3D(Basis.from_euler(Vector3(-0.08, y * PI / 2, 0)), c.pos + Vector3(0, 2.6, 0)); cam.global_transform = v; var fr := cam.get_frustum(); var a := 0.0; var b := 0.0
			for r in rows:
				var bb: AABB = r[3]
				if LK._out(fr, bb.get_center(), bb.size.length() * 0.5) or r[0].visibility_range_end > 0.0 and v.origin.distance_to(bb.get_center()) > r[0].visibility_range_end: continue
				var near := v.origin.clamp(bb.position, bb.end).distance_to(v.origin)
				for su in r[1]: a += LK.pick(su, 0.0, 1.0, 1.0).x * r[2]; b += LK.pick(su, near, r[4] / r[5], 1.0).x * r[2]
			sa += a; sb += b; all.append([a - b, a, b, v])
	print("[o834b] %d meshes on %d nodes: %.0f k -> %.0f k a view, %d views" % [info.size(), rows.size(), sa / 1000.0 / all.size(), sb / 1000.0 / all.size(), all.size()])
	get_viewport().mesh_lod_threshold = get_tree().root.size.x / 1920.0      # versions as at 1920 wide
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): c.visible = false
	for l in get_tree().root.find_children("*", "Light3D", true, false): l.shadow_enabled = SHADE and l is DirectionalLight3D and l.shadow_enabled
	cam.make_current(); get_viewport().disable_3d = false
	all.sort_custom(func(x, y): return x[0] > y[0]); var used := []
	for e in all:
		var v: Transform3D = e[3]
		if used.size() >= 8: break
		if used.any(func(u): return u.distance_to(v.origin) < 15.0): continue
		used.append(v.origin); cam.global_transform = v; var pics := []
		for n in 1: await RenderingServer.frame_post_draw
		for p in 3:
			for r in rows: r[0].lod_bias = r[5] if p == 1 else 1000.0
			for n in 2: await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.save_png("%s/late_%d%s.png" % [dir, used.size(), "abc"[p]]); pics.append(im.get_data())
		print("[o834b] view %d from %s yaw %.0f: %.0f k -> %.0f k; %d pixels full to now, %d full to full, of %d" % [used.size(), v.origin.round(), rad_to_deg(v.basis.get_euler().y), e[1] / 1000.0, e[2] / 1000.0, LK._diff(pics[0], pics[1]), LK._diff(pics[0], pics[2]), pics[0].size() / 3])
	get_tree().quit()
