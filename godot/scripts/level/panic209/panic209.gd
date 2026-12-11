extends RefCounted
## panic209 (H17): crowd panic flow in fights. Level 1 people panic away from the danger instead of into it.
## Watching the plaza / docks / terrace / gardens fights (`--panic209-log`) showed citizens running at the bots they flee
## (the flee goal was "far from the threat" as the crow flies, but the walk-grid path to it went right past the bot or through
## Vesk's fight), people leaving the keep-clear area (docks105) by its far side, through the middle of the fight, and walkers
## brushing through bots that crossed their path. Hooks in crowd.gd (three lines), both only while a fight is on (crowd.d105 set):
##   VET    every new walk path is checked once: it must not pass within PATH_BOT_R of a live bot and, for someone outside the
##          fight circle, must not cut into the middle of it (within PATH_FIGHT_R of Vesk); someone inside must head out, not
##          deeper in. A bad path gets a new goal: the best of a few open cells around, scored on the straight line to it
##          (clear of bots, pointing away from Vesk and the nearest bot, outside the keep-clear area when any such cell is
##          open, and not where others already stand or are headed), then a fresh path. At most MAX_TRIES per person,
##          then the path is kept (never a loop).
##   STEER  a walker with a bot ahead within STEER_R bends round it on the side away from it (walkable cells only), and one
##          whose next leg heads straight at a bot within AHEAD_R is given a new safe goal (at most every RECHECK s).
##          A walker circling a path point (the monitor's "circle": over ~240 deg of turning the same way in about a second,
##          seen at the plaza's south steps) skips that point, or asks for a new path at the last one.
##   OFF A BLOCKED SPOT  some Pier queue slots lie on cells the walk grid calls blocked; a queuer sent off in a fight could not
##          take a step (every next cell was "blocked" too) and stood there re-pathing. crowd._follow now lets a step out of a
##          blocked spot through (one condition on its existing check).
## Cost: VET samples a new path at 1 m steps (first 30 m) against a handful of bots, only in a fight and only on a new
## path (crowd.gd already spends at most 3 paths a frame); a new goal scores 16 cells against the crowd (~60 reroutes a fight);
## STEER is a few distance checks per walker per frame. No nodes,
## nothing allocated per frame. Voice and calm-area reactions are not touched. Off with `--no-panic209`.

const D105 := preload("res://scripts/level/docks105/fight_clear.gd")
const PATH_BOT_R := 3.5
const PATH_FIGHT_R := 7.0
const MAX_TRIES := 3
const STEER_R := 2.6
const AHEAD_R := 8.0
const RECHECK := 0.8
const CANDS := 16        # goal cells tried per new goal
const CROWD_K := 1.2     # score lost per person already at / headed for a goal
const SPIN_T := 1.2      # s: how long turning is remembered
const SPIN_MAX := 4.2    # rad (~240 deg) of turning the same way within about that time = circling

static var ON: bool = not OS.get_cmdline_user_args().has("--no-panic209")
static var stats := {"vetted": 0, "rerouted": 0, "kept": 0, "steered": 0, "turned": 0, "unspun": 0, "nodest": 0}

static func _fight(c) -> bool:
	return not c.d105.is_empty() and not c.calm

## after a fresh path (crowd._step, walk): true when the path was bad and a new one is wanted (the caller returns)
static func vet(c, p: Dictionary) -> bool:
	if not _fight(c) or (p.path as PackedVector3Array).is_empty(): return false
	if p.role == "evac" and p.slot >= 0 and p.flee_from == Vector3.ZERO: return false   # queuing for the shuttle: their own route
	stats.vetted += 1
	if not _bad(c, p, p.path):
		p.p209_n = 0
		return false
	var n: int = p.get("p209_n", 0)
	if n >= MAX_TRIES:
		p.p209_n = 0; stats.kept += 1
		return false
	var to := safe_dest(c, p)
	if to.x < 0:
		p.p209_n = 0; stats.kept += 1
		return false
	p.p209_n = n + 1
	p.dest = to; p.want_path = true
	stats.rerouted += 1
	return true

## the path passes a live bot, or cuts into the fight (from outside), or goes deeper in (from inside)
static func _bad(c, p: Dictionary, path: PackedVector3Array) -> bool:
	var vp: Vector3 = c.d105.pl
	var start: Vector3 = p.pos
	var d0 := _flat(start, vp)
	var inside := d0 < D105.FIGHT_R
	var prev := start
	var walked := 0.0
	for k in path.size():
		var q: Vector3 = path[k]
		var seg := _flat(prev, q)
		var steps := maxi(1, int(ceil(seg)))
		for s in steps:
			var x: Vector3 = prev.lerp(q, float(s + 1) / steps)
			if absf(x.y - vp.y) < 4.0:
				var dv := _flat(x, vp)
				if not inside and dv < PATH_FIGHT_R: return true
				if inside and dv < d0 - 1.5: return true
			for b in c.bots:
				if absf((b as Vector3).y - x.y) < 3.0 and _flat(x, b) < PATH_BOT_R: return true
		walked += seg
		if walked > 30.0: break
		prev = q
	return false

## a goal cell around p that is open, outside the keep-clear area, with a straight line to it that stays off the bots and
## points away from the fight; (-1, -1) when none of the candidates is any good
static func safe_dest(c, p: Dictionary) -> Vector2i:
	var ly: Dictionary = c.layers[p.layer]
	var vp: Vector3 = c.d105.pl
	var away: Vector3 = p.pos - vp; away.y = 0.0
	var nb := _nearest_bot(c, p.pos)
	if nb != Vector3.INF and _flat(nb, p.pos) < 10.0:
		var ab: Vector3 = p.pos - nb; ab.y = 0.0
		away = away.normalized() + ab.normalized() * 1.5 if ab.length() > 0.01 else away
	away = away.normalized() if away.length() > 0.01 else Vector3(1, 0, 0)
	var best := Vector2i(-1, -1); var best_s := -1e9
	for k in CANDS:
		var r: float = 8.0 + 26.0 * c.rng.randf()
		var dir := away.rotated(Vector3.UP, c.rng.randf_range(-1.7, 1.7)) if k < CANDS - 4 else Vector3(1, 0, 0).rotated(Vector3.UP, c.rng.randf() * TAU)
		var at: Vector3 = p.pos + dir * r
		var cell: Vector2i = c._cell(ly, at)
		if c._walk_at(ly, cell) != 1: continue
		var w: Vector3 = c._world(ly, cell)
		var s := _line_score(c, p.pos, w, away)
		if D105.blocked(c, w): s -= 6.0          # still inside the fight's area: only when nothing outside it is open
		s -= _crowded(c, p, cell, w) * CROWD_K
		if s > best_s: best_s = s; best = cell
	if best.x < 0: stats.nodest += 1
	return best

## how many others stand near w or are already headed for a goal near it (a choke such as the plaza's south steps filled up
## when every runner picked the same best way out)
static func _crowded(c, p: Dictionary, cell: Vector2i, w: Vector3) -> int:
	var n := 0
	for q in c.people:
		if q == p or q.state == "gone" or q.layer != p.layer: continue
		if _flat(q.pos, w) < 4.0: n += 1
		elif q.state == "walk" and (q.dest as Vector2i).distance_squared_to(cell) < 16: n += 1
	return n

static func _line_score(c, a: Vector3, b: Vector3, away: Vector3) -> float:
	var v: Vector3 = b - a; v.y = 0.0
	var l := v.length()
	if l < 0.5: return -1e9
	var dir := v / l
	var s := dir.dot(away) * 4.0
	var clear := 99.0
	for bot in c.bots:
		var bp: Vector3 = bot
		if absf(bp.y - a.y) > 4.0: continue
		var u := clampf((bp - a).dot(dir) / l, 0.0, 1.0)
		var q: Vector3 = a + v * u
		clear = minf(clear, _flat(q, bp))
	if clear < PATH_BOT_R: s -= 10.0 + (PATH_BOT_R - clear) * 3.0
	s += minf(clear, 10.0) * 0.3
	return s

## the walking step (crowd._follow): bend round a bot just ahead; re-goal a walker heading straight at one
static func steer(c, p: Dictionary, step: Vector3, dt: float) -> Vector3:
	if not _fight(c): return step
	var l := step.length()
	if l < 0.0001: return step
	var dir := step / l
	_unspin(c, p, dir, dt)
	if c.bots.is_empty(): return step
	var nb := _nearest_bot(c, p.pos)
	if nb == Vector3.INF: return step
	var to: Vector3 = nb - p.pos; to.y = 0.0
	var d := to.length()
	if d > AHEAD_R or d < 0.01: return step
	var ahead := dir.dot(to / d)
	# heading straight at it: a new goal away from it (not too often)
	if ahead > 0.6 and d > 1.2 and c.t >= p.get("p209_rt", 0.0):
		p.p209_rt = c.t + RECHECK
		var cell := safe_dest(c, p)
		if cell.x >= 0:
			p.dest = cell; p.want_path = true; p.p209_n = 0
			stats.turned += 1
	if d > STEER_R or ahead < -0.2: return step
	var side := Vector3(-dir.z, 0, dir.x)
	if side.dot(to) > 0.0: side = -side
	var w := clampf((STEER_R - d) / (STEER_R - 0.6), 0.0, 1.0) * (0.6 + maxf(ahead, 0.0))
	var nd := (dir + side * w * 1.8).normalized()
	var ly: Dictionary = c.layers[p.layer]
	if c._walk_at(ly, c._cell(ly, p.pos + nd * maxf(l, 0.3))) == 0: return step
	stats.steered += 1
	return nd * l

## a walker circling a path point (it keeps turning the same way without reaching it): skip that point, or re-path at the end
static func _unspin(c, p: Dictionary, dir: Vector3, dt: float) -> void:
	var a := atan2(dir.x, dir.z)
	var spin: float = p.get("p209_sp", 0.0) * exp(-dt / SPIN_T)
	if p.has("p209_a"): spin += angle_difference(p.p209_a, a)
	p.p209_a = a
	if absf(spin) > SPIN_MAX:
		spin = 0.0
		stats.unspun += 1
		if p.pi + 1 < (p.path as PackedVector3Array).size(): p.pi += 1
		else: p.want_path = true
	p.p209_sp = spin

static func _nearest_bot(c, pos: Vector3) -> Vector3:
	var best := Vector3.INF; var bd := 1e9
	for b in c.bots:
		var bp: Vector3 = b
		if absf(bp.y - pos.y) > 3.0: continue
		var d := _flat(bp, pos)
		if d < bd: bd = d; best = bp
	return best

static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
