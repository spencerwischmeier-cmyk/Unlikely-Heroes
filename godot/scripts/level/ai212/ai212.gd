extends RefCounted
## ai212: bot navigation snags (2026-12-10). `--no-ai212` turns every fix off; `--ai212-log` (ai212_log.gd) prints snags.
## Found with et-bot and idle-Vesk zone runs (the bots have to come to a player who stands still) over every fight zone:
##  - Tin Hornets fly with no collision at all (collision_mask 0) and went straight through stalls, containers, the
##    water tower and the pylon's posts (yard row 5 times a fight, plaza 2-4, terrace 2). fly_clear() looks ahead
##    along the hornet's flight with a sphere and steers it up and along anything solid in the way (and out, if inside).
##  - A Scrap Roller waiting its turn prowls a ring round Vesk (foes21) on the side his camera can see. When that bit
##    of ring is inside a prop or off the deck (Vesk standing near a wall, a container, the terrace stalls), the
##    roller pressed against the obstacle a metre outside the distance it may rush from, and never rushed: one
##    roller sat out 60 s in the junkyard and on the terrace. ring_angle() moves its spot along the ring to the
##    nearest open one, and stalled() lets a roller that has waited 5 s take its turn from where it is (within 10 m).
static var _off := OS.get_cmdline_user_args().has("--no-ai212")
static var _ball: SphereShape3D
static var _dbg := OS.get_cmdline_user_args().has("--ai212-route-log")

static func on() -> bool:
	return not _off

# ---------------------------------------------------------------- hornets
## the hornet's velocity, turned so it doesn't fly into the level (look-ahead 0.35 s, at least 1 m)
const O696 := preload("res://scripts/level/o696/o696.gd")
static var _sq: PhysicsShapeQueryParameters3D
static func fly_clear(h: Node3D, v: Vector3, dt: float) -> Vector3:
	if _off or not h.is_inside_tree(): return v
	if _ball == null: _ball = SphereShape3D.new(); _ball.radius = 0.55
	var space := h.get_world_3d().direct_space_state
	var p := h.global_position
	if _sq == null or not O696.ON: _sq = PhysicsShapeQueryParameters3D.new(); _sq.shape = _ball; _sq.collision_mask = 1      # o696: kept
	var q := _sq
	q.motion = Vector3.ZERO
	q.exclude = [h.get_rid()] if h is CollisionObject3D else []
	q.transform = Transform3D(Basis(), p)
	# already inside something (it can sit in a post when its circle point is in there): straight out sideways,
	# away from the thing's middle, and up; the position is nudged too, so the circle can't pull it straight back
	var ins := space.intersect_shape(q, 4)
	if not ins.is_empty():
		var c = ins[0].collider
		var mid: Vector3 = (c as Node3D).global_position if c is Node3D else p - v
		var n := p - mid; n.y = 0
		if n.length() < 0.05: n = Vector3(-v.z, 0, v.x) if Vector2(v.x, v.z).length() > 0.1 else Vector3.RIGHT
		n = n.normalized()
		h.global_position += (n * 4.0 + Vector3(0, 1.5, 0)) * dt
		if _dbg: print("[ai212] hornet %s inside %s at %s: out %s" % [h.name, c.name if c is Node else c, p.snapped(Vector3(0.1, 0.1, 0.1)), n.snapped(Vector3(0.01, 0.01, 0.01))])
		return n * 6.0 + Vector3(0, 2.0, 0)
	var ahead := v * 0.35
	if ahead.length() < 1.0: ahead = (ahead.normalized() if ahead.length() > 0.01 else Vector3.ZERO) * 1.0
	if ahead == Vector3.ZERO: return v
	q.motion = ahead
	var f := space.cast_motion(q)
	if f.is_empty() or float(f[1]) >= 1.0: return v
	# something solid in the way: take the speed into it away and climb / slide round it
	q.motion = Vector3.ZERO
	q.transform = Transform3D(Basis(), p + ahead * float(f[1]))
	var hit := space.get_rest_info(q)
	var n2: Vector3 = (p + ahead * float(f[1]) - hit.point) if not hit.is_empty() else -ahead
	n2.y = maxf(n2.y, 0.0)
	n2 = n2.normalized() if n2.length() > 0.01 else Vector3.UP
	var into := v.dot(-n2)
	var out := v + n2 * maxf(0.0, into) * 1.1 + Vector3(0, 3.0, 0) * (1.0 - float(f[1]))
	return v.lerp(out, 1.0 - exp(-14.0 * dt))

# ---------------------------------------------------------------- rollers
## the waiting-ring spot at angle a round Vesk: open (a clear line from Vesk, floor under it at his level)?
static func _ring_ok(b: Node3D, pp: Vector3, a: float, r: float) -> bool:
	var space := b.get_world_3d().direct_space_state
	var g := pp + Vector3(cos(a), 0, sin(a)) * r
	var q := PhysicsRayQueryParameters3D.create(pp + Vector3(0, 0.45, 0), g + Vector3(0, 0.45, 0)); q.collision_mask = 1
	if b is CollisionObject3D: q.exclude = [b.get_rid()]
	if not space.intersect_ray(q).is_empty(): return false
	var d := PhysicsRayQueryParameters3D.create(g + Vector3(0, 1.0, 0), g - Vector3(0, 1.6, 0)); d.collision_mask = 1
	var h := space.intersect_ray(d)
	return not h.is_empty() and absf(float(h.position.y) - pp.y) < 0.8

## the approach angle, moved along the ring to the nearest open spot when its own is shut (checked twice a second)
static func ring_angle(b: Node3D, pp: Vector3, a: float, r: float) -> float:
	if _off or not b.is_inside_tree(): return a
	var now := Time.get_ticks_msec()
	if now - int(b.get_meta("a212_t", 0)) < 500: return a + float(b.get_meta("a212_da", 0.0))
	b.set_meta("a212_t", now)
	var out := a
	if not _ring_ok(b, pp, a, r):
		for k in range(1, 10):
			var s := 1.0 if k % 2 == 1 else -1.0
			var c := a + s * 0.35 * ceilf(k / 2.0)
			if _ring_ok(b, pp, c, r): out = c; break
	b.set_meta("a212_da", out - a)
	return out

## a roller that has been waiting its turn (prowling the ring, not rushing) for 5 s on end: it may take its turn from
## where it is (called only while it waits, a few times a second; a gap in the calls means it rushed or stopped waiting)
static func stalled(b: Node3D) -> bool:
	if _off: return false
	var now: float = preload("res://scripts/level/f973/f973.gd").sec()      # f973: a pause is no gap
	if now - float(b.get_meta("a212_last", -9.0)) > 0.6: b.set_meta("a212_since", now)
	b.set_meta("a212_last", now)
	return now - float(b.get_meta("a212_since", now)) > 5.0

## Ground bots: Vesk behind something they can't climb (a 9 m beam in the junkyard, a stall front, a container):
## the old detour rolled along it for a second and then turned back (flipping sides each time), so a long obstacle
## kept the bot shuffling in front of it for good. route() finds a way round: points along the obstacle, past its
## end, with floor under them, a clear run from the bot and a clear line on to Vesk; the bot heads for the nearest
## one until it can see Vesk. Returns the wanted velocity (unchanged when the way is clear or nothing was found).
static func route(b: CharacterBody3D, want: Vector3, target: Vector3) -> Vector3:
	if _off or not b.is_inside_tree(): return want
	var spd := Vector2(want.x, want.z).length()
	if spd < 0.3: return want
	var p := b.global_position
	var to := target - p; to.y = 0
	if to.length() < 1.6 or Vector3(want.x, 0, want.z).normalized().dot(to.normalized()) < 0.2: return want     # (not trying to come in)
	var now := Time.get_ticks_msec()
	var wp: Vector3 = b.get_meta("a212_wp", Vector3.INF)
	if now - int(b.get_meta("a212_rt", 0)) > 300:
		b.set_meta("a212_rt", now)
		var space := b.get_world_3d().direct_space_state
		var hit := _ray(space, b, p + Vector3(0, 0.3, 0), target + Vector3(0, 0.3, 0))
		if hit.is_empty(): wp = Vector3.INF
		elif wp == Vector3.INF or _ray(space, b, p + Vector3(0, 0.3, 0), wp + Vector3(0, 0.3, 0)).size() > 0:
			wp = _round(space, b, p, target, hit)
			if _dbg: print("[ai212] route %s at %s blocked by %s (n %s) -> %s" % [b.name, p.snapped(Vector3(0.1, 0.1, 0.1)), hit.position.snapped(Vector3(0.1, 0.1, 0.1)), hit.normal.snapped(Vector3(0.01, 0.01, 0.01)), wp])
		b.set_meta("a212_wp", wp)
	if wp == Vector3.INF: return want
	var d := wp - p; d.y = 0
	if d.length() < 0.7: b.set_meta("a212_wp", Vector3.INF); return want
	var v := d.normalized() * maxf(spd, 3.0)
	return Vector3(v.x, want.y, v.z)

static func _ray(space: PhysicsDirectSpaceState3D, b: CharacterBody3D, a: Vector3, c: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, c); q.collision_mask = b.collision_mask & 1
	q.exclude = [b.get_rid(), Game.player.get_rid()] if Game.player else [b.get_rid()]
	return space.intersect_ray(q)

static func _round(space: PhysicsDirectSpaceState3D, b: CharacterBody3D, p: Vector3, target: Vector3, hit: Dictionary) -> Vector3:
	var n: Vector3 = hit.normal; n.y = 0
	if n.length() < 0.1: return Vector3.INF
	n = n.normalized()
	var h: Vector3 = hit.position
	var tg := Vector3(-n.z, 0, n.x)
	var first := signf(tg.dot(p - h)) if absf(tg.dot(p - h)) > 0.3 else (1.0 if randf() < 0.5 else -1.0)
	for off in [1.5, 3.0, 4.5, 6.0, 7.5, 9.0, 11.0]:
		for s in [first, -first]:
			var c: Vector3 = h + n * 0.9 + tg * s * off; c.y = p.y
			var f := PhysicsRayQueryParameters3D.create(c + Vector3(0, 1.0, 0), c - Vector3(0, 1.5, 0)); f.collision_mask = 1
			var fh := space.intersect_ray(f)
			if fh.is_empty() or absf(float(fh.position.y) - p.y) > 0.6:
				if _dbg: print("[ai212]   cand %s: floor %s" % [c.snapped(Vector3(0.1, 0.1, 0.1)), fh.get("position")])
				continue
			c.y = float(fh.position.y)
			var r1 := _ray(space, b, p + Vector3(0, 0.3, 0), c + Vector3(0, 0.3, 0))
			if not r1.is_empty():
				if _dbg: print("[ai212]   cand %s: run blocked at %s" % [c.snapped(Vector3(0.1, 0.1, 0.1)), r1.position])
				continue
			if not _ray(space, b, c + Vector3(0, 0.3, 0), target + Vector3(0, 0.3, 0)).is_empty():
				# round the corner: one step on past the end must see Vesk
				var c2: Vector3 = c - n * 1.6
				if not _ray(space, b, c + Vector3(0, 0.3, 0), c2 + Vector3(0, 0.3, 0)).is_empty(): continue
				var r2 := _ray(space, b, c2 + Vector3(0, 0.3, 0), target + Vector3(0, 0.3, 0))
				if not r2.is_empty():
					if _dbg: print("[ai212]   cand %s: no line on, blocked at %s by %s" % [c.snapped(Vector3(0.1, 0.1, 0.1)), r2.position, r2.collider.name])
					continue
			return c
	return Vector3.INF

## A ground bot carried off its fight deck (a roller that rolled onto the Relay Pylon lift as it left and rode it to the
## top, 10 m over the fight, where Vesk can't get at it and it can't get down): after 2 s up there, the next moment
## Vesk's camera isn't on it, it drops back in on the deck (a floor-checked story spawn spot) with a puff.
static func stranded(b: CharacterBody3D, dt: float) -> void:
	if _off or not b.is_on_floor() or Game.story == null: return
	var st: Node = Game.story
	if not st.active or st.index < 0 or st.index >= st.zones.size(): return
	var z: Dictionary = st.zones[st.index]
	if not (b in st.alive) and b.get("zone") != z.rect: return     # (a story bot, or one the Crew Chief called in)
	var y := float(z.get("y", 0.0))
	var vy: float = Game.player.global_position.y if Game.player else y
	# (only well above both the deck and Vesk, with Vesk down on the deck: a fight that spreads over raised decks,
	# the turbines, has bots follow him up there on purpose)
	if b.global_position.y - y < 2.5 or b.global_position.y - vy < 2.5 or absf(vy - y) > 1.5: b.set_meta("a212_up", 0.0); return
	var t := float(b.get_meta("a212_up", 0.0)) + dt
	b.set_meta("a212_up", t)
	if t < 2.0: return
	var cam := b.get_viewport().get_camera_3d()
	if cam and cam.is_position_in_frustum(b.global_position + Vector3(0, 0.5, 0)): return
	var spot: Vector3 = st._spawn_spot(z.rect, y, randf() * TAU)
	if cam and cam.is_position_in_frustum(spot + Vector3(0, 0.5, 0)): return
	if OS.get_cmdline_user_args().has("--ai212-log"):
		print("[ai212] %s stranded at %s, dropped back on the deck at %s" % [b.name, b.global_position.snapped(Vector3(0.1, 0.1, 0.1)), spot.snapped(Vector3(0.1, 0.1, 0.1))])
	b.global_position = spot + Vector3(0, 0.3, 0); b.velocity = Vector3.ZERO
	b.set_meta("a212_up", 0.0)
	FX.puff(spot + Vector3(0, 0.1, 0), Color(1, 0.75, 0.7))
