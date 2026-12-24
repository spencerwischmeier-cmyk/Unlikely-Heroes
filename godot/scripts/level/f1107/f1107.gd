extends RefCounted
## f1107 (`--no-f1107` = off, PC only; needs f1079): a roller penned in by props within 7 m of Vesk hops out too. f1079 leaves that close
## range alone, because there a roller may well stand about on purpose: it waits its turn on the ring. So here standing still isn't
## enough. After PEN seconds in one place the floor round it is walked in small steps; only when no way leads REACH metres off, or to
## Vesk, is it penned in, and then it takes f914's way out. It never lands on Vesk's heels: from there it comes in like any other.
##   --f1107-log   say what each check found
const A1109 := preload("res://scripts/level/a1109/a1109.gd")
const F914 := preload("res://scripts/level/f914/f914.gd")
const PEN := 3.0
const AWAY := 2.5          # some pace to and fro in a nook: being this near for PEN seconds is only the reason to look
const STEP := 0.4
const REACH := 2.8
const FUSE_R := 1.9        # closer than this to Vesk it lights its fuse
const KEEP := 2.6          # a hop ends at least this far from Vesk
static var ON: bool = F914.ON and not OS.get_cmdline_user_args().has("--no-f1107")
static var _log: bool = OS.get_cmdline_user_args().has("--f1107-log")

## called by f1079 for a chasing roller nearer than its NEAR; `to` = the way to Vesk on the ground
static func settle(b: CharacterBody3D, to: Vector2, dt: float) -> void:
	if not ON: return
	var p := b.global_position; var d: Vector3 = p - b.near_at
	if b.near_t <= 0.0 or d.x * d.x + d.z * d.z > AWAY * AWAY or absf(d.y) > 1.0:
		b.near_at = p; b.near_t = dt; return
	if b.stun > 0.0 or b.daze > 0.0: b.near_t = dt; return
	b.near_t += dt
	if b.near_t < PEN or not b.is_on_floor(): return
	b.near_t = dt
	var us := Time.get_ticks_usec()
	var pen := {}; var way := Vector3.ZERO
	if penned(b, p, to, pen):
		way = _out(b, p, to, pen); b.near_n += 1
		if way != Vector3.ZERO: b.velocity = way; b.hop_go = Vector3(way.x, 0, way.z); b.hang_t = 0.0; A1109.hop(b)
	else: b.near_n = 0
	if _log: print("[f1107] %s at %s, %.1f m from Vesk: %s, %d us" % [b.name, p.snappedf(0.1), to.length(), "free" if b.near_n == 0 else "penned in, no way out" if way == Vector3.ZERO else "penned in, hops out", Time.get_ticks_usec() - us])

## f914's way off, tried toward Vesk first and then round: one that ends on open floor, else one that at least ends outside this pen
static func _out(b: CharacterBody3D, p: Vector3, to: Vector2, pen: Dictionary) -> Vector3:
	var next := Vector3.ZERO
	for k in 4:
		var way := F914._way(b, p, to.normalized().rotated((b.near_n + k) * 1.9))
		if way == Vector3.ZERO: return next      # (it looks all round: none this way is none at all)
		var go := Vector2(way.x, way.z) * way.y / 12.5      # where it lands: they fall at 25 m/s2
		if (to - go).length() < KEEP or pen.has(Vector2i((go / STEP).round())): continue
		if not penned(b, p + Vector3(go.x, 0, go.y), to - go): return way
		if next == Vector3.ZERO: next = way
	return next

## no way on the floor leads REACH metres off or within fuse range of Vesk; `seen` gets the steps it can get to. Other bots don't count as walls: they move on.
static func penned(b: CharacterBody3D, p: Vector3, to: Vector2, seen := {}) -> bool:
	var mask := b.collision_mask; b.collision_mask = 1
	seen[Vector2i.ZERO] = true; var open: Array = [[Vector2i.ZERO, p]]; var out := false
	var hit := KinematicCollision3D.new()
	while not open.is_empty() and not out:
		var cur: Array = open.pop_back()
		for s: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			var c: Vector2i = cur[0] + s
			if seen.has(c): continue
			var q: Vector3 = cur[1]; var go := Vector3(s.x, 0, s.y) * STEP
			if b.test_move(Transform3D(b.global_basis, q + Vector3(0, 0.12, 0)), go, hit):
				if hit.get_normal().y < 0.7: continue
				q.y += STEP      # up a ramp
				if b.test_move(Transform3D(b.global_basis, q + Vector3(0, 0.12, 0)), go): continue
			seen[c] = true; q += go
			var off := Vector2(c) * STEP
			if off.length() >= REACH or off.distance_to(to) < FUSE_R: out = true; break
			open.append([c, q])
	b.collision_mask = mask
	return not out
