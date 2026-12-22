extends RefCounted
## Collision and fall QA, second pass (geo26), final world coordinates. Measured with systems/zz_geo_probe.gd
## (now stepping physics at the game's real rate when sped up, and screening out runs that are plainly clear,
## so the islands-wide sweep finishes): see the notes on each part below.
##   Signal Mast fourth ledge: geo23's catch rails round the old fourth ledge have colliders 3 m tall (0.6 m
##   above the deck) so a walk off the deck can't land on a top bar and topple over; above the visible rail
##   that was an invisible wall. The rails now show it: their posts carry on up to a second top bar and glow
##   line at the collider's height, a catch fence you can see from the deck.
##   Market Terrace stalls on the south edge: a stall's counter (1.2 m, easy to hop onto mid-fight) stands
##   0.45 m from the edge railing, whose top is at 1.1 m, so stepping back off the counter carried Vesk over
##   the railing and off the terrace (8 of 384 probe runs over the terrace island). Any stall whose back is at
##   an open edge gets a collider over its back shelving (between its back posts, up to the awning). Other
##   market props as tall standing as close to the south and east railings get a raised guard section behind.
##   Climbable things against a railing at a drop: the same walk-off from on top of something 1-1.2 m tall
##   that stands within a metre of a 1.1 m railing (the request-line radio on its crate by the dish deck's west
##   rail, 3 of 72 probe runs over the dish deck; the barrels and both crates in the Relay Pylon's corners,
##   5 of 56; the 2.2 m crate stack by Pier A's west railing, 2 of 376: its guard goes to 3.3 m). The railing behind each gets a raised guard section (posts on up to a second top bar at 2.3 m,
##   collider to match), a short visible screen rather than an invisible one.
##   Relay Pylon (the Signal Mast's opening fight, 13 m up): the east railing's 4 m gap for the pylon lift was
##   a hole to the clouds whenever the lift was up at the pylon top (most of its 9 s cycle); 3 of 40 probe
##   runs off the pylon went down it. It gets a lift gate like the plaza's: down unless the lift is at the
##   pylon stop.
##   Crane Yard gate island (the yard_gate fight, three waves): its east fence's 5 m gap to the holding pen's
##   shuttling pallet was open to the void whenever the pallet was over at the pen end (5 of 392 probe runs);
##   it gets a lift gate, down unless the pallet is at the gate island.
##   Pier B and Pier C (the turbines fight: a roller squad and a hornet on each) had no railings at all, so 43 of
##   176 and 43 of 184 probe runs went off into the clouds. They get the docks' white railings along every
##   edge except where a way on or off meets it (a grind rail crossing the edge, a hook, the cargo lift, a
##   pickup, a neighbouring deck), worked out from the level's own lists (see _edge_rails).
##   Plaza lift gate (level/rail_bar.gd): it read the cargo lift's node position, which (an AnimatableBody3D
##   synced to physics) trails the lift by a physics step, so it opened and shut a step late each way per lift
##   cycle (geo23's "8 frames" was the probe's 4x-long steps; 2 at the real rate). It now works the lift's
##   position out from the level's mover entry, stepping after the level (process_physics_priority).
##   Dock Plaza north edge: the fence's gap for the old causeway walkway is 10 m (x -11..-1) but the walkway is
##   6 m (x -9..-3) and has no rails, so 2 m slots either side of it dropped Vesk off the plaza mid-fight (the
##   plaza fight spans the whole deck). The slots are railed and the walkway's sides railed through to the
##   Freight Approach's railings (which start 1 m further out, at x -10 and -2).
##   Dock Plaza clock balcony plinths: the four 0.4 m stone plinths under the balcony posts were a lip Vesk
##   stopped dead on (too narrow for the step-up to find footing) under a post that had no collider at all.
##   Each plinth and post is now one round collider the height of the post, so he slides round it.
## Named x_ so it runs after x_geo23.gd (which it builds on) and before the y_ look passes.
## `--no-geo26` leaves all of it out.

const G553 := preload("res://scripts/level/guard553/guard553.gd")
const MastBuild := preload("res://scripts/level/mast/mast_build.gd")
const S := preload("res://scripts/level/layout/spread.gd")
const Geo23 := preload("res://scripts/level/areas/x_geo23.gd")

static var _post: CylinderMesh

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-geo26")

static func build(L) -> void:
	if not on(): return
	_plaza(L)
	_stalls(L)
	_guards(L)
	for n in ["pier_b", "pier_c"]: _edge_rails(L, n)
	if Geo23.on():
		_mast(L)
		_pylon(L)
		_yard_gate(L)
		_gates(L)
	_share_posts(L)

## x_geo23.rail draws each post with L.cyl (a CylinderMesh of its own): the posts under geo26's roots share one
static func _share_posts(L) -> void:
	var shared: CylinderMesh = null
	for root in L.get_children():
		if not String(root.name).begins_with("Geo26"): continue
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			var cm := (mi as MeshInstance3D).mesh as CylinderMesh
			if cm == null or cm == _post or not is_equal_approx(cm.height, 1.0) or not is_equal_approx(cm.top_radius, 0.05): continue
			if shared == null: shared = cm
			else: (mi as MeshInstance3D).mesh = shared

## the upper half of a catch fence from floor point a to b: posts from the rail's top bar (1 m) up to h, and a
## white top bar with a cyan glow line under it at h (same pieces as x_geo23.rail). Posts at the rail's own
## post spots (i = 0..n), skipping the ends that have none.
static func fence_top(L, root: Node3D, a: Vector3, b: Vector3, h: float, post_a: bool, post_b: bool) -> void:
	var d := b - a
	var len := d.length()
	if len < 0.05: return
	var z := d / len
	var x := Vector3.UP.cross(z).normalized()
	var bs := Basis(x, z.cross(x), z)
	var mid := (a + b) * 0.5
	var ub: BoxMesh = MastBuild.unit_box()
	for e in [[h - 0.05, 0.1, L.mat_white], [h - 0.17, 0.04, L.glow_cyan]]:
		var mi := MeshInstance3D.new(); mi.mesh = ub; mi.material_override = e[2]
		root.add_child(mi); mi.transform = Transform3D(bs.scaled_local(Vector3(e[1], e[1], len)), mid + Vector3(0, e[0], 0)); G553.sloped(mi, e[1] < 0.09, false)
	if _post == null:
		_post = CylinderMesh.new(); _post.top_radius = 0.05; _post.bottom_radius = 0.05; _post.height = 1.0
		_post.radial_segments = 8; _post.rings = 1
		if G553.ON: _post.radial_segments = 14; _post.top_radius = 0.036; _post.bottom_radius = 0.036
	var n := maxi(1, roundi(len / 2.4))
	var ph := h - 1.0
	for i in n + 1:
		if (i == 0 and not post_a) or (i == n and not post_b): continue
		var p := a.lerp(b, float(i) / n)
		var mi := MeshInstance3D.new(); mi.mesh = _post; mi.material_override = L.mat_white
		root.add_child(mi); mi.position = p + Vector3(0, 1.0 + ph * 0.5, 0); mi.scale = Vector3(1, ph, 1)

# ------------------------------------------------------------------ Signal Mast
static func _mast(L) -> void:
	if not L.islands.has("dish_deck"): return
	var r: Rect2 = L.islands.dish_deck
	var B := MastBuild
	var i := 0.12
	# the fourth ledge's rails, as x_geo23._mast builds them (collider 3.0 m over the 17.6 ledge)
	var lc: Vector3 = S.at(Vector3(B.C.x + 6.5 * cos(deg_to_rad(111.0)), 0, B.C.z + 6.5 * sin(deg_to_rad(111.0))))
	var lx0 := lc.x - 1.25 + i; var lx1 := lc.x + 1.25 - i
	var ly := 17.6; var lz1 := lc.z + 1.25 - i; var lzd := r.end.y + 0.05
	var root := Node3D.new(); root.name = "Geo26Mast"; L.add_child(root)
	var h := 2.95       # just under the 3.0 collider; 0.55 m over the deck beside the hop-up opening
	fence_top(L, root, Vector3(lx0, ly, lzd), Vector3(lx0, ly, lz1), h, false, true)
	fence_top(L, root, Vector3(lx0, ly, lz1), Vector3(lx1, ly, lz1), h, false, true)
	fence_top(L, root, Vector3(lx1, ly, lz1), Vector3(lx1, ly, lzd), h, false, false)

# ------------------------------------------------------------------ Dock Plaza
static func _plaza(L) -> void:
	if not L.islands.has("plaza"): return
	var Y := 0.0
	var i := 0.12
	# north: plaza edge z 14, walkway x -9..-3 from z 9 to 14, Freight Approach railings at x -10 / -2 from z 9
	var R := Geo23
	var proot := Node3D.new(); proot.name = "Geo26Plaza"; L.add_child(proot)
	R.rail(L, Vector3(-11.0, Y, 14.0), Vector3(-9.0 + i, Y, 14.0), false, true, proot)
	R.rail(L, Vector3(-9.0 + i, Y, 14.0), Vector3(-9.0 + i, Y, 9.0), false, false, proot)
	R.rail(L, Vector3(-9.0 + i, Y, 9.0 - i), Vector3(-10.0, Y, 9.0 - i), true, false, proot)
	R.rail(L, Vector3(-1.0, Y, 14.0), Vector3(-3.0 - i, Y, 14.0), false, true, proot)
	R.rail(L, Vector3(-3.0 - i, Y, 14.0), Vector3(-3.0 - i, Y, 9.0), false, false, proot)
	R.rail(L, Vector3(-3.0 - i, Y, 9.0 - i), Vector3(-2.0, Y, 9.0 - i), true, false, proot)
	# the clock balcony's post plinths (areas/plaza.gd _clock_tower): one round collider each, post height
	var spots := [Vector2(13.3, 19.3), Vector2(21.7, 19.3), Vector2(13.3, 26.2), Vector2(21.7, 26.2)]
	var found := 0
	for c in L.get_children():
		if not (c is MeshInstance3D) or c.get_child_count() == 0: continue
		var cp: Vector3 = (c as Node3D).position
		if absf(cp.y - 0.2) > 0.01: continue
		for sp: Vector2 in spots:
			if Vector2(cp.x, cp.z).distance_to(sp) > 0.01: continue
			for b in c.get_children():
				if b is StaticBody3D:
					for cs in b.get_children(): if cs is CollisionShape3D: (cs as CollisionShape3D).disabled = true
					found += 1
	if found == 0: return          # the plaza dressing moved on: leave it be
	var sh := CylinderShape3D.new(); sh.radius = 0.4; sh.height = 4.5
	for sp: Vector2 in spots:
		var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); cs.shape = sh; sb.add_child(cs)
		L.add_child(sb); sb.position = Vector3(sp.x, Y + 2.25, sp.y)

# ------------------------------------------------------------------ raised guard sections
## a raised guard on an existing railing from floor point a to b: posts and top bar up to h, solid to h
static func guard(L, root: Node3D, a: Vector3, b: Vector3, h := 2.3) -> void:
	fence_top(L, root, a, b, h, true, true)
	var d := b - a; var len := d.length()
	var z := d / len; var x := Vector3.UP.cross(z).normalized()
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var sh := BoxShape3D.new()
	sh.size = Vector3(0.25, h - 0.9, len); cs.shape = sh; sb.add_child(cs); root.add_child(sb)
	sb.global_transform = Transform3D(Basis(x, z.cross(x), z), (a + b) * 0.5 + Vector3(0, 0.9 + (h - 0.9) * 0.5, 0))

static func _guards(L) -> void:
	var root := Node3D.new(); root.name = "Geo26Guards"; L.add_child(root)
	# dish deck: behind the request-line radio (areas/x_sky_polish.gd RADIO, on the west rail)
	if L.islands.has("dish_deck"):
		var wx: float = (L.islands.dish_deck as Rect2).position.x + 0.12
		guard(L, root, Vector3(wx, 20.0, -49.4), Vector3(wx, 20.0, -47.0))
	# Pier A: the 2.2 m crate stack against the west railing just south of the gangway mouth (2 probe runs off a
	# double jump onto it: x 58, z 35.8..37.2)
	if L.islands.has("pier_a"):
		var pa: Rect2 = L.islands.pier_a
		guard(L, root, Vector3(pa.position.x, 0.0, 35.0), Vector3(pa.position.x, 0.0, 38.0), 3.3)
	# Relay Pylon corners (mast_build._pylon: barrels by the north-east corner, crates north-west and south-east)
	if L.islands.has("mast_pylon"):
		var B := MastBuild
		var P: Rect2 = B.P1; var y: float = B.P1_Y
		var at := func(px: float, pz: float) -> Vector3: return S.at(Vector3(px, y, pz))
		guard(L, root, at.call(45.0, P.position.y), at.call(P.end.x, P.position.y))
		guard(L, root, at.call(P.end.x, P.position.y), at.call(P.end.x, -54.8))
		guard(L, root, at.call(P.position.x, P.position.y), at.call(40.2, P.position.y))
		guard(L, root, at.call(P.position.x, P.position.y), at.call(P.position.x, -54.2))
		guard(L, root, at.call(45.2, P.end.y), at.call(P.end.x, P.end.y))
		guard(L, root, at.call(P.end.x, P.end.y), at.call(P.end.x, -49.0))

# ------------------------------------------------------------------ Market Terrace stalls
static func _stalls(L) -> void:
	var root: Node3D = L.find_child("MarketTerrace", true, false)
	if root == null: return
	var sh := BoxShape3D.new(); sh.size = Vector3(3.0, 1.7, 0.2)
	var backed := 0
	for sb in root.get_children():
		if not (sb is StaticBody3D) or sb.get_child_count() != 1: continue
		var cs := sb.get_child(0) as CollisionShape3D
		if cs == null or not (cs.shape is BoxShape3D) or not (cs.shape as BoxShape3D).size.is_equal_approx(Vector3(3.0, 1.2, 1.9)): continue
		var gt: Transform3D = (sb as Node3D).global_transform
		var behind: Vector3 = gt * Vector3(0, 0, -1.95)
		var open := true
		for n in L.islands:
			if (L.islands[n] as Rect2).has_point(Vector2(behind.x, behind.z)): open = false; break
		if not open: continue
		var b := StaticBody3D.new(); var c := CollisionShape3D.new(); c.shape = sh; b.add_child(c)
		root.add_child(b); b.global_transform = gt * Transform3D(Basis(), Vector3(0, 1.45, -0.85))
		backed += 1
	if OS.get_cmdline_user_args().has("--geo-probe"): print("[geo26] edge stalls backed: %d" % backed)
	# market props with box colliders 0.8-1.7 m tall standing within 1.3 m of the terrace's railed drops (south
	# edge; east edge either side of the plaza gap): a raised guard on the railing behind each
	if not L.islands.has("terrace"): return
	var r: Rect2 = L.islands.terrace
	var groot := Node3D.new(); groot.name = "Geo26TerraceGuards"; L.add_child(groot)
	var spans := { s = [], e = [] }
	for host in [L.find_child("MarketBuildUp", true, false), root]:
		if host == null: continue
		for sb in host.get_children():
			if not (sb is StaticBody3D) or sb.get_child_count() != 1: continue
			var cs := sb.get_child(0) as CollisionShape3D
			if cs == null or not (cs.shape is BoxShape3D): continue
			if (cs.shape as BoxShape3D).size.is_equal_approx(Vector3(3.0, 1.2, 1.9)): continue    # stalls: backed above
			var gt: Transform3D = (sb as Node3D).global_transform * cs.transform
			var hs: Vector3 = (cs.shape as BoxShape3D).size * 0.5
			var ext := Vector3(absf(gt.basis.x.x) * hs.x + absf(gt.basis.y.x) * hs.y + absf(gt.basis.z.x) * hs.z,
				absf(gt.basis.x.y) * hs.x + absf(gt.basis.y.y) * hs.y + absf(gt.basis.z.y) * hs.z,
				absf(gt.basis.x.z) * hs.x + absf(gt.basis.y.z) * hs.y + absf(gt.basis.z.z) * hs.z)
			var top := gt.origin.y + ext.y
			if top < 0.8 or top > 1.7 or gt.origin.y - ext.y > 0.3: continue
			if not r.grow(0.5).has_point(Vector2(gt.origin.x, gt.origin.z)): continue
			if r.end.y - (gt.origin.z + ext.z) < 1.3: spans.s.append(Vector2(gt.origin.x - ext.x - 0.8, gt.origin.x + ext.x + 0.8))
			if r.end.x - (gt.origin.x + ext.x) < 1.3: spans.e.append(Vector2(gt.origin.z - ext.z - 0.8, gt.origin.z + ext.z + 0.8))
	var n := 0
	for side in ["s", "e"]:
		var lo := r.position.x if side == "s" else r.position.y
		var hi := r.end.x if side == "s" else r.end.y
		var cuts: Array = [] if side == "s" else [Vector2(29.0, 37.0)]     # the east fence's gap to the plaza
		for sp: Vector2 in _merge(spans[side]):
			var parts: Array = [Vector2(maxf(sp.x, lo), minf(sp.y, hi))]
			for c: Vector2 in cuts:
				var out: Array = []
				for q: Vector2 in parts:
					if q.y <= c.x or q.x >= c.y: out.append(q); continue
					if q.x < c.x: out.append(Vector2(q.x, c.x))
					if q.y > c.y: out.append(Vector2(c.y, q.y))
				parts = out
			for q: Vector2 in parts:
				if q.y - q.x < 0.3: continue
				if side == "s": guard(L, groot, Vector3(q.x, 0.0, r.end.y), Vector3(q.y, 0.0, r.end.y))
				else: guard(L, groot, Vector3(r.end.x, 0.0, q.x), Vector3(r.end.x, 0.0, q.y))
				n += 1
	if OS.get_cmdline_user_args().has("--geo-probe"): print("[geo26] terrace edge guards: %d" % n)

static func _merge(list: Array) -> Array:
	list.sort_custom(func(a, b): return a.x < b.x)
	var out: Array = []
	for v: Vector2 in list:
		if not out.is_empty() and v.x <= (out[-1] as Vector2).y: out[-1] = Vector2((out[-1] as Vector2).x, maxf((out[-1] as Vector2).y, v.y))
		else: out.append(v)
	return out

# ------------------------------------------------------------------ railings round an open deck
## Rails along every edge of island `n` except where something uses the edge: a grind rail crossing it
## (1.8 m either side, at deck height to 5 m above), a swing hook within 4 m, a mover's stop within 3.5 m, a pickup within
## 4 m, another deck within 1 m beyond the edge at a height within 3.5 m. Gaps shorter than 1 m are railed.
static func _edge_rails(L, n: String) -> void:
	if not L.islands.has(n): return
	var r: Rect2 = L.islands[n]; var y := float(L.heights.get(n, 0.0))
	var keep: Array = []            # [Vector3 point, radius, y_lo, y_hi, why]
	for rl in L.rails:
		var path: Path3D = rl.path; var c: Curve3D = rl.curve
		if path == null or c == null: continue
		# only where the rail crosses the deck's edge (its run over the deck needs no gap)
		var ring := r.grow(0.6); var inner := r.grow(-0.6)
		for q: Vector3 in c.get_baked_points():
			var g := path.to_global(q)
			if ring.has_point(Vector2(g.x, g.z)) and not inner.has_point(Vector2(g.x, g.z)): keep.append([g, 1.8, y - 1.0, y + 5.0, "rail"])
	for h in L.hooks: keep.append([(h as Node3D).global_position, 4.0, y - 1.0, y + 9.0, "hook"])
	for m in L.movers:
		var par: Node3D = (m.body as Node3D).get_parent() as Node3D
		for e in [m.a, m.b]: keep.append([par.to_global(e) if par else e, 3.5, y - 3.0, y + 3.0, "mover " + str(m.id)])
	for ps in L.pickup_spots: keep.append([ps.pos, 4.0, y - 1.0, y + 5.0, "pickup " + str(ps.get("id", ""))])
	var root := Node3D.new(); root.name = "Geo26Rails_" + n; L.add_child(root)
	var i := 0.12
	var sides := [[Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y), Vector2(0, -1)],
		[Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y), Vector2(1, 0)],
		[Vector2(r.end.x, r.end.y), Vector2(r.position.x, r.end.y), Vector2(0, 1)],
		[Vector2(r.position.x, r.end.y), Vector2(r.position.x, r.position.y), Vector2(-1, 0)]]
	var segs := 0
	var made: Array = []
	var dbg := OS.get_cmdline_user_args().has("--geo-probe")
	var why := {}
	for sd in sides:
		var a: Vector2 = sd[0]; var b: Vector2 = sd[1]; var out: Vector2 = sd[2]
		var len := a.distance_to(b); var steps := int(len / 0.25)
		var run_from := -1.0
		for k in steps + 1:
			var t := float(k) / steps
			var p := a.lerp(b, t) - out * i
			var open := false
			for e in keep:
				var q: Vector3 = e[0]
				if q.y >= e[2] and q.y <= e[3] and Vector2(q.x, q.z).distance_to(p) < e[1]:
					open = true
					if dbg and not why.has(e[4]): why[e[4]] = p
					break
			if not open:
				var o := p + out * (i + 1.0)
				for m in L.islands:
					if m == n: continue
					if absf(float(L.heights.get(m, 0.0)) - y) < 3.5 and (L.islands[m] as Rect2).grow(0.3).has_point(o):
						open = true
						if dbg and not why.has(m): why[m] = p
						break
			var last := k == steps
			if not open and run_from < 0.0: run_from = t
			if (open or last) and run_from >= 0.0:
				var t1 := t if not open else float(k - 1) / steps
				if (t1 - run_from) * len >= 1.0:
					var pa := a.lerp(b, run_from) - out * i; var pb := a.lerp(b, t1) - out * i
					Geo23.rail(L, Vector3(pa.x, y, pa.y), Vector3(pb.x, y, pb.y), true, true, root)
					segs += 1
					made.append([pa, pb])
				run_from = -1.0
	if dbg: print("[geo26] %s edge rails: %d runs; left open for %s" % [n, segs, why])
	_prop_guards(L, root, r, y, made)

## raised guards (see guard) on the railings `segs` ([Vector2 a, Vector2 b] at height y) behind anything solid
## 1.0-1.8 m tall standing within 1.3 m of them (anything lower can't carry him over a 1.1 m railing) (box and cylinder colliders: crates, generators, lamp bases)
static func _prop_guards(L, root: Node3D, r: Rect2, y: float, segs: Array) -> void:
	var spans := {}                 # seg index -> [Vector2(t0, t1) in metres along it]
	for sb in L.find_children("*", "StaticBody3D", true, false):
		var b := sb as StaticBody3D
		if b.get_child_count() == 0 or not r.grow(1.0).has_point(Vector2(b.global_position.x, b.global_position.z)): continue
		var cs := b.get_child(0) as CollisionShape3D
		if cs == null or cs.disabled: continue
		var gt: Transform3D = b.global_transform * cs.transform
		var hx := 0.0; var hy := 0.0; var hz := 0.0
		if cs.shape is BoxShape3D:
			var hs: Vector3 = (cs.shape as BoxShape3D).size * 0.5
			hx = absf(gt.basis.x.x) * hs.x + absf(gt.basis.y.x) * hs.y + absf(gt.basis.z.x) * hs.z
			hy = absf(gt.basis.x.y) * hs.x + absf(gt.basis.y.y) * hs.y + absf(gt.basis.z.y) * hs.z
			hz = absf(gt.basis.x.z) * hs.x + absf(gt.basis.y.z) * hs.y + absf(gt.basis.z.z) * hs.z
		elif cs.shape is CylinderShape3D:
			hx = (cs.shape as CylinderShape3D).radius; hz = hx; hy = (cs.shape as CylinderShape3D).height * 0.5
		else: continue
		var top := gt.origin.y + hy - y
		# (not railings: thin; not anything long)
		if top < 1.0 or top > 1.8 or gt.origin.y - hy > y + 0.3 or hx > 4.0 or hz > 4.0 or minf(hx, hz) < 0.2: continue
		var c := Vector2(gt.origin.x, gt.origin.z)
		for k in segs.size():
			var a: Vector2 = segs[k][0]; var bb: Vector2 = segs[k][1]
			var d := bb - a; var len := d.length(); var u := d / len
			var nrm := Vector2(-u.y, u.x)
			var half_n := absf(nrm.x) * hx + absf(nrm.y) * hz       # the prop's half depth toward the rail
			var half_u := absf(u.x) * hx + absf(u.y) * hz
			if absf((c - a).dot(nrm)) - half_n > 1.3: continue
			var t := (c - a).dot(u)
			var t0 := maxf(0.0, t - half_u - 0.8); var t1 := minf(len, t + half_u + 0.8)
			if t1 - t0 < 0.3: continue
			if not spans.has(k): spans[k] = []
			spans[k].append(Vector2(t0, t1))
	for k in spans:
		var a: Vector2 = segs[k][0]; var u: Vector2 = (segs[k][1] - a).normalized()
		for sp: Vector2 in _merge(spans[k]):
			var p0 := a + u * sp.x; var p1 := a + u * sp.y
			guard(L, root, Vector3(p0.x, y, p0.y), Vector3(p1.x, y, p1.y))
			if OS.get_cmdline_user_args().has("--geo-probe"): print("[geo26]   guard %s -> %s" % [p0, p1])

# ------------------------------------------------------------------ Crane Yard gate island: pallet gate
static func _yard_gate(L) -> void:
	if not L.islands.has("yard_gate"): return
	var pal: Dictionary = {}
	for m in L.movers: if m.id == "yard_pallet": pal = m
	if pal.is_empty(): return
	var gi: Rect2 = L.islands.yard_gate
	# the east fence's gap (level_skyharbor.gd: z -68.5..-63.5 before the spread) is 5 m, centred on the
	# pallet's track: the bar pivots at its south end and reaches north across it
	var par: Node3D = (pal.body as Node3D).get_parent() as Node3D
	var dock: Vector3 = par.to_global(pal.a) if par else pal.a
	var bar: Node3D = Geo23.boom(L, Vector3(gi.end.x, 0.0, dock.z + 2.5), -PI / 2, 5.0, -1)
	bar.name = "PalletGate"
	bar.open_r = 0.8         # it slides sideways: open only while its edge is within ~1.2 m of the island
	bar.mover = pal.body
	bar.dock = dock

# ------------------------------------------------------------------ Relay Pylon lift gate
static func _pylon(L) -> void:
	if not L.islands.has("mast_pylon"): return
	var lift: Dictionary = {}
	for m in L.movers: if m.id == "mast_lift": lift = m
	if lift.is_empty(): return
	var B := MastBuild
	var pv: Vector3 = S.at(Vector3(B.P1.end.x, B.P1_Y, B.LIFT.z + 2.0))
	var bar: Node3D = Geo23.boom(L, pv, -PI / 2, 4.0, -1)
	bar.name = "PylonLiftGate"
	bar.mover = lift.body
	bar.dock = (lift.body.get_parent() as Node3D).to_global(lift.a)

# ------------------------------------------------------------------ boom bars / lift gate
static func _gates(L) -> void:
	for n in L.get_children():
		if not n.has_method("_player_in_line"): continue
		n.process_physics_priority = L.process_physics_priority + 1
		if n.mover:
			for m in L.movers: if m.body == n.mover: n.mv = m
