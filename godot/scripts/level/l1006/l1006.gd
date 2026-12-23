extends RefCounted
## l1006 (2026-12-23, `--no-l1006` = off, PC only): the crowd knows about the townsfolk who are not part of it. The people of
## life43 and life48 (life77's group: the two talkers on the terrace path, stall keepers, gardeners, the pairs and the angler on the docks) stand
## in one place; the crowd walked through them and stopped inside them to wave, 0.03-0.4 m away for up to 6 s, in every run.
##   PATHS    the cells round such a person cost more, so a path goes past them. None is ever blocked.
##   GOALS    nobody picks the floor within GOAL_R of them to stop on.
##   ROUND    a walker heading into them bends round, as crowd._steer does for Vesk.
##   APART    whoever still ends up within BODY_R eases out.
##   PENNED   the grid leaves a few people on a scrap of floor by the garden walkway (l916 moves them on once Vesk looks away, but
##            he can stay for minutes), others have only two or three places to go to. They walked to and fro between two ends
##            without a pause, for up to 160 s: now they mostly stand, look about, and only now and then take a few steps.
##   KEEPERS  a stall's keeper changed ends every 12 s or so; they stay longer at each.
##   PASSING  somebody standing was shoved along by every walker who came by, turning and shuffling on the spot for up to 3.6 s, and
##            the walker held up. calm172 kept any two 1.15 m apart; a walker now passes a stander at PASS_GAP (as l827 does at
##            props and in gaps), and l795's rule of not shoving a stander counts in freed areas too (l763.share, l763.ease).
## For calm or freed people only: the panic is as it was.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-l1006") and not Device.phone()
const GROUP := "ambient_citizens"
const POSTS := "l1006_posts"     # people life77 leaves alone (the angler on the docks)
const LOOK_S := 0.5
const GOAL_R := 1.3
const BODY_R := 0.8
const ROUND_R := 1.6
const EASE := 0.7            # m/s
const APART_S := 0.05
const COST_AT := 24.0
const COST_BY := 8.0
const PASS_GAP := 0.8       # m
const PEN := 24              # cells (1 m), as l916's SMALL
const SAME_R := 1.5          # m
const PEN_WALK := 0.2        # share of the stops there that end in a walk

## crowd._process, before anybody moves: where they stand now
static func look(c, dt: float) -> void:
	if not ON: return
	var s: Dictionary = c.l1006
	var todo: PackedVector3Array = s.get("todo", PackedVector3Array())
	for k in mini(3, todo.size()):          # a few a frame
		_cost(c, todo[-1]); todo.remove_at(todo.size() - 1)
	s.todo = todo
	s.t = float(s.get("t", 0.0)) - dt
	if s.t > 0.0: return
	s.t = LOOK_S
	var at := PackedVector3Array()
	for g in [GROUP, POSTS]:
		for n: Node3D in c.get_tree().get_nodes_in_group(g):
			if n.is_visible_in_tree(): at.append(n.global_position.snapped(Vector3.ONE * 0.1))
	var grids: Array = c.layers.map(func(ly): return ly.get("astar"))
	var same: bool = s.has("grids") and grids.size() == s.grids.size()
	for i in (grids.size() if same else 0): if not is_same(grids[i], s.grids[i]): same = false
	if same and at == s.at: return      # (nearly always: they stand in one place)
	s.at = at; s.grids = grids; s.todo = at.duplicate()
	var by := {}                 # cell of the world (1 m) -> places of the people within 2 cells of it
	for w in at:
		var k := Vector2i(floori(w.x), floori(w.z))
		for dz in range(-2, 3):
			for dx in range(-2, 3):
				var q := k + Vector2i(dx, dz)
				if by.has(q): (by[q] as Array).append(w)
				else: by[q] = [w]
	s.by = by

## the nearest of them to `at`, or INF
static func _by(c, at: Vector3) -> Vector3:
	var best := Vector3.INF; var bd := INF
	var here = (c.l1006 as Dictionary).get("by", {}).get(Vector2i(floori(at.x), floori(at.z)))
	if here == null: return best
	for q: Vector3 in here:
		if absf(q.y - at.y) > 1.5: continue
		var d := Vector2(q.x - at.x, q.z - at.z).length_squared()
		if d < bd: bd = d; best = q
	return best

static func _calm(c, p: Dictionary) -> bool:
	return (c.calm or p.get("lib", false)) and p.flee_from == Vector3.ZERO and p.role != "evac"

## the grid is made again now and then (clip231, crowd488), so what was marked is kept with the grid it was marked on
static func _cost(c, at: Vector3) -> void:
	for ly: Dictionary in c.layers:
		if ly.get("astar") == null: continue
		var me: Vector2i = c._cell(ly, at)
		if me.x < 1 or me.y < 1 or me.x >= ly.w - 1 or me.y >= ly.h - 1: continue
		var m: Dictionary = ly.get("l1006", {})
		if m.is_empty() or not is_same(m.grid, ly.astar): m = {grid = ly.astar, done = {}}; ly.l1006 = m
		if m.done.has(me): continue
		m.done[me] = true
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var cc := me + Vector2i(dx, dz)
				if c._walk_at(ly, cc) == 0 or absf(float(ly.hgt[cc.y * ly.w + cc.x]) - at.y) > 1.5: continue
				var a: AStarGrid2D = ly.astar[ly.patch[cc.y * ly.w + cc.x]] if ly.astar is Array else ly.astar
				if a == null or not a.is_in_boundsv(cc): continue
				a.set_point_weight_scale(cc, maxf(a.get_point_weight_scale(cc), COST_AT if cc == me else COST_BY))

## crowd._random_cell: is this floor too close to one of them to stop on?
static func taken(c, at: Vector3) -> bool:
	if not ON: return false
	var q := _by(c, at)
	return q != Vector3.INF and Vector2(q.x - at.x, q.z - at.z).length() < GOAL_R

## crowd._follow: this frame's step, bent round one of them who stands in the way ahead
static func round_them(c, p: Dictionary, step: Vector3) -> Vector3:
	if not ON or not _calm(c, p): return step
	var q := _by(c, p.pos)
	if q == Vector3.INF: return step
	var l := Vector2(step.x, step.z).length()
	var dp := Vector3(q.x - p.pos.x, 0.0, q.z - p.pos.z)
	var d := dp.length()
	if l < 0.0001 or d > ROUND_R or d < 0.0001: return step
	var dir := Vector3(step.x, 0.0, step.z) / l
	var ahead := dir.dot(dp / d)
	if ahead <= 0.0: return step
	var side := Vector3(-dir.z, 0.0, dir.x)
	if side.dot(dp) > 0.0: side = -side
	var ly: Dictionary = c.layers[p.layer]
	if c._walk_at(ly, c._cell(ly, p.pos + side * 0.6)) == 0: side = -side
	var w := clampf((ROUND_R - d) / 0.8, 0.0, 1.0) * ahead
	return (dir + side * w * 1.8).normalized() * l

## crowd._process, after the crowd's own spacing
static func apart(c, dt: float) -> void:
	if not ON: return
	var s: Dictionary = c.l1006
	s.a_t = float(s.get("a_t", 0.0)) + dt
	if s.a_t < APART_S or not s.has("by"): return
	dt = s.a_t; s.a_t = 0.0
	var by: Dictionary = s.by
	for p: Dictionary in c.people:
		var o: Vector3 = p.pos
		if not by.has(Vector2i(floori(o.x), floori(o.z))): continue
		if not p.active or (p.state != "walk" and p.state != "react") or p.get("u371_on", false) or not _calm(c, p): continue
		var q := _by(c, o)
		if q == Vector3.INF: continue
		var v := Vector3(o.x - q.x, 0.0, o.z - q.z)
		var d := v.length()
		if d >= BODY_R: continue
		v = v / d if d > 0.02 else Vector3(sin(float(p.yaw)), 0.0, cos(float(p.yaw)))
		var ly: Dictionary = c.layers[p.layer]
		var m := minf(BODY_R - d, EASE * dt)
		for turn in [0.0, 1.1, -1.1]:
			var np: Vector3 = o + v.rotated(Vector3.UP, turn) * m
			if c._walk_at(ly, c._cell(ly, np)) != 0: p.pos = np; break

## the last four places they set out from: the same two in turn?
static func _to_and_fro(p: Dictionary) -> bool:
	var at: PackedVector3Array = p.get("l1006_at", PackedVector3Array())
	if at.is_empty() or at[-1].distance_to(p.pos) > SAME_R:
		at.append(p.pos)
		if at.size() > 4: at.remove_at(0)
		p.l1006_at = at
	return at.size() == 4 and at[3].distance_to(at[1]) < SAME_R and at[2].distance_to(at[0]) < SAME_R

## crowd._go, once l916 has had its chance to move them on: true when somebody penned in stays where they are
static func pen(c, p: Dictionary) -> bool:
	if not ON or not _calm(c, p) or p.get("keeper", false) or p.get("tipper", false) or p.has("l495c"): return false
	var ly: Dictionary = c.layers[p.layer]
	if not _to_and_fro(p) and (int(c._piece) == 0 or not ly.has("l916_n") or int(ly.l916_n[c._piece - 1]) >= PEN): return false
	if c.rng.randf() < PEN_WALK: return false
	c._piece = 0
	preload("res://scripts/level/use371/use371.gd")._release(p)
	c._react(p, "idle" if p.react == "look" else "look", c.rng.randf_range(5.0, 10.0))
	return true

## crowd._follow, at the end of a walk: how long a keeper stands
static func stay(p: Dictionary, secs: float) -> float:
	return secs * 1.8 if ON and p.get("keeper", false) and p.get("lib", false) else secs

## l763.ease (calm172's spacing): a walker beside somebody who stands, close but clear of them
static func lets_by(a: Dictionary, b: Dictionary, dd: float) -> bool:
	return ON and dd >= PASS_GAP and (a.state == "walk") != (b.state == "walk") and a.get("lib", false) and b.get("lib", false)
