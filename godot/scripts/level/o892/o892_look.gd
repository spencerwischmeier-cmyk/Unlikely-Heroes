extends Node
## Triangles and pictures for o892 (dev only): `--o892-look` counts (headless), `--o892-look=<dir>` also takes pictures (xvfb).
## Count: the towers in the picture from every checkpoint in four directions. Pictures: towers from the player's side at the change-over (a full,
## b light, c full again as the control), then from three checkpoints with everything as it is in play.
var dir := ""
var _t := 0.0
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args(): if a.begins_with("--o892-look="): dir = a.get_slice("=", 1)

func _process(dt: float) -> void:
	_t += dt; get_viewport().disable_3d = true
	if _t < 30.0: return
	set_process(false); _run()

func _tris(m: Mesh) -> int: return m.surface_get_array_index_len(0) / 3

func _run() -> void:
	get_tree().paused = true
	var cam := Camera3D.new(); cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(cam); cam.fov = 75.0; cam.far = 4000.0
	var pairs: Array = Game.level.get_node("O892").pairs; var a := 0; var b := 0; var views := 0; var lit := 0; var seen := 0; var top := [0, 0]; var wrong := 0
	for p in pairs: if not is_equal_approx(p[0].visibility_range_end, p[1].visibility_range_begin) or p[1].visibility_range_end > 0.0 or not p[1].is_visible_in_tree(): wrong += 1
	for c in Game.level.checkpoints: for y in 4:
		views += 1; cam.global_transform = Transform3D(Basis.from_euler(Vector3(-0.08, y * PI / 2, 0)), c.pos + Vector3(0, 2.6, 0)); var fr := cam.get_frustum(); var va := 0; var vb := 0
		for p in pairs:
			var bb: AABB = p[0].global_transform * p[0].get_aabb(); var out := false
			for q: Plane in fr: if q.distance_to(bb.get_center()) > bb.size.length() * 0.5: out = true; break
			if out: continue
			var far: bool = cam.global_position.distance_to(bb.get_center()) >= p[0].visibility_range_end
			seen += 1; lit += int(far); va += _tris(p[0].mesh); vb += _tris(p[1].mesh if far else p[0].mesh)
		a += va; b += vb
		if va > top[0]: top = [va, vb]
	print("[o892] %d towers (%d not set right), %d views: %.1f k -> %.1f k triangles a view, the fullest %.0f k -> %.0f k; %d of %d towers in view show the light model" % [pairs.size(), wrong, views, a / 1000.0 / views, b / 1000.0 / views, top[0] / 1000.0, top[1] / 1000.0, lit, seen])
	if dir != "": await _pictures(cam, pairs)
	get_tree().quit()

func _pictures(cam: Camera3D, pairs: Array) -> void:
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): c.visible = false
	cam.make_current(); get_viewport().disable_3d = false
	for i in [2, 11, 14, 24]:
		var bb: AABB = pairs[i][0].global_transform * pairs[i][0].get_aabb(); var ct := bb.get_center(); var d := Vector3(25, ct.y, -5) - ct; d.y = 0.0
		cam.global_transform = Transform3D(Basis.IDENTITY, ct + d.normalized() * pairs[i][0].visibility_range_end).looking_at(ct)
		await _three("tower%d" % i, pairs)
	for i in [0, 9, 20]:
		var ps: Vector3 = Game.level.checkpoints[i].pos + Vector3(0, 6, 0); var best: Vector3 = Vector3.FORWARD * 1000.0
		for p in pairs: if p[0].global_position.distance_to(ps) < best.length(): best = p[0].global_position - ps
		cam.global_transform = Transform3D(Basis.IDENTITY, ps).looking_at(ps + best)
		await _three("cp%d" % i, pairs)

func _three(nm: String, pairs: Array) -> void:
	var was := pairs.map(func(p): return p[0].visibility_range_end); var pics := []
	for k in 3:
		for j in pairs.size():
			var r: float = was[j] * (0.99 if nm.begins_with("tower") else 1.0) if k == 1 else 9999.0
			pairs[j][0].visibility_range_end = r; pairs[j][1].visibility_range_begin = r
		for n in 2: await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.save_png("%s/%s%s.png" % [dir, nm, "abc"[k]]); pics.append(im.get_data())
	for j in pairs.size(): pairs[j][0].visibility_range_end = was[j]; pairs[j][1].visibility_range_begin = was[j]
	print("[o892] %s: %d pixels full to light, %d full to full, of %d" % [nm, _diff(pics[0], pics[1]), _diff(pics[0], pics[2]), pics[0].size() / 3])

static func _diff(a: PackedByteArray, b: PackedByteArray) -> int:
	var d := 0
	for p in range(0, a.size(), 3): if maxi(absi(a[p] - b[p]), maxi(absi(a[p + 1] - b[p + 1]), absi(a[p + 2] - b[p + 2]))) > 8: d += 1
	return d
