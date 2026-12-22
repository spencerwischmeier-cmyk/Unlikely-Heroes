extends RefCounted
## hook81 (beta pass 12: the top fall spot is the Balloon Barge's east lip, where the Pier C balloon-line hook
## swings land, and those falls are hook landings that came up short). Landing forgiveness for every swing hook
## and every rail end (zipline) in level 1. `--no-hook81` turns it all off.
##  - Landing magnetism: when a hook is let go (or a rail runs out) the flight is predicted (the player's own
##    gravity and speed, 0.05 s steps, rays down). If it would come down with no floor, or a floor over 2.5 m below
##    a pad that passes within 3.2 m of it at the same height, Vesk's flight is nudged toward that pad: a short push
##    (at most 6 m/s, spread over 0.2 s, re-planned three times in the first 0.6 s) that aims 0.4 m inside the
##    pad's edge. A pad must be wide enough to stand on (floor 0.6 m on beyond the edge too), so railings and posts
##    never attract him. Flights that already land on something decent are never touched.
##  - Ledge catch: for 1.2 s after a release the ledge assist (player.gd `_ledge_assist`) also works with a
##    double jump left and with the stick at rest, so a swing that ends against a lip's face pops up onto it.
## Debug: `--hook81-log` prints each plan. `--hook81-test` (headless, --no-title --no-bots --no-capture) releases
## the Pier C hooks early at the barge, the gardens promenade hooks and the mast hook, and checks he lands.
const GRAV := 28.0
const REACH := 3.2
const MAX_DV := 6.0
const MAX_DROP := 2.5
const STEP := 0.05
const RINGS := [0.8, 1.6, 2.4, 3.2]
const DIRS := 8

static var off := OS.get_cmdline_user_args().has("--no-hook81")
static var log_on := OS.get_cmdline_user_args().has("--hook81-log")

## Per-player state lives in the player's `h81` dictionary: {t: since release, dv: Vector3, left: s of push, plan_at: s}
static func begin(p: CharacterBody3D) -> void:
	if off: return
	p.h81 = {"t": 0.0, "dv": Vector3.ZERO, "left": 0.0, "plans": 0}
	_plan(p)

static func live(p: CharacterBody3D) -> bool:
	return not off and not p.h81.is_empty() and p.h81.t < 1.2

## Called every physics frame before move_and_slide.
static func step(p: CharacterBody3D, dt: float) -> void:
	if off or p.h81.is_empty(): return
	var s: Dictionary = p.h81
	if p.grounded or p.riding or p.swing_hook or s.t > 1.2:
		p.h81 = {}; return
	s.t += dt
	if s.left > 0.0:
		var f := minf(dt, s.left)
		p.velocity.x += s.dv.x * f / 0.2; p.velocity.z += s.dv.z * f / 0.2
		s.left -= f
	if s.plans < 3 and s.t >= 0.2 * s.plans + 0.2 and s.t < 0.7:
		_plan(p)

static func _floor(sp: PhysicsDirectSpaceState3D, p: CharacterBody3D, from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to); q.collision_mask = 1; q.exclude = [p.get_rid()]
	var h: Dictionary = sp.intersect_ray(q)
	if h.is_empty() or h.normal.y < 0.7: return {}
	return h

static func _plan(p: CharacterBody3D) -> void:
	var s: Dictionary = p.h81
	s.plans += 1
	var sp := p.get_world_3d().direct_space_state
	var pos := p.global_position; var v := p.velocity
	var hv := Vector3(v.x, 0, v.z)
	if hv.length() < 1.0: return
	var cand := Vector3.INF; var cand_t := 0.0; var nat_y := -INF; var nat_at := Vector3.INF
	var i := 0
	while i < 50:
		i += 1
		var g := 0.7 if absf(v.y) < 2.5 else (1.25 if v.y < 0.0 else 1.0)
		v.y = maxf(v.y - GRAV * STEP * g, -30.0)
		var prev := pos
		pos += v * STEP
		# a wall in the way: he stops against it and slides down (the flight is still judged from there)
		if v.x != 0.0 or v.z != 0.0:
			var wq := PhysicsRayQueryParameters3D.create(prev + Vector3(0, 0.8, 0), pos + Vector3(v.x, 0, v.z).normalized() * 0.4 + Vector3(0, 0.8, 0))
			wq.collision_mask = 1; wq.exclude = [p.get_rid()]
			var wh: Dictionary = sp.intersect_ray(wq)
			if not wh.is_empty() and absf(wh.normal.y) < 0.5:
				pos = Vector3(prev.x, pos.y, prev.z); v.x = 0.0; v.z = 0.0
		if v.y >= 0.0: continue
		# a floor under the path: he lands (this is where a flight that works ends)
		var nat: Dictionary = _floor(sp, p, prev + Vector3(0, 0.2, 0), pos - Vector3(0, 0.35, 0))
		if not nat.is_empty(): nat_y = nat.position.y; nat_at = nat.position; break
		if cand != Vector3.INF or i % 2 != 0: continue
		var found := _pad(sp, p, pos, v, hv.normalized())
		if found != Vector3.INF: cand = found; cand_t = i * STEP
	if cand == Vector3.INF or nat_y >= cand.y - MAX_DROP: return
	if preload("res://scripts/level/swing495/swing495.gd").keep(p, nat_at, cand, true): return   # swing495: a flight landing on its route's landing is not pulled off it
	var d := Vector3(cand.x - pos.x, 0, cand.z - pos.z)
	# the path above, at the time of the sighting, is what we correct: recompute where it was then
	var t := cand_t
	var p0 := p.global_position; var v0 := p.velocity
	var at := Vector3(p0.x + v0.x * t, 0, p0.z + v0.z * t)
	d = Vector3(cand.x - at.x, 0, cand.z - at.z)
	if t < 0.3: return
	var dv := d / (t - 0.1)
	if dv.length() > MAX_DV: dv = dv.normalized() * MAX_DV
	s.dv = dv; s.left = 0.2
	if log_on: print("[hook81] plan %d at %s: pad %s in %.2fs (natural landing y %.1f) push %s" % [s.plans, p0.snapped(Vector3.ONE * 0.1), cand.snapped(Vector3.ONE * 0.1), t, nat_y, dv.snapped(Vector3.ONE * 0.1)])

## The nearest standable pad at his height around `pos` (descending at `v`): a floor top within the step's fall
## and 0.9 m above, with floor 0.6 m on beyond it too. Returns the target (0.4 m inside the edge) or INF.
static func _pad(sp: PhysicsDirectSpaceState3D, p: CharacterBody3D, pos: Vector3, v: Vector3, fwd: Vector3) -> Vector3:
	var lo := pos.y + v.y * 0.1 - 0.3
	var hi := pos.y + 0.9
	for r in RINGS:
		var best := Vector3.INF; var bd := INF
		for k in DIRS:
			var a := TAU * k / DIRS
			var dir := Vector3(cos(a), 0, sin(a))
			var c: Vector3 = pos + dir * r
			var h: Dictionary = _floor(sp, p, Vector3(c.x, hi, c.z), Vector3(c.x, lo, c.z))
			if h.is_empty(): continue
			var c2: Vector3 = c + dir * 0.6
			var h2: Dictionary = _floor(sp, p, Vector3(c2.x, hi + 0.3, c2.z), Vector3(c2.x, lo - 0.3, c2.z))
			if h2.is_empty() or absf(h2.position.y - h.position.y) > 0.5: continue
			var sc: float = r - dir.dot(fwd) * 0.3   # prefer ahead
			if sc < bd: bd = sc; best = Vector3(c.x + dir.x * 0.4, h.position.y, c.z + dir.z * 0.4)
		if best != Vector3.INF: return best
	return Vector3.INF
