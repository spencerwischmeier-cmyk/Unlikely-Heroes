extends Node
## rail497 probe (`--rail497-probe[=out.tsv]`, headless, with --no-title --no-cutscenes --no-bots --no-capture --fixed-fps 60
## --save=<scratch>): can a player see where each grind rail starts?
##   --rail497-routes=<dir>  the walks recorded by reach418_route.gd: per start, how near they come, seconds with the start on
##                           screen (16:9, a clear line from the lens to one of its first metres) within 12 / 25 / 45 m, and
##                           whether a halo marks it
##   --rail497-what=x,y,z    what stands at a point: its collider, and the drawn meshes round it
##   --rail497-shots=<dir>   (xvfb) stills of the starts in --rail497-only from up to three walk-ups each, all rails if left out
const DT := 0.25
var out := "user://rail497.tsv"
var dir := ""
var shots := ""
var what: Array = []
var only: Array = []
var rows: PackedStringArray = []
var route: Array = []      # [lens, forward, tan_h, tan_v, file]
var L: Node
var P: CharacterBody3D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rail497-probe="): out = a.substr(16)
		elif a.begins_with("--rail497-routes="): dir = a.substr(17)
		elif a.begins_with("--rail497-shots="): shots = a.substr(16); DirAccess.make_dir_recursive_absolute(shots)
		elif a.begins_with("--rail497-only="): only = Array(a.substr(15).split(","))
		elif a.begins_with("--rail497-what="):
			var v := a.substr(15).split_floats(","); what.append(Vector3(v[0], v[1], v[2]))
	if shots != "": RenderingServer.render_loop_enabled = false
	_run.call_deferred()

func _row(s: String) -> void:
	rows.append(s); print("[rail497] ", s)

func _load() -> void:
	var d := DirAccess.open(dir)
	if d == null: return
	for fn in d.get_files():
		if not fn.ends_with(".tsv"): continue
		var f := FileAccess.open(dir.path_join(fn), FileAccess.READ)
		f.get_line()
		while not f.eof_reached():
			var c := f.get_line().split("\t")
			if c.size() < 11: continue
			var tv := tan(deg_to_rad(float(c[10])) * 0.5) * 0.92
			route.append([Vector3(float(c[4]), float(c[5]), float(c[6])), Vector3(float(c[7]), float(c[8]), float(c[9])).normalized(), tv * 16.0 / 9.0, tv, fn.get_basename()])

func _q(r: Dictionary, u: float) -> Vector3:
	return r.path.to_global(r.curve.sample_baked(clampf(u, 0.0, r.length)))

func _clear(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b); q.collision_mask = 1; q.exclude = [P.get_rid()]
	var h := P.get_world_3d().direct_space_state.intersect_ray(q)
	return h.is_empty() or (h.position as Vector3).distance_to(b) < 0.3

func _in_view(s: Array, w: Vector3) -> bool:
	var f: Vector3 = s[1]
	var d: Vector3 = w - s[0]
	var z := d.dot(f)
	if z < 0.5: return false
	var right := f.cross(Vector3.UP).normalized()
	return absf(d.dot(right)) < z * s[2] and absf(d.dot(right.cross(f))) < z * s[3]

## the halos zz_wayfind.gd (and rail497.gd) stand on rail starts
func _halo(w: Vector3) -> String:
	for mi: MeshInstance3D in L.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh is QuadMesh and mi.global_position.distance_to(w + Vector3(0, 0.1, 0)) < 0.3 and mi.material_override is StandardMaterial3D and (mi.material_override as StandardMaterial3D).blend_mode == BaseMaterial3D.BLEND_MODE_ADD:
			return "halo" if mi.is_visible_in_tree() else "halo hidden"
	return "no halo"

func _run() -> void:
	while Game.player == null or Game.level == null or Game.main == null: await get_tree().physics_frame
	for i in 300: await get_tree().physics_frame
	if shots != "": RenderingServer.render_loop_enabled = false
	L = Game.level; P = Game.player
	Game.input_locked = false
	var was: Array = L.rails.map(func(r): return r.locked)
	var before: Array = L.rails.map(func(r): return _halo(_q(r, 0.0)))
	for i in L.rails.size(): L.set_rail_locked(i, false)
	for g in L.gates.keys(): L.open_gate(g)
	for i in 150: await get_tree().physics_frame
	for w in what: _what(w)
	_load()
	var best := {}
	if not route.is_empty():
		_row("rail\tstart\tnearest walk m\ts in view <12 m\t<25 m\t<45 m\ts near (<25 m)\tfirst seen from m\tas built\tunlocked")
		for i in L.rails.size():
			var r: Dictionary = L.rails[i]
			var w := _q(r, 0.0)
			var near := INF; var s12 := 0.0; var s25 := 0.0; var s45 := 0.0; var by := 0.0; var far := 0.0; var who := {}
			for s in route:
				var d: float = (s[0] as Vector3).distance_to(w)
				near = minf(near, d)
				if d < 25.0: by += DT
				if d > 45.0: continue
				var seen := false
				for u in [0.0, 1.0, 2.0]:
					var p := _q(r, u) + Vector3(0, 0.15, 0)
					if _in_view(s, p) and _clear(s[0], p): seen = true; break
				if not seen:
					if d < 25.0:
						var p0 := _q(r, 0.0) + Vector3(0, 0.15, 0)
						var k := "out of picture"
						if _in_view(s, p0):
							var bq := PhysicsRayQueryParameters3D.create(s[0], p0); bq.collision_mask = 1; bq.exclude = [P.get_rid()]
							var b := P.get_world_3d().direct_space_state.intersect_ray(bq)
							k = "%s y %.0f, lens %s" % [str(b.collider.get_path()).right(34), b.position.y, (s[0] as Vector3).snapped(Vector3.ONE * 4)] if not b.is_empty() else "?"
						who[k] = who.get(k, 0.0) + DT
					continue
				s45 += DT; far = maxf(far, d)
				if d < 25.0: s25 += DT
				if d < 12.0: s12 += DT
			_row("%d\t(%.1f %.1f %.1f)\t%.1f\t%.1f\t%.1f\t%.1f\t%.1f\t%.0f\t%s%s\t%s" % [i, w.x, w.y, w.z, near, s12, s25, s45, by, far, before[i], ", locked" if was[i] else "", _halo(w)])
			var ks := who.keys(); ks.sort_custom(func(a, b): return who[a] > who[b])
			_row("\tnot in view <25 m: %s" % ", ".join(ks.slice(0, 4).map(func(k): return "%s %.0f s" % [k, who[k]])))
	for i in L.rails.size(): _spots(i, best)
	if shots != "": await _shots(best)
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f: f.store_string("\n".join(rows) + "\n")
	print("[rail497] done")
	get_tree().quit()

## every floor spot 4-16 m from the start and within 3 m of its height: does the lens behind him there (4.2 m back, 2 m up,
## facing the start) have a clear line to one of its first metres, and what is in the way
func _spots(i: int, best: Dictionary) -> void:
	var r: Dictionary = L.rails[i]
	var w := _q(r, 0.0)
	var ok := 0; var n := 0; var who := {}; var picks: Array = []; var sides := ""
	for a in 16:
		var sok := 0; var sn := 0
		for rad in [4.0, 6.0, 8.0, 10.0, 12.0, 14.0, 16.0]:
			var d := Vector3(cos(TAU * a / 16), 0, sin(TAU * a / 16))
			var hq := PhysicsRayQueryParameters3D.create(w + d * rad + Vector3(0, 2.6, 0), w + d * rad - Vector3(0, 3.4, 0)); hq.collision_mask = 1; hq.exclude = [P.get_rid()]
			var h := P.get_world_3d().direct_space_state.intersect_ray(hq)
			if h.is_empty() or (h.normal as Vector3).y < 0.7: continue
			var eye: Vector3 = h.position + Vector3(0, 2.0, 0) + d * 4.2
			if not _clear(h.position + Vector3(0, 1.5, 0), eye): eye = h.position + Vector3(0, 1.9, 0) + d * 1.0      # (the boom folds against a wall)
			sn += 1
			var good := false
			for u in [0.0, 1.0, 2.0]: good = good or _clear(eye, _q(r, u) + Vector3(0, 0.15, 0))
			if good:
				sok += 1
				var bk := (_q(r, 0.0) - _q(r, 3.0)); bk.y = 0.0
				picks.append([[eye, (w + Vector3(0, 0.6, 0) - eye).normalized()], bk.normalized().dot(d) - absf(rad - 9.0) * 0.12, d])
			else:
				var q := PhysicsRayQueryParameters3D.create(eye, w + Vector3(0, 0.15, 0)); q.collision_mask = 1; q.exclude = [P.get_rid()]
				var b := P.get_world_3d().direct_space_state.intersect_ray(q)
				if not b.is_empty():
					var k := "%s at %s" % [str(b.collider.get_path()).right(40), (b.position as Vector3).snapped(Vector3.ONE)]
					who[k] = who.get(k, 0) + 1
		ok += sok; n += sn
		if sn > 0: sides += " %d:%d/%d" % [int(a * 22.5), sok, sn]
	# for the stills: up to three walk-ups, from behind the start first, each at least 45 degrees from the last
	picks.sort_custom(func(x, y): return x[1] > y[1])
	var use: Array = []
	for k in picks:
		if use.size() < 3 and use.all(func(z): return (z[2] as Vector3).dot(k[2]) < 0.7): use.append(k)
	best[i] = use
	_row("spots\t%d\tclear from %d of %d\t%s\t%s" % [i, ok, n, sides, str(who).left(300)])

func _what(w: Vector3) -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := SphereShape3D.new(); sh.radius = 0.5; q.shape = sh; q.transform.origin = w; q.exclude = [P.get_rid()]; q.collision_mask = 0xFFFFFFFF
	for h in P.get_world_3d().direct_space_state.intersect_shape(q, 16):
		var c: Node = h.collider
		for k in c.get_children():
			if k is CollisionShape3D: _row("what\t%s\t%s layer %d\tshape %s at %s" % [w, str(c.get_path()).right(90), c.collision_layer, (k.shape as BoxShape3D).size if k.shape is BoxShape3D else k.shape, k.global_position])
	for m in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if not (m as Node3D).is_visible_in_tree(): continue
		var bb: AABB = m.global_transform * m.get_aabb()
		if bb.grow(0.3).has_point(w) and bb.size.length() < 30.0: _row("what\t%s\tdrawn %s\tbox %s size %s" % [w, str(m.get_path()).right(90), bb.get_center(), bb.size])

func _shots(best: Dictionary) -> void:
	get_tree().paused = true
	if Game.main.get("hud") is CanvasLayer: Game.main.hud.visible = false
	var cam := Camera3D.new(); cam.fov = 58.0; cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(cam)
	for i in L.rails.size():
		if (not only.is_empty() and not only.has(str(i))) or not best.has(i): continue
		for k in (best[i] as Array).size():
			var s: Array = best[i][k][0]
			cam.global_position = s[0]; cam.look_at(s[0] + s[1], Vector3.UP); cam.current = true
			RenderingServer.render_loop_enabled = true
			for n in 4: await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/rail%d_%d.jpg" % [shots, i, k], 0.9)
			RenderingServer.render_loop_enabled = false
			print("[rail497] shot rail %d_%d from %s" % [i, k, s[0]])
	get_tree().paused = false
