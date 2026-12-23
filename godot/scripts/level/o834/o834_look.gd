extends Node
## Triangle count and pictures for o834 (dev only): `--o834-look` counts (headless will do), `--o834-look=<dir>` also takes pictures (xvfb).
## Count: from every checkpoint in four directions, what each kind draws in the picture in full (as before) and with its versions.
## Pictures: the views where a version is off by most, each in full (a), as it is now (b) and in full again (c, the control).
## `--o834-only=depot,blocks` = these kinds, and without shadows (three times as fast).
const MULT := 2.0 * 0.767327 * 16.0 / 9.0
const PER := 4
var dir := ""
var _t := 0.0
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args(): if a.begins_with("--o834-look="): dir = a.get_slice("=", 1)

func _process(dt: float) -> void:
	_t += dt; get_viewport().disable_3d = true
	if _t < 25.0: return
	set_process(false); _run()

static func _kind(n: MeshInstance3D) -> String:
	if n.has_meta(&"o834"): return "window boxes"
	if n.mesh == null or not n.mesh.has_meta(&"o834"): return ""
	if n.name == "D545" or n.mesh.get_surface_count() == 1 and not str(n.name).begins_with("P532_"): return "depot"
	return "plots" if str(n.name).begins_with("P532_") else "blocks"

func _run() -> void:
	get_tree().paused = true
	var cam := Camera3D.new(); cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(cam); cam.fov = 75.0; cam.far = 4000.0
	var rows := []; var sums := {}; var whole := {}
	for n: MeshInstance3D in Game.level.find_children("*", "MeshInstance3D", true, false):
		var k := _kind(n)
		if k == "" or not n.is_visible_in_tree(): continue
		var su := []; for i in n.mesh.get_surface_count(): su.append(RenderingServer.mesh_get_surface(n.mesh.get_rid(), i))
		var bb := n.global_transform * n.get_aabb(); rows.append([n, k, su, bb])
		if not sums.has(k): sums[k] = [0.0, 0.0, 0, 0, 0]
		sums[k][2] += 1; sums[k][3] += 1 if su.any(func(s): return not (s.get("lods", []) as Array).is_empty()) else 0
		for s in su: sums[k][4] += int(pick(s, 0.0, 1.0, 1.0).x)
		if k == "window boxes": whole[n.material_override] = bb if not whole.has(n.material_override) else (whole[n.material_override] as AABB).merge(bb)
	var views := []; var score := {}
	for c in Game.level.checkpoints: for y in 4: views.append(Transform3D(Basis.from_euler(Vector3(-0.08, y * PI / 2, 0)), c.pos + Vector3(0, 2.6, 0)))
	var all := []
	for v: Transform3D in views:
		cam.global_transform = v; var fr := cam.get_frustum(); var va := 0.0; var vb := 0.0
		for r in rows:
			var n: MeshInstance3D = r[0]; var bb: AABB = r[3]; var was: AABB = whole[n.material_override] if r[1] == "window boxes" else bb      # (one mesh before)
			if n.visibility_range_end > 0.0 and v.origin.distance_to(bb.get_center()) > n.visibility_range_end: continue
			var near := v.origin.clamp(bb.position, bb.end).distance_to(v.origin)
			for su in r[2]:
				var a := pick(su, 0.0, 1.0, 1.0).x
				if not _out(fr, was.get_center(), was.size.length() * 0.5): sums[r[1]][0] += a; va += a
				if not _out(fr, bb.get_center(), bb.size.length() * 0.5): var b := pick(su, near, 1.0, 1.0); sums[r[1]][1] += b.x; vb += b.x
		all.append([va - vb, va, vb, v])
	for k in sums: print("[o834] %s: %d meshes (%d with versions), %d triangles in full; %.1f k -> %.1f k a view" % [k, sums[k][2], sums[k][3], sums[k][4], sums[k][0] / 1000.0 / views.size(), sums[k][1] / 1000.0 / views.size()])
	all.sort_custom(func(x, y): return x[0] > y[0])
	print("[o834] all: %.1f k -> %.1f k a view, %d views, the best saves %.0f k, the middle one %.0f k" % [all.reduce(func(s, x): return s + x[1], 0.0) / 1000.0 / views.size(), all.reduce(func(s, x): return s + x[2], 0.0) / 1000.0 / views.size(), views.size(), all[0][0] / 1000.0, all[all.size() / 2][0] / 1000.0])
	if dir != "": await _pictures(cam, rows)
	get_tree().quit()

func _pictures(cam: Camera3D, rows: Array) -> void:
	get_viewport().mesh_lod_threshold = get_tree().root.size.x / 1920.0      # versions as at 1920 wide
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): c.visible = false
	cam.make_current(); get_viewport().disable_3d = false; var sp := get_viewport().world_3d.direct_space_state
	var only := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--o834-only="): only = a.get_slice("=", 1)
	for l in get_tree().root.find_children("*", "Light3D", true, false): l.shadow_enabled = l.shadow_enabled and only == ""
	for k in ["window boxes", "depot", "blocks", "plots"]:
		if only != "" and not only.contains(k): continue
		var of := rows.filter(func(r): return r[1] == k); var done := 0
		of.sort_custom(func(x, y): return x[3].size.length() > y[3].size.length())
		for d: float in [5.0, 9.0, 18.0, 40.0]:      # m from the thing
			var hit := false
			for r in of:
				if hit: break
				var bb: AABB = r[3]; var ct := bb.get_center()
				for a in 12:
					var from := ct + Vector3(cos(a * TAU / 12), 0, sin(a * TAU / 12)) * (d + minf(bb.size.x, bb.size.z) * 0.5); from.y = maxf(bb.position.y - 1.9, ct.y - d * 0.4)
					var q := PhysicsRayQueryParameters3D.create(from, ct.move_toward(from, 2.4 if k != "window boxes" else 0.5)); q.hit_from_inside = true
					if not sp.intersect_ray(q).is_empty(): continue
					cam.global_transform = Transform3D(Basis.IDENTITY, from).looking_at(ct); hit = true; break
			if not hit: continue
			done += 1; var pics := []
			for p in 3:
				for r in of: r[0].lod_bias = 1.0 if p == 1 else 128.0
				for n in 2: await RenderingServer.frame_post_draw
				var im := get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.save_png("%s/%s_%d%s.png" % [dir, k.replace(" ", "_"), int(d), "abc"[p]]); pics.append(im.get_data())
			print("[o834] %s from %d m: %d pixels full to now, %d full to full, of %d" % [k, d, _diff(pics[0], pics[1]), _diff(pics[0], pics[2]), pics[0].size() / 3])

## [triangles, the error in pixels at 1920 wide of the version picked] from `near` m, for one surface
static func pick(su: Dictionary, near: float, s: float, real: float) -> Vector2:
	var vc := int(su.vertex_count); var r := Vector2((int(su.get("index_count", 0)) if int(su.get("index_count", 0)) > 0 else vc) / 3, 0)
	for l in su.get("lods", []):
		if near <= 0.0 or l.edge_length * s / (near * MULT) > 1.0 / 1920.0: break
		r = Vector2((l.index_data as PackedByteArray).size() / (2 if vc <= 65536 else 4) / 3, l.edge_length * real / (near * MULT) * 1920.0)
	return r

static func _out(planes: Array, c: Vector3, rad: float) -> bool:
	for p: Plane in planes: if p.distance_to(c) > rad: return true
	return false

static func _diff(a: PackedByteArray, b: PackedByteArray) -> int:
	var d := 0
	for p in range(0, a.size(), 3): if maxi(absi(a[p] - b[p]), maxi(absi(a[p + 1] - b[p + 1]), absi(a[p + 2] - b[p + 2]))) > 8: d += 1
	return d
