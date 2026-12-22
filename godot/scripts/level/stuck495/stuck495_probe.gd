extends "res://scripts/level/wedge350/wedge350_probe.gd"
## stuck495 catch probe (dev), headless with --no-title --no-cutscenes --no-bots --no-capture, best with --stuck495-quiet.
## `--stuck495-sweep=<out>`: from every floor of the level (wedge350's 1 m grid) Vesk's capsule is pushed 1.6 m in 12
##   directions. Kept, one per collider and 2 m cell:
##     LIP   it stops, but held 0.45 m higher the way is clear: a low thing he ought to step over
##     NUB   it stops, but 0.45 m to either side the way is clear: a thin post or corner that can catch him mid-run
##     WALL  it stops with nothing drawn within 0.45 m of where it touches (an invisible wall); not the edge guards over
##           drops (no floor 1.2 m on). Needs the drawn-surface space, which headless builds from the xforms metas
##   Then Vesk himself runs each one from 2.5 m back, stick held straight (3 lines: centre, +-0.2 m): caught = under
##   1 m/s for 0.3 s within 1.1 m of it. Low things he steps and posts he slides round drop out here.
## `--stuck495-blank=<out>` (xvfb GL, --quality=pc, for the multimesh data): every solid box 0.5 m or taller, 0.5-9 m across: points
##   every 0.4 m round its sides, 0.3 and 0.8 m up; the share with nothing drawn within 0.6 m. 40% or more is written out.
## `--stuck495-still=x,y,z,yaw;...  --stuck495-pre=<prefix>` (xvfb): a still of Vesk at each, seen from behind his back
##   along yaw (deg). Only the saved frames are drawn.
## `--stuck495-runs=<file>`: only the runs, for the CAND lines of an earlier sweep (the paired check).
## `--stuck495-near=x,y,z,r;...`: what is drawn within r of a point (not the static batches). `--stuck495-holders`: what each
##   walk154 crate pile still draws.
func _go() -> void:
	if args.has("--stuck495-norun") or _arg("--stuck495-blank") != "\u0000" or _arg("--stuck495-still") != "\u0000": get_viewport().disable_3d = true     # (xvfb: nothing drawn, the multimesh data is all it needs)
	while Game.player == null or Game.cam == null or Game.level == null:
		if not await _frame(): return
	for i in 300: if not await _frame(): return
	var bt = Game.main.get_node_or_null("ZzzBatcher")
	var w := 0
	while bt != null and "done" in bt and not bt.done and w < 6000:
		if not await _frame(): return
		w += 1
	for i in 60: if not await _frame(): return
	p = Game.player; mask = p.collision_mask; Game.input_locked = false
	var shs := _arg("--stuck495-still")
	if shs != "\u0000": await _stills(shs); return
	if _arg("--stuck495-near") != "\u0000": _near(_arg("--stuck495-near")); get_tree().quit(); return
	if args.has("--stuck495-holders"): _holders(); get_tree().quit(); return
	if _arg("--stuck495-blank") != "\u0000": _blank(_arg("--stuck495-blank")); get_tree().quit(); return
	var list: Array = []
	var re := _arg("--stuck495-runs")
	if re != "\u0000": list = _load(re)
	else: list = _sweep(_arg("--stuck495-sweep", "/tmp/s495.txt"))
	if args.has("--stuck495-norun"): get_tree().quit(); return
	var pa := _arg("--stuck495-part")
	var part := (pa if pa != "\u0000" else "0/1").split("/")
	var mine: Array = []
	for i in list.size(): if i % int(part[1]) == int(part[0]): mine.append(list[i])
	await _runs(mine)
	_release_all(); Engine.time_scale = 1.0
	get_tree().quit()

func _load(f: String) -> Array:
	var out: Array = []
	for ln in FileAccess.get_file_as_string(f).split("\n"):
		var s := ln.split(" ")
		if s.size() < 5 or s[0] != "CAND": continue
		var a := s[2].split_floats(","); var d := s[3].split_floats(",")
		out.append({ kind = s[1], at = Vector3(a[0], a[1], a[2]), dir = Vector3(d[0], 0, d[1]), dist = float(s[4]), who = " ".join(s.slice(5)) })
	return out

func _push(at: Vector3, d: Vector3, col = null) -> bool:
	return p.test_move(Transform3D(Basis(), at), d, col, 0.001)

func _sweep(out: String) -> Array:
	_build_visual()
	var vs := PhysicsServer3D.space_get_direct_state(vspace)
	var ball := SphereShape3D.new(); ball.radius = 0.45
	var vq := PhysicsShapeQueryParameters3D.new(); vq.shape = ball
	var t0 := Time.get_ticks_msec()
	var keep := {}
	var nf := 0
	for xi in range(-150, 151):
		for zi in range(-190, 191):
			for f: Vector3 in _floors(xi + 0.5, zi + 0.5, 45.0, -20.0):
				var at := f + Vector3(0, 0.06, 0)
				if not _fits(f): continue
				nf += 1
				for k in 12:
					var a := TAU * k / 12.0
					var d := Vector3(sin(a), 0, cos(a))
					var col := KinematicCollision3D.new()
					if not _push(at, d * 1.6, col): continue
					if col.get_normal().y > 0.6 or col.get_travel().length() < 0.15: continue
					var kind := ""
					var side := Vector3(d.z, 0, -d.x) * 0.45
					if not _push(at, Vector3(0, 0.45, 0)) and not _push(at + Vector3(0, 0.45, 0), d * 1.6): kind = "LIP"
					elif not _push(at, side) and not _push(at, -side) and not _push(at + side, d * 1.6) and not _push(at - side, d * 1.6): kind = "NUB"
					var hit := col.get_position()
					vq.transform = Transform3D(Basis(), hit + Vector3(0, 0.15, 0))
					if vs.intersect_shape(vq, 1).is_empty():
						var on := at + d * (col.get_travel().length() + 1.2)
						if not _floors(on.x, on.z, on.y + 0.7, on.y - 0.7).is_empty(): kind = "WALL"
					if kind == "": continue
					var key := "%s|%d|%d|%d" % [kind, floori(hit.x / 2.0), floori(hit.y), floori(hit.z / 2.0)]
					var off := absf(col.get_normal().dot(d))        # the most head-on push of the cell
					var tq := _ray(Vector3(hit.x, f.y + 2.2, hit.z) + d * 0.06, Vector3(hit.x, f.y - 0.1, hit.z) + d * 0.06)
					var top := 9.0 if tq.is_empty() else (tq.position as Vector3).y - f.y
					if kind == "LIP" and top > 0.62: continue          # higher than a step: a crate, a counter (he jumps it)
					if not keep.has(key) or off > float(keep[key].off):
						keep[key] = { kind = kind, at = f, dir = d, dist = col.get_travel().length(), off = off, who = _nm(col.get_collider()).replace(" ", "_") + " n=%s hy=%.2f top=%.2f hit=%s size=%s gap=%s" % [_s(col.get_normal()).replace(" ", ""), hit.y - f.y, top, _s(hit).replace(" ", ""), _size(col).replace(" ", ""), _gap(vs, hit) if kind == "WALL" else "-"] }
	var o := FileAccess.open(out, FileAccess.WRITE)
	var n := { LIP = 0, NUB = 0, WALL = 0 }
	for e in keep.values():
		n[e.kind] += 1
		o.store_line("CAND %s %.3f,%.3f,%.3f %.4f,%.4f %.2f %s" % [e.kind, e.at.x, e.at.y, e.at.z, e.dir.x, e.dir.z, e.dist, e.who])
	o.close()
	print("[s495] sweep: %d floors, %s in %.1f s -> %s" % [nf, n, (Time.get_ticks_msec() - t0) / 1000.0, out])
	return keep.values()

func _runs(list: Array) -> void:
	var ts := 4.0
	Engine.time_scale = ts; Engine.physics_ticks_per_second = roundi(base_hz * ts); Engine.max_physics_steps_per_frame = maxi(8, ceili(ts * 6.0))
	var gdt := 1.0 / base_hz
	var tot := { runs = 0, caught = 0, spots = 0 }
	for e in list:
		var d: Vector3 = e.dir
		var side := Vector3(d.z, 0, -d.x)
		var yaw := atan2(d.x, d.z)
		var got := 0; var n := 0; var ends: Array = []
		for off in [0.0, 0.2, -0.2]:
			# as far back as there is floor and room, up to 2.5 m from the thing
			var st: Vector3 = e.at
			for back in [2.5, 1.8, 1.2, 0.0]:
				var b: Vector3 = e.at + side * off - d * maxf(0.0, back - float(e.dist))
				var fl := _floors(b.x, b.z, b.y + 0.6, b.y - 0.6)
				if fl.is_empty() or not _fits(fl[0]) or _push(fl[0] + Vector3(0, 0.06, 0), d * maxf(0.0, back - float(e.dist))): continue
				st = fl[0]; break
			_place(st, yaw)
			for i in 6: if not await _frame(): return
			var t := 0.0; var slow := 0.0; var worst := 0.0; var last := p.global_position
			_hold("move_forward", true)
			while t < 1.6:
				if not await _frame(): return
				t += gdt; Game.cam.yaw = yaw
				var q := p.global_position
				var v := Vector2(q.x - last.x, q.z - last.z).length() / gdt; last = q
				var th: Vector3 = e.at + d * float(e.dist)          # (held by this thing, not by whatever is further on)
				if t > 0.25 and v < 1.0 and Vector2(q.x - th.x, q.z - th.z).length() < 1.1: slow += gdt; worst = maxf(worst, slow)
				else: slow = 0.0
			_release_all()
			n += 1
			if worst >= 0.3: got += 1; ends.append(_s(p.global_position) + _touch())
		tot.runs += n; tot.caught += got
		if got > 0:
			tot.spots += 1
			print("[s495] CAUGHT %d/%d %s at %s dir %.2f,%.2f by %s | %s" % [got, n, e.kind, _s(e.at), d.x, d.z, e.who, ends[0]])
	print("[s495-sum] %s spots %d, runs %d, caught runs %d, caught spots %d" % ["off" if args.has("--no-stuck495") else "on", list.size(), tot.runs, tot.caught, tot.spots])

func _size(col: KinematicCollision3D) -> String:
	var cs = col.get_collider_shape()
	if not (cs is CollisionShape3D): return "?"
	var sh: Shape3D = cs.shape
	return str((sh as BoxShape3D).size.snapped(Vector3.ONE * 0.01)) if sh is BoxShape3D else sh.get_class()

## how far the nearest drawn surface is from an invisible wall's face
func _gap(vs: PhysicsDirectSpaceState3D, hit: Vector3) -> String:
	for r in [0.7, 1.0, 1.5, 2.5]:
		var b := SphereShape3D.new(); b.radius = r
		var q := PhysicsShapeQueryParameters3D.new(); q.shape = b; q.transform = Transform3D(Basis(), hit + Vector3(0, r - 0.3, 0))
		if not vs.intersect_shape(q, 1).is_empty(): return "<%.1f" % r
	return ">2.5"

func _stills(shs: String) -> void:
	var i := 0
	var cam := Camera3D.new(); cam.fov = 60.0; add_child(cam)
	for sp in shs.split(";"):
		var v := sp.split_floats(",")
		var at := Vector3(v[0], v[1], v[2]); var yw := deg_to_rad(v[3])
		_place(at, yw)
		cam.global_position = at - Vector3(sin(yw), 0, cos(yw)) * 3.6 + Vector3(0, 2.4, 0)
		cam.look_at(at + Vector3(sin(yw), 0.3, cos(yw)) * 1.5, Vector3.UP)
		cam.current = true
		for k in 12:
			if not await _frame(): return
			p.global_position = at + Vector3(0, 0.05, 0); p.velocity = Vector3.ZERO
		get_viewport().disable_3d = false
		for k in 2: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [_arg("--stuck495-pre"), i])
		get_viewport().disable_3d = true
		print("[s495] still %d" % i); i += 1
	get_tree().quit()

func _blank(out: String) -> void:
	_build_visual()
	var vs := PhysicsServer3D.space_get_direct_state(vspace)
	var ball := SphereShape3D.new(); ball.radius = 0.6
	var vq := PhysicsShapeQueryParameters3D.new(); vq.shape = ball
	var rows: Array = []; var n := 0
	for cs: CollisionShape3D in Game.main.find_children("*", "CollisionShape3D", true, false):
		if cs.disabled or not (cs.shape is BoxShape3D) or not (cs.get_parent() is StaticBody3D) or not cs.is_inside_tree(): continue
		var b := cs.get_parent() as StaticBody3D
		if (b.collision_layer & 1) == 0 or b.process_mode == Node.PROCESS_MODE_DISABLED: continue
		var sz := (cs.shape as BoxShape3D).size * cs.global_basis.get_scale()
		if sz.y < 0.5 or sz.x < 0.5 or sz.z < 0.5 or sz.x > 9.0 or sz.z > 9.0 or absf(cs.global_basis.y.normalized().y) < 0.97: continue
		n += 1
		var xf := Transform3D(cs.global_basis.orthonormalized(), cs.global_position)
		var tot := 0; var bare := 0
		for u in [0.3, 0.8]:
			if u > sz.y: continue
			for ax in 2:
				var w: float = sz.x if ax == 0 else sz.z
				var k := maxi(1, roundi(w / 0.4))
				for i in k:
					for sg in [-1.0, 1.0]:
						var a: float = ((i + 0.5) / k - 0.5) * w
						var l := Vector3(a, -sz.y * 0.5 + u, sg * sz.z * 0.5) if ax == 0 else Vector3(sg * sz.x * 0.5, -sz.y * 0.5 + u, a)
						vq.transform = Transform3D(Basis(), xf * l + Vector3(0, 0.35, 0))
						tot += 1
						if vs.intersect_shape(vq, 1).is_empty(): bare += 1
		if tot > 0 and float(bare) / tot >= 0.4: rows.append([float(bare) / tot, "BLANK %.2f %s size %s at %s yaw %.2f" % [float(bare) / tot, _nm(b).replace(" ", "_"), str(sz.snapped(Vector3.ONE * 0.01)).replace(" ", ""), _s(cs.global_position).replace(" ", ""), xf.basis.get_euler().y]])
	rows.sort_custom(func(x, y): return x[0] > y[0])
	var o := FileAccess.open(out, FileAccess.WRITE)
	for r in rows: o.store_line(r[1])
	o.close()
	print("[s495] blank: %d boxes, %d with 40%%+ of their sides bare -> %s" % [n, rows.size(), out])

## dev: `--stuck495-near=x,y,z,r;...` every geometry (drawn or hidden) with its origin near a point, and why it is hidden
func _near(shs: String) -> void:
	for sp in shs.split(";"):
		var v := sp.split_floats(","); var at := Vector3(v[0], v[1], v[2])
		print("[s495] near %s" % _s(at))
		for g: GeometryInstance3D in Game.main.find_children("*", "GeometryInstance3D", true, false):
			var c := g.global_transform * g.get_aabb().get_center()
			if g is MultiMeshInstance3D:
				var mm := (g as MultiMeshInstance3D).multimesh
				if mm == null: continue
				var mx: Array = g.get_meta("xfs", g.get_meta("xforms", []))
				for i in mx.size():
					var o: Vector3 = g.global_transform * (mx[i] as Transform3D).origin
					if o.distance_to(at) < v[3]: print("[s495]   mm %s #%d at %s scale %.4f vis %s" % [_nm(g), i, _s(o), mm.get_instance_transform(i).basis.get_scale().x, g.is_visible_in_tree()])
				continue
			if c.distance_to(at) > v[3] or g.get_aabb().size.length() > 40.0: continue
			var why := ""; var x: Node = g
			while x != null and x != Game.main:
				if x is Node3D and not (x as Node3D).visible: why += " hidden:%s(%s)" % [x.name, x.get_meta_list()]
				x = x.get_parent()
			print("[s495]   %s %s/%s at %s size %s range %.0f%s metas %s mesh %s" % [g.get_class(), _nm(g.get_parent()), g.name, _s(c), _s(g.get_aabb().size), g.visibility_range_end, why, g.get_meta_list(), (str(g.mesh) + " " + str(g.mesh.get_surface_count()) + g.mesh.resource_path) if g is MeshInstance3D and g.mesh != null else "null"])

## dev: `--stuck495-holders`: what each walk154 body's holder still draws
func _holders() -> void:
	for b in Game.main.find_children("Walk154Body", "StaticBody3D", true, false):
		var h := b.get_parent() as Node3D
		var o := ""
		for n in h.find_children("*", "Node3D", true, false):
			if n == b: continue
			var ms := ""
			if n is MeshInstance3D: ms = " mesh=%s" % ("null" if n.mesh == null else "%d surf" % n.mesh.get_surface_count())
			o += " | %s %s vis=%s%s %s" % [n.get_class(), n.name, n.visible, ms, n.get_meta_list()]
		print("[s495] holder %s of %s vis %s at %s metas %s:%s" % [h.name, h.get_parent().name, h.is_visible_in_tree(), _s(h.global_position), h.get_meta_list(), o])
