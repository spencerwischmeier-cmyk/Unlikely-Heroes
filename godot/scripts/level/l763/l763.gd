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
## HOPS and SHOUT are for calm or freed people only. Phones keep the old behaviour.
## l795 (`--no-l795` = off): the same during the panic (`--l763-panic`, `--l763-fight`). STALL and ELBOW leave freed areas alone.
##   STALL    a runner boxed in by Vesk in a narrow place jogged at him for up to 16 s. They give up sooner than calm people
##            (P_SKIP_S, P_GIVE_UP_S), take a scared look and run somewhere else.
##   ELBOW    whoever stops where someone already stands takes a few more steps to the nearest free floor; two standing people too
##            close ease apart slowly, and a passer-by goes round a stander without moving them. They were shoved about, sliding in a
##            standing clip.
##   HIDING   the people crouching on Dock Plaza and the docks (life43) never moved while the city panicked: with no bot near they
##            put their head up for a look now and then.
##   MABBET   the stallkeeper waved (or hopped, once her job was done) for as long as Vesk stood by: a wave, then a rest.
const L827 := preload("res://scripts/level/l827/l827.gd")   # l827: sooner when it is Vesk who stands there
const L1006 := preload("res://scripts/level/l1006/l1006.gd")
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-l763") and not Device.phone()
static var ON795: bool = ON and not OS.get_cmdline_user_args().has("--no-l795")
static var O805: bool = not OS.get_cmdline_user_args().has("--no-o805")
const LOOK_S := 0.125
const STALL_S := 1.6
const GIVE_UP_S := 3.2
const P_SKIP_S := 0.7
const P_GIVE_UP_S := 1.5
const HELD_S := 0.35
const ELBOW := 1.15          # m, calm172's MIN_GAP
const ELBOW_R := 3           # cells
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
	if not ON or p.get("tipper", false): return false
	var scared := not _calm(c, p)
	if scared and (not ON795 or c.calm): return false
	var d := Vector2(tgt.x - p.pos.x, tgt.z - p.pos.z).length()
	var w: Dictionary = p.get_or_add("l763", {pi = -1, tgt = tgt, best = d, t = 0.0, skip = false, at = p.pos})
	if w.pi != p.pi or w.tgt != tgt:
		# a new point starts the count again only for someone who has moved: a skipped point does not, nor does the new path
		# asked for every frame by a walker whose way round Vesk is blocked
		w.pi = p.pi; w.tgt = tgt; w.best = d
		if p.pos.distance_to(w.at) > 0.6: w.at = p.pos; w.t = 0.0; w.skip = false
	elif d < float(w.best) - 0.25 and (scared or L827.gained(p, w)):
		w.best = d; w.t = 0.0; w.skip = false; w.at = p.pos
	w.t = float(w.t) + dt
	if w.t > (P_SKIP_S if scared else STALL_S) and not w.skip:
		w.skip = true
		if p.pi + 1 < p.path.size() and _clear(c, p, p.path[p.pi + 1]): p.pi += 1; stats.skip += 1
	if w.t < (P_GIVE_UP_S if scared else L827.patience(c, p, GIVE_UP_S)): return false
	p.erase("l763"); stats.gave_up += 1
	preload("res://scripts/level/use371/use371.gd")._release(p)
	p.erase("l495_last")
	if scared:
		c._leave_queue(p)
		c._react(p, preload("res://scripts/level/danger364/danger364.gd").pick(c, p, ["look", "look", "cower", "shout"]), c.rng.randf_range(0.6, 1.3))
		return true
	c._react(p, "look", c.rng.randf_range(1.0, 2.2))
	return true

## crowd._follow, at the end of a walk with nothing special there: true when they walk on to free floor close by
static func elbow(c, p: Dictionary) -> bool:
	if not ON795 or c.calm or p.get("lib", false) or p.role == "evac" or p.get("d364_cv", false): return false
	var n: int = p.get("l795_n", 0)
	p.l795_n = 0
	if n >= 2 or not _taken(c, p, p.pos): return false
	var ly: Dictionary = c.layers[p.layer]
	var me: Vector2i = c._cell(ly, p.pos)
	var h := Vector3(sin(float(p.yaw)), 0.0, cos(float(p.yaw)))
	var best := Vector3.INF; var bs := INF
	for dz in range(-ELBOW_R, ELBOW_R + 1):
		for dx in range(-ELBOW_R, ELBOW_R + 1):
			var cc := me + Vector2i(dx, dz)
			if c._walk_at(ly, cc) != 1: continue
			var w: Vector3 = c._world(ly, cc)
			var v := Vector3(w.x - p.pos.x, 0.0, w.z - p.pos.z)
			var s := v.length() - v.normalized().dot(h)      # near, and rather onward than back
			if v.length() < 0.6 or s >= bs or _taken(c, p, w) or not _clear(c, p, w): continue
			bs = s; best = w
	if best == Vector3.INF: return false
	p.l795_n = n + 1
	p.dest = c._cell(ly, best); p.path = PackedVector3Array([best]); p.pi = 0
	return true

## somebody else (or Vesk) stands at `at`, or is about to stop there
static func _taken(c, p: Dictionary, at: Vector3) -> bool:
	if Vector2(c._pp.x - at.x, c._pp.z - at.z).length() < ELBOW and absf(c._pp.y - at.y) < 2.0: return true
	for q in c.people:
		if q.layer != p.layer or q.state == "gone" or is_same(q, p): continue
		var o: Vector3 = q.pos
		if q.state == "walk":
			if q.path.is_empty() or q.pi < q.path.size() - 1: continue
			o = q.path[q.path.size() - 1]
		if absf(o.x - at.x) < ELBOW and absf(o.z - at.z) < ELBOW and Vector2(o.x - at.x, o.z - at.z).length() < ELBOW: return true
	return false

## calm172: two people standing a little too close ease apart (m this frame, for the pair)
static func ease(a: Dictionary, b: Dictionary, dd: float, move: float, dt: float) -> float:
	if L1006.lets_by(a, b, dd): return 0.0
	if not ON795 or ((a.get("lib", false) or b.get("lib", false)) and not L1006.ON) or dd < 0.6 or a.state == "walk" or b.state == "walk": return move
	return minf(move, 0.5 * dt)

## farlife360.give: what a stander gives way to a walker. Every passer-by slid them along a little, up to 1.5 s at a time; now only
## one who walks right into them does, or one held up by them (between two people 1.1 m apart nobody else got through)
static func share(x: Dictionary, y: Dictionary, was: float) -> float:
	if not ON795 or ((x.get("lib", false) or y.get("lib", false)) and not L1006.ON): return was      # l1006: in freed areas too
	if Vector2(x.pos.x - y.pos.x, x.pos.z - y.pos.z).length() < 0.55: return was
	return was if y.has("l763") and float(y.l763.t) > HELD_S else 0.0

## life43: what someone who hides does at time t (each at their own moments)
static func hiding(life: Node, who: Dictionary, t: float) -> String:
	if not ON795: return "cower"
	var u := fmod(t + float(who.rate) * 97.0, 15.0)
	if u > 2.8: return "cower"
	var c := life.get_parent().get_node_or_null("Panic/Crowd")
	if c != null:
		for b in c.bots: if (b as Vector3).distance_squared_to((who.node as Node3D).global_position) < 625.0: return "cower"
	return "look"

## side_jobs: Mabbet's clip, `near_t` s after Vesk came up
static func mabbet(clip: String, near_t: float) -> String:
	if not ON795 or clip == "idle": return clip
	return clip if fmod(near_t, 14.0) < 3.0 else "idle"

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
