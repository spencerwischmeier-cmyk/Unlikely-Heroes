extends RefCounted
## f914 (`--no-f914` = off, PC only): a roller, Plated Roller or Work Crew bot that comes down on a railing, a post or between two props gets
## off again. Dropped on narrow things it stood trembling on top for the rest of the fight (half its ticks count as "in the
## air", and in the air it can't steer), and wedged between two of them it never woke up at all. Now, after 0.6 s of
## hanging in one place, it hops off toward the middle of its zone, and each further try goes another way and higher.
## Called by enemy_roller.gd and enemy_crew_roller.gd after move_and_slide().
## f943 (`--no-f943` = off): two kinds still stayed. One balanced on the edge of a crate or a railing: half its ticks counted as standing, so the
## 0.6 s never filled up; leaning on an edge or standing for a blink counts as hanging now (a ramp or a plain floor does not). The other sat where every hop was
## blocked, between a tank and a wall in the corner of its zone: the way out is looked for first, as low as one is free.
##   --f914-log   say who hopped and where
const A1109 := preload("res://scripts/level/a1109/a1109.gd")
const Device := preload("res://scripts/device.gd")
const HANG := 0.6          # s in the air on the spot; an ordinary hop is 0.26
const UP := 4.5
const OFF := 3.5
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f914") and Device.tier() == "pc"
const STAND := 0.15        # s without a break: shorter is trembling, not standing
const LEAN := 0.88         # a floor that faces up less than this is an edge or a slope
static var F943: bool = ON and not OS.get_cmdline_user_args().has("--no-f943")
static var _log: bool = OS.get_cmdline_user_args().has("--f914-log")

static func settle(b: CharacterBody3D, dt: float) -> void:
	if not ON: return
	var floor_: bool = b.is_on_floor()
	b.stood = b.stood + dt if floor_ and b.get_floor_normal().y >= LEAN else 0.0
	if b.hop_go != Vector3.ZERO:      # up along what blocks it, then over: a wall would take the way out of its speed
		if floor_ or b.hang_t > 0.3: b.hop_go = Vector3.ZERO
		else: b.velocity.x = b.hop_go.x; b.velocity.z = b.hop_go.z
	if floor_ if not F943 else b.stood > STAND:
		if b.hang_t > 0.0: b.hang_t = maxf(0.0, b.hang_t - 0.5 * dt)
		return
	var p := b.global_position; var d: Vector3 = p - b.hang_at
	if b.hang_t <= 0.0 or absf(d.y) > 0.6 or d.x * d.x + d.z * d.z > 0.16:
		b.hang_at = p; b.hang_t = dt; return
	b.hang_t += dt
	if b.hang_t < HANG: return
	if floor_ and _ramp(b, p): b.hang_t = 0.0; return
	var z: Rect2 = b.zone; var to := (z.get_center() if z.size.x > 0.0 else Vector2(b.player.global_position.x, b.player.global_position.z)) - Vector2(p.x, p.z)
	to = to.normalized() if to.length() > 0.5 else Vector2.RIGHT
	to = to.rotated(b.hang_n * 1.9)
	var way := _way(b, p, to) if F943 else Vector3.ZERO
	b.velocity = way if way != Vector3.ZERO else Vector3(to.x * OFF, UP + 1.5 * mini(b.hang_n, 3), to.y * OFF)
	b.hop_go = Vector3(way.x, 0, way.z); b.hang_n += 1; b.hang_t = 0.0; A1109.hop(b)
	if _log: print("[f914] %s hops off at %s, try %d" % [b.name, p.snappedf(0.1), b.hang_n])

## it stands on the thing right below it: a ramp or a floor, not an edge
static func _ramp(b: CharacterBody3D, p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.5, 0), p - Vector3(0, 0.4, 0), b.collision_mask, [b.get_rid()])
	var h := b.get_world_3d().direct_space_state.intersect_ray(q)
	return not h.is_empty() and (h.normal as Vector3).dot(b.get_floor_normal()) > 0.97

## the speed for a free way off, or zero: the lowest hop first, then the shortest, then the direction nearest to `to`. It ends inside the
## zone and over a floor.
static func _way(b: CharacterBody3D, p: Vector3, to: Vector2) -> Vector3:
	var z: Rect2 = b.zone.grow(-0.55) if b.zone.size.x > 1.5 else Rect2(); var sp := b.get_world_3d().direct_space_state      # (they are held 0.6 m inside it)
	var at := b.global_transform
	for rise: float in [0.6, 1.4, 2.4, 3.4].slice(clampi(b.hang_n - 1, 0, 2)):      # higher when that led nowhere
		if b.test_move(at, Vector3(0, rise, 0)): break      # something overhead
		var top := at.translated(Vector3(0, rise, 0)); var up := sqrt(50.0 * (rise + 0.25))      # (they fall at 25 m/s2)
		for far: float in [1.8, 3.2]:
			for a: float in [0.0, 0.7, -0.7, 1.4, -1.4, 2.1, -2.1, PI]:
				var d := to.rotated(a); var go := Vector3(d.x, 0, d.y) * far
				if z.size.x > 0.0 and not z.has_point(Vector2(p.x + go.x, p.z + go.z)): continue
				if b.test_move(top, go): continue
				if not _room(b, sp, p + go, rise): continue
				return go * (12.5 / up) + Vector3(0, up, 0)      # there by the time it is back at this height
	return Vector3.ZERO

## room to stand there: a level floor under its middle and round it, not the top of a post
static func _room(b: CharacterBody3D, sp: PhysicsDirectSpaceState3D, at: Vector3, rise: float) -> bool:
	var y := INF
	for o: Vector3 in [Vector3.ZERO, Vector3(0.45, 0, 0), Vector3(-0.45, 0, 0), Vector3(0, 0, 0.45), Vector3(0, 0, -0.45)]:
		var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(at + o + Vector3(0, rise + 0.5, 0), at + o - Vector3(0, 7.0, 0), b.collision_mask, [b.get_rid()]))
		if h.is_empty() or (h.normal as Vector3).y < LEAN: return false
		if y == INF: y = h.position.y
		elif absf(h.position.y - y) > 0.35: return false
	return true
