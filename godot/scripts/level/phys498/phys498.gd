extends RefCounted
## phys498 (2026-12-22): cost of the physics tick (120 a second), cut without changing what it does. Found by timing every
## statement of the busiest per-tick functions (method, numbers and logs: /mnt/project-files/manager/phys498/).
## `--no-phys498` turns every cut off. `--phys498-check` works out the old answer next to the new one and prints
## "[phys498-check] N checks, M differences". Cuts (one line each in the script they speed up):
##   EXCL   camera_rig.gd: the camera's wall casts were handed the same ~95-body skip list six times a tick, and the engine
##          rebuilds its set on every hand-over. Each cast keeps its own query, handed a list only when the list changed.
##   BIG    cam331: the "big enemy in front of the lens" test walked every shootable thing (~140 crates, panels, props)
##          every tick; only live bots can count, so those are listed (again whenever the group changes, or every 12 ticks).
##   RAIL   player.gd _catch_rail: the closest point on every grind rail, twice a tick. Rails whose box is out of reach
##          are left out.
##   CP     player.gd: checkpoints out of reach are left out of the per-tick loop.
##   NUTS   docks/anim.gd: loose sprockets out of reach and out of drawing distance are left out of the per-tick loop, and
##          those off screen aren't turned (their turn is a function of time, so they are right when next seen).
##   LINE   aa280: a thin piece's width is not worked out again until the lens has moved far enough to matter.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-phys498")
static var CHECK: bool = ON and OS.get_cmdline_user_args().has("--phys498-check")
static var checks := {}            # cut -> [checks, differences]
static var _hooked := false

static func count(cut: String, same: bool) -> void:
	if not _hooked:
		_hooked = true
		var tree := Engine.get_main_loop() as SceneTree
		if tree: tree.root.tree_exiting.connect(_print)
	var c: Array = checks.get(cut, [0, 0])
	c[0] += 1
	if not same: c[1] += 1
	checks[cut] = c

static func _print() -> void:
	var n := 0; var d := 0
	for k in checks: n += int(checks[k][0]); d += int(checks[k][1])
	print("[phys498-check] %d checks, %d differences %s" % [n, d, str(checks)])

# ------------------------------------------------------------------ EXCL
static var _kept := {}             # query instance id -> [the list it was last given, a copy of what was in it, refills]
static var refills := 0            # cam92.gd counts it up when it fills its lists again in place (all others hand out new ones)

## q.exclude = ex, only when `ex` holds something else than last time. Only for queries nobody else sets `exclude` on.
static func excl(q: RefCounted, ex: Array[RID]) -> void:
	if not ON: q.set("exclude", ex); return
	var id := q.get_instance_id()
	var k = _kept.get(id)
	if k != null and is_same(k[0], ex) and k[2] == refills:
		if CHECK: count("excl", k[1] == ex)
		return
	if k == null or k[1] != ex:
		q.set("exclude", ex)
		if _kept.size() > 64: _kept.clear()      # (a rig is rebuilt with each level: old ones don't pile up)
		_kept[id] = [ex, ex.duplicate(), refills]
	else: k[0] = ex; k[2] = refills

# ------------------------------------------------------------------ BIG
static var _bots: Array = []
static var _bots_n := -1
static var _bots_f := -99
static var _bots_t := 0

## the members of "targets" that cam331's boom limit can care about: characters that are not a crate or the boss
static func bots(tree: SceneTree) -> Array:
	if not ON: return tree.get_nodes_in_group("targets")
	var n := tree.get_node_count_in_group("targets")
	var f := Engine.get_physics_frames()
	if n != _bots_n or f - _bots_f >= 12 or tree.get_instance_id() != _bots_t:
		_bots_n = n; _bots_f = f; _bots_t = tree.get_instance_id()
		_bots = _live(tree)
	elif CHECK: count("big", _bots == _live(tree))
	return _bots.filter(func(e): return is_instance_valid(e) and e.is_inside_tree()) if _bots.any(func(e): return not is_instance_valid(e) or not e.is_inside_tree()) else _bots

static func _live(tree: SceneTree) -> Array:
	return tree.get_nodes_in_group("targets").filter(func(e): return e is CharacterBody3D and not e.is_in_group("boss") and not e.is_in_group("crate"))

# ------------------------------------------------------------------ RAIL
const RAIL_REACH := 3.5            # m; a catch needs 1.4 m sideways and at most grind315's hop height above, 0.8 m below

static func _rail_box(r: Dictionary) -> AABB:
	var xf: Transform3D = (r.path as Node3D).global_transform
	var box := AABB(); var first := true
	for v: Vector3 in (r.curve as Curve3D).get_baked_points():
		var w := xf * v
		if first: box = AABB(w, Vector3.ZERO); first = false
		else: box = box.expand(w)
	return box

## the rails player.gd could catch him on from `p`, in their own order (locked ones too: it looks at that itself)
static func rails(src: Array, p: Vector3) -> Array:
	if not ON: return src
	var e := _fresh("rail", src, p)
	if e.is_empty():
		var out: Array = []
		for r in src: if _rail_box(r).grow(RAIL_REACH + SLACK).has_point(p): out.append(r)
		e = { n = src.size(), src = src, f = Engine.get_physics_frames(), at = p, out = out }
		_near["rail"] = e
	elif CHECK:
		var ok := true
		for r in src:
			if e.out.any(func(o): return is_same(o, r)): continue
			var q: Vector3 = r.path.to_global(r.curve.sample_baked(r.curve.get_closest_offset(r.path.to_local(p))))
			if Vector2(p.x - q.x, p.z - q.z).length() <= 1.4 and p.y - q.y >= -0.8 and p.y - q.y <= 3.0: ok = false
		count("rail", ok)
	return e.out

# ------------------------------------------------------------------ CP
const SLACK := 4.0                 # m further than the reach a list goes; good until Vesk has moved half of it
const RELIST := 30                 # ticks at most between lists (0.25 s)
static var _near := {}             # key -> { src size, at, frame, level, out }

static func _fresh(key: String, src: Array, here: Vector3) -> Dictionary:
	var e: Dictionary = _near.get(key, {})
	if e.is_empty() or e.n != src.size() or not is_same(e.src, src) or Engine.get_physics_frames() - int(e.f) >= RELIST or (e.at as Vector3).distance_squared_to(here) > SLACK * SLACK * 0.25: return {}
	return e

static func checkpoints(src: Array, here: Vector3) -> Array:
	if not ON: return src
	var e := _fresh("cp", src, here)
	if e.is_empty():
		var out: Array = []
		for c in src:
			if Vector2(here.x - c.pos.x, here.z - c.pos.z).length() < c.r + SLACK: out.append(c)
		e = { n = src.size(), src = src, f = Engine.get_physics_frames(), at = here, out = out }
		_near["cp"] = e
	elif CHECK:
		var ok := true
		for c in src: if Vector2(here.x - c.pos.x, here.z - c.pos.z).length() < c.r and not e.out.any(func(o): return is_same(o, c)): ok = false
		count("cp", ok)
	return e.out

# ------------------------------------------------------------------ NUTS
const P303 := preload("res://scripts/level/phys303/phys303.gd")
static var _nuts := {}             # { id, n, lp, cl, f, draw, touch }

## docks/anim.gd's sprockets worth a look this tick: on a drawn frame's first tick (`cl` = the lens) the ones near enough to
## be drawn or touched, on the ticks between only the ones Vesk (at `lp`) can touch
static func nuts(o: Node, src: Array, lp: Vector3, cl: Vector3) -> Array:
	if not ON: return src
	var between := cl == Vector3.INF
	if between:
		if _nuts.is_empty() or _nuts.id != o.get_instance_id(): return src
		cl = _nuts.cl
	if _nuts.is_empty() or _nuts.id != o.get_instance_id() or _nuts.n != src.size() or Engine.get_physics_frames() - int(_nuts.f) >= 120 \
			or lp.distance_squared_to(_nuts.lp) > 4.0 or cl.distance_squared_to(_nuts.cl) > 4.0:
		var draw: Array = []; var touch: Array = []
		for s in src:
			if s.taken: continue
			var near: bool = lp.distance_squared_to(s.pos) < 16.0
			if near: touch.append(s)
			if near or cl.distance_to(s.pos) < sqrt(P303.draw_r2(s.node, s)) + 2.5: draw.append(s)
		_nuts = { id = o.get_instance_id(), n = src.size(), lp = lp, cl = cl, f = Engine.get_physics_frames(), draw = draw, touch = touch }
	elif CHECK:
		var ok := true
		for s in src:
			if s.taken: continue
			if lp.distance_to(s.pos + Vector3(0, -0.4, 0)) < 1.3 and not _nuts.touch.any(func(x): return is_same(x, s)): ok = false
			if cl.distance_squared_to(s.pos) < P303.draw_r2(s.node, s) and not _nuts.draw.any(func(x): return is_same(x, s)): ok = false
		count("nuts", ok)
	return _nuts.touch if between else _nuts.draw

## the edges of the picture in `o`'s own space (normals point out of it), and whether `p` is inside them or within 3 m
static func edges(o: Node3D, cam: Camera3D) -> Array:
	var out: Array = []
	var inv := o.global_transform.affine_inverse()
	var fr := cam.get_frustum()
	for i in [2, 4, 3, 5, 0]: if i < fr.size(): out.append(inv * fr[i])
	return out

static func seen(fr: Array, p: Vector3) -> bool:
	for pl: Plane in fr: if pl.distance_to(p) > 3.0: return false
	return true

# ------------------------------------------------------------------ EXCL (2)
## `q` again with another skip list, as its own query, so `q` keeps the list it has
static func twin(q: PhysicsShapeQueryParameters3D, t: PhysicsShapeQueryParameters3D, ex: Array[RID]) -> PhysicsShapeQueryParameters3D:
	t.shape = q.shape; t.transform = q.transform; t.motion = q.motion; t.collision_mask = q.collision_mask
	excl(t, ex)
	return t

# ------------------------------------------------------------------ LINE
## aa280 keeps ~2,000 thin pieces at least a pixel wide, 64 a tick. How far the lens must travel before a piece can need
## another width is known when it is worked out, so until then (or for two seconds at most) it is passed over.
static var _odo := 0.0             # m the lens has travelled
static var _odo_at := Vector3.INF
static var _odo_k := 0.0
const LINE_K := 0.02               # a zoom of 2% starts every piece afresh; and 2% of a pixel is as close as a width is kept
const LINE_TICKS := 240

static func lens(cp: Vector3, k: float) -> float:
	if absf(k - _odo_k) > _odo_k * LINE_K: _odo_k = k; _odo += 1e5
	elif _odo_at != Vector3.INF: _odo += cp.distance_to(_odo_at)
	_odo_at = cp
	return _odo

## `e`: aa280's entry, grown by [world transform, travel it is good to, tick it is good to, times its own width it was last
## given]. Is the width it has as good as `f` times its own?
static func line_ok(e: Array, xf: Transform3D, f: float) -> bool:
	return ON and e.size() > 9 and e[9] != null and e[6] == xf and absf(f - e[9]) <= f * LINE_K

## need = the width wanted, in m; d = how far off it is
static func line_done(e: Array, xf: Transform3D, d: float, need: float, f: float, wrote: bool) -> void:
	if not ON: return
	var thin: float = e[3]
	if e.size() < 10: e.resize(10)
	var still: bool = e[6] == xf      # (the first time it is null: a piece must be seen standing still once)
	e[6] = (e[0] as Node3D).global_transform if wrote else xf
	if wrote or e[9] == null: e[9] = f
	var m := 0.0
	if need <= thin: m = d * (thin / maxf(need, 1e-6) * (1.0 - LINE_K) - 1.0)        # as built: until need reaches its own width
	elif need >= thin * 8.0: m = d * (1.0 - thin * 8.0 / need * (1.0 + LINE_K))     # widest: until need falls under that
	else: m = d * LINE_K
	e[7] = _odo + minf(maxf(m, 0.0), 1e4) if still else -1.0
	e[8] = Engine.get_physics_frames() + LINE_TICKS

## --phys498-check: a piece passed over still has the width it should, to 6% of a pixel (it is looked at every ~30 ticks as it is)
static func line_check(e: Array, cp: Vector3, k: float, min_px: float) -> void:
	if not is_instance_valid(e[0]) or not e[0].is_inside_tree() or e[9] == null: return
	var xf: Transform3D = (e[0] as Node3D).global_transform
	var ax: Vector3 = (xf.basis * e[5]).normalized()
	var q := xf.origin + ax * clampf((cp - xf.origin).dot(ax), -float(e[4]), float(e[4]))
	var f := clampf(min_px * k * cp.distance_to(q) / float(e[3]), 1.0, 8.0)
	count("line", absf(f - e[9]) <= f * 0.06)
