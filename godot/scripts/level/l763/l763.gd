extends RefCounted
## l763 (2026-12-23, `--no-l763` = off): townsfolk in free roam no longer get stuck, circle or repeat themselves. Found with
## l763_log.gd (`--l763-log=`): Vesk at two spots in each area of a finished save. Existing people, clips and paths only.
##   PASS     a walker who met someone standing at a prop (a rail, a bench, a stall) was pushed straight back by calm172's spacing
##            and walked into them on the spot, up to 28 s; two walkers head on held each other up the same way. The walker now
##            steps round (farlife360's rule), and two head on each keep to their own right.
##   STALL    a calm walker who still gets no nearer to the next path point for STALL_S skips it; after GIVE_UP_S they stop,
##            look round and pick somewhere else. A prop spot they were heading for goes back to use371.
##   HOPS     crowd.gd's cheering list after the Crane Bot is half hops, and it never ended. PARTY_S after the boss (at once after a
##            Continue) people are back to the freed areas' list, and nobody hops, waves or shouts twice running. People right next
##            to a standing Vesk hopped again each time their clip changed: now once in HOP_S.
##   CARRY    a dock worker bending to lift, hand over or set down a crate stepped on the spot (the walking carry clip kept
##            playing): they stand (crowd256, farlife360).
##   SHOUT    the shouting goat on the terrace path (life48) shouted without a pause: a shout, then a look or a breather.
##   KEEPERS  a stall's keeper paced and hopped in their few metres; they stand and look about longer between walks.
##   TIPPER   the grateful citizen with a tip has to come within 2.6 m; with Vesk standing off the walk grid they jogged on the
##            spot at its edge. They speak from there now (up to 4.5 m), and go back to their own patch afterwards: they
##            kept a 4 x 4 m home where Vesk had stood and paced in it for good.
## The panic is untouched: STALL, HOPS and SHOUT only for calm or freed people. Phones keep the old behaviour.
const L827 := preload("res://scripts/level/l827/l827.gd")   # l827: sooner when it is Vesk who stands there
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-l763") and not Device.phone()
static var O805: bool = not OS.get_cmdline_user_args().has("--no-o805")
const LOOK_S := 0.125
const STALL_S := 1.6
const GIVE_UP_S := 3.2
const PARTY_S := 75.0
const HOP_S := 9.0
const GEST := ["hop", "wave", "shout"]
static var stats := {skip = 0, gave_up = 0}

static func _calm(c, p: Dictionary) -> bool:
	return (c.calm or p.get("lib", false)) and p.flee_from == Vector3.ZERO and p.role != "evac"

## crowd._follow, before the step: true when this walker stopped trying
## o805: looked at LOOK_S apart instead of every step (0.11-0.17 ms a frame in the cloud for some 25 walkers, most of this piece's cost)
static func stalled(c, p: Dictionary, tgt: Vector3, dt: float) -> bool:
	if O805:
		var gap: float = c.t - float(p.get(&"o805", 0.0)) + LOOK_S      # since the last look; someone who stood in between starts afresh
		dt = gap if gap < LOOK_S * 3.0 else dt
		p.o805 = c.t + LOOK_S
	if not ON or not _calm(c, p) or p.get("tipper", false): return false
	var d := Vector2(tgt.x - p.pos.x, tgt.z - p.pos.z).length()
	var w: Dictionary = p.get_or_add("l763", {pi = -1, tgt = tgt, best = d, t = 0.0, skip = false, at = p.pos})
	if w.pi != p.pi or w.tgt != tgt:
		# a new point starts the count again only for someone who has moved: a skipped point does not, nor does the new path
		# asked for every frame by a walker whose way round Vesk is blocked
		w.pi = p.pi; w.tgt = tgt; w.best = d
		if p.pos.distance_to(w.at) > 0.6: w.at = p.pos; w.t = 0.0; w.skip = false
	elif d < float(w.best) - 0.25 and L827.gained(p, w):
		w.best = d; w.t = 0.0; w.skip = false; w.at = p.pos
	w.t = float(w.t) + dt
	if w.t > STALL_S and not w.skip:
		w.skip = true
		if p.pi + 1 < p.path.size() and _clear(c, p, p.path[p.pi + 1]): p.pi += 1; stats.skip += 1
	if w.t < L827.patience(c, p, GIVE_UP_S): return false
	p.erase("l763"); stats.gave_up += 1
	preload("res://scripts/level/use371/use371.gd")._release(p)
	p.erase("l495_last")
	c._react(p, "look", c.rng.randf_range(1.0, 2.2))
	return true

## open floor all the way to a path point
static func _clear(c, p: Dictionary, to: Vector3) -> bool:
	var ly: Dictionary = c.layers[p.layer]
	var n := ceili(p.pos.distance_to(to) / 0.4)
	for k in range(1, n + 1):
		if c._walk_at(ly, c._cell(ly, p.pos.lerp(to, float(k) / n))) == 0: return false
	return true

## farlife360.give: the extra sideways share for x when x and y walk head on (each to their own right)
static func head_on(x: Dictionary, y: Dictionary, kx: Vector3) -> Vector3:
	if not ON or x.state != "walk" or y.state != "walk" or cos(float(x.yaw) - float(y.yaw)) > -0.3: return Vector3.ZERO
	return Vector3(-cos(float(x.yaw)), 0.0, sin(float(x.yaw))) * kx.length() * 1.5

## calm172: how x gives way (v) to y, who stays put at a prop or in the queue: a walker goes round
static func round_them(x: Dictionary, y: Dictionary, v: Vector2) -> Vector2:
	if not ON or x.state != "walk" or y.state != "react": return v
	return preload("res://scripts/level/farlife360/farlife360.gd").give2(x, y, v * 0.6)

## what calm people do at the end of a walk
static func acts(c, p: Dictionary, was: Array) -> Array:
	if not ON or not (c.calm or p.get("lib", false)): return was
	var out := was
	if c.calm:
		if not c.has_meta("l763_calm"): c.set_meta("l763_calm", c.t)
		var at: float = c.get_meta("l763_calm")
		if at < 40.0 or c.t - at > PARTY_S: out = ["idle", "look", "wave", "idle", "hop", "look"]
	if p.get("keeper", false): out = ["idle", "look"]
	if p.react in GEST: out = out.filter(func(a): return a != p.react)
	return out

## ... and for how long: a stall's keeper minds a 5 x 5 m patch, and paced from end to end of it every few seconds
static func stay(p: Dictionary, secs: float) -> float:
	return secs * 3.5 if ON and p.get("keeper", false) and p.get("lib", false) else secs

## crowd's push away from Vesk: may this person jump back (again)?
static func may_hop(c, p: Dictionary) -> bool:
	if not ON or not _calm(c, p): return true
	if c.t < float(p.get("l763_hop", -1e9)): return false
	p.l763_hop = c.t + HOP_S
	return true

## standing with a crate in the arms (life495's cargo), in the walking carry clip
static func bent(p: Dictionary) -> bool:
	return ON and p.state == "react" and p.anim == "carry"

## life48: a shouter's clip at time t
static func shouter(clip: String, t: float, ph: float) -> String:
	if not ON or clip != "shout": return clip
	var u := fmod(t + ph * 3.1, 11.0)
	return "shout" if u < 2.6 else ("look" if u < 6.0 else "idle")

## liberation._tip_step: as near to Vesk as the floor lets them
static func tip_near(c, p: Dictionary, d: float) -> bool:
	if not ON or d > 4.5 or p.state != "walk" and p.state != "react": return false
	var to: Vector2i = c._nearest_walk(c.layers[p.layer], Game.player.global_position)
	return to.x >= 0 and c._cell(c.layers[p.layer], p.pos).distance_squared_to(to) <= 2

static func tip_over(p: Dictionary, tp: Dictionary) -> void:
	if ON: p.home = tp.home; p.area_home = tp.home
