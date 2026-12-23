extends RefCounted
## f793: Work Crew bots find a way round what stands between them and where their crew sends them (`--no-f793`).
## They steered straight at the goal with only wall_steer() to help, so one whose goal lay behind a barricade (often
## its own crew's, packing up after a hold) or a yard prop pushed at it or shuffled in front of it. ai212's route()
## doesn't do for them: its rays slip through the 0.15 m gaps in a row of barricades and past corners a bot catches on.
## Here a bot that has got nowhere for HELD_S sweeps a ball its own size toward the goal; when that hits something, a
## short search over a grid of CELL m squares (the same ball, with floor under it) finds the way round, and the bot heads
## for the farthest point of it that it can roll to in a line. With no way through, it goes to the nearest spot it can reach.
## Only once it is held up: crews that went round everything at once had a clear shot far more often, and a weak player
## took twice the hits (8 fights on, 8 off).

const CELL := 0.8
const R := 0.44                 # the ball: a little under the bot's own 0.5 m, so touching a wall doesn't count as blocked
const UP := 0.62                # its centre over the bot's feet (clears kerbs)
const HELD_S := 0.9             # held up: under HELD_M gained in this long
const HELD_M := 0.7
const LOOK := 0.3               # seconds between looks
const REACH := 16               # squares searched to each side
const MAX_CELLS := 240          # squares opened in one search
const PER_TICK := 8              # and in one tick: a long search is spread over a few of them (at most half a second)
const NEAR: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]

static var ON := not OS.get_cmdline_user_args().has("--no-f793")
static var _dbg := OS.get_cmdline_user_args().has("--f793-log")
static var _ball: SphereShape3D

## the velocity a crew bot wants, turned toward a way round when the straight line to its goal is blocked
static func steer(m: CharacterBody3D, want: Vector3) -> Vector3:
	if not ON: return want
	var spd := Vector2(want.x, want.z).length()
	if spd < 0.3: _forget(m); return want     # there, or told to stay put
	var p := m.global_position
	var goal := Vector3(m.goal.x, p.y, m.goal.z)
	if not m.has_meta(&"f793_on"):     # going its own way, as before, till it is held up
		var at: Vector3 = m.get_meta(&"f793_at", Vector3.INF)
		if at == Vector3.INF or at.distance_to(p) > HELD_M or m.stun > 0.0: m.set_meta(&"f793_at", p); m.set_meta(&"f793_at_t", m.t); return want
		if m.t - float(m.get_meta(&"f793_at_t", m.t)) < HELD_S: return want
		m.set_meta(&"f793_at_t", m.t)
		if _clear(m, p, goal): return want
		m.set_meta(&"f793_on", true)
	var us := Time.get_ticks_usec() if _dbg else 0
	var wp: Vector3 = m.get_meta(&"f793_wp", Vector3.INF)
	var arrived := wp != Vector3.INF and Vector2(wp.x - p.x, wp.z - p.z).length() < 0.35
	if m.has_meta(&"f793_s"):
		var s: Dictionary = m.get_meta(&"f793_s")
		if _search(m, s):
			wp = _heading(m, p, s)
			m.set_meta(&"f793_wp", wp); m.set_meta(&"f793_t", m.t + LOOK); m.remove_meta(&"f793_s")
		elif arrived: wp = Vector3.INF
	elif arrived or m.t >= float(m.get_meta(&"f793_t", 0.0)):
		m.set_meta(&"f793_t", m.t + LOOK)
		if _clear(m, p, goal): _forget(m); return want     # past it: its own way again
		elif wp != Vector3.INF and not arrived and goal.distance_to(m.get_meta(&"f793_g", goal)) < 1.5 and _clear(m, p, wp): pass     # (still on its way there: no second thoughts)
		else: m.set_meta(&"f793_g", goal); m.set_meta(&"f793_s", _start(p, _open_goal(m, goal)))
	if _dbg and Time.get_ticks_usec() - us > 30: print("[f793] look %d us" % (Time.get_ticks_usec() - us))
	if wp == Vector3.INF: return want
	var d := Vector3(wp.x - p.x, 0, wp.z - p.z)
	if d.length() < 0.05: return Vector3(0, want.y, 0)
	d = d.normalized() * maxf(spd, 2.0)
	return Vector3(d.x, want.y, d.z)

static func _forget(m: CharacterBody3D) -> void:
	for k in [&"f793_wp", &"f793_on", &"f793_at", &"f793_g", &"f793_s"]: if m.has_meta(k): m.remove_meta(k)

static func _query(m: CharacterBody3D, at: Vector3) -> PhysicsShapeQueryParameters3D:
	if _ball == null: _ball = SphereShape3D.new(); _ball.radius = R
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _ball; q.collision_mask = 1; q.margin = 0.0
	q.exclude = [m.get_rid(), m.player.get_rid()]
	q.transform = Transform3D(Basis(), at + Vector3(0, UP, 0))
	return q

## can the bot roll from a to b in a line? (a wall it only touches as it starts is not in the way)
static func _clear(m: CharacterBody3D, a: Vector3, b: Vector3) -> bool:
	var q := _query(m, a); q.motion = b - a
	return m.get_world_3d().direct_space_state.cast_motion(q)[0] >= 1.0

static func _free(m: CharacterBody3D, at: Vector3) -> bool:
	if m.zone.has_area() and not m.zone.grow(-0.4).has_point(Vector2(at.x, at.z)): return false
	var space := m.get_world_3d().direct_space_state
	if not space.intersect_shape(_query(m, at), 1).is_empty(): return false
	var r := PhysicsRayQueryParameters3D.create(at + Vector3(0, UP, 0), at - Vector3(0, 0.5, 0), 1)
	return not space.intersect_ray(r).is_empty()

## a goal inside a prop or off the deck: the first open spot around it, so the search has somewhere to end
static func _open_goal(m: CharacterBody3D, g: Vector3) -> Vector3:
	if _free(m, g): return g
	for r: float in [0.9, 1.8, 2.7]:
		var c := g; var bd := INF
		for i in 8:
			var e := g + Vector3(cos(i * PI / 4.0), 0, sin(i * PI / 4.0)) * r
			var d := e.distance_squared_to(m.global_position)
			if d < bd and _free(m, e): bd = d; c = e
		if bd < INF: return c
	return g

## the way round: A* over the squares, from the bot's own
static func _start(p: Vector3, goal: Vector3) -> Dictionary:
	var g := Vector2(goal.x - p.x, goal.z - p.z) / CELL
	return { p = p, g = g, from = {Vector2i.ZERO: Vector2i.ZERO}, cost = {Vector2i.ZERO: 0.0}, free = {Vector2i.ZERO: true},
		closed = {}, open = [[g.length(), Vector2i.ZERO]], best = Vector2i.ZERO, best_h = g.length(), n = 0 }

## a tick's worth of the search; true when it is over
static func _search(m: CharacterBody3D, s: Dictionary) -> bool:
	var p: Vector3 = s.p
	var goal: Vector2 = s.g
	var cost: Dictionary = s.cost
	var free: Dictionary = s.free
	var closed: Dictionary = s.closed
	var open: Array = s.open
	var stop := int(s.n) + PER_TICK
	while int(s.n) < stop:
		if open.is_empty() or int(s.n) >= MAX_CELLS: return true
		var k := 0
		for i in range(1, open.size()): if open[i][0] < open[k][0]: k = i
		var c: Vector2i = open[k][1]
		open[k] = open[-1]; open.pop_back()
		if closed.has(c): continue
		closed[c] = true; s.n = int(s.n) + 1
		var h := goal.distance_to(c)
		if h < float(s.best_h) - 0.01: s.best_h = h; s.best = c
		if h < 1.1: return true
		for o in NEAR:
			var e: Vector2i = c + o
			if closed.has(e) or absi(e.x) > REACH or absi(e.y) > REACH: continue
			if not _cell(m, p, e, free): continue
			if o.x != 0 and o.y != 0 and not (_cell(m, p, c + Vector2i(o.x, 0), free) and _cell(m, p, c + Vector2i(0, o.y), free)): continue     # (no cutting a corner)
			var g: float = cost[c] + Vector2(o).length()
			if g >= float(cost.get(e, INF)): continue
			cost[e] = g; s.from[e] = c
			open.append([g + goal.distance_to(e), e])
	return false

## the farthest point along the way found that the bot can roll straight to from where it is now
static func _heading(m: CharacterBody3D, p: Vector3, s: Dictionary) -> Vector3:
	var c: Vector2i = s.best
	if c == Vector2i.ZERO: return Vector3.INF
	var out := Vector3.INF
	while c != Vector2i.ZERO:
		out = _at(s.p, c)
		if _clear(m, p, out): break
		c = s.from[c]
	if _dbg: print("[f793] way %s at %s: %d squares opened, ends %.1f m off, heading for %s" % [m.name, p.snapped(Vector3(0.1, 0.1, 0.1)), s.n, float(s.best_h) * CELL, out.snapped(Vector3(0.1, 0.1, 0.1))])
	return out

static func _at(p: Vector3, c: Vector2i) -> Vector3:
	return p + Vector3(c.x * CELL, 0, c.y * CELL)

static func _cell(m: CharacterBody3D, p: Vector3, c: Vector2i, free: Dictionary) -> bool:
	if not free.has(c): free[c] = _free(m, _at(p, c))
	return free[c]
