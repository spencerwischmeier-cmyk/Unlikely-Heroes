extends RefCounted
## fix354 items 2 and 3 (beta pass 48; `--no-fix354` = off; PC only, because it reads fly339's occupancy map, which phones don't build).
## ITEM 3, DODGER: fly339 only steered the hornets. The same logger found Dodger inside the terrace market's stalls, a fruit stall and a
## sign mount (166 frames) and the plaza's React71 bell and level pieces (121 frames): his follow goal and path (dodger_life.gd) look at
## colliders only, and most of what hangs at head height has none. Two hooks, both through fly339's map (scripts/level/fly339):
##   goal()  the follow goal after all of dodger_life's own rules and clamps. If it is inside the map (0.3 m body), it moves to the
##           nearest open spot round Vesk's head that is in the picture (his fight spot from dodger235 first: the same height and side,
##           then closer to Vesk, then over him, then further round), with a clear line from Vesk's head, and eases there (the offset
##           is smoothed, so he glides round it and doesn't snap).
##   step()  his move this frame. It never goes from open into a taken cell: it slides along the free axes, else holds still. If he is
##           already inside (a stall grew round him, a teleport), he is let go: the goal has moved out of the map and the spring leads him out.
## The map is conservative (0.75 m cells, so a post is a 0.75 m column): he keeps a little further from stalls than the mesh needs.
## ITEM 2, HORNETS: see hornet_gap().
const F := preload("res://scripts/level/fly339/fly339.gd")
const BODY := 0.12
const LAG := 2.6            # m from Vesk's head past which step() lets him through (a fight leash: far is 3.5 m in dodger235's probe)
const DIAG := 0.0            # the corner points of his box (cells only count where a triangle's samples fell)
static var _off := Vector3.ZERO         # smoothed offset applied to the goal
static var _tgt := Vector3.ZERO
static var _find_t := 0.0
static var _stats := { goal = 0, moved = 0, step = 0, held = 0, out = 0, none = 0 }

static var _on := -1
static func on() -> bool:
	if _on < 0:
		var a := OS.get_cmdline_user_args()
		_on = 1 if not a.has("--no-fix354") and (not preload("res://scripts/device.gd").lite() or a.has("--fix354-pc")) else 0   # (--fix354-pc: stills under xvfb, see fix354_stage.gd)
	return _on == 1

## his body against the map: the cell he is in, the six cells a ball of BODY would touch on the axes, and the eight corners
static func _taken(m: Node, p: Vector3) -> bool:
	if m.blocked_at(p, BODY): return true
	if DIAG > 0.0:
		for sx in [-DIAG, DIAG]:
			for sy in [-DIAG, DIAG]:
				for sz in [-DIAG, DIAG]:
					if m.has(m._key(p + Vector3(sx, sy, sz))): return true
	return false

static func _ready_map() -> bool:
	return F.me != null and F.me._sorted

## dodger_life._goal's result: out of the occupancy map, in the picture
static func goal(life: RefCounted, head: Vector3, g: Vector3, dt: float) -> Vector3:
	if not on() or not _ready_map(): return g
	var m = F.me
	_find_t -= dt
	if not _taken(m, g): _tgt = Vector3.ZERO
	elif _find_t <= 0.0 or _taken(m, g + _tgt):
		_find_t = 0.25
		_stats.goal += 1
		_tgt = _search(life, head, g)
	_off = _off.lerp(_tgt, 1.0 - exp(-7.0 * dt))
	if _off.length_squared() < 0.0004 and _tgt == Vector3.ZERO: _off = Vector3.ZERO
	if _off != Vector3.ZERO: _stats.moved += 1
	return g + _off

## the offset to the nearest open spot, or zero if there is none (step() still keeps him out). Two passes: first the spots his fight rule
## would take (the middle of the picture, his outer side, out of the line of fire), then, if there are none, any spot that is in the picture.
static func _search(life: RefCounted, head: Vector3, g: Vector3) -> Vector3:
	var p: Vector3 = (life.d.drone as Node3D).global_position
	for mode in [[false, true], [true, true], [true, false]]:       # [wide, the way from where he is must be open too]
		var c := _search_pass(life, head, g, p, mode[0], mode[1])
		if c != Vector3.INF: return c - g
	_stats.none += 1
	return Vector3.ZERO

static func _search_pass(life: RefCounted, head: Vector3, g: Vector3, from: Vector3, wide: bool, path: bool) -> Vector3:
	var m = F.me
	var cam: Camera3D = life.d.get_viewport().get_camera_3d() if life.d != null else null
	var vs := cam.get_viewport().get_visible_rect().size if cam != null else Vector2(1280, 720)
	var mx := 0.06 if wide else 0.14          # margins of the picture (a share of its width / height)
	var my := 0.08 if wide else 0.14
	var rel := g - head
	var best := INF
	var best_c := Vector3.INF
	var ang0 := atan2(rel.x, rel.z)
	var right: Vector3 = life._right()
	var fwd := Vector3(right.z, 0, -right.x)
	var lat_g := rel.dot(right)
	var h0 := Vector2(rel.x, rel.z).length()
	# candidate spots round the head: the goal's own bearing first, then both ways round; near, mid, far; at its height, then over / under
	var rings: Array = [h0, 0.6, 0.85, 1.25, 1.7, 2.3] if wide else [h0, 0.85, 1.25, 0.6]
	var lifts: Array = [0.0, -0.3, 0.5, -0.6, 1.0, -0.9, 1.6, 2.2] if wide else [0.0, -0.3, 0.5, -0.6, 1.0, -0.9, 1.6]
	for ring in rings:
		for lift in lifts:
			for turn in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.4, -2.4, 3.14]:
				var a: float = ang0 + turn
				var c: Vector3 = head + Vector3(sin(a) * ring, rel.y + lift, cos(a) * ring)
				c.y = clampf(c.y, head.y - 0.8, head.y + 2.4)
				var rc := c - head
				var lat_c := rc.dot(right)
				var cost := c.distance_to(g) + 0.15 * absf(turn)
				if not wide:
					if lat_c * lat_g < 0.0 and absf(lat_c) > 0.2: cost += 1.5            # the other side of Vesk: his rule (dodger235) is the outer side
					if rc.dot(fwd) > 0.0 and absf(lat_c) < 0.8 and rc.dot(fwd) < 14.0: cost += 1.5   # in the line of fire
				if cost >= best or _taken(m, c): continue
				if cam != null:
					if c.distance_to(cam.global_position) < 1.7 or cam.is_position_behind(c): continue
					var sp := cam.unproject_position(c)
					if sp.x < vs.x * mx or sp.x > vs.x * (1.0 - mx) or sp.y < vs.y * my or sp.y > vs.y * (1.0 - my): continue
					cost += 3.0 * maxf(absf(sp.x / vs.x * 2.0 - 1.0) - 0.62, 0.0)      # dodger235 keeps him inside the middle 62% across
					if cost >= best: continue
				if path and not _open_way(m, from, c): continue
				life._rq.from = head; life._rq.to = c
				if not life._space().intersect_ray(life._rq).is_empty(): continue
				life._sq.transform = Transform3D(Basis(), c)
				if not life._space().intersect_shape(life._sq, 1).is_empty(): continue       # not inside a collider either
				best = cost; best_c = c
	return best_c

## the straight way from a to b has no taken cell (so the spring that leads him there does not stop at one)
static func _open_way(m: Node, a: Vector3, b: Vector3) -> bool:
	var d := b - a
	var n := ceili(d.length() / 0.4)
	for i in range(1, n + 1):
		if _taken(m, a + d * (float(i) / n)): return false
	return true

## inside the middle of the picture (96% across / 94% up), in front of the lens
static func _in_frame(p: Vector3) -> bool:
	var cam: Camera3D = F.me.get_viewport().get_camera_3d()
	if cam == null or cam.is_position_behind(p): return false
	var vs := cam.get_viewport().get_visible_rect().size
	var sp := cam.unproject_position(p)
	return sp.x > vs.x * 0.04 and sp.x < vs.x * 0.96 and sp.y > vs.y * 0.06 and sp.y < vs.y * 0.94

## his move from p to np: not from open into a taken cell
static var _held_t := 0.0
static var _pass_t := 0.0
static func step(p: Vector3, np: Vector3, vel: Vector3, dt: float, head: Vector3) -> Array:      # [new position, new velocity]
	if not on() or not _ready_map() or np.distance_squared_to(p) < 1e-8: return [np, vel]
	if p.distance_squared_to(head) > LAG * LAG: return [np, vel]      # left behind: catching up (and in the picture) comes before the scenery
	var m = F.me
	if not _in_frame(p): return [np, vel]      # already off the picture: getting back in frame comes before the scenery
	if _pass_t > 0.0:                      # he was held for 0.5 s: a free pass for a moment (he is never left behind scenery)
		_pass_t -= dt
		return [np, vel]
	if not _taken(m, np):
		_held_t = maxf(_held_t - dt * 2.0, 0.0)
		return [np, vel]
	if _taken(m, p): return [np, vel]            # already inside (a stall grew round him, a teleport): goal() has moved his goal out, let him go
	_stats.step += 1
	var dx := Vector3(np.x - p.x, 0, 0); var dy := Vector3(0, np.y - p.y, 0); var dz := Vector3(0, 0, np.z - p.z)
	var q := p
	var keep := Vector3.ONE
	for ax in [[dy, Vector3(1, 0, 1)], [dx, Vector3(0, 1, 1)], [dz, Vector3(1, 1, 0)]]:
		var t: Vector3 = q + (ax[0] as Vector3)
		if not _taken(m, t): q = t
		else: keep *= (ax[1] as Vector3)
	if q.distance_squared_to(p) < 1e-6 or (q - p).length() < 0.3 * (np - p).length():
		_held_t += dt
		if _held_t > 0.5: _held_t = 0.0; _pass_t = 0.5; _stats.held += 1
	return [q, vel * keep]

## ITEM 2 (hornets): fly339's _mark counts a piece's cells from FLOOR_UP over the ground under it, and for a piece 8 m or more across it
## takes "the ground" to be the piece's own lowest point (a big floor or road piece lies on the ground). A big canopy is not on the ground:
## the terrace market's awning strip (15 x 1.2 x 5 m, 4.9 to 6.1 m up, Spread_west/MarketTerrace) lay wholly under "its lowest point
## + 1.2 m", so none of it was marked and hornets (and Dodger) flew through it (3 passes, 112 frames in beta pass 48, x -62..-72 z 46-48).
## Here: ground rays from five points of the piece's footprint (centre and four inset corners); when none finds ground within 1.5 m under
## its lowest point, but at least one finds ground (not a bridge over the void), it hangs over the ground and all of it counts. Only for
## pieces at least 0.9 m thick and 2.5 m across: a thin sheet over lower ground is a deck (left out, as before) and a beam is no canopy.
const GROUND_GAP := 1.5
const MIN_THICK := 0.9
const MIN_WIDE := 2.5
static var _floats: Array = []        # the pieces that count as hung over the ground (printed by the test helpers)
static func floating_lo(m: Node, gab: AABB, lo: float) -> float:
	if not on() or gab.size.y < MIN_THICK or minf(gab.size.x, gab.size.z) < MIN_WIDE: return lo       # (a thin sheet over lower ground is a deck, left out as before; a beam is no canopy)
	var q: PhysicsRayQueryParameters3D = m._q
	var space: PhysicsDirectSpaceState3D = m.get_viewport().world_3d.direct_space_state
	var found := false
	for u in [Vector2(0.5, 0.5), Vector2(0.2, 0.2), Vector2(0.8, 0.2), Vector2(0.2, 0.8), Vector2(0.8, 0.8)]:
		var x: float = gab.position.x + gab.size.x * u.x
		var z: float = gab.position.z + gab.size.z * u.y
		q.from = Vector3(x, gab.position.y - 0.05, z); q.to = Vector3(x, gab.position.y - 60.0, z)
		q.collision_mask = 1; q.exclude = []; q.collide_with_areas = false
		var hit := space.intersect_ray(q)
		if hit.is_empty(): continue
		if gab.position.y - float(hit.position.y) < GROUND_GAP: return lo       # stands on something: a floor or a wall piece
		found = true
	if found:
		_floats.append(gab)
		return gab.position.y
	return lo

## fly339._read: Dodger's own drone is not scenery. (The map is made while he may be hovering by Vesk; his cells would then keep him out of there.)
static var _dd = null
static func is_dodger(n: Node) -> bool:
	if not on(): return false
	if _dd == null or not is_instance_valid(_dd):
		var d = Game.main.get_node_or_null("Dodger") if Game.main else null
		_dd = d.get("drone") if d != null else null
		if _dd == null: return false
	return n == _dd or n == (Game.main.get_node_or_null("Dodger") if Game.main else null)
