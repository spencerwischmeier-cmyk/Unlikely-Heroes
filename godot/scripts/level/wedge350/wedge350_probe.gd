extends Node
## wedge350 probe (dev). Run with --no-title --no-cutscenes --no-bots --no-capture (headless).
##   `--wedge350-scan[=out]`  scan the whole level's floors (down rays every 1 m, every floor layer) for trap candidates and
##        write them (default /tmp/w350_cands.txt):
##          pocket  closed in on 11+ of 16 sides within 1 m (corners, crevices, between props and walls)
##          slot    walls both sides within 1.3 m in all (gaps between crates / props / walls)
##          low     a roof 0.7-1.75 m over the floor (under stairs, under props: only a slide gets in)
##          perch   a floor with no floor under its rim on any side down to the kill depth (a place he'd only leave by dying)
##        one per 2 m cell and kind. A start floor 2.5-4.5 m away at about the same height is stored with each.
##   `--wedge350-probe=<file> [--wedge350-part=i/n] [--wedge350-trials=6] [--wedge350-secs=4]` for each candidate: Vesk
##        set down at its start, a human-ish monkey (stick at the spot +-50 deg, then anywhere; jumps, double jumps, dashes,
##        slides; time scale 4, physics step unchanged) for `secs`, `trials` times. Logged per candidate:
##          STUCK   he moved < 0.6 m in the last 3 s, and a 3 s try in each of 8 directions (run + jump + double jump, then a
##                  dash) can't get him 1.5 m away or 1 m up: "can't move out with normal input within 3 s"
##          INSIDE  his body (0.3 m / 1.0 m up) inside a solid he collides with for 0.2 s
##          INVIS   standing 0.3 s on a floor with no visible surface within 0.4 m (an invisible guard top / ledge)
##          PERCH   he stood on a perch candidate (a reachable spot he can only leave by falling to his death)
##        and "[w350-sum]" per part. `--wedge350-one=x,y,z` one candidate (as a pocket), traced.
## `--no-wedge350` runs it with the fix off (paired runs).
const STEP := 1.0
const DIRS := 16
var args := OS.get_cmdline_user_args()
var mask := 1
var vspace: RID
var _vis_built := false
var rng := RandomNumberGenerator.new()
var base_hz := int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second", 120))
var trials := 6
var secs := 4.0
var p: CharacterBody3D
var counts := { stuck = 0, inside = 0, invis = 0, perch = 0, runs = 0, cands = 0 }
var found: Array = []

func _ready() -> void:
	_go.call_deferred()

func _arg(k: String, d := "") -> String:
	for a in args:
		if a == k: return d
		if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return "\u0000"

func _frame() -> bool:
	return await preload("res://scripts/level/flake265/flake265.gd").frame(self, true)

func _go() -> void:
	while Game.player == null or Game.cam == null or Game.level == null:
		if not await _frame(): return
	for i in 300:
		if not await _frame(): return
	var bt = Game.main.get_node_or_null("ZzzBatcher")
	var w := 0
	while bt != null and "done" in bt and not bt.done and w < 6000:
		if not await _frame(): return
		w += 1
	for i in 60:
		if not await _frame(): return
	p = Game.player
	mask = p.collision_mask
	Game.input_locked = false
	var L: Node = Game.level
	if L and L.get("rails") != null:
		for i in L.rails.size(): L.set_rail_locked(i, false)
	print("[w350] vesk mask %d, fix %s" % [mask, "off" if args.has("--no-wedge350") else "on"])
	var shs := _arg("--wedge350-still")
	if shs != "\u0000":
		# x,y,z[,yaw];x,y,z... -> <prefix>_<i>.png : Vesk set down there, a camera 4.5 m back and 2.5 m up looking at him
		var pre := _arg("--wedge350-still-pre", "/tmp/w350_still")
		var i := 0
		for sp in shs.split(";"):
			var v := sp.split_floats(",")
			var at := Vector3(v[0], v[1], v[2])
			var yw: float = v[3] if v.size() > 3 else 0.0
			_place(at, yw)
			var cam := Camera3D.new(); cam.fov = 55.0; add_child(cam)
			var back := Vector3(sin(yw), 0, cos(yw)) * 4.5
			cam.global_position = at + back + Vector3(0, 2.6, 0)
			cam.look_at(at + Vector3(0, 0.6, 0), Vector3.UP)
			cam.current = true
			for k in 40:
				if not await _frame(): return
				p.global_position = at + Vector3(0, 0.05, 0); p.velocity = Vector3.ZERO
			get_viewport().get_texture().get_image().save_png("%s_%d.png" % [pre, i])
			print("[w350] still %s_%d.png at %s" % [pre, i, _s(at)])
			cam.current = false; cam.queue_free(); i += 1
		get_tree().quit(); return
	var bo := _arg("--wedge350-bodies")
	if bo != "\u0000":
		for sp in bo.split(";"):
			var v := sp.split_floats(",")
			var sq := PhysicsShapeQueryParameters3D.new(); var sph := SphereShape3D.new(); sph.radius = float(v[3]) if v.size() > 3 else 1.2
			sq.shape = sph; sq.transform = Transform3D(Basis(), Vector3(v[0], v[1] + 0.9, v[2])); sq.collision_mask = mask; sq.exclude = [p.get_rid()]
			for h in p.get_world_3d().direct_space_state.intersect_shape(sq, 32):
				var co: CollisionObject3D = h.collider
				var own := co.shape_find_owner(h.shape_index if h.has("shape_index") else h.shape)
				var cs = co.shape_owner_get_owner(own)
				var shp = cs.shape if cs is CollisionShape3D else null
				print("[w350] body %s L%d script %s meta %s shape %s size %s at %s basis %s" % [_nm(co), co.collision_layer, co.get_script().resource_path if co.get_script() else "-", co.get_meta_list(),
					shp.get_class() if shp else "?", shp.get("size") if shp else "", (cs as Node3D).global_transform.origin.snapped(Vector3.ONE * 0.01) if cs is Node3D else "", (cs as Node3D).global_transform.basis.get_euler().snapped(Vector3.ONE * 0.01) if cs is Node3D else ""])
		get_tree().quit(); return
	var wh := _arg("--wedge350-what")
	if wh != "\u0000":
		var v := wh.split_floats(",")
		_what(Vector3(v[0], v[1], v[2]))
		_build_visual()
		var ss := PhysicsServer3D.space_get_direct_state(vspace)
		var q := PhysicsRayQueryParameters3D.create(Vector3(v[0], v[1] + 6.0, v[2]), Vector3(v[0], v[1] - 30.0, v[2])); q.hit_back_faces = true
		print("[w350] visible ray: ", ss.intersect_ray(q))
		get_tree().quit(); return
	var sc := _arg("--wedge350-scan", "/tmp/w350_cands.txt")
	if sc != "\u0000":
		_scan(sc); get_tree().quit(); return
	var rc := _arg("--wedge350-reach")
	var one := _arg("--wedge350-one")
	var cands: Array = []
	if rc != "\u0000":
		# x,y,z;... : each trial starts from open floor 4.5-7 m away (a random side), the monkey heads for the spot
		for sp in rc.split(";"):
			var v := sp.split_floats(",")
			cands.append({ kind = "reach", at = Vector3(v[0], v[1], v[2]), start = Vector3(v[0], v[1], v[2]), reach = true })
	elif one != "\u0000":
		var v := one.split_floats(",")
		var c := Vector3(v[0], v[1], v[2])
		cands.append({ kind = "pocket", at = c, start = _start_near(c) })
	else:
		var f := _arg("--wedge350-probe", "/tmp/w350_cands.txt")
		var fa := FileAccess.open(f, FileAccess.READ)
		if fa == null: print("[w350] no candidate file ", f); get_tree().quit(); return
		var i := 0
		var pa := _arg("--wedge350-part")
		var part := (pa if pa != "\u0000" else "0/1").split("/")
		var pi := int(part[0]); var pn := maxi(1, int(part[1]))
		while not fa.eof_reached():
			var ln := fa.get_line().strip_edges()
			if ln == "" or ln.begins_with("#"): continue
			var s := ln.split(" ")
			if i % pn == pi:
				var a := s[1].split_floats(","); var b := s[2].split_floats(",")
				cands.append({ kind = s[0], at = Vector3(a[0], a[1], a[2]), start = Vector3(b[0], b[1], b[2]), reach = args.has("--wedge350-asreach") })
			i += 1
		var only := _arg("--wedge350-kinds")
		if only != "\u0000": cands = cands.filter(func(c): return c.kind in only.split(","))
	var tr := _arg("--wedge350-trials")
	if tr != "\u0000": trials = int(tr)
	var se := _arg("--wedge350-secs")
	if se != "\u0000": secs = float(se)
	_build_visual()
	await _probe(cands)
	_sum()
	for a in ["move_forward", "move_back", "move_left", "move_right", "dash", "jump"]: _hold(a, false)
	Engine.time_scale = 1.0
	get_tree().quit()

## ---------- scan ----------
func _ray(a: Vector3, b: Vector3, m := -1) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b); q.collision_mask = mask if m < 0 else m
	q.exclude = [p.get_rid()]
	return p.get_world_3d().direct_space_state.intersect_ray(q)

func _fits(at: Vector3) -> bool:
	return not p.test_move(Transform3D(Basis(), at + Vector3(0, 0.06, 0)), Vector3(0, 0.02, 0))

## every floor (walkable, any layer of the stack) under the column x,z between y top and bottom
func _floors(x: float, z: float, top: float, bottom: float) -> Array:
	var out: Array = []
	var y := top
	for k in 8:
		var h := _ray(Vector3(x, y, z), Vector3(x, bottom, z))
		if h.is_empty(): break
		if (h.normal as Vector3).y >= 0.7: out.append(h.position)
		y = h.position.y - 0.05
	return out

func _scan(out: String) -> void:
	var t0 := Time.get_ticks_msec()
	var bx := Rect2(-140, -210, 300, 380)
	var br := _arg("--wedge350-box")
	if br != "\u0000":
		var v := br.split_floats(","); bx = Rect2(v[0], v[1], v[2], v[3])
	var all := {}     # cell key -> floor points (for starts)
	var cells := {}   # "kind|cx,cz,cy" -> [score, at]
	var n_fl := 0
	var x := bx.position.x
	while x < bx.end.x:
		var z := bx.position.y
		while z < bx.end.y:
			for fp in _floors(x + 0.5, z + 0.5, 70.0, -30.0):
				n_fl += 1
				var f: Vector3 = fp
				var ck := "%d,%d" % [floori(f.x / 4.0), floori(f.z / 4.0)]
				if not all.has(ck): all[ck] = []
				all[ck].append(f)
				_classify(f, cells)
			z += STEP
		x += STEP
	var lines: PackedStringArray = []
	var kinds := {}
	for k in cells:
		var e: Array = cells[k]
		var at: Vector3 = e[1]
		var kind: String = k.get_slice("|", 0)
		var st := _start_from(at, all)
		lines.append("%s %.2f,%.2f,%.2f %.2f,%.2f,%.2f %.2f" % [kind, at.x, at.y, at.z, st.x, st.y, st.z, e[0]])
		kinds[kind] = int(kinds.get(kind, 0)) + 1
	lines.sort()
	var fa := FileAccess.open(out, FileAccess.WRITE)
	fa.store_string("\n".join(lines) + "\n")
	fa.close()
	print("[w350] scan: %d floor points, %d candidates %s in %.1f s -> %s" % [n_fl, lines.size(), kinds, (Time.get_ticks_msec() - t0) / 1000.0, out])

func _classify(f: Vector3, cells: Dictionary) -> void:
	# headroom
	var up := _ray(f + Vector3(0, 0.05, 0), f + Vector3(0, 1.75, 0))
	var head := 9.0 if up.is_empty() else (up.position as Vector3).y - f.y
	if head < 0.7: return       # (inside a thing, or under a slab: not somewhere he can be)
	var key_c := "%d,%d,%d" % [floori(f.x / 2.0), floori(f.z / 2.0), floori(f.y / 2.0)]
	if head < 1.75:
		_keep(cells, "low|" + key_c, 2.0 - head, f); return
	if not _fits(f): return
	var blocked := 0
	var dist: Array = []
	for i in DIRS:
		var a := TAU * i / DIRS
		var d := Vector3(cos(a), 0, sin(a))
		var best := 9.0
		for hgt in [0.45, 1.1]:
			var h := _ray(f + Vector3(0, hgt, 0), f + Vector3(0, hgt, 0) + d * 1.0)
			if not h.is_empty(): best = minf(best, (h.position - (f + Vector3(0, hgt, 0))).length())
		dist.append(best)
		if best < 9.0: blocked += 1
	if blocked >= 11: _keep(cells, "pocket|" + key_c, float(blocked), f)
	else:
		var slot := 9.0
		for i in DIRS / 2: slot = minf(slot, dist[i] + dist[i + DIRS / 2])
		if slot < 1.3: _keep(cells, "slot|" + key_c, 2.0 - slot, f)
	# perch: no floor at all under the rim (down to the kill depth), nothing reachable higher
	var void_n := 0
	for i in DIRS:
		var a := TAU * i / DIRS
		var ok := false
		for r in [1.2, 2.4, 3.6]:
			var q := f + Vector3(cos(a) * r, 0, sin(a) * r)
			if not _ray(q + Vector3(0, 2.6, 0), Vector3(q.x, -26.0, q.z)).is_empty(): ok = true; break
		if not ok: void_n += 1
	if void_n == DIRS: _keep(cells, "perch|" + key_c, 16.0, f)

func _keep(cells: Dictionary, k: String, score: float, f: Vector3) -> void:
	var e: Array = cells.get(k, [])
	if e.is_empty() or score > float(e[0]): cells[k] = [score, f]

## a floor 2.5-4.5 m from `at`, at about its height, with room for him (else `at` itself)
func _start_from(at: Vector3, all: Dictionary) -> Vector3:
	var best := at; var bd := INF
	var cx := floori(at.x / 4.0); var cz := floori(at.z / 4.0)
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			for f in all.get("%d,%d" % [cx + dx, cz + dz], []):
				var d := Vector2(f.x - at.x, f.z - at.z).length()
				if d < 2.5 or d > 4.5 or absf(f.y - at.y) > 1.2: continue
				var s := absf(d - 3.2)
				if s < bd and _fits(f): bd = s; best = f
	return best

func _start_near(at: Vector3) -> Vector3:
	for r in [3.0, 2.5, 4.0]:
		for i in 12:
			var a := TAU * i / 12.0
			var q := at + Vector3(cos(a) * r, 0, sin(a) * r)
			var fl := _floors(q.x, q.z, at.y + 1.5, at.y - 1.5)
			if not fl.is_empty() and _fits(fl[0]): return fl[0]
	return at

## ---------- visible surfaces (for invisible ledges) ----------
func _build_visual() -> void:
	vspace = PhysicsServer3D.space_create()
	PhysicsServer3D.space_set_active(vspace, true)
	var st: Array = [Game.main]
	var shapes := {}
	var body := RID(); var per := 0
	var n := 0
	while not st.is_empty():
		var nd: Node = st.pop_back()
		if nd == Game.player: continue
		if nd.is_in_group("bots"): continue
		for c in nd.get_children(): st.append(c)
		if not (nd is GeometryInstance3D) or not (nd as GeometryInstance3D).is_visible_in_tree(): continue
		if nd is GPUParticles3D or nd is CPUParticles3D or nd is Label3D: continue
		var g := nd as GeometryInstance3D
		if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		var mesh: Mesh = null
		var xfs: Array = []
		if g is MeshInstance3D: mesh = (g as MeshInstance3D).mesh; xfs = [g.global_transform]
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
			var mm := (g as MultiMeshInstance3D).multimesh
			mesh = mm.mesh
			if mm.instance_count > 4000: continue
			var mx = g.get_meta("xfs") if g.has_meta("xfs") else g.get_meta("xforms") if g.has_meta("xforms") else null
			if mx is Array and (mx as Array).size() > 0:
				for t in mx: xfs.append(g.global_transform * (t as Transform3D))
			else:
				for i in (mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count): xfs.append(g.global_transform * mm.get_instance_transform(i))
		if mesh == null: continue
		if g.get_aabb().size.length() > 600.0: continue
		var sh: RID = shapes.get(mesh, RID())
		if not sh.is_valid():
			var faces: PackedVector3Array = preload("res://scripts/level/mem319/mem319.gd").faces(mesh)
			if faces.size() < 3: continue
			sh = PhysicsServer3D.concave_polygon_shape_create()
			PhysicsServer3D.shape_set_data(sh, { "faces": faces, "backface_collision": true })
			shapes[mesh] = sh
		for xf: Transform3D in xfs:
			if absf(xf.basis.determinant()) < 1e-6: continue
			if not body.is_valid() or per >= 128:
				body = PhysicsServer3D.body_create(); PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
				PhysicsServer3D.body_set_space(body, vspace); per = 0
			PhysicsServer3D.body_add_shape(body, sh, xf); per += 1; n += 1
	_vis_built = true
	print("[w350] visible surfaces: %d pieces, %d meshes" % [n, shapes.size()])

func _visible_floor(at: Vector3) -> bool:
	var ss := PhysicsServer3D.space_get_direct_state(vspace)
	for o in [Vector3.ZERO, Vector3(0.35, 0, 0), Vector3(-0.35, 0, 0), Vector3(0, 0, 0.35), Vector3(0, 0, -0.35)]:
		var q := PhysicsRayQueryParameters3D.create(at + o + Vector3(0, 0.4, 0), at + o - Vector3(0, 0.4, 0))
		q.hit_back_faces = true
		if not ss.intersect_ray(q).is_empty(): return true
	return false

## ---------- monkey ----------
func _hold(a: String, on: bool) -> void:
	if on and not Input.is_action_pressed(a): Input.action_press(a)
	elif not on and Input.is_action_pressed(a): Input.action_release(a)

func _release_all() -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right", "dash", "jump"]: _hold(a, false)

func _place(at: Vector3, yaw: float) -> void:
	_release_all()
	p.riding = false; p.swing_hook = null; p.velocity = Vector3.ZERO
	p.set("sliding", false)
	var far := p.global_position.distance_to(at) > 20.0
	p.global_position = at + Vector3(0, 0.05, 0); p.respawn_pos = at + Vector3(0, 0.05, 0)
	p.face_yaw = yaw; Game.cam.yaw = yaw
	if far and p.get("cam") and p.cam.has_method("snap"): p.cam.snap(p)     # (as respawn() does)
	if Game.combat: Game.combat.hull = Game.combat.max_hull

func _inside(m := -1) -> bool:
	var ss := p.get_world_3d().direct_space_state
	for up in [0.3, 1.0]:
		var q := PhysicsPointQueryParameters3D.new(); q.position = p.global_position + Vector3(0, up, 0)
		q.collision_mask = mask if m < 0 else m; q.exclude = [p.get_rid()]
		if not ss.intersect_point(q, 1).is_empty(): return true
	return false

func _probe(cands: Array) -> void:
	var ts := 4.0
	Engine.time_scale = ts
	Engine.physics_ticks_per_second = roundi(base_hz * ts)
	Engine.max_physics_steps_per_frame = maxi(8, ceili(ts * 6.0))
	var gdt := 1.0 / base_hz
	var perches: Array = cands.filter(func(c): return c.kind == "perch").map(func(c): return c.at)
	for ci in cands.size():
		var c: Dictionary = cands[ci]
		counts.cands += 1
		var at: Vector3 = c.at
		var st: Vector3 = c.start
		var res := { stuck = 0, inside = 0, invis = 0, perch = 0 }
		var where: Array = []
		for tr in trials:
			counts.runs += 1
			rng.seed = 35000 + ci * 31 + tr
			if c.get("reach", false):
				st = _ring_start(at, 35000 + ci * 31 + tr)
				if st == Vector3.INF: continue
			var to := at - st; to.y = 0
			var yaw0 := atan2(to.x, to.z) if to.length() > 0.2 else rng.randf() * TAU
			_place(st, yaw0)
			for i in 6:
				if not await _frame(): return
			# --wedge350-in-fill: a start inside a wedge350 filler counts (the fair "drop him into the old trap" check)
			if _inside(mask & ~(1 << 23) if args.has("--wedge350-in-fill") else -1):      # a start inside something (a thin collider the capsule test missed): not his doing
				if tr == 0: where.append("bad start")
				continue
			var t := 0.0; var hold_t := 0.0; var jump_t := 0.0
			var path: Array = []
			var ins_t := 0.0; var inv_t := 0.0
			var got := { inside = false, invis = false, perch = false }
			while t < secs:
				if not await _frame(): return
				t += gdt
				if Game.combat: Game.combat.hull = Game.combat.max_hull
				var pos := p.global_position
				path.append(pos)
				hold_t -= gdt
				if hold_t <= 0.0:
					hold_t = rng.randf_range(0.25, 1.0)
					var d := at - pos; d.y = 0
					var aim := atan2(d.x, d.z) if d.length() > 0.3 else rng.randf() * TAU   # climbcam370: forward is (sin yaw, cos yaw); this pointed away before
					Game.cam.yaw = aim + rng.randf_range(-0.9, 0.9) if t < secs * 0.6 else rng.randf() * TAU
					_hold("move_forward", rng.randf() < 0.9); _hold("move_left", rng.randf() < 0.15); _hold("move_right", rng.randf() < 0.15)
					var dash := rng.randf() < 0.18
					_hold("dash", false)
					if dash: Input.action_press("dash")          # held: a slide at the end of the dash
					elif rng.randf() < 0.05: _hold("move_back", true)
					else: _hold("move_back", false)
				jump_t -= gdt
				if jump_t <= 0.0:
					jump_t = rng.randf_range(0.2, 1.1)
					_hold("jump", false)
					if rng.randf() < 0.55: Input.action_press("jump")
				elif Input.is_action_pressed("jump") and rng.randf() < 0.05: Input.action_release("jump")
				# checks
				if c.get("reach", false) and not got.get("near", false) and Vector2(pos.x - at.x, pos.z - at.z).length() < 0.6 and absf(pos.y - at.y) < 0.7:
					got.near = true; res.near = int(res.get("near", 0)) + 1
				if t > 0.3 and _inside(): ins_t += gdt
				else: ins_t = 0.0
				if ins_t >= 0.2 and not got.inside:
					got.inside = true; res.inside += 1; where.append("INSIDE %s" % _s(pos))
				if p.is_on_floor():
					var h := _ray(pos + Vector3(0, 0.15, 0), pos - Vector3(0, 0.35, 0))
					if not h.is_empty() and not _visible_floor(h.position): inv_t += gdt
					else: inv_t = 0.0
					if inv_t >= 0.3 and not got.invis:
						got.invis = true; res.invis += 1
						where.append("INVIS %s on %s" % [_s(pos), _nm(h.get("collider"))])
					if not got.perch:
						for pc in perches:
							if Vector2(pc.x - pos.x, pc.z - pos.z).length() < 1.0 and absf(pc.y - pos.y) < 0.5:
								got.perch = true; res.perch += 1; where.append("PERCH %s" % _s(pos)); break
				else: inv_t = 0.0
				if pos.y < -24.0: break
			_release_all()
			# wedged? (moved < 0.6 m over the last 3 s) -> the escape test
			var n3 := int(3.0 / gdt)
			if path.size() > n3 and p.global_position.y > -20.0:
				var a0: Vector3 = path[path.size() - n3]
				var moved := 0.0
				for k in range(path.size() - n3, path.size()): moved = maxf(moved, Vector2(path[k].x - a0.x, path[k].z - a0.z).length() + maxf(0.0, path[k].y - a0.y))
				if moved < 0.6:
					var w: Vector3 = p.global_position
					if not await _escape(w):
						res.stuck += 1; where.append("STUCK %s%s" % [_s(w), _touch()])
		counts.stuck += 1 if res.stuck > 0 else 0
		counts.inside += 1 if res.inside > 0 else 0
		counts.invis += 1 if res.invis > 0 else 0
		counts.perch += 1 if res.perch > 0 else 0
		var bad: bool = res.stuck + res.inside + res.invis + res.perch > 0
		if bad or args.has("--wedge350-all") or (c.get("reach", false) and not args.has("--wedge350-asreach")):
			print("[w350] cand %s %s (start %s): stuck %d inside %d invis %d perch %d of %d%s | %s" % [c.kind, _s(at), _s(st), res.stuck, res.inside, res.invis, res.perch, trials,
				(" reached %d" % int(res.get("near", 0))) if c.get("reach", false) else "", "; ".join(where.slice(0, 4))])
		if bad: found.append({ kind = c.kind, at = at, res = res })
		if ci % 25 == 0: print("[w350] %d/%d candidates done" % [ci + 1, cands.size()])

## from `w`: 8 directions, 3 s each (run, jump at 0.15 s, double jump at 0.55 s, a dash at 1.2 s): out if any gets him
## 1.5 m away or 1 m up (a fall counts as out: that's the perch rule's business)
func _escape(w: Vector3) -> bool:
	var gdt := 1.0 / base_hz
	for i in 8:
		var yaw := TAU * i / 8.0
		_place(w - Vector3(0, 0.05, 0), yaw)
		for k in 3:
			if not await _frame(): return true
		p.global_position = w; p.velocity = Vector3.ZERO
		var t := 0.0
		_hold("move_forward", true)
		while t < 3.0:
			if not await _frame(): return true
			t += gdt
			Game.cam.yaw = yaw
			_hold("jump", (t > 0.15 and t < 0.4) or (t > 0.55 and t < 0.9) or (t > 1.6 and t < 1.9) or (t > 2.1 and t < 2.4))
			_hold("dash", t > 1.2 and t < 1.35)
			var q := p.global_position
			if Vector2(q.x - w.x, q.z - w.z).length() > 1.5 or q.y - w.y > 1.0 or q.y < w.y - 3.0:
				_release_all(); return true
		_release_all()
	return false

func _touch() -> String:
	var o: PackedStringArray = []
	for i in p.get_slide_collision_count():
		var c := p.get_slide_collision(i)
		o.append(_nm(c.get_collider()))
	return (" touching " + ", ".join(o)) if not o.is_empty() else ""

func _nm(n) -> String:
	if not (n is Node): return "?"
	var path := ""; var x: Node = n
	for k in 3:
		if x == null: break
		path = String(x.name) + ("/" + path if path != "" else ""); x = x.get_parent()
	if n is CollisionObject3D: path += " L%d" % (n as CollisionObject3D).collision_layer
	return path

func _s(v: Vector3) -> String:
	return "(%.1f, %.1f, %.1f)" % [v.x, v.y, v.z]

func _sum() -> void:
	print("[w350-sum] part %s fix %s: candidates %d, runs %d | spots stuck %d inside %d invisible-ledge %d death-perch %d" % [_arg("--wedge350-part", "0/1"),
		"off" if args.has("--no-wedge350") else "on", counts.cands, counts.runs, counts.stuck, counts.inside, counts.invis, counts.perch])

## dev: every drawn thing whose box holds `at` (+-0.5 m), and the collider under it
func _what(at: Vector3) -> void:
	var st: Array = [Game.main]
	while not st.is_empty():
		var nd: Node = st.pop_back()
		for c in nd.get_children(): st.append(c)
		if not (nd is GeometryInstance3D): continue
		var g := nd as GeometryInstance3D
		if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and (g as MultiMeshInstance3D).multimesh.mesh:
			var mm := (g as MultiMeshInstance3D).multimesh
			var la := mm.mesh.get_aabb()
			var xs: Array = []
			if g.has_meta("xfs"): xs = g.get_meta("xfs")
			elif g.has_meta("xforms"): xs = g.get_meta("xforms")
			else:
				for i in mm.instance_count: xs.append(mm.get_instance_transform(i))
			for xf in xs:
				if (g.global_transform * (xf as Transform3D) * la).grow(2.5).has_point(at) and absf((g.global_transform * (xf as Transform3D) * la).position.y - at.y) < 1.0 and (g.global_transform * (xf as Transform3D) * la).size.y < 0.3:
					print("[w350] what MMI %s n %d meta %s inst-aabb %s" % [_nm(g), mm.instance_count, g.get_meta_list(), g.global_transform * (xf as Transform3D) * la])
			continue
		var ab := g.global_transform * g.get_aabb()
		if g is MultiMeshInstance3D: ab = g.global_transform * (g as MultiMeshInstance3D).multimesh.get_aabb() if (g as MultiMeshInstance3D).multimesh else ab
		if ab.grow(0.6).has_point(at) and not String(g.name).begins_with("FarLayer"):
			print("[w350] what %s %s vis %s cast %d aabb %s meta %s" % [g.get_class(), _nm(g), g.is_visible_in_tree(), g.cast_shadow, ab, g.get_meta_list()])
	var h := _ray(at + Vector3(0, 0.5, 0), at - Vector3(0, 0.5, 0))
	print("[w350] collider ", _nm(h.get("collider")) if not h.is_empty() else "none", " at ", h.get("position"))
	if not h.is_empty():
		var co: CollisionObject3D = h.collider
		var sh := co.shape_owner_get_owner(co.shape_find_owner(h.shape))
		if sh is CollisionShape3D: print("[w350] shape ", (sh as CollisionShape3D).shape, " ", (sh as CollisionShape3D).shape.get("size"), " at ", (sh as CollisionShape3D).global_transform.origin)

## open floor 4.5-7 m from `at` at about its height (1.5 m), with room for him and nothing inside: a random side per seed
func _ring_start(at: Vector3, sd: int) -> Vector3:
	var r := RandomNumberGenerator.new(); r.seed = sd
	for k in 40:
		var a := r.randf() * TAU; var d := r.randf_range(4.5, 7.0)
		var q := at + Vector3(cos(a) * d, 0, sin(a) * d)
		for f in _floors(q.x, q.z, at.y + 2.0, at.y - 1.5):
			if _fits(f):
				_place(f, 0.0)
				if not _inside(): return f
	return Vector3.INF
