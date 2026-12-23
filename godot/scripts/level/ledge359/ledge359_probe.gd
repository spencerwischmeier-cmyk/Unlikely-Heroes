extends Node
var _nan_said := false
## ledge359 probe (dev). Headless: --no-title --no-cutscenes --no-bots --no-capture.
##   `--ledge359-scan[=out]`  every edge in level 1 that Vesk could jump up to: a floor (the top) with a lower floor 0.25-3.4 m
##        below it just past its rim, Vesk room on both. One per 1.5 m cell, facing and height band. Each edge is described:
##        who (the collider of its top), moving (AnimatableBody / scripted mover), kw (rail / sign / foliage / cloth / roof
##        ...), thick (how far the top goes on, 0.3-1.0 m), ny (top normal), vis (visible top within 0.12 m of the collider top).
##        Written to out (default /tmp/l359_edges.txt).
##   `--ledge359-probe=<file> [--ledge359-part=i/n] [--ledge359-trials=6]` per edge: Vesk on the lower floor, `trials`
##        human approaches in turn (foot jump + double jump, run-up, dash jump, tap, walk/dash in, late double jump; stick
##        held at the edge with some aim error), and logs per try:
##          ok      stood on the top
##          catches LEDGE (player._ledge_assist pop) / STEP (step up or open237 step catch lift) / VAULT / POP (any other
##                  air lift), each with the lip it used (described as above, so a catch on a rail, sign, foliage, a moving
##                  deck, a thin edge, a sloped top or an invisible top shows up)
##          inside  his body inside a solid within 0.6 s after a catch (popped into / through geometry)
##          cam     the camera's biggest one-tick jump (beyond Vesk's own move) within 0.5 s after a catch
##          reach   at the face in the air with the lip 0.2-0.85 m over his feet (the assist's window) and the assist's
##                  first failing check there (ledge252.why) when no catch came
##        "[l359] edge ..." per edge and "[l359-sum]" per part.
## `--no-ledge359` runs it with the fix off (paired runs).
const L252 := preload("res://scripts/level/ledge252/ledge252.gd")
const KW := ["rail", "sign", "leaf", "foliage", "plant", "tree", "bush", "flag", "awning", "cloth", "lamp", "fence", "guard", "rope", "pipe", "cable", "banner", "umbrella", "canopy", "roof", "hook", "pole", "post"]
var args := OS.get_cmdline_user_args()
var mask := 1
var vspace: RID
var p: CharacterBody3D
var rng := RandomNumberGenerator.new()
var base_hz := int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second", 120))
var trials := 6
var tot := { edges = 0, tries = 0, ok = 0, ledge = 0, step = 0, vault = 0, pop = 0, bad_catch = 0, inside = 0, cam = 0, reach_miss = 0 }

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
	print("[l359] fix %s" % ("off" if args.has("--no-ledge359") else "on"))
	_build_visual()
	if not args.has("--ledge359-render"): RenderingServer.render_loop_enabled = false   # (under xvfb: the real renderer only for the mesh data)
	var sc := _arg("--ledge359-scan", "/tmp/l359_edges.txt")
	if sc != "\u0000":
		_scan(sc); get_tree().quit(); return
	var vv := _arg("--ledge359-vis")
	if vv != "\u0000":
		for sp in vv.split(";"):
			var v := sp.split_floats(",")
			var at := Vector3(v[0], v[1], v[2])
			var ss := PhysicsServer3D.space_get_direct_state(vspace)
			var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 8, 0), at - Vector3(0, 8, 0)); q.hit_back_faces = true
			print("[l359] vis down at %s: %s / collider %s" % [_s(at), ss.intersect_ray(q).get("position"), _ray(at + Vector3(0, 8, 0), at - Vector3(0, 8, 0), 1).get("position")])
			var stk: Array = [Game.main]
			while not stk.is_empty():
				var nd: Node = stk.pop_back()
				for c in nd.get_children(): stk.append(c)
				if nd is VisualInstance3D and (nd as VisualInstance3D).get_aabb().size.length() < 600.0:
					var ab: AABB = (nd as Node3D).global_transform * (nd as VisualInstance3D).get_aabb()
					if ab.grow(0.3).has_point(at): print("[l359]   near %s %s vis=%s aabb=%s meta=%s" % [nd.get_class(), _nm(nd), (nd as Node3D).is_visible_in_tree(), ab, nd.get_meta_list()])
		get_tree().quit(); return
	var wy := _arg("--ledge359-why")
	if wy != "\u0000":
		var L3 = load("res://scripts/level/ledge359/ledge359.gd")
		for sp in wy.split(";"):
			var v := sp.split_floats(",")
			var at := Vector3(v[0], v[1], v[2]); var into := Vector3(sin(v[3]), 0, cos(v[3]))
			var h := _ray(at + Vector3(0, 0.6, 0), at - Vector3(0, 0.6, 0), 1)
			var holder: Node = h.collider.get_parent() if not h.is_empty() else null
			var files := []
			if holder:
				for c in holder.get_children():
					files.append("%s:%s%s" % [c.name, c.get_class(), (":" + c.scene_file_path) if c.scene_file_path != "" else ""])
					if c is MeshInstance3D and (c as MeshInstance3D).mesh: files.append(" mesh " + (c as MeshInstance3D).mesh.resource_path + " " + (c as MeshInstance3D).mesh.get_class())
				files.append(" parent " + _nm(holder.get_parent()) + " meta " + str(holder.get_meta_list()))
			print("[l359] why %s: %s (hit %s on %s, files %s)" % [_s(at), L3.why(p, into, h), h.get("position"), _nm(h.get("collider")), files])
		get_tree().quit(); return
	var shs := _arg("--ledge359-still")
	if shs != "\u0000":
		await _stills(shs); get_tree().quit(); return
	var f := _arg("--ledge359-probe", "/tmp/l359_edges.txt")
	var fa := FileAccess.open(f, FileAccess.READ)
	if fa == null: print("[l359] no edge file ", f); get_tree().quit(); return
	var pa := _arg("--ledge359-part")
	var part := (pa if pa != "\u0000" else "0/1").split("/")
	var pi := int(part[0]); var pn := maxi(1, int(part[1]))
	var tr := _arg("--ledge359-trials")
	if tr != "\u0000": trials = int(tr)
	var edges: Array = []
	var i := 0
	while not fa.eof_reached():
		var ln := fa.get_line().strip_edges()
		if ln == "" or ln.begins_with("#"): continue
		if i % pn == pi: edges.append(ln)
		i += 1
	await _probe(edges)
	print("[l359-sum] part %s fix %s: %s" % [pa, "off" if args.has("--no-ledge359") else "on", tot])
	_release_all()
	Engine.time_scale = 1.0
	get_tree().quit()

## ---------- geometry helpers ----------
func _ray(a: Vector3, b: Vector3, m := -1) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b); q.collision_mask = mask if m < 0 else m
	if p: q.exclude = [p.get_rid()]
	return p.get_world_3d().direct_space_state.intersect_ray(q)

func _fits(at: Vector3) -> bool:
	if p.test_move(Transform3D(Basis(), at + Vector3(0, 0.06, 0)), Vector3(0, 0.02, 0)): return false
	return not _solid(at) and not _overlaps(at)

## s694: his whole body (3 cm in from the skin) at a spot: a gap filler reached into the side of it where the points above
## see nothing, and he was set down stuck in it
var _cap: CapsuleShape3D
var _cap_y := 0.0
func _overlaps(at: Vector3) -> bool:
	if _cap == null:
		for c in p.get_children():
			if c is CollisionShape3D and (c as CollisionShape3D).shape is CapsuleShape3D:
				_cap = (c as CollisionShape3D).shape.duplicate(); _cap_y = (c as CollisionShape3D).position.y
				_cap.radius -= 0.03; _cap.height -= 0.06
				break
		if _cap == null: return false
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = _cap; q.collision_mask = p.collision_mask; q.exclude = [p.get_rid()]
	q.transform = Transform3D(Basis(), at + Vector3(0, _cap_y + 0.06, 0))
	return not p.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

## move497: test_move says "free" for a spot deep inside a solid box (and the floor rays pass through it from inside), so
## Vesk was set down inside the Market Terrace stalls and shoved 0.45 m out when he moved. Points in his body tell.
func _solid(at: Vector3) -> bool:
	var ss := p.get_world_3d().direct_space_state
	for up in [0.3, 1.0, 1.5]:
		var q := PhysicsPointQueryParameters3D.new(); q.position = at + Vector3(0, up, 0)
		q.collision_mask = mask; q.exclude = [p.get_rid()]
		if not ss.intersect_point(q, 1).is_empty(): return true
	return false

func _floors(x: float, z: float, top: float, bottom: float) -> Array:
	var out: Array = []
	var y := top
	for k in 10:
		var h := _ray(Vector3(x, y, z), Vector3(x, bottom, z), 1)
		if h.is_empty(): break
		if (h.normal as Vector3).y >= 0.7: out.append(h.position)
		y = h.position.y - 0.05
	return out

func _nm(n) -> String:
	if not (n is Node) or not is_instance_valid(n): return "?"
	var s := String(n.name)
	var pp: Node = n.get_parent()
	if pp: s = String(pp.name) + "/" + s
	if pp and pp.get_parent(): s = String(pp.get_parent().name) + "/" + s
	return s

func _s(v: Vector3) -> String:
	return "(%.1f,%.1f,%.1f)" % [v.x, v.y, v.z]

## Describes the lip at `top` (a point on a top surface) seen from `into` (the way onto the top): what it is, how deep the
## top is through that point (back to its rim + on ahead, up to 1 m each way), its normal and whether a visible surface is there.
func lipinfo(top: Vector3, into: Vector3) -> Dictionary:
	var d := { who = "?", moving = false, kw = "", thick = 0.0, ny = 1.0, vis = true, vdy = 0.0, path = "" }
	var h := _ray(top + Vector3(0, 0.3, 0), top - Vector3(0, 0.3, 0), 1)
	if h.is_empty(): d.who = "none"; d.vis = false; return d
	var co = h.collider
	d.who = _nm(co); d.ny = (h.normal as Vector3).y
	var y0: float = (h.position as Vector3).y
	var path := ""
	var nd: Node = co
	for k in 3:
		if nd == null or nd == Game.level or nd == Game.main: break
		path += String(nd.name).to_lower() + "/"
		for m in nd.get_meta_list(): path += String(m).to_lower() + "/"
		if nd is AnimatableBody3D: d.moving = true
		nd = nd.get_parent()
	d.path = path
	var kws: Array = []
	for k in KW:
		if path.contains(k): kws.append(k)
	d.kw = ",".join(kws)
	var th := 0.0
	for sgn in [1.0, -1.0]:
		var r := 0.1
		while r <= 1.0:
			var q: Vector3 = top + into * r * sgn
			var g := _ray(q + Vector3(0, 0.3, 0), q - Vector3(0, 0.3, 0), 1)
			if g.is_empty() or absf((g.position as Vector3).y - y0) > 0.12: break
			th += 0.1; r += 0.1
	d.thick = th + 0.05
	var ss := PhysicsServer3D.space_get_direct_state(vspace)
	var best := 9.0
	for o in [0.0, 0.15, -0.15]:
		var a: Vector3 = top + into * float(o)
		var q := PhysicsRayQueryParameters3D.create(a + Vector3(0, 0.6, 0), a - Vector3(0, 0.6, 0)); q.hit_back_faces = true
		var v := ss.intersect_ray(q)
		if not v.is_empty(): best = minf(best, absf((v.position as Vector3).y - y0))
	d.vdy = best; d.vis = best <= 0.12
	return d

## does this lip look like something you'd climb onto? ("" = yes, else why not)
func looks_bad(d: Dictionary) -> String:
	var r: Array = []
	if d.moving: r.append("moving")
	if d.kw != "": r.append("kw:" + d.kw)
	if d.thick < 0.3: r.append("thin%.2f" % d.thick)
	if d.ny < 0.9: r.append("slope%.2f" % d.ny)
	if not d.vis and args.has("--ledge359-visbad"): r.append("invis%.2f" % d.vdy)   # (headless can't read imported meshes: info only)
	return " ".join(r)

func _dstr(d: Dictionary) -> String:
	return "path=%s who=%s mv=%d kw=%s thick=%.2f ny=%.2f vis=%d vdy=%.2f" % [String(d.get("path", "")).replace(" ", "_"), String(d.who).replace(" ", "_"), int(d.moving), d.kw if d.kw != "" else "-", d.thick, d.ny, int(d.vis), d.vdy]

## ---------- scan ----------
func _scan(out: String) -> void:
	var t0 := Time.get_ticks_msec()
	var bx := Rect2(-140, -210, 300, 380)
	var br := _arg("--ledge359-box")
	if br != "\u0000":
		var v := br.split_floats(","); bx = Rect2(v[0], v[1], v[2], v[3])
	var cells := {}
	var n_fl := 0
	var x := bx.position.x
	while x < bx.end.x:
		var z := bx.position.y
		while z < bx.end.y:
			for fp in _floors(x + 0.25, z + 0.25, 70.0, -30.0):
				n_fl += 1
				_edges_at(fp, cells)
			z += 0.5
		x += 0.5
	var lines: PackedStringArray = []
	var bad := 0
	for k in cells:
		var e: Dictionary = cells[k]
		var lb := looks_bad(e.d)
		if lb != "": bad += 1
		lines.append("%.2f,%.2f,%.2f %.3f,%.3f %.2f,%.2f,%.2f %.2f %s %s" % [e.lip.x, e.lip.y, e.lip.z, e.into.x, e.into.z, e.low.x, e.low.y, e.low.z, e.h, _dstr(e.d), ("bad=" + lb.replace(" ", "|")) if lb != "" else "bad=-"])
	lines.sort()
	if _arg("--ledge359-fillers") != "\u0000": lines = _near_fillers(lines)
	var fa := FileAccess.open(out, FileAccess.WRITE)
	fa.store_string("\n".join(lines) + "\n"); fa.close()
	print("[l359] scan: %d floor points, %d edges (%d look ungrabbable) in %.1f s -> %s" % [n_fl, lines.size(), bad, (Time.get_ticks_msec() - t0) / 1000.0, out])

func _edges_at(f: Vector3, cells: Dictionary) -> void:
	var up := _ray(f + Vector3(0, 0.05, 0), f + Vector3(0, 1.8, 0), 1)
	if not up.is_empty(): return
	for i in 8:
		var a := TAU * i / 8.0
		var d := Vector3(cos(a), 0, sin(a))
		var q := f + d * 0.5
		# the first thing under q from just over the top: a lower floor 0.25-3.4 m down = an edge between
		var h := _ray(q + Vector3(0, 0.3, 0), q - Vector3(0, 3.6, 0), 1)
		if h.is_empty() or (h.normal as Vector3).y < 0.7: continue
		var low: Vector3 = h.position
		var dh := f.y - low.y
		if dh < 0.25 or dh > 3.4: continue
		# the face: a level ray from the low side back toward the top, a little under the lip
		var fy := f.y - minf(0.15, dh * 0.5)
		var face := _ray(Vector3(q.x, fy, q.z) + d * 0.6, Vector3(f.x, fy, f.z), 1)
		if face.is_empty(): continue
		var fn: Vector3 = face.normal; fn.y = 0
		if fn.length() < 0.5: continue
		var into := -fn.normalized()
		var lip := Vector3(face.position.x, f.y, face.position.z) + into * 0.05
		# floor under the lip at the top's height (not a face of something else)
		var top := _ray(lip + Vector3(0, 0.25, 0) + into * 0.1, lip - Vector3(0, 0.25, 0) + into * 0.1, 1)
		if top.is_empty() or absf((top.position as Vector3).y - f.y) > 0.1: continue
		# Vesk room on the low side, 0.6 m out from the face
		var stand := Vector3(face.position.x, low.y, face.position.z) - into * 0.6
		var sf := _ray(stand + Vector3(0, 0.3, 0), stand - Vector3(0, 0.4, 0), 1)
		if sf.is_empty(): continue
		stand = sf.position
		if not _fits(stand): continue
		var ang := int(round(atan2(into.x, into.z) / (TAU / 8.0))) % 8
		var key := "%d,%d,%d,%d,%d" % [floori(lip.x / 1.5), floori(lip.z / 1.5), floori(lip.y / 1.0), ang, int(dh / 0.6)]
		if cells.has(key): continue
		cells[key] = { lip = lip, into = into, low = stand, h = dh, d = lipinfo(lip + into * 0.1, into) }

## s694: `--ledge359-scan=<out> --ledge359-fillers[=n]` keeps only the edges with one of the invisible gap fillers (snag320,
## stuck497) within 1.5 m of the lip (measured flat; =n: the n nearest grabbable ones of each filler), and prints every filler
## with how many edges it has. The probe then says how many tries met a filler in the air ("fillair"), and "each" gives every try: L/R start (stand point / run-up), + stood on top (# on a filler's top),
## o got over the top but came down past it, - never got up there; f met a filler in the air.
func _near_fillers(lines: PackedStringArray) -> PackedStringArray:
	var F := preload("res://scripts/level/snag320/snag320.gd")
	var fl: Array = []      # [footprint, bottom, top, edges, name, [distance, edge]]
	for b in F.bodies:
		if not is_instance_valid(b): continue
		for cs in b.get_children():
			if not (cs is CollisionShape3D): continue
			var pts := PackedVector2Array(); var y0 := INF; var y1 := -INF
			for q in ((cs as CollisionShape3D).shape as ConvexPolygonShape3D).points:
				var w: Vector3 = (cs as CollisionShape3D).global_transform * q
				pts.append(Vector2(w.x, w.z)); y0 = minf(y0, w.y); y1 = maxf(y1, w.y)
			fl.append([Geometry2D.convex_hull(pts), y0, y1, 0, String(b.name), []])
	var out: PackedStringArray = []
	for ln in lines:
		var s := ln.split(" "); var lv := s[0].split_floats(","); var wv := s[2].split_floats(",")
		var at := Vector2(lv[0], lv[2]); var hit := false
		for f in fl:
			if float(f[2]) < wv[1] + 0.3 or float(f[1]) > lv[1] + 1.5: continue
			var h: PackedVector2Array = f[0]
			var d := 0.0 if Geometry2D.is_point_in_polygon(at, h) else INF
			for i in h.size() - 1:
				d = minf(d, at.distance_to(Geometry2D.get_closest_point_to_segment(at, h[i], h[i + 1])))
			if d <= 1.5:
				hit = true; f[3] += 1
				if ln.contains("bad=-"): f[5].append([d, ln])
		if hit: out.append(ln)
	var nn := _arg("--ledge359-fillers")
	if int(nn) > 0:      # only the nearest few edges of each filler
		var pick := {}
		for f in fl:
			f[5].sort()
			for e in (f[5] as Array).slice(0, int(nn)): pick[e[1]] = true
		out = PackedStringArray(pick.keys()); out.sort()
	var used := 0
	for f in fl:
		if f[3] > 0: used += 1
		var c := Vector2.ZERO
		for q in f[0]: c += q / float((f[0] as PackedVector2Array).size())
		print("[l359] filler %s at (%.1f,%.1f,%.1f) high %.1f edges %d" % [f[4], c.x, f[1], c.y, f[2] - f[1], f[3]])
	print("[l359] fillers: %d, %d of them within 1.5 m of an edge; %d of %d edges kept" % [fl.size(), used, out.size(), lines.size()])
	return out

## ---------- visible surfaces ----------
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
	print("[l359] visible surfaces: %d pieces, %d meshes" % [n, shapes.size()])

## ---------- walker ----------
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
	if far and p.get("cam") and p.cam.has_method("snap"): p.cam.snap(p)
	if Game.combat: Game.combat.hull = Game.combat.max_hull
	p.air_hs = 0.0; p.land_hs = 0.0; p.land_age = 9.4; p.since_dash = 9.4; p.coyote = 0.0; p.jumps = 0
	p.jump_cut = false; p.jump_buf = -0.4; p.ledge_used = false; p.ledge_t = 0.0

func _inside() -> bool:
	return _solid(p.global_position)

const MODES := ["foot", "run", "dash", "tap", "walk", "late", "dashin"]

## the press plan for a mode: [[t, action, down], ...] and the start distance back from the face
func _plan(mode: String, h: float) -> Array:
	var dj := rng.randf_range(0.22, 0.5)
	match mode:
		"foot": return [1.0, [[0.0, "move_forward", true], [0.05, "jump", true], [0.3, "jump", false], [dj, "jump", true], [dj + 0.3, "jump", false]]]
		"run": return [3.0, [[0.0, "move_forward", true], [0.22, "jump", true], [0.5, "jump", false], [0.22 + dj, "jump", true], [0.6 + dj, "jump", false]]]
		"dash": return [3.6, [[0.0, "move_forward", true], [0.05, "dash", true], [0.15, "dash", false], [0.25, "jump", true], [0.5, "jump", false], [0.25 + dj, "jump", true], [0.6 + dj, "jump", false]]]
		"tap": return [1.0, [[0.0, "move_forward", true], [0.08, "jump", true], [0.17, "jump", false]]]
		"walk": return [2.0, [[0.0, "move_forward", true]]]
		"late": return [1.4, [[0.0, "move_forward", true], [0.05, "jump", true], [0.35, "jump", false], [0.58, "jump", true], [0.9, "jump", false]]]
		"dashin": return [3.0, [[0.0, "move_forward", true], [0.08, "dash", true], [0.5, "dash", false]]]
	return [1.0, []]

## `--ledge359-ends` prints where each try ended.
## s722: what he stands on is a gap filler's flat top beside the ledge, not the ledge
func _on_filler() -> bool:
	for i in p.get_slide_collision_count():
		var c := p.get_slide_collision(i); var o := c.get_collider() as CollisionObject3D
		if o != null and c.get_normal().y > 0.7: return o.collision_layer == 1 << 23
	return false

func _cam() -> Camera3D:
	return get_viewport().get_camera_3d()

## s694: `--ledge359-lite` stops every script of the level but Vesk's and the camera's, for long lists (moving decks stand still)
func _lite() -> void:
	var keep := [p, Game.cam, self]
	var n := 0; var st: Array = [Game.main]
	while not st.is_empty():
		var nd: Node = st.pop_back()
		if nd in keep: continue
		st.append_array(nd.get_children())
		if nd == Game.main or nd.get_script() == null and not (nd is AnimationPlayer or nd is AnimationMixer or nd is GPUParticles3D or nd is CPUParticles3D): continue
		if nd is AnimationMixer: (nd as AnimationMixer).active = false
		nd.set_process(false); nd.set_physics_process(false); n += 1
	print("[l359] lite: %d nodes stopped" % n)

func _probe(edges: Array) -> void:
	if args.has("--ledge359-lite"): _lite()
	var ts := 4.0
	Engine.time_scale = ts
	Engine.physics_ticks_per_second = roundi(base_hz * ts)
	Engine.max_physics_steps_per_frame = maxi(8, ceili(ts * 6.0))
	var gdt := 1.0 / base_hz
	for ei in edges.size():
		var s: PackedStringArray = (edges[ei] as String).split(" ")
		var lv := s[0].split_floats(","); var iv := s[1].split_floats(","); var wv := s[2].split_floats(",")
		var lip := Vector3(lv[0], lv[1], lv[2]); var into := Vector3(iv[0], 0, iv[1]).normalized(); var low := Vector3(wv[0], wv[1], wv[2])
		var h := float(s[3])
		var ebad := (edges[ei] as String).get_slice("bad=", 1)
		if _solid(low) or _overlaps(low):      # move497: an edge list from before the _fits fix can hold a stand point inside a solid
			print("[l359] edge (%.1f,%.1f,%.1f) skipped: its stand point is inside something solid" % [lip.x, lip.y, lip.z]); continue
		tot.edges += 1
		var res := { ok = 0, ledge = 0, step = 0, vault = 0, pop = 0, bad_catch = 0, inside = 0, cam = 0.0, reach = 0, reach_miss = 0 }
		var notes: Array = []
		var whys := {}
		var sd := absi(hash(s[0] + s[1])) % 100000      # (by the edge, not its place in the list: two lists give the same tries)
		var each := ""
		for tr in trials:
			tot.tries += 1
			rng.seed = 35900 + sd * 37 + tr
			var mode: String = MODES[(sd + tr) % MODES.size()]
			var pl: Array = _plan(mode, h)
			var back: float = pl[0]
			var steps: Array = pl[1]
			var err := rng.randf_range(-0.35, 0.35) if tr % 2 == 1 else 0.0
			# start: back from the face on the low side (open floor), else the scanned stand point
			var st := low - into * (back - 0.6)
			var sf := _ray(st + Vector3(0, 0.6, 0), st - Vector3(0, 0.8, 0), 1)
			st = sf.position if not sf.is_empty() and absf((sf.position as Vector3).y - low.y) < 0.3 and _fits(sf.position) else low
			each += "R" if st != low else "L"
			var ok0: int = res.ok
			var yaw := atan2(into.x, into.z) + err
			_place(st, yaw)
			for k in 8:
				if not await _frame(): return
				p.velocity.x = 0.0; p.velocity.z = 0.0; Game.cam.yaw = yaw
			p.jumps = 0; p.coyote = 0.0; p.ledge_used = false
			var t := 0.0; var si := 0
			var lt_prev: float = p.ledge_t; var vn_prev: int = p.vault_n
			var prev: Vector3 = p.global_position; var vy_prev: float = p.velocity.y
			var cam_prev := _cam().global_position if _cam() else Vector3.ZERO
			var since_catch := 9.0; var ins_t := 0.0
			var since_crest := 9.0; var cam_try := 0.0
			var reach_t := false; var caught := false; var fill_t := false; var over_t := false; var on_fill := false
			var fwd_off := false
			var jp_prev := false; var last_press := -9.0
			while t < 2.6:
				while si < steps.size() and t >= steps[si][0]:
					if steps[si][2]:
						if not (fwd_off and steps[si][1] == "move_forward"): Input.action_press(steps[si][1])
					else: Input.action_release(steps[si][1])
					si += 1
				if Input.is_action_pressed("jump") and not jp_prev: last_press = t
				jp_prev = Input.is_action_pressed("jump")
				if not await _frame(): return
				t += gdt
				Game.cam.yaw = yaw
				if not fill_t and not p.grounded:
					for k in p.get_slide_collision_count():
						var fo := p.get_slide_collision(k).get_collider() as CollisionObject3D
						if fo != null and fo.collision_layer == 1 << 23: fill_t = true
				if Game.combat: Game.combat.hull = Game.combat.max_hull
				var gp: Vector3 = p.global_position
				var kind := ""
				if p.ledge_t > lt_prev + 0.01: kind = "LEDGE" if p.ledge_dir.length() < 1.5 else "HOP"   # (rails31's rail-top hop borrows the ledge push)
				elif int(p.vault_n) > vn_prev: kind = "VAULT"
				elif p.grounded and gp.y - prev.y > 0.05 and vy_prev <= 0.5 and (gp - prev).length() < 1.0: kind = "STEP"
				elif not p.grounded and p.velocity.y - vy_prev > 2.5 and t - last_press > 0.25 and p.velocity.y > 1.0 and not p.riding and float(p.cam_hold) < 0.45: kind = "POP"   # (not a wall kick / rail catch: they set cam_hold)
				if kind == "POP" and args.has("--ledge359-dbg"): print("   dbgpop t=%.2f vy %.2f->%.2f jumps=%d gr=%s prevgr? lastpress=%.2f pos=%s cam_hold=%.2f jet=%s" % [t, vy_prev, p.velocity.y, p.jumps, p.grounded, last_press, gp, p.cam_hold, p.get("jet_t")])
				lt_prev = p.ledge_t; vn_prev = p.vault_n
				if kind != "":
					# the lip this catch used
					var lp := gp
					var dir := into
					if kind == "LEDGE" and p.ledge_dir.length() > 0.5: dir = (p.ledge_dir * Vector3(1, 0, 1)).normalized()
					if kind == "VAULT":
						# the vaulted thing: the highest top along the vault path
						var vd: Vector3 = (p.vault_to - p.vault_from); vd.y = 0; dir = vd.normalized()
						var bt := -INF
						for k in 12:
							var q: Vector3 = p.vault_from.lerp(p.vault_to, (k + 0.5) / 12.0)
							var g := _ray(Vector3(q.x, p.vault_from.y + 2.5, q.z), Vector3(q.x, p.vault_from.y - 0.5, q.z), 1)
							if not g.is_empty() and (g.position as Vector3).y > bt: bt = g.position.y; lp = g.position
					elif kind == "STEP": lp = gp
					else:
						# as the assist looks: 0.62 m in from where he was, down from LEDGE_MAX + 0.15 over his feet
						for base in [prev, gp, prev - dir * 0.1]:
							var top: Vector3 = base + dir * 0.62 + Vector3(0, L252.LEDGE_MAX + 0.15, 0)
							var hh := _ray(top, top - Vector3(0, L252.LEDGE_MAX + 0.8, 0), 1)
							if not hh.is_empty(): lp = hh.position; break
					var d := lipinfo(lp, dir)
					if kind == "POP" and notes.size() < 6: notes.append("POP(%s) at %s" % [mode, _s(gp)])
					elif kind != "HOP" and d.who == "none" and notes.size() < 6: notes.append("%s(%s) at %s nolip" % [kind, mode, _s(lp)])
					if args.has("--ledge359-dbg"): print("   dbg %s prev=%s lp=%s dir=%s raw=%s" % [kind, prev, lp, dir, _ray(lp + Vector3(0, 0.3, 0), lp - Vector3(0, 0.3, 0), 1)])
					var lb := looks_bad(d)
					if kind == "HOP":
						res.hop = int(res.get("hop", 0)) + 1; kind = ""
					match kind:
						"": pass
						"LEDGE": res.ledge += 1
						"STEP": res.step += 1
						"VAULT": res.vault += 1
						_: res.pop += 1
					if d.who == "none" or kind == "" or kind == "POP": pass
					elif lb != "" and kind != "STEP" or (kind == "STEP" and (d.moving or d.kw.contains("rail") or not d.vis)):
						res.bad_catch += 1
						if notes.size() < 6: notes.append("%s(%s) at %s %s [%s]" % [kind, mode, _s(lp), lb, _dstr(d)])
					if kind != "" and kind != "POP": caught = true; since_catch = 0.0
				since_catch += gdt
				# after a catch: inside geometry / camera snap
				if since_catch < 0.6:
					if _inside(): ins_t += gdt
					else: ins_t = 0.0
					if ins_t >= 0.05:
						res.inside += 1; ins_t = -99.0
						if notes.size() < 6: notes.append("INSIDE(%s) %s" % [mode, _s(gp)])
				var c := _cam()
				if args.has("--ledge359-nan") and not _nan_said and (not Game.cam.global_position.is_finite() or not p.global_position.is_finite() or (c and not c.global_position.is_finite()) or not is_finite(float(Game.cam.get("cam_y")))):
					_nan_said = true; print("[l359] NAN t=%.2f mode=%s vesk=%s v=%s piv=%s camy=%s boom=%s lt=%s" % [t, mode, p.global_position, p.velocity, Game.cam.global_position, Game.cam.get("cam_y"), Game.cam.get("_boom_len"), p.ledge_t])
				if since_crest > 8.0 and gp.y > lip.y - 0.3 and Vector2(gp.x - lip.x, gp.z - lip.z).length() < 1.5: since_crest = 0.0
				since_crest += gdt
				if c:
					var cp := c.global_position
					if since_crest < 0.5: cam_try = maxf(cam_try, ((cp - cam_prev) - (gp - prev)).length())
					if since_catch < 0.5:
						var jump_d: float = ((cp - cam_prev) - (gp - prev)).length()
						res.cam = maxf(res.cam, jump_d)
						if args.has("--ledge359-dbg"): print("   dbgcam pitch=%.1f lt=%.2f g=%s camy=%.2f piv=%s" % [rad_to_deg(Game.cam.pitch_node.rotation.x), p.ledge_t, p.grounded, float(Game.cam.get("cam_y")), Game.cam.global_position], " boom=%.2f" % float(Game.cam.get("_boom_len")), " lens=", c.global_position, "  t=%.2f jump %.2f cam %s -> %s vesk %s" % [t, jump_d, cam_prev, cp, gp])
					cam_prev = cp
				if args.has("--ledge359-trace") and not p.grounded:
					print("      t=%.2f %s p=%s v=%s wall=%s j=%d why=%s lt=%.2f" % [t, mode, _s(gp), p.velocity.snapped(Vector3.ONE * 0.1), p.is_on_wall(), p.jumps, L252.why(p, p.wish_dir()), p.ledge_t])
				# reach window: in the air at this edge's face, lip 0.2-0.85 over his feet
				if not p.grounded and p.is_on_wall() and p.jumps >= 2:
					var lipdy := lip.y - gp.y
					var flat := Vector2(gp.x - lip.x, gp.z - lip.z)
					if lipdy >= 0.2 and lipdy <= L252.LEDGE_MAX and flat.length() < 1.2:
						reach_t = true
						if p.ledge_t <= 0.0:
							var w := L252.why(p, p.wish_dir())
							if w != "" and w != "used": whys[w] = int(whys.get(w, 0)) + 1
				# over the top at its height or more, though he may fly on past it: the climb itself is open
				if not over_t and gp.y > lip.y - 0.05 and Vector2(gp.x - lip.x, gp.z - lip.z).length() < 2.5:
					var uh := _ray(gp + Vector3(0, 0.2, 0), Vector3(gp.x, lip.y - 0.3, gp.z), 1)
					if not uh.is_empty() and absf((uh.position as Vector3).y - lip.y) < 0.12: over_t = true
				# on top: stop pushing (as a player would)
				var on_top := gp.y > lip.y - 0.25 and (gp - lip).dot(into) > -0.1
				if on_top and not fwd_off and t > 0.2:
					fwd_off = true; Input.action_release("move_forward"); Input.action_release("dash")
				if p.grounded and absf(gp.y - lip.y) < 0.3 and (gp - lip).dot(into) > -0.1 and Vector2(gp.x - lip.x, gp.z - lip.z).length() < 2.5:
					res.ok += 1; on_fill = _on_filler(); break
				prev = gp; vy_prev = p.velocity.y
				if gp.y < low.y - 5.0: break
			if args.has("--ledge359-ends"): print("   end %d %s %s at %.2v (from the lip: in %.2f, along %.2f, up %.2f)%s%s" % [tr, mode, "UP" if res.ok > ok0 else "over" if over_t else "no", p.global_position, (p.global_position - lip).dot(into), (p.global_position - lip).dot(Vector3(-into.z, 0, into.x)), p.global_position.y - lip.y, " filler met" if fill_t else "", " stands on filler" if on_fill else ""])
			_release_all()
			if since_crest < 8.0 or caught:
				var ck := "camc" if caught else "camn"
				res[ck + "_n"] = int(res.get(ck + "_n", 0)) + 1
				if cam_try > 1.0: res[ck + "_big"] = int(res.get(ck + "_big", 0)) + 1
			if reach_t: res.reach += 1
			each += ("#" if on_fill else "+" if res.ok > ok0 else "o" if over_t else "-") + ("f" if fill_t else ".")
			if fill_t: res["fill"] = int(res.get("fill", 0)) + 1
			if reach_t and not caught and res.ok == 0: res.reach_miss += 1
		for k in ["ok", "ledge", "step", "vault", "pop", "bad_catch", "inside", "reach_miss"]: tot[k] += res[k]
		if res.cam > 0.35: tot.cam += 1
		var wl: Array = []
		for w in whys: wl.append("%s:%d" % [w, whys[w]])
		if args.has("--ledge359-nan") and not _nan_said:
			var bad: Array = []
			var st: Array = [get_tree().root]
			while not st.is_empty() and bad.size() < 4:
				var n: Node = st.pop_back()
				if n is Node3D and not (n as Node3D).global_transform.origin.is_finite(): bad.append(str(n.get_path()))
				st.append_array(n.get_children())
			if not bad.is_empty(): _nan_said = true; print("[l359] NAN nodes ", bad)
		print("[l359] edge %s h=%.2f into=(%.2f,%.2f) lookbad=%s | ok %d/%d ledge %d step %d vault %d pop %d hop %d badcatch %d inside %d cam %.2f reach %d reachmiss %d why %s camc %d/%d camn %d/%d fillair %d each %s | %s" % [_s(lip), h, into.x, into.z, ebad, res.ok, trials,
			res.ledge, res.step, res.vault, res.pop, int(res.get("hop", 0)), res.bad_catch, res.inside, res.cam, res.reach, res.reach_miss, ",".join(wl) if wl.size() > 0 else "-", int(res.get("camc_big", 0)), int(res.get("camc_n", 0)), int(res.get("camn_big", 0)), int(res.get("camn_n", 0)), int(res.get("fill", 0)), each, "; ".join(notes)])

## ---------- stills ----------
func _stills(shs: String) -> void:
	var pre := _arg("--ledge359-still-pre", "/tmp/l359_still")
	var i := 0
	for sp in shs.split(";"):
		var v := sp.split_floats(",")
		var at := Vector3(v[0], v[1], v[2])
		var yw: float = v[3] if v.size() > 3 else 0.0
		_place(at, yw)
		var cam := Camera3D.new(); cam.fov = 55.0; add_child(cam)
		var back := Vector3(sin(yw), 0, cos(yw)) * -4.5
		cam.global_position = at + back + Vector3(0, 2.4, 0)
		cam.look_at(at + Vector3(0, 0.8, 0), Vector3.UP)
		cam.current = true
		for k in 40:
			if not await _frame(): return
			p.global_position = at + Vector3(0, 0.05, 0); p.velocity = Vector3.ZERO
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [pre, i])
		print("[l359] still %s_%d.png at %s" % [pre, i, _s(at)])
		cam.current = false; cam.queue_free(); i += 1
