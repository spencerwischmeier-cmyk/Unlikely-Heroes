extends Node
## danger364 (2026-12-13): citizens react believably when danger is near. Existing crowd/panic/life systems, clips and models
## only; nothing on Vesk; panic stays frantic. Off with `--no-danger364`. Logger: danger364_log.gd (`--danger364-log=<dir>/<tag>`).

static func a(f: String) -> bool: return OS.get_cmdline_user_args().has(f)
static var ON := not a("--no-danger364")

## recent blasts (FX.explosion calls boom(): bot deaths, bombs, hazard blasts, the Crane Bot's slams), kept ~6 s
static var booms: Array = []          # [time_s, pos, scale]

static func now() -> float: return preload("res://scripts/level/f939/f939.gd").sec()

## fx.gd hook (one line in FX.explosion): remember a blast for the crowd (and the logger), whatever ON is
static func boom(pos: Vector3, scale: float) -> void:
	var t := now()
	booms.append([t, pos, scale])
	while booms.size() > 0 and t - float(booms[0][0]) > 6.0: booms.pop_front()
	if booms.size() > 48: booms.pop_front()

const DANGER_R := 15.0          # m: a live bot or a fresh blast this near is danger
const FIGHT_R := 24.0           # m round Vesk while a fight runs
const CALM_ANIMS := ["idle", "wave", "hop", "sneak", "carry", "look"]
const HOLD_MIN := 0.2           # s: a calm person looks toward the danger this long (random up to HOLD_MAX) before running
const HOLD_MAX := 0.7
const COVER_R := 6              # cells (1 m): how far a person runs to cower by cover
const SCARED_ACTS := ["look", "look", "shout", "cower", "shout"]

## a freed person running from a threat (crowd._go): the panic pace, not the calm stroll
static func flees(p: Dictionary) -> bool: return ON and p.flee_from != Vector3.ZERO

## the nearest danger round pos (a live bot, a blast in the last 4 s, a running fight's middle), or Vector3.INF
static func danger_at(c, pos: Vector3) -> Vector3:
	var best := Vector3.INF; var bd := DANGER_R * DANGER_R
	for b in c.bots:
		var bv: Vector3 = b
		if absf(bv.y - pos.y) > 6.0: continue
		var d := Vector2(bv.x - pos.x, bv.z - pos.z).length_squared()
		if d < bd: bd = d; best = bv
	if best != Vector3.INF: return best
	var t := now()
	for i in range(booms.size() - 1, -1, -1):
		var bm: Array = booms[i]
		if t - float(bm[0]) > 4.0: break
		var bp: Vector3 = bm[1]
		if absf(bp.y - pos.y) < 8.0 and Vector2(bp.x - pos.x, bp.z - pos.z).length_squared() < DANGER_R * DANGER_R: return bp
	var dd: Dictionary = c.d105
	if not dd.is_empty():
		var pl: Vector3 = dd.pl
		if absf(pl.y - pos.y) < 6.0 and Vector2(pl.x - pos.x, pl.z - pos.z).length_squared() < FIGHT_R * FIGHT_R: return pl
	return Vector3.INF

## a stable 0..1 number per person and moment (no draw from the crowd's own RNG, so the crowd's other picks stay the same)
static func _h(p: Dictionary, salt: int) -> float:
	var x := int(p.node.get_instance_id()) * 2654435761 + salt * 40503 + int(now() * 7.0)
	x = (x ^ (x >> 13)) * 1274126177
	return float((x ^ (x >> 16)) & 0xFFFF) / 65535.0

## LOOK THEN FLEE (crowd._go and crowd.d105_leave, as a person is sent running): someone calm (idle, waving, hopping, strolling, carrying) first
## turns to look at the danger for 0.2-0.7 s (a different time each), then runs. Before, the run clip cut in the same frame,
## and a fight starting sent everyone round it off in the same frame. True when it took over (the run starts in held()).
static func startle(c, p: Dictionary, fight := false) -> bool:
	if not ON or p.state != "walk": return false
	if now() < float(p.get("d364_until", 0.0)): return true        # already taking it in: the run starts when that ends
	if not (String(p.anim) in CALM_ANIMS): return false
	var th := danger_at(c, p.pos)
	if th == Vector3.INF and fight and not (c.d105 as Dictionary).is_empty(): th = c.d105.pl      # sent out of a fight (docks105)
	if th == Vector3.INF and p.flee_from == Vector3.ZERO: return false      # no danger: the city's everyday panic runs on as before
	p.d364_until = now() + lerpf(HOLD_MIN, HOLD_MAX, _h(p, 1))
	p.d364_go = true
	p.d364_at = th if th != Vector3.INF else p.flee_from
	c._play(p, "look", 0.15)
	return true

## stopped to look at the danger right now (farlife360's push counts them as standing)
static func holding(p: Dictionary) -> bool:
	return p.get("d364_go", false) and now() < float(p.get("d364_until", 0.0))

## crowd._step (walk state): a person still taking in the danger stands and turns to it; then the run starts
static func held(c, p: Dictionary, dt: float) -> bool:
	if not p.get("d364_go", false): return false
	if now() < float(p.d364_until):
		c._face(p, (p.d364_at as Vector3) - p.pos, dt, 9.0)
		return true
	p.d364_go = false
	if String(p.anim) == "look": c._play(p, p.run_clip, 0.2, p.speed / 5.0)
	return false

## FLEE DIRECTION (crowd._go's pick of the far one of a few cells): far from the threat as before, but a cell whose way out
## heads toward the threat or crosses Vesk's line of fire scores low, and each person leans a different way (spread, not
## everyone to the same far corner)
static func flee_score(c, p: Dictionary, cell: Vector3, k: int) -> float:
	var th: Vector3 = p.flee_from
	var s := cell.distance_to(th)
	if not ON: return s
	var go := Vector3(cell.x - p.pos.x, 0.0, cell.z - p.pos.z)
	var away := Vector3(p.pos.x - th.x, 0.0, p.pos.z - th.z)
	if go.length_squared() > 0.01 and away.length_squared() > 0.01:
		var cosv := go.normalized().dot(away.normalized())
		if cosv < -0.2: s -= 12.0                           # back past the threat
		elif cosv < 0.3: s -= 4.0                           # across its face
	var dd: Dictionary = c.d105
	if not dd.is_empty():
		var pl: Vector3 = dd.pl
		for b in c.bots:
			var bv: Vector3 = b
			if bv.distance_to(pl) > 25.0: continue
			for f in [0.33, 0.66, 1.0]:
				var q: Vector3 = p.pos.lerp(cell, f)
				if _seg_d2(q, pl, bv) < 2.25: s -= 8.0; break
	return maxf(s + _h(p, 10 + k) * 6.0, 0.001)

## squared xz distance from q to the segment a-b (inner part only; INF off its ends)
static func _seg_d2(q: Vector3, a: Vector3, b: Vector3) -> float:
	var sx := b.x - a.x; var sz := b.z - a.z
	var l2 := sx * sx + sz * sz
	if l2 < 1.0: return INF
	var u := ((q.x - a.x) * sx + (q.z - a.z) * sz) / l2
	if u < 0.05 or u > 0.95: return INF
	var dx := a.x + sx * u - q.x; var dz := a.z + sz * u - q.z
	return dx * dx + dz * dz

## the stop a walker makes at the end of its way (crowd._follow): with danger near nobody waves or hops; someone who ran to
## cover cowers there
static func pick(c, p: Dictionary, acts: Array) -> String:
	if ON and p.get("d364_cv", false): return "cower"
	if ON and not c.calm and danger_at(c, p.pos) != Vector3.INF: return SCARED_ACTS[int(_h(p, 3) * SCARED_ACTS.size()) % SCARED_ACTS.size()]
	return preload("res://scripts/level/l949/l949.gd").aim(c, p, acts.pick_random())      # l949: at somebody

## NEAREST COVER (crowd._follow, cower picked): someone about to cower in the open runs first to the nearest spot beside
## something solid (a blocked walk cell: wall, stall, crate stack) within 6 m, on the side away from the danger when there is
## one, and cowers there. True when it sent them.
static func to_cover(c, p: Dictionary) -> bool:
	if not ON: return false
	if p.get("d364_cv", false): p.d364_cv = false; return false     # arrived: cower here
	var ly: Dictionary = c.layers[p.layer]
	var me: Vector2i = c._cell(ly, p.pos)
	var th := danger_at(c, p.pos)
	var best := Vector2i(-1, -1); var bs := INF; var here_ok := false
	for dz in range(-COVER_R, COVER_R + 1):
		for dx in range(-COVER_R, COVER_R + 1):
			var cc := Vector2i(me.x + dx, me.y + dz)
			if c._walk_at(ly, cc) == 0 or not _beside_block(c, ly, cc): continue
			var dist := Vector2(dx, dz).length()
			if dist > COVER_R: continue
			if dist < 1.5: here_ok = true; break
			var s := dist
			if th != Vector3.INF:
				var w: Vector3 = c._world(ly, cc)
				if Vector2(w.x - th.x, w.z - th.z).length() < Vector2(p.pos.x - th.x, p.pos.z - th.z).length() - 1.0: s += 6.0   # toward the danger
			if s < bs: bs = s; best = cc
		if here_ok: break
	if here_ok or best.x < 0: return false
	p.dest = best; p.want_path = true; p.state = "walk"; p.d364_cv = true
	p.speed = 4.4 + _h(p, 4) * 1.0
	c._play(p, p.run_clip, 0.2, p.speed / 5.0)
	return true

## a walkable cell with a blocked cell (inside the layer: not the island's edge) right next to it
static func _beside_block(c, ly: Dictionary, cc: Vector2i) -> bool:
	for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n: Vector2i = cc + o
		if n.x < 0 or n.y < 0 or n.x >= int(ly.w) or n.y >= int(ly.h): continue
		if c._walk_at(ly, n) == 0: return true
	return false

## CALM BY DANGER (this node, 5 times a second): someone strolling at a calm pace (a freed person's run2, a sneak) or idling,
## waving or hopping when danger comes within 15 m is not left at it: a stroller looks, then runs away from it (startle +
## crowd._go with the threat); one standing turns to watch it (look / shout). Evacuees with their luggage keep heading for
## the shuttle (taking it off would pop the bag away).
var crowd: Node
var scan_t := 0.0
var watchers: Array = []
func _process(dt: float) -> void:
	if not ON: return
	# watchers turn to what they watch (eased, as crowd._face does), until their look ends
	if not watchers.is_empty():
		var keep: Array = []
		for p in watchers:
			if p.state != "react" or not p.has("d364_watch"): p.erase("d364_watch"); continue
			crowd._face(p, (p.d364_watch as Vector3) - p.pos, dt, 4.0)
			keep.append(p)
		watchers = keep
	scan_t -= dt
	if scan_t > 0.0: return
	scan_t = 0.2
	if crowd == null or not is_instance_valid(crowd):
		var lv := get_parent()
		crowd = lv.get_node_or_null("Panic/Crowd") if lv != null else null
		return
	if crowd.get("ready_") != true or crowd.get("paused") == true or crowd.calm: return
	var pl: Node3D = Game.player
	if pl == null: return
	var pp := pl.global_position
	for p in crowd.people:
		if not p.active or p.state == "gone" or p.skip > 0: continue
		if Vector2(p.pos.x - pp.x, p.pos.z - pp.z).length_squared() > 2500.0: continue
		var anim := String(p.anim)
		# (p.speed is eased by life107 at starts and stops: the calm walks are told by the clip, not the speed)
		var stroll: bool = p.state == "walk" and (anim == "sneak" or (anim == "run2" and p.get("lib", false) and p.flee_from == Vector3.ZERO)) and not p.get("d364_go", false)
		var idle: bool = p.state == "react" and (anim == "idle" or anim == "wave" or anim == "hop")
		if not (stroll or idle): continue
		var th := danger_at(crowd, p.pos)
		if th == Vector3.INF: continue
		if stroll:
			p.flee_from = th
			crowd._go(p, true)
		else:
			var a: String = "shout" if _h(p, 5) < 0.35 else "look"
			crowd._react(p, a, maxf(float(p.t), 1.0))
			p.d364_watch = th
			if not watchers.has(p): watchers.append(p)
