extends Node
## o632 stills (dev only, xvfb): `--o632-shots=<dir>`, with and without `--no-o632`. The sky from the story places, the edge strips, the
## number of flying cars the engine would draw at each place, and the time traffic.gd's cars take. Only the traffic, the strips, the sky
## and pieces larger than 12 m are drawn (a software renderer needs minutes for the whole level).
const O632 := preload("res://scripts/level/o632/o632.gd")
var dir := ""
func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--o632-shots="): dir = a.get_slice("=", 1)
	var vp := get_viewport(); vp.disable_3d = true
	await get_tree().create_timer(50.0).timeout
	var o641: Node = Game.level.get_node_or_null("O641")
	while o641 != null and not o641.done: await get_tree().create_timer(1.0).timeout
	process_mode = Node.PROCESS_MODE_ALWAYS
	var tr: Node3D = Game.level.find_child("Traffic", true, false); var b: Node = Game.level.find_child("Bounds395", true, false)
	var set := {}
	for g in tr.find_children("*", "MultiMeshInstance3D", true, false):
		var mm: MultiMesh = g.multimesh; print("[o632] traffic %s: end %.0f, %d of %d copies, middle %s" % [g.name, g.visibility_range_end, mm.visible_instance_count, mm.instance_count, ((g.global_transform * mm.get_aabb()) as AABB).get_center().round()])
	for g in b.find_children("*rim*", "MultiMeshInstance3D", true, false): set[g] = (g.global_transform * g.get_aabb() as AABB).get_center()
	var car: MultiMeshInstance3D
	for g in tr.get_children(): if g is MultiMeshInstance3D and g.multimesh == tr.car_mm: car = g
	for cp in Game.level.checkpoints:      # what a player would see of the traffic
		var mid: Vector3 = (car.global_transform * car.multimesh.get_aabb()).get_center(); var shown: bool = car.visibility_range_end <= 0.0 or mid.distance_to(cp.pos) < car.visibility_range_end
		var n := 0; var near := INF
		for c in tr.cars: var d: float = (c.pos as Vector3).distance_to(cp.pos); near = minf(near, d); n += int(shown and d < 300.0 and c.mode != "down")
		var gone := 0
		for r in b.rim_done:
			var m: Vector3 = r[0]
			if m.distance_to(cp.pos) > 60.0: continue
			var ok := false
			for g in set: if set[g].distance_to(cp.pos) < g.visibility_range_end and (g.get_meta("xforms") as Array).any(func(x): return x.origin.distance_to(m) < 3.0): ok = true
			gone += int(not ok)
		print("[o632] at %s: %d cars drawn within 300 m (nearest car %.0f m); edge strips within 60 m not drawn: %d" % [(cp.pos as Vector3).round(), n, near, gone])
	var a641 := OS.get_cmdline_user_args().has("--o641-look")      # the arena gate from the far side of the level instead
	get_tree().paused = true
	for g in get_tree().root.find_children("*", "VisualInstance3D", true, false):
		if g is DirectionalLight3D or tr.is_ancestor_of(g) or set.has(g): continue
		if g is Light3D: g.visible = false
		elif a641 and g is GeometryInstance3D and g.get_parent().name == "Look52": continue
		elif g is GeometryInstance3D and ((g is MultiMeshInstance3D) or g.get_aabb().size.length() * g.global_transform.basis.get_scale().x < 12.0) and not String(g.get_path()).contains("SkyWorld"): g.layers = 0
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): c.visible = false
	var cam := Camera3D.new(); add_child(cam); cam.fov = 75.0; cam.far = 4000.0; cam.make_current(); vp.disable_3d = false
	var views := []
	for i in [1, 6, 12, 20]: views.append([Game.level.checkpoints[i].pos + Vector3(0, 2.6, 0), Vector3(0.25, deg_to_rad(40.0 + i * 50.0), 0)])
	var bb := AABB(b.rim_done[0][0], Vector3.ZERO)
	for r in b.rim_done: bb = bb.expand(r[0])
	var away: Array = b.rim_done.filter(func(r): return r[0].distance_to(bb.get_center()) > 150.0); print("[o632] %d of %d edge strips lie beyond the old group's distance: %s" % [away.size(), b.rim_done.size(), away.map(func(r): return (r[0] as Vector3).round())])
	for k in 3: var r: Array = away[k * (away.size() - 1) / 2]; var from: Vector3 = r[0] - r[1] * 4.0 + Vector3(0, 2.2, 0); views.append([from, Basis.looking_at(r[0] - from).get_euler()])
	var c0: Dictionary = tr.cars.filter(func(c): return c.mode == "lane")[0]; var up: Vector3 = c0.pos + Vector3(14, 3, 14); views.append([up, Basis.looking_at(c0.pos - up).get_euler()])
	for d in [88.0, 92.0]: var w: Vector3 = c0.pos + Vector3(0.7, 0.1, 0.7).normalized() * d; views.append([w, Basis.looking_at(c0.pos - w).get_euler(), 20.0])
	if "_split632" in tr and tr._split632 != null and tr._split632.far != null:
		var x = tr._split632; print("[o632] cars: %d corners full, far version %d corners" % [(x.near.mesh as ArrayMesh).surface_get_array_index_len(0), (x.far.mesh as ArrayMesh).surface_get_array_index_len(0)])
		var u := Time.get_ticks_usec()
		for k in 200: x.put(tr.car_buf, up, up)
		print("[o632] sorting the cars: %.3f ms a frame" % ((Time.get_ticks_usec() - u) / 200000.0))
	if OS.get_cmdline_user_args().has("--o632-sheet"):      # as a player sees them: plaza and Roof Gardens, eye height, a little up
		views = [[Vector3(0, 2.6, 40), Vector3(0.18, deg_to_rad(-60), 0)], [Vector3(-66, 11.6, -43), Vector3(0.18, deg_to_rad(-60), 0)]]
		for v in views: var n := tr.cars.map(func(c): return O632.Cars.aside(c.pos, v[0]).distance_to(v[0])).min() as float; print("[o632] nearest car drawn from %s: %.0f m" % [v[0], n])
	if a641:
		var arch: Node3D = Game.level.get_node("Look52/L52_st_arch"); var mid: Vector3 = (arch.global_transform * arch.get_aabb()).get_center(); views.clear()
		for cp in Game.level.checkpoints:
			var from: Vector3 = cp.pos + Vector3(0, 2.6, 0); var d := from.distance_to(mid); print("[o632] arena gate from %s: %.0f m, draw distance %.0f" % [from.round(), d, arch.visibility_range_end])
			if d > 256.0: views.append([from, Basis.looking_at(mid - from).get_euler(), 25.0])
	for i in views.size():
		cam.position = views[i][0]; cam.rotation = views[i][1]; cam.fov = views[i][2] if views[i].size() > 2 else 75.0
		if "_split632" in tr and tr._split632 != null and tr._split632.far != null: tr._split632.put(tr.car_buf, cam.position, cam.position)
		for k in 2: await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("%s/v%d.png" % [dir, i])
	print("[o632] saved"); get_tree().quit()
