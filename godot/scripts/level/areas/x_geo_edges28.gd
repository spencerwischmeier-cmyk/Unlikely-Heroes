extends RefCounted
## Fight-area edges, third pass (edges28), final world coordinates. Measured with systems/zz_geo_probe.gd
## (`--geo-probe --gp-islands`). Builds on x_geo23.gd / x_geo26.gd (named x_geo_ so it runs after them).
##   Signal Mast gallery (8 m; the mast fight's hornet guard hovers over it, and the climb from the landing
##   crosses it): it had no railings at all (53 of 232 probe runs off, 45 into the clouds). The dish deck's
##   white railings now run round it, open only where a route meets the edge: the hop up from the catch ledge
##   and cableway terminal (west, over the middle 3.6 m of the ledge: a step off there lands on it 1.4 m down) and the hop up
##   from the landing's top step (east, either side of the step). The control hut's roof (2.9 m up, flush with
##   the south edge, sprockets on it) gets a railing along that edge, turning a metre in at each end, and climbable props by a railing get
##   geo26's raised guard behind them.
##   Junkyard Scrap Heap and Hull Dock (Vesk's home: open to explore from the start, next to the tutorial fight,
##   with climbs right by the edges: the summit's hidden ledge is 2 m from the heap's west edge): they had no
##   edge at all but the hazard trim (86 of 512 and 92 of 528 probe runs off). They get the plank bridges' rope
##   rails (wooden posts, two sagging ropes, a solid collider to the top rope) along every edge except the
##   bridges, the walk north from the heap to the Sorting Works and the heap's south edge facing the junk raft
##   (the long-jump teaser stays a jump). Taller junk next to the rope (a pile or crate 1-2.5 m high) gets a
##   taller run of posts and a third rope behind it.
##   Piers B and C: the grind-rail mouths geo26 left open (each about 5 m wide for a 1 m rail) are cut to
##   2.8 m round the rail, as on Pier A (10 and 3 probe runs off).
##   Boarding the Crane Yard pallet and the Relay Pylon lift: their gates open only while the platform is
##   docked (geo26), which with a plain back-and-forth was about 1.3 s in every 5 s (pallet) and 2.6 s in
##   9 s (lift). Each now waits at its stops (pallet 1.5 s at the gate island, 0.6 s at the pen; lift 1.5 s at
##   the pylon deck, 0.5 s at the top), so the gate stays up about 2.8 s of 7.1 s and 4.2 s of 11 s, and the
##   gap is never open while the platform is away.
## `--no-edges28` leaves all of it out.

const Geo23 := preload("res://scripts/level/areas/x_geo23.gd")
const Geo26 := preload("res://scripts/level/areas/x_geo26.gd")
const JK := preload("res://scripts/level/junkyard/junk_kit.gd")

## [mover id, wait at a (s), wait at b (s)]: a is the dock the gate watches
const DWELL := [["yard_pallet", 1.5, 0.6], ["mast_lift", 1.5, 0.5]]

static var _post: CylinderMesh
static var _rope: CylinderMesh

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-edges28")

static func _dbg() -> bool:
	return OS.get_cmdline_user_args().has("--geo-probe")

static func build(L) -> void:
	if not on(): return
	_gallery(L)
	_junk(L, "junk_heap")
	_junk(L, "junk_hull")
	if Geo26.on():
		for n in ["pier_b", "pier_c"]: _mouths(L, n)
	_dwell(L)

# ------------------------------------------------------------------ Signal Mast gallery
static func _gallery(L) -> void:
	if not L.islands.has("gallery"): return
	var r: Rect2 = L.islands.gallery                 # x 11..29, z -57..-39 at 8
	var y := float(L.heights.get("gallery", 8.0))
	var i := 0.12
	var x0 := r.position.x + i; var x1 := r.end.x - i; var z0 := r.position.y + i; var z1 := r.end.y - i
	var root := Node3D.new(); root.name = "Edges28Gallery"; L.add_child(root)
	# the ways on: the catch ledge / cableway terminal west (the ledge spans z -57..-51: open over z -56.2..-52.6,
	# so a step or a diagonal run off still lands on it), the landing's top
	# step east (found by its collider, 1.9 m down just past the edge)
	var west_gap := Vector2(r.position.y + 0.8, r.position.y + 4.4)
	var step := _step_z(L, r, y)
	var east_gap := Vector2(step.x - 1.0, step.y + 1.0) if step != Vector2.ZERO else Vector2(-49.4, -45.6)
	var segs: Array = []
	var add := func(a: Vector3, b: Vector3, pa: bool, pb: bool) -> void:
		if a.distance_to(b) < 0.5: return
		Geo23.rail(L, a, b, pa, pb, root)
		segs.append([Vector2(a.x, a.z), Vector2(b.x, b.z)])
	add.call(Vector3(x0, y, z0), Vector3(x1, y, z0), true, true)                    # north
	add.call(Vector3(x0, y, z1), Vector3(x1, y, z1), true, true)                    # south
	add.call(Vector3(x0, y, z0), Vector3(x0, y, west_gap.x), false, true)           # west, the ledge's north end
	add.call(Vector3(x0, y, west_gap.y), Vector3(x0, y, z1), true, false)           # west, south of the ledge
	add.call(Vector3(x1, y, z0), Vector3(x1, y, east_gap.x), false, true)           # east, north of the step
	add.call(Vector3(x1, y, east_gap.y), Vector3(x1, y, z1), true, false)           # east, south of the step
	Geo26._prop_guards(L, root, r, y, segs)
	_hut_roof(L, root, r, y)
	if _dbg(): print("[edges28] gallery railed: west open z %s, east open z %s" % [west_gap, east_gap])

## the landing's top step beside the gallery's east edge: z extent of a floor 1-3 m under deck level just outside
static func _step_z(L, r: Rect2, y: float) -> Vector2:
	var ss: PhysicsDirectSpaceState3D = L.get_world_3d().direct_space_state
	var lo := INF; var hi := -INF
	var z := r.position.y
	while z <= r.end.y:
		var q := PhysicsRayQueryParameters3D.create(Vector3(r.end.x + 0.6, y + 0.5, z), Vector3(r.end.x + 0.6, y - 3.5, z))
		var h := ss.intersect_ray(q)
		if h and h.position.y < y - 1.0 and h.position.y > y - 3.0:
			lo = minf(lo, z); hi = maxf(hi, z)
		z += 0.25
	return Vector2(lo, hi) if lo < INF else Vector2.ZERO

## the control hut's roof on the south edge (mast_build._gallery: its collider is the one box in MastGallery
## standing 2.5 m+ tall on the deck): a railing along the roof's south edge
static func _hut_roof(L, root: Node3D, r: Rect2, y: float) -> void:
	var mg: Node = L.find_child("MastGallery", true, false)
	if mg == null: return
	for sb in mg.get_children():
		if not (sb is StaticBody3D) or sb.get_child_count() == 0: continue
		var cs := sb.get_child(0) as CollisionShape3D
		if cs == null or not (cs.shape is BoxShape3D): continue
		var s: Vector3 = (cs.shape as BoxShape3D).size
		var c: Vector3 = (sb as Node3D).global_position
		if s.y < 2.5 or c.y - s.y * 0.5 > y + 0.5: continue
		if r.end.y - (c.z + s.z * 0.5) > 1.0: continue     # not at the south edge
		var top := c.y + s.y * 0.5; var zs := c.z + s.z * 0.5 - 0.12
		var xa := c.x - s.x * 0.5 + 0.1; var xb := c.x + s.x * 0.5 - 0.1
		Geo23.rail(L, Vector3(xa, top, zs), Vector3(xb, top, zs), true, true, root)
		# short returns along both ends, so a slanted step off a south corner is caught too
		Geo23.rail(L, Vector3(xa, top, zs), Vector3(xa, top, zs - 1.0), false, true, root)
		Geo23.rail(L, Vector3(xb, top, zs), Vector3(xb, top, zs - 1.0), false, true, root)
		if _dbg(): print("[edges28] hut roof rail at y %.2f z %.2f" % [top, zs])
		return

# ------------------------------------------------------------------ Junkyard: rope rails
## the plank bridges' look (junk_kit.plank_bridge): wooden posts 1.3 m, ropes at 1.1 and 0.6 m sagging between
## them, a 1.1 m collider. h > 1.5: posts to h + 0.2, a third rope at h (and one between over 2.2 m), collider to h.
static func rope_rail(L, root: Node3D, a: Vector3, b: Vector3, h := 1.1, post_a := true, post_b := true) -> void:
	var d := b - a; var len := d.length()
	if len < 0.3: return
	if _post == null:
		_post = CylinderMesh.new(); _post.top_radius = 0.07; _post.bottom_radius = 0.09; _post.height = 1.0
		_post.radial_segments = 8; _post.rings = 1
		_rope = CylinderMesh.new(); _rope.top_radius = 0.03; _rope.bottom_radius = 0.03; _rope.height = 1.0
		_rope.radial_segments = 5; _rope.rings = 1
	var n := maxi(1, roundi(len / 2.4))
	var ph := maxf(1.3, h + 0.2)
	var pts: Array = []
	for k in n + 1: pts.append(a.lerp(b, float(k) / n))
	for k in n + 1:
		if (k == 0 and not post_a) or (k == n and not post_b): continue
		var mi := MeshInstance3D.new(); mi.mesh = _post; mi.material_override = JK.mat("wood")
		root.add_child(mi); mi.position = (pts[k] as Vector3) + Vector3(0, ph * 0.5 - 0.1, 0); mi.scale = Vector3(1, ph, 1)
	var heights := [1.1, 0.6]
	if h > 1.5: heights.append(h)
	if h > 2.2: heights.append((h + 1.1) * 0.5)
	for k in n:
		var p0: Vector3 = pts[k]; var p1: Vector3 = pts[k + 1]
		for rh in heights:
			var sag: float = 0.12 if rh > 0.7 else 0.07
			var m := (p0 + p1) * 0.5 + Vector3(0, rh - sag, 0)
			_seg(root, p0 + Vector3(0, rh, 0), m)
			_seg(root, m, p1 + Vector3(0, rh, 0))
	var z := d / len; var x := Vector3.UP.cross(z).normalized()
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var sh := BoxShape3D.new()
	sh.size = Vector3(0.2, h, len); cs.shape = sh; sb.add_child(cs); root.add_child(sb)
	sb.set_meta("a35_rope", true)     # audio35: Vesk running into it (or wobbling off its top) creaks the rope
	sb.global_transform = Transform3D(Basis(x, z.cross(x), z), (a + b) * 0.5 + Vector3(0, h * 0.5, 0))

static func _seg(root: Node3D, p0: Vector3, p1: Vector3) -> void:
	var mi := MeshInstance3D.new(); mi.mesh = _rope; mi.material_override = JK.mat("rope")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	var d := p1 - p0; var up := d.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.global_transform = Transform3D(Basis(side, up, side.cross(up)).scaled_local(Vector3(1, d.length() + 0.02, 1)), (p0 + p1) * 0.5)

## open stretches of each side of the Scrap Heap and the Hull Dock: [side, from, to] along x (n/s) or z (e/w).
## Found from the floor just outside (a bridge or walk at deck height) plus the raft's long-jump stretch.
static func _junk_gaps(L, n: String, r: Rect2, y: float) -> Array:
	var gaps: Array = []
	var ss: PhysicsDirectSpaceState3D = L.get_world_3d().direct_space_state
	var sides := { n = [r.position, Vector2(r.end.x, r.position.y), Vector2(0, -1)], e = [Vector2(r.end.x, r.position.y), r.end, Vector2(1, 0)],
		s = [Vector2(r.position.x, r.end.y), r.end, Vector2(0, 1)], w = [r.position, Vector2(r.position.x, r.end.y), Vector2(-1, 0)] }
	for sd in sides:
		var a: Vector2 = sides[sd][0]; var b: Vector2 = sides[sd][1]; var o: Vector2 = sides[sd][2]
		var horiz: bool = sd == "n" or sd == "s"
		var steps := int(a.distance_to(b) / 0.25)
		var run := -INF; var last := -INF
		for k in steps + 1:
			var p := a.lerp(b, float(k) / steps)
			var t := p.x if horiz else p.y
			var floor_out := true
			for dd in [0.6, 1.5]:
				var pp: Vector2 = p + o * dd
				var h := ss.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(pp.x, y + 0.6, pp.y), Vector3(pp.x, y - 0.6, pp.y)))
				if h.is_empty() or h.normal.y < 0.7: floor_out = false
			if floor_out:
				if run == -INF: run = t
				last = t
			if (not floor_out or k == steps) and run != -INF:
				gaps.append([sd, run - 0.3, last + 0.3]); run = -INF
	# the junk raft (long jump off the heap's south edge): its width and 2 m either side for a slanted run-up
	if L.islands.has("junk_raft"):
		var rf: Rect2 = L.islands.junk_raft
		if rf.position.x < r.end.x and rf.end.x > r.position.x and rf.position.y > r.end.y and rf.position.y - r.end.y < 10.0:
			gaps.append(["s", rf.position.x - 2.0, rf.end.x + 2.0])
	return gaps

static func _junk(L, n: String) -> void:
	if not L.islands.has(n): return
	var r: Rect2 = L.islands[n]; var y := float(L.heights.get(n, 0.0))
	var gaps := _junk_gaps(L, n, r, y)
	var root := Node3D.new(); root.name = "Edges28Rope_" + n; L.add_child(root)
	var i := 0.15
	var lines := { n = [r.position.x, r.end.x, r.position.y + i, true], s = [r.position.x, r.end.x, r.end.y - i, true],
		w = [r.position.y, r.end.y, r.position.x + i, false], e = [r.position.y, r.end.y, r.end.x - i, false] }
	var segs: Array = []
	for sd in lines:
		var lo: float = lines[sd][0]; var hi: float = lines[sd][1]; var fixed: float = lines[sd][2]; var horiz: bool = lines[sd][3]
		var parts: Array = [Vector2(lo + i, hi - i)]
		for g in gaps:
			if g[0] != sd: continue
			var out: Array = []
			for q: Vector2 in parts:
				if q.y <= g[1] or q.x >= g[2]: out.append(q); continue
				if q.x < g[1]: out.append(Vector2(q.x, g[1]))
				if q.y > g[2]: out.append(Vector2(g[2], q.y))
			parts = out
		for q: Vector2 in parts:
			if q.y - q.x < 0.8: continue
			var a := Vector3(q.x, y, fixed) if horiz else Vector3(fixed, y, q.x)
			var b := Vector3(q.y, y, fixed) if horiz else Vector3(fixed, y, q.y)
			segs.append([a, b])
	# taller where something 1-2.5 m high (a junk pile, a crate) stands within 1.3 m of the rope
	var tall := _prop_spans(L, r, y, segs)
	var made := 0
	for k in segs.size():
		var a: Vector3 = segs[k][0]; var b: Vector3 = segs[k][1]
		var len := a.distance_to(b); var u := (b - a) / len
		var cur := 0.0
		var first := true
		for sp: Vector3 in tall.get(k, []):
			if sp.x - cur > 0.3:
				rope_rail(L, root, a + u * cur, a + u * sp.x, 1.1, first, true); first = false
			# a step off the top must not find the collider's top within step-up reach (it toppled him over)
			rope_rail(L, root, a + u * maxf(sp.x, cur), a + u * sp.y, maxf(2.1, sp.z + 0.9), first, true); first = false
			cur = sp.y
		if len - cur > 0.3: rope_rail(L, root, a + u * cur, b, 1.1, first, true)
		made += 1
	if _dbg(): print("[edges28] %s rope rails: %d runs, gaps %s, taller spans %s" % [n, made, gaps, tall])

## geo26's climbable-prop test (x_geo26._prop_guards, here up to 2.5 m tall and every shape of a body) returning
## the spans instead: seg index -> merged
## [Vector3(from, to, prop top)] in metres along segs[k] ([Vector3 a, Vector3 b] at height y)
static func _prop_spans(L, r: Rect2, y: float, segs: Array) -> Dictionary:
	var spans := {}
	for sb in L.find_children("*", "StaticBody3D", true, false):
		var b := sb as StaticBody3D
		if b.get_child_count() == 0 or not r.grow(3.0).has_point(Vector2(b.global_position.x, b.global_position.z)): continue
		for cs0 in b.get_children(): _span_of(cs0 as CollisionShape3D, b, y, segs, spans)
	for k in spans: spans[k] = _merge3(spans[k])
	return spans

## merge overlapping [from, to, top] spans, keeping the highest top
static func _merge3(list: Array) -> Array:
	list.sort_custom(func(a, b): return a.x < b.x)
	var out: Array = []
	for v: Vector3 in list:
		if not out.is_empty() and v.x <= (out[-1] as Vector3).y:
			var o: Vector3 = out[-1]; out[-1] = Vector3(o.x, maxf(o.y, v.y), maxf(o.z, v.z))
		else: out.append(v)
	return out

static func _span_of(cs: CollisionShape3D, b: StaticBody3D, y: float, segs: Array, spans: Dictionary) -> void:
		if cs == null or cs.disabled: return
		var gt: Transform3D = b.global_transform * cs.transform
		var hx := 0.0; var hy := 0.0; var hz := 0.0
		if cs.shape is BoxShape3D:
			var hs: Vector3 = (cs.shape as BoxShape3D).size * 0.5
			hx = absf(gt.basis.x.x) * hs.x + absf(gt.basis.y.x) * hs.y + absf(gt.basis.z.x) * hs.z
			hy = absf(gt.basis.x.y) * hs.x + absf(gt.basis.y.y) * hs.y + absf(gt.basis.z.y) * hs.z
			hz = absf(gt.basis.x.z) * hs.x + absf(gt.basis.y.z) * hs.y + absf(gt.basis.z.z) * hs.z
		elif cs.shape is CylinderShape3D:
			hx = (cs.shape as CylinderShape3D).radius; hz = hx; hy = (cs.shape as CylinderShape3D).height * 0.5
		else: return
		var top := gt.origin.y + hy - y
		if top < 1.0 or top > 2.5 or gt.origin.y - hy > y + 0.3 or hx > 4.0 or hz > 4.0 or minf(hx, hz) < 0.2: return
		var c := Vector2(gt.origin.x, gt.origin.z)
		for k in segs.size():
			var a := Vector2((segs[k][0] as Vector3).x, (segs[k][0] as Vector3).z)
			var bb := Vector2((segs[k][1] as Vector3).x, (segs[k][1] as Vector3).z)
			var d := bb - a; var len := d.length(); var u := d / len
			var nrm := Vector2(-u.y, u.x)
			if absf((c - a).dot(nrm)) - (absf(nrm.x) * hx + absf(nrm.y) * hz) > 1.3: continue
			var t := (c - a).dot(u); var hu := absf(u.x) * hx + absf(u.y) * hz
			var t0 := maxf(0.0, t - hu - 0.8); var t1 := minf(len, t + hu + 0.8)
			if t1 - t0 < 0.3: continue
			if not spans.has(k): spans[k] = []
			spans[k].append(Vector3(t0, t1, top))

# ------------------------------------------------------------------ Piers B and C: rail mouths
## each grind rail crossing the pier's edge: the gap geo26 left round it is railed up to 1.4 m either side
static func _mouths(L, n: String) -> void:
	if not L.islands.has(n): return
	var root: Node3D = L.get_node_or_null("Geo26Rails_" + n)
	if root == null: return
	var r: Rect2 = L.islands[n]; var y := float(L.heights.get(n, 0.0))
	var i := 0.12
	# geo26's railing runs on this pier: [side, from, to] along the side
	var runs: Array = []
	for sb in root.get_children():
		if not (sb is StaticBody3D) or sb.get_child_count() == 0: continue
		var cs := sb.get_child(0) as CollisionShape3D
		if cs == null or not (cs.shape is BoxShape3D): continue
		var bx := cs.shape as BoxShape3D
		if not is_equal_approx(bx.size.x, 0.25) or absf(bx.size.y - 1.1) > 0.01: continue    # (not a raised guard)
		var gt: Transform3D = (sb as Node3D).global_transform
		var a: Vector3 = gt.origin - gt.basis.z.normalized() * bx.size.z * 0.5
		var b: Vector3 = gt.origin + gt.basis.z.normalized() * bx.size.z * 0.5
		var sd := _side_of(r, Vector2(gt.origin.x, gt.origin.z), i)
		if sd == "": continue
		var horiz := sd == "n" or sd == "s"
		runs.append([sd, minf(a.x, b.x) if horiz else minf(a.z, b.z), maxf(a.x, b.x) if horiz else maxf(a.z, b.z)])
	var made := 0
	for rl in L.rails:
		var path: Path3D = rl.path; var c: Curve3D = rl.curve
		if path == null or c == null: continue
		var pts := c.get_baked_points()
		for k in pts.size() - 1:
			var p := path.to_global(pts[k]); var q := path.to_global(pts[k + 1])
			if p.y < y - 1.0 or p.y > y + 5.0: continue
			for sd in ["n", "s", "w", "e"]:
				var horiz: bool = sd == "n" or sd == "s"
				var line: float = (r.position.y if sd == "n" else r.end.y) if horiz else (r.position.x if sd == "w" else r.end.x)
				var pv := p.z if horiz else p.x; var qv := q.z if horiz else q.x
				if (pv - line) * (qv - line) > 0.0 or is_equal_approx(pv, qv): continue
				var t := (line - pv) / (qv - pv)
				var at: float = lerpf(p.x, q.x, t) if horiz else lerpf(p.z, q.z, t)
				var lo: float = r.position.x if horiz else r.position.y
				var hi: float = r.end.x if horiz else r.end.y
				if at < lo or at > hi: continue
				# the open stretch round the crossing: from the nearest railing run's end on each side
				var g0 := lo + i; var g1 := hi - i
				for ru in runs:
					if ru[0] != sd: continue
					if ru[2] <= at: g0 = maxf(g0, ru[2])
					elif ru[1] >= at: g1 = minf(g1, ru[1])
				var fixed := line + (i if sd == "n" or sd == "w" else -i)
				var mk := func(u0: float, u1: float, pa: bool, pb: bool) -> void:
					if u1 - u0 < 0.3: return
					var a := Vector3(u0, y, fixed) if horiz else Vector3(fixed, y, u0)
					var b := Vector3(u1, y, fixed) if horiz else Vector3(fixed, y, u1)
					Geo23.rail(L, a, b, pa, pb, root)
				mk.call(g0, at - 1.4, g0 <= lo + i + 0.01, true)
				mk.call(at + 1.4, g1, true, g1 >= hi - i - 0.01)
				made += 1
				if _dbg(): print("[edges28] %s rail mouth (%s side) at %.2f: open %.2f..%.2f now %.2f..%.2f" % [n, sd, at, g0, g1, at - 1.4, at + 1.4])
	if _dbg() and made == 0: print("[edges28] %s: no rail mouths found" % n)

static func _side_of(r: Rect2, c: Vector2, i: float) -> String:
	if absf(c.y - (r.position.y + i)) < 0.05: return "n"
	if absf(c.y - (r.end.y - i)) < 0.05: return "s"
	if absf(c.x - (r.position.x + i)) < 0.05: return "w"
	if absf(c.x - (r.end.x - i)) < 0.05: return "e"
	return ""

# ------------------------------------------------------------------ platforms that wait at their stops
static func _dwell(L) -> void:
	var list: Array = []
	for d in DWELL:
		for m in L.movers:
			if m.id == d[0]: list.append({ m = m, wa = d[1], wb = d[2], hold = 0.0 })
	if list.is_empty(): return
	var w := Dwell.new(); w.name = "Edges28Dwell"; w.list = list
	w.process_physics_priority = L.process_physics_priority - 1     # before the level moves its movers
	L.add_child(w)

## Holds a mover at its stops: the level advances m.t by dt each step (level_skyharbor.gd _physics_process)
## and places the body from it, so while holding this takes dt off first. A stop is held with m.t just short
## of the stop's phase (0 for a, half a period for b), so anything watching the phase (mast_fx's lift clank)
## still sees it cross as the platform leaves; the gates and the probe read the position from m.t as before.
class Dwell extends Node:
	var list: Array = []
	func _physics_process(dt: float) -> void:
		for e in list:
			var m: Dictionary = e.m
			if not m.powered: e.hold = 0.0; continue
			if e.hold > 0.0:
				e.hold -= dt
				if e.hold > 0.0: m.t -= dt
				continue     # (released: the level steps it over the mark and away)
			var per: float = m.period
			var c0: float = m.t / per; var c1: float = (m.t + dt) / per
			# crossing a stop this step: stop exactly on it (just short of the phase mark), then hold
			if floorf(c1) > floorf(c0):
				m.t = floorf(c1) * per - 0.0001 - dt; e.hold = e.wa
			elif floorf(c1 - 0.5) > floorf(c0 - 0.5):
				m.t = (floorf(c1 - 0.5) + 0.5) * per - 0.0001 - dt; e.hold = e.wb
