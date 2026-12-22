extends Node
## trav153 tests (headless, --no-title --no-bots --no-cutscenes --save=<x>):
##   --trav153-rail-audit  prints every rail: where it is, whether its tube is really drawn
##   --trav153-rail-test   rides every rail end to end
##   --trav153-swing-test  tries every hook from typical approaches
static func a(f: String) -> bool: return OS.get_cmdline_user_args().has(f)
var L

func _ready() -> void:
	L = get_parent()
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return

func _area(n: Node) -> String:
	var p := n
	while p and p.get_parent() != L: p = p.get_parent()
	return String(p.name) if p else "?"

func _tube_state(r: Dictionary) -> String:
	var path: Node3D = r.path
	if not is_instance_valid(path): return "PATH FREED"
	var out := []
	if not path.is_visible_in_tree(): out.append("path hidden")
	var csgs := path.find_children("*", "CSGShape3D", true, false)
	var meshes := path.find_children("*", "MeshInstance3D", true, false)
	var vis := 0
	for c in csgs:
		var cs := c as CSGShape3D
		if cs.is_visible_in_tree() and cs.layers != 0: vis += 1
		else: out.append("csg hidden/layers0")
		var m: Array = cs.get_meshes()
		if m.is_empty(): out.append("csg no mesh")
	for m in meshes:
		var mi := m as MeshInstance3D
		if mi.is_visible_in_tree() and mi.layers != 0: vis += 1
	if csgs.is_empty() and meshes.is_empty(): out.append("NO VISUAL CHILD")
	return "%d vis (csg %d mesh %d)%s" % [vis, csgs.size(), meshes.size(), (" " + ", ".join(out)) if out.size() else ""]

## how much of the rail has a drawn mesh within 0.8 m: samples every 3 m, looks at every visible mesh (and CSG shape) whose box holds the point
func _coverage(r: Dictionary, boxes: Array) -> String:
	var n := 0; var hit := 0; var gaps := []
	var u := 0.0
	while u <= r.length:
		var p: Vector3 = r.path.to_global(r.curve.sample_baked(u))
		n += 1
		var ok := false
		for b in boxes:
			if not (b.box as AABB).has_point(p): continue
			var vs: PackedVector3Array = b.verts
			for v in vs:
				if v.distance_squared_to(p) < 0.64: ok = true; break
			if ok: break
		if ok: hit += 1
		else: gaps.append(roundi(u))
		u += 3.0
	return "cover %d/%d%s" % [hit, n, (" gaps@" + str(gaps.slice(0, 6))) if gaps.size() else ""]

func _boxes() -> Array:
	var out := []
	var add := func(mesh: Mesh, xf: Transform3D, who: Node) -> void:
		if mesh == null: return
		var aabb := xf * mesh.get_aabb()
		var faces := mesh.get_faces()
		if faces.size() > 60000: return
		var vs := PackedVector3Array()
		for v in faces: vs.append(xf * v)
		out.append({ box = aabb.grow(0.9), verts = vs, who = who })
	for n in L.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.is_visible_in_tree() and m.layers != 0 and m.mesh != null: add.call(m.mesh, m.global_transform, m)
	for n in L.find_children("*", "CSGShape3D", true, false):
		var c := n as CSGShape3D
		if not c.is_visible_in_tree() or c.layers == 0 or not c.is_root_shape(): continue
		var ms: Array = c.get_meshes()
		if ms.size() >= 2: add.call(ms[1], c.global_transform * (ms[0] as Transform3D), c)
	return out

## long thin visible meshes that are not a grind rail: things a player could take for one
func _lookalikes() -> void:
	for n in L.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree() or m.layers == 0: continue
		var ab := m.global_transform * m.mesh.get_aabb()
		var d := [ab.size.x, ab.size.y, ab.size.z]; d.sort()
		if d[2] < 5.0 or d[1] > 0.9: continue
		var c := ab.get_center()
		var near := false
		for r in L.rails:
			var q: Vector3 = r.path.to_global(r.curve.sample_baked(r.curve.get_closest_offset(r.path.to_local(c))))
			if q.distance_to(c) < d[2] * 0.5 + 1.0: near = true; break
		if near: continue
		var body := false
		var p: Node = m
		while p and p != L: 
			if p is CollisionObject3D: body = true
			p = p.get_parent()
		print("[trav153-look] %s  len=%.1f thick=%.2f at (%.0f,%.0f,%.0f) area=%s collider=%s" % [L.get_path_to(m), d[2], d[1], c.x, c.y, c.z, _area(m), body])

func _audit() -> void:
	await _frames(240)
	if a("--trav153-lookalikes"): _lookalikes()
	var boxes := _boxes()
	for i in L.rails.size():
		var r: Dictionary = L.rails[i]
		var cv: Curve3D = r.curve
		var p0: Vector3 = r.path.to_global(cv.sample_baked(0.0)); var p1: Vector3 = r.path.to_global(cv.sample_baked(r.length))
		if a("--trav153-dump"):
			for c in (r.path as Node).find_children("*", "CSGShape3D", true, false):
				var ms: Array = (c as CSGShape3D).get_meshes()
				if ms.size() >= 2: print("   csg ", c.global_position, " aabb ", (c.global_transform * (ms[0] as Transform3D)) * (ms[1] as Mesh).get_aabb(), " path at ", (r.path as Node3D).global_position)
		print("[trav153-audit] rail %d area=%s len=%.1f locked=%s (%.1f,%.1f,%.1f)->(%.1f,%.1f,%.1f) %s" % [i, _area(r.path), r.length, r.locked, p0.x, p0.y, p0.z, p1.x, p1.y, p1.z, _tube_state(r) + " " + _coverage(r, boxes)])

## ride every rail end to end: Vesk starts 1 m along it, moving along it, and must stay on until the end
func _ride_all() -> int:
	var pl = Game.player
	Game.input_locked = true
	var fails := 0
	var locks: Array = []
	for r in L.rails: locks.append(r.locked)
	for i in L.rails.size(): L.set_rail_locked(i, false)
	await _frames(40)
	for i in L.rails.size():
		var r: Dictionary = L.rails[i]
		var t0: Vector3 = r.path.to_global(r.curve.sample_baked(1.0)); var t1: Vector3 = r.path.to_global(r.curve.sample_baked(3.0))
		var tan := (t1 - t0).normalized()
		pl.riding = false; pl.swing_hook = null; pl.rail_cool = 0.0; pl.last_rail = null; pl.last_rail_t = 0.0
		pl.global_position = t0 + Vector3(0, 0.25, 0) - tan * 0.3; pl.velocity = tan * 8.0 + Vector3(0, -1.0, 0)
		var got := false; var maxoff := 0.0; var t := 0.0; var endpos: Vector3 = pl.global_position
		while t < 9.0:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			if pl.riding and pl.rail == r:
				got = true; maxoff = maxf(maxoff, pl.rail_off if pl.rail_dir > 0.0 else r.length - pl.rail_off)
			elif got: break
		endpos = pl.global_position
		var q: Vector3 = r.path.to_global(r.curve.sample_baked(r.length))
		var ok: bool = got and maxoff >= r.length - 1.0
		print("[trav153-rail-test] %s rail %d len=%.1f ridden=%.1f/%.1f end_dist=%.1f" % ["PASS" if ok else "FAIL", i, r.length, maxoff, r.length, endpos.distance_to(q)])
		if not ok: fails += 1
	for i in L.rails.size(): L.set_rail_locked(i, locks[i])
	return fails

## floor under a point (first solid hit going down from `from`), or Vector3.INF
func _floor(from: Vector3, depth: float) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -depth, 0)); q.collision_mask = 1
	var h: Dictionary = L.get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty() or h.normal.y < 0.7: return Vector3.INF
	return h.position

func _swing_test() -> int:
	var pl = Game.player
	Game.input_locked = true
	pl.set_physics_process(true)
	var fails := 0
	var tot_any := 0; var tot_this := 0; var tot := 0
	var dists := [5.0, 10.0, 14.5]
	var offs := [0.0, 60.0]
	for hi in L.hooks.size():
		var h: Node3D = L.hooks[hi]
		if not is_instance_valid(h): continue
		var n := 0; var any := 0; var this := 0
		var hp := h.global_position
		var worst := ""
		for dd in dists:
			for k in 4:
				var ang := k * TAU / 8.0
				var xz := Vector3(hp.x + cos(ang) * dd, 0, hp.z + sin(ang) * dd)
				var fl := _floor(Vector3(xz.x, hp.y - 1.3, xz.z), 40.0)
				if fl == Vector3.INF or hp.y - fl.y < 1.6 or hp.y - fl.y > 22.0: continue
				if fl.distance_to(hp) > 15.0 or fl.distance_to(hp) < 4.0: continue     # the old rules' own window
				for off in offs:
					var to := Vector3(hp.x - xz.x, 0, hp.z - xz.z)
					var yaw := atan2(to.x, to.z) + deg_to_rad(off) * (1.0 if (k % 2) == 0 else -1.0)
					pl.riding = false; pl.swing_hook = null
					pl.global_position = fl + Vector3(0, 0.05, 0); pl.velocity = Vector3.ZERO
					pl.face_yaw = yaw; Game.cam.yaw = yaw
					await get_tree().physics_frame
					pl.global_position = fl + Vector3(0, 0.05, 0); pl.velocity = Vector3.ZERO
					await get_tree().physics_frame
					await get_tree().physics_frame
					n += 1
					if pl.hook_target != null: any += 1
					if pl.hook_target == h: this += 1
					elif pl.hook_target == null and worst == "": worst = "(%.0f,%.0f,%.0f) off %.0f" % [fl.x, fl.y, fl.z, off]
		tot += n; tot_any += any; tot_this += this
		print("[trav153-swing-test] hook %d at (%.1f,%.1f,%.1f): %d approaches, a hook offered %d, this one %d  %s" % [hi, hp.x, hp.y, hp.z, n, any, this, worst])
	print("[trav153-swing-test] TOTAL approaches %d, some hook offered %d (%.1f%%), the right hook %d (%.1f%%)" % [tot, tot_any, 100.0 * tot_any / maxf(1, tot), tot_this, 100.0 * tot_this / maxf(1, tot)])
	# press attaches: from a clean approach to every hook
	var att := 0; var tried := 0
	for hi in L.hooks.size():
		var h: Node3D = L.hooks[hi]
		if not is_instance_valid(h): continue
		var hp := h.global_position
		var done := false
		for dd in [8.0, 6.0, 11.0, 5.0]:
			if done: break
			for k in 8:
				var ang := k * TAU / 8.0
				var xz := Vector3(hp.x + cos(ang) * dd, 0, hp.z + sin(ang) * dd)
				var fl := _floor(Vector3(xz.x, hp.y - 1.3, xz.z), 40.0)
				if fl == Vector3.INF or hp.y - fl.y < 1.6 or hp.y - fl.y > 22.0 or fl.distance_to(hp) > 15.0: continue
				# swing232 deliberately does not offer hook 5 from the cable-car station side (east of it): sample the other approaches
				if hi == 5 and not preload("res://scripts/level/swing232/swing232.gd").off and fl.x > hp.x + 1.5: continue
				var yaw := atan2(hp.x - xz.x, hp.z - xz.z)
				pl.riding = false; pl.swing_hook = null
				pl.global_position = fl + Vector3(0, 0.05, 0); pl.velocity = Vector3.ZERO; pl.face_yaw = yaw; Game.cam.yaw = yaw
				await _frames(3)
				Input.action_press("hook"); await _frames(2); Input.action_release("hook")
				await _frames(2)
				tried += 1; done = true
				var ok: bool = pl.swing_hook != null
				if ok: att += 1
				else: print("[trav153-swing-test] FAIL attach hook %d from (%.1f,%.1f,%.1f)" % [hi, fl.x, fl.y, fl.z]); fails += 1
				pl.swing_hook = null; pl.rope.visible = false
				await _frames(10)
				break
	print("[trav153-swing-test] attach %d/%d" % [att, tried])
	# the buffered press: pressed 1 m outside the reach, then Vesk steps into it within 0.2 s
	if not H153on():
		print("[trav153-swing-test] buffer test skipped (off)")
	else:
		for hi in L.hooks.size():
			var h: Node3D = L.hooks[hi]
			if not is_instance_valid(h): continue
			var hp := h.global_position
			var placed := false
			for k in 8:
				var ang := k * TAU / 8.0
				var near := Vector3(hp.x + cos(ang) * 9.0, 0, hp.z + sin(ang) * 9.0)
				var far := Vector3(hp.x + cos(ang) * 30.0, 0, hp.z + sin(ang) * 30.0)
				var fn := _floor(Vector3(near.x, hp.y - 1.3, near.z), 40.0)
				var ff := _floor(Vector3(far.x, hp.y - 1.3, far.z), 60.0)
				if fn == Vector3.INF or ff == Vector3.INF or hp.y - fn.y < 1.6 or fn.distance_to(hp) > 15.0 or hp.y - ff.y < 1.6: continue
				var yaw := atan2(hp.x - near.x, hp.z - near.z)
				pl.riding = false; pl.swing_hook = null
				pl.global_position = ff + Vector3(0, 0.05, 0); pl.velocity = Vector3.ZERO; pl.face_yaw = yaw; Game.cam.yaw = yaw
				await _frames(4)
				Input.action_press("hook"); await _frames(2); Input.action_release("hook")
				await _frames(3)
				pl.global_position = fn + Vector3(0, 0.05, 0); pl.velocity = Vector3.ZERO
				await _frames(4)
				var ok2: bool = pl.swing_hook != null
				print("[trav153-swing-test] %s buffered press attaches on stepping into reach, hook %d" % ["PASS" if ok2 else "FAIL", hi])
				if not ok2: fails += 1
				pl.swing_hook = null; pl.rope.visible = false
				placed = true; break
			if placed: break
	return fails

static func H153on() -> bool: return load("res://scripts/level/trav153/trav153_hook.gd").on()

func _run() -> void:
	if a("--trav153-rail-audit") or a("--trav153-rail-test"):
		await _audit()
	var fails := 0
	if a("--trav153-rail-test"):
		fails += await _ride_all()
		print("[trav153-rail-test] ", "ALL PASS" if fails == 0 else "FAILED %d" % fails)
	if a("--trav153-swing-test"):
		await _frames(200)
		var sf: int = await _swing_test()
		fails += sf
		print("[trav153-swing-test] ", "ALL PASS" if sf == 0 else "FAILED %d" % sf)
	get_tree().quit(1 if fails > 0 else 0)   # flake499: a FAIL sets the exit code
