extends Node
## stuck497 (2026-12-22): gaps between solid props just too narrow for Vesk that snag320's slot filler doesn't see. It pairs
## boxes of at most 4 m whose faces overlap side by side; the junkyard, docks and the rest also have
##   corner to corner gaps (a fight cover's corner 0.6 m off the end of a beam: he ran into it and stood pinned),
##   a small prop beside a long wall, beam or container,
##   round things (barrels, bollards, planters) beside anything, and bodies of more than one box.
## Here every upright solid box or cylinder is a footprint; two footprints 0.04-0.76 m apart at their nearest get the
## stretch where he doesn't fit filled, as tall as the lower of the two, on snag320's layer (only
## Vesk's own body meets it). He never fitted through any of them, so no way is closed. PC only. Left open, as in snag320:
## scripted props, two fight covers, gates and anything else that moves, anything with a roof close over it. A filler goes when one of
## the two it stands between goes, moves or stops being solid. Built a few ms a tick after snag320's own fill (snag320_live). 
## stuck498: the breakable supply crates count too (`--no-stuck498` leaves them out); when one is smashed its fillers go within a tenth of a second.
## The Crane Bot's arena stays as it was: with its two gaps (back wall, 0.3 m) filled a weak bot took 20% less damage there over 29
## paired fights, more than the "not easier" rule allows. `--stuck498-arena` fills them.
## `--no-stuck497` leaves it all out; `--stuck497-log` lists the fillers.
const Device := preload("res://scripts/device.gd")
const S := preload("res://scripts/level/snag320/snag320.gd")
const CR := preload("res://scripts/systems/crates.gd")
static var CRATES_ON := not OS.get_cmdline_user_args().has("--no-stuck498")
const O610 := preload("res://scripts/level/o610/o610.gd")
static var arena_on := OS.get_cmdline_user_args().has("--stuck498-arena")
const ARENA := Rect2(-20, -156, 40, 44)      # the Crane Bot's arena (world xz)
## s1049: between the yard's hazard barrier and the wall beside it: with it filled he got onto the barrier 10 of 20 times, not 7
const BARRIER := Vector2(-17.5, -107.6)
static var S1049_OPEN: bool = not OS.get_cmdline_user_args().has("--no-s1049")
const GAP0 := 0.04
const GAP1 := 0.76           # his body's width
const REACH := 0.45          # how far along the faces past the nearest points
const CELL := 4.0
static var off := OS.get_cmdline_user_args().has("--no-stuck497")

const START := 240           # ticks: the last dressing solids and guards go in over the first two seconds
const SLICE := 2500          # us a tick while building
var follow: Array = []       # snag320_live's: [filler body, fight cover]
var _gates := {}
var _t0 := 0
var _kept: Array = []        # [shape, body a, where it was, body b, where it was]
var _at := 0
var _host: StaticBody3D

var _gone := false      # the level went during a wait (is_inside_tree() still says yes then)
func _next() -> bool:
	_gone = not await preload("res://scripts/level/o870/o870.gd").frame(self, true)
	return not _gone

func _late() -> bool: return Time.get_ticks_usec() - _t0 > SLICE

## [body, footprint (world xz, convex), bottom, top, bounds, body id, thin (a rail)]
func _prints(root: Node) -> Array:
	var out: Array = []; var stack: Array = [root]; var i := 0
	while not stack.is_empty():
		i += 1
		if i % 64 == 0 and _late():
			if not await _next(): return []
			_t0 = Time.get_ticks_usec()
		var it = stack.pop_back()
		if not is_instance_valid(it): continue
		var n: Node = it
		if _gates.has(n.get_instance_id()): continue
		stack.append_array(n.get_children())
		if not (n is StaticBody3D) or n is AnimatableBody3D or ((n as StaticBody3D).collision_layer & 1) == 0: continue
		if CRATES_ON and n is CR.Crate: pass
		elif n.has_meta("snag320") or n.get_script() != null or n.is_in_group("targets") or n.is_in_group("crate"): continue
		elif ((n as StaticBody3D).collision_layer & 4) != 0 and not n.has_meta("owner"): continue
		for cs in n.get_children():
			if not (cs is CollisionShape3D) or cs.disabled: continue
			var xf: Transform3D = cs.global_transform
			if absf(xf.basis.y.normalized().y) < 0.99: continue
			var fp := PackedVector2Array(); var h := 0.0
			if cs.shape is BoxShape3D:
				var b: Vector3 = cs.shape.size * 0.5; h = b.y * 2.0 * xf.basis.y.length()
				for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					var w := xf * Vector3(b.x * c.x, 0, b.z * c.y); fp.append(Vector2(w.x, w.z))
			elif cs.shape is CylinderShape3D:
				h = cs.shape.height * xf.basis.y.length()
				for c in 12:
					var w := xf * (Vector3(cos(c * TAU / 12.0), 0, sin(c * TAU / 12.0)) * float(cs.shape.radius)); fp.append(Vector2(w.x, w.z))
			else: continue
			if h < 0.55: continue           # (lower than that he steps up on it)
			var bb := Rect2(fp[0], Vector2.ZERO)
			for q in fp: bb = bb.expand(q)
			var thin: bool = cs.shape is BoxShape3D and minf(cs.shape.size.x, cs.shape.size.z) <= 0.3
			out.append([n, fp, xf.origin.y - h * 0.5, xf.origin.y + h * 0.5, bb, n.get_instance_id(), thin])
	return out

## nearest points of two footprints [distance, on a, on b]; 0 where they meet
static func _nearest(a: PackedVector2Array, b: PackedVector2Array) -> Array:
	if not Geometry2D.intersect_polygons(a, b).is_empty(): return [0.0, a[0], b[0]]
	var best := [INF, Vector2.ZERO, Vector2.ZERO]
	for i in a.size():
		for j in b.size():
			var r := Geometry2D.get_closest_points_between_segments(a[i], a[(i + 1) % a.size()], b[j], b[(j + 1) % b.size()])
			var d := r[0].distance_to(r[1])
			if d < float(best[0]) - 0.001: best = [d, r[0], r[1]]
	return best

## the parts of a footprint's outline within r of m, as points
static func _part(fp: PackedVector2Array, m: Vector2, r: float, out: PackedVector2Array) -> void:
	for i in fp.size():
		var a := fp[i]; var b := fp[(i + 1) % fp.size()]
		if m.distance_to(a) <= r: out.append(a)
		var t0 := Geometry2D.segment_intersects_circle(a, b, m, r); var t1 := Geometry2D.segment_intersects_circle(b, a, m, r)
		if t0 >= 0.0: out.append(a.lerp(b, t0))
		if t1 >= 0.0: out.append(b.lerp(a, t1))

## the parts of a's outline he can't stand beside for b (under his width from it), as points 0.15 m apart: a long slot is filled
## all along (filled only round its narrowest spot, he could drop into the rest from above and hang there, wedged: Lantern Loft)
static func _beside(a: PackedVector2Array, b: PackedVector2Array, bb: Rect2, out: PackedVector2Array) -> void:
	var g := bb.grow(GAP1)
	for i in a.size():
		var p := a[i]; var q := a[(i + 1) % a.size()]
		var t0 := 0.0; var t1 := 1.0
		for ax in 2:              # (only the stretch near b)
			var d := q[ax] - p[ax]
			if absf(d) < 1e-6:
				if p[ax] < g.position[ax] or p[ax] > g.end[ax]: t1 = -1.0
				continue
			var u := (g.position[ax] - p[ax]) / d; var v := (g.end[ax] - p[ax]) / d
			t0 = maxf(t0, minf(u, v)); t1 = minf(t1, maxf(u, v))
		if t1 < t0: continue
		var n := maxi(1, ceili((t1 - t0) * p.distance_to(q) / 0.15))
		for k in n + 1:
			var c := p.lerp(q, lerpf(t0, t1, float(k) / n))
			for j in b.size():
				if c.distance_to(Geometry2D.get_closest_point_to_segment(c, b[j], b[(j + 1) % b.size()])) < GAP1: out.append(c); break

func _ready() -> void:
	if off or Device.phone(): set_physics_process(false); return      # (the fillers take 2.3 MB, a third of the phone build's memory margin)
	_build()

const O1020 := preload("res://scripts/level/o1020/o1020.gd")
static var O1020_K: int = 2 if O1020.ON else 1
func _physics_process(_dt: float) -> void:
	if O1020.ON and Engine.get_physics_frames() % 2 == 1: return      # (every second tick, twice as many)
	if O610.ON and Game.player != null and is_instance_valid(Game.player): _near_look(); return
	for k in mini(24 * O1020_K, _kept.size()):
		_at = (_at + 1) % _kept.size()
		_look(_kept[_at])

func _look(e: Array) -> void:
	var ok := _stands(e)
	if ok != not e[0].disabled: e[0].disabled = not ok

func _stands(e: Array) -> bool:
	for i in [1, 3]:
		var o = e[i]
		if not is_instance_valid(o) or not o.is_inside_tree() or (o.collision_layer & 1) == 0 or o.global_position.distance_squared_to(e[i + 1]) > 0.0025: return false
	return true

## o610: the ones near him come round as often as they did, the rest two a tick
var _nears := O610.Near.new()
var _na := 0
func _near_look() -> void:
	var n := _kept.size()
	if n == 0: return
	if _nears.stale(Game.player.global_position, n):
		for i in n: _nears.add(i, (_kept[i][0] as Node3D).global_position)
	var m := _nears.ids.size()
	for k in mini(m, ceili(m * 24.0 * O1020_K / n)):
		_na = (_na + 1) % m
		_look(_kept[_nears.ids[_na]])
	for k in 2 * O1020_K:
		_at = (_at + 1) % n
		_look(_kept[_at])
	if O610.CHECK: _check(n)

var _wrong := {}      # filler -> ticks it has been behind
func _check(n: int) -> void:
	var pp: Vector3 = Game.player.global_position
	for i in n:
		if (_kept[i][0] as Node3D).global_position.distance_squared_to(pp) > 100.0: continue
		if _stands(_kept[i]) != _kept[i][0].disabled: _wrong.erase(i); O610.count("stuck", true); continue
		_wrong[i] = int(_wrong.get(i, 0)) + 1
		O610.count("stuck", _wrong[i] <= ceili(n / 24.0) + 1)      # (the old round took this long too)

func _build() -> void:
	var L: Node3D = get_parent()
	var log_on := OS.get_cmdline_user_args().has("--stuck497-log")
	for i in START: await get_tree().physics_frame
	_t0 = Time.get_ticks_usec()
	for g in L.gates.values(): _mark(g)
	var ps: Array = await _prints(Game.main)
	if _gone: return
	var grid := {}; var pairs := {}
	for i in ps.size():
		if i % 16 == 0 and _late():
			if not await _next(): return
			_t0 = Time.get_ticks_usec()
		var b: Array = ps[i]
		var bb: Rect2 = (b[4] as Rect2).grow(GAP1 * 0.5)
		for x in range(floori(bb.position.x / CELL), floori(bb.end.x / CELL) + 1):
			for z in range(floori(bb.position.y / CELL), floori(bb.end.y / CELL) + 1):
				var k := Vector2i(x, z)
				if not grid.has(k): grid[k] = []
				for j in grid[k]:
					var a: Array = ps[j]
					if a[5] == b[5] or absf(float(a[2]) - float(b[2])) > 0.3 or not (a[4] as Rect2).grow(GAP1).intersects(b[4]): continue
					pairs[Vector2i(j, i)] = true
				grid[k].append(i)
	var n := 0; var mem := 0
	for pr in pairs:
		if _late():
			if not await _next(): return
			_t0 = Time.get_ticks_usec()
		var a: Array = ps[pr.x]; var b: Array = ps[pr.y]
		if not is_instance_valid(a[0]) or not is_instance_valid(b[0]): continue
		var m0 := OS.get_static_memory_usage()
		if _pair(L, a, b, log_on): n += 1; mem += OS.get_static_memory_usage() - m0
	if " --stuck497-" in " " + " ".join(OS.get_cmdline_user_args()): print("[stuck497] %d solids, %d pairs, %d gaps filled, %.0f KB" % [ps.size(), pairs.size(), n, mem / 1024.0])

## everything under a gate (it sinks or swings when it opens)
func _mark(g) -> void:
	if g is Array:
		for o in g: _mark(o)
	elif g is Dictionary:
		for o in g.values(): _mark(o)
	elif g is Node: _gates[g.get_instance_id()] = true

## how high the solid really goes at p: a rail's guard, or the next crate, stands on the box itself (a filler as low as the
## rail under a guard is a ledge out of nothing: he hopped onto one behind a junkyard container and stood there)
func _top(space: PhysicsDirectSpaceState3D, p: Vector2, y: float) -> float:
	var q := PhysicsPointQueryParameters3D.new(); q.collision_mask = 1 | 1024
	var up := y
	while up < y + 4.0:
		q.position = Vector3(p.x, up + 0.1, p.y)
		if space.intersect_point(q, 1).is_empty(): break
		up += 0.2
	return up

func _pair(L: Node3D, a: Array, b: Array, log_on: bool) -> bool:
	var ha: bool = a[0].has_meta("owner"); var hb: bool = b[0].has_meta("owner")
	if ha and hb: return false
	var near := _nearest(a[1], b[1])
	if near[0] < GAP0 or near[0] > GAP1: return false
	var space := L.get_world_3d().direct_space_state
	var into: Vector2 = (near[2] - near[1]).normalized() * 0.06
	var ta := _top(space, near[1] - into, a[3]); var tb := _top(space, near[2] + into, b[3])
	# a rail beside a prop: its guard (3 m, put up later or not always up) counts
	if a[6] and not b[6]: ta = maxf(ta, a[2] + 3.0)
	elif b[6] and not a[6]: tb = maxf(tb, b[2] + 3.0)
	var y0 := maxf(a[2], b[2]); var y1 := minf(ta, tb)
	if y1 - y0 < 0.55: return false
	var m: Vector2 = (near[1] + near[2]) * 0.5
	if not arena_on and ARENA.has_point(m): return false
	if S1049_OPEN and m.distance_to(BARRIER) < 0.6: return false
	var at := Vector3(m.x, y0 + 0.4, m.y)
	# already closed (another solid or one of snag320's fillers stands in it), no floor under it, or a roof close over it
	var q := PhysicsPointQueryParameters3D.new(); q.position = at; q.collision_mask = 1 | S.SLOT_LAYER
	if not space.intersect_point(q, 1).is_empty(): return false
	if space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at - Vector3(0, 0.8, 0), 1)).is_empty(): return false
	var top := Vector3(m.x, y1 + 0.05, m.y)
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3(0, 2.0, 0), 1)).is_empty(): return false
	var pts := PackedVector2Array(); var rad := float(near[0]) * 0.5 + REACH
	_part(a[1], m, rad, pts); _part(b[1], m, rad, pts)
	var short := pts.duplicate()
	_beside(a[1], b[1], b[4], pts); _beside(b[1], a[1], a[4], pts)
	var hull := Geometry2D.convex_hull(pts)
	for h in hull:              # (a roof over a far part of it: only the narrowest spot, as checked above)
		var c := h.lerp(m, 0.3); var o := Vector3(c.x, y1 + 0.05, c.y)
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + Vector3(0, 2.0, 0), 1)).is_empty(): hull = Geometry2D.convex_hull(short); break
	if hull.size() < 4: return false
	var v3 := PackedVector3Array()
	for i in hull.size() - 1:
		v3.append(Vector3(hull[i].x - m.x, 0, hull[i].y - m.y)); v3.append(Vector3(hull[i].x - m.x, y1 - y0, hull[i].y - m.y))
	var on := _host
	if on == null or ha or hb:
		on = StaticBody3D.new(); on.name = "Stuck497Fill"; on.set_meta("snag320", true); on.set_meta("stuck497", true)
		on.collision_layer = S.SLOT_LAYER; on.collision_mask = 0
		L.add_child(on); S.bodies.append(on)
		if ha or hb: follow.append([on, a[0] if ha else b[0]])
		else: _host = on
	var cs := CollisionShape3D.new(); var cv := ConvexPolygonShape3D.new(); cv.points = v3; cs.shape = cv
	on.add_child(cs); cs.global_position = Vector3(m.x, y0, m.y)
	S.centres.append(cs.global_position + Vector3(0, (y1 - y0) * 0.5, 0))
	_kept.append([cs, a[0], a[0].global_position, b[0], b[0].global_position])
	if log_on: print("[stuck497] fill at %s gap %.2f high %.1f | %s | %s" % [cs.global_position.snapped(Vector3.ONE * 0.1), near[0], y1 - y0, a[0].get_path(), b[0].get_path()])
	return true
