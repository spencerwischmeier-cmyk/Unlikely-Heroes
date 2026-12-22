extends RefCounted
## swing463 (`--no-swing463` = off): a swing on a route's LAST hook starts high enough to reach the platform the route lands on.
## Owner report: "quite a few times the swing begins far too low and it's impossible to swing to a platform".
## Cause (swing380 probe, traced): player.gd's swing is a pendulum whose amplitude A is just the angle from the hook to where Vesk is
## when he presses (`swing_A = atan2(flat, up)`), released at k 0.8 with speed 0.588 * A * pi / T * L. The run-in carry only picks the
## START PHASE (k0, capped at 0.16) on that same small arc; it never grows the arc. So a second press made close in under the next
## hook (walking up to the chain, a late press, a stop on the deck between the hooks) gives a short, low arc (A ~25-35 deg) whatever
## speed he brings, and the release (7-8 m/s) drops him 2-12 m short of the landing deck: mast foot/late and docks late, every rep.
## The grove chain is the same shape but its landing (the Hive Grove) is long and low, so the same small arc is the intended one there
## (giving every press its full speed overshot the grove: swing380's "full carry" test, 20 -> 18/27).
## Fix (player.gd `_start_swing`, 1 line at the end of the normal start): for a hook that ends a route (the routes' own landing
## areas, from the area scripts' traversal_cases: the same data the traversal test and the probe judge a landing by) the release
## flight is predicted (player.gd's swing release, its release pop and its air gravity). Only if it would come down short of the
## landing area is the arc's amplitude raised: to the least amplitude that reaches AIM m into the area, then (in 1.5 deg steps) until
## the flight, checked against the level (a body-wide ball for walls and lips, rays for the floor, and hook81's landing-magnet plan,
## which would otherwise pull a lowish flight onto the mast spire's collar), comes down ON the landing. Never above the amplitude whose
## release speed equals the speed he brings (his speed at the press, or within 0.5 s of letting go of the route's previous hook the
## speed he let go with, as swing380's chain carry): the swing turns his own speed upward, it never flings him faster than he came.
## The arc starts at the phase where it passes through his position (no jump). A swing that already reaches is untouched, so nothing
## lands further than before (no overshoot; the grove chain is never touched), and a press with no speed gains little.
const AIM := 2.5          # m past the landing area's near edge the raised arc aims for (hook81's landing magnet covers the rest)
const AIM_FRAC := 0.35    # ... or this share of the area's depth, if that is less
const A_MAX := 1.3        # rad: the largest amplitude any swing start uses (swing232/swing380's cap)
const SWING_T := 1.05     # player.gd
const RELEASE := 0.8      # player.gd
const GRAV := 28.0        # player.gd
const CHAIN_WIN := 0.5    # s: swing380's chain window
## the release may be at most this many times the speed he brings. swing471 (owner's call, H271): 1.05, the least that lets the
## slow walk-in to the mast's second hook reach the deck (it needs a 55 deg arc, 1.03-1.05x his 12 m/s); `--no-swing471` = 1.0
static var CAP_K: float = 1.0 if OS.get_cmdline_user_args().has("--no-swing471") else 1.05
const H81 := preload("res://scripts/hook81.gd")
## routes whose landing is judged here: [area script, traversal case]. (The gardens promenade pair lands on the cable car station
## and runs on along the cableway; it reaches from every way in already, so it is left out.)
const ROUTES := [["res://scripts/level/areas/gardens.gd", "hooks_gd_grove"], ["res://scripts/level/areas/mast.gd", "hooks_mast"],
	["res://scripts/level/areas/w_routes.gd", "hooks_docks"]]

static var ON: bool = not OS.get_cmdline_user_args().has("--no-swing463")
static var TRACE: bool = OS.get_cmdline_user_args().has("--swing463-trace")
## hook instance id -> {rect: Rect2, y: float} (ids, never Node keys)
static var _land := {}
static var _built_for := 0
static var _q: PhysicsShapeQueryParameters3D = null

## the landing areas of the routes, matched to the hook nearest each (the route's last hook), built once per level
static func _table(level: Node) -> void:
	if level.get_instance_id() == _built_for: return
	_built_for = level.get_instance_id(); _land = {}
	var S := preload("res://scripts/level/layout/spread.gd")
	var mv := {}
	for k in ["dj", "dj_short", "glide", "sj", "hooks2", "run", "vault"]: mv[k] = []
	for r in ROUTES:
		var sc: Script = load(r[0])
		if sc == null or not sc.has_method("traversal_cases"): continue
		var cases: Dictionary = sc.traversal_cases(mv)
		if not cases.has(r[1]): continue
		var c: Array = cases[r[1]]
		var start: Vector3 = c[0]; var rect: Rect2 = c[4]
		if not (c.size() > 5 and c[5]):   # a case not already in world space moves with its area (as traversal_test.gd)
			var o: Vector3 = S.at(start) - start
			start += o; rect = S.shift_rect(rect, o)
		# the route's last hook: of the hooks within 30 m of the route start, the one nearest the landing area
		var best: Node3D = null; var bd := 1e9
		for h in level.hooks:
			if not is_instance_valid(h): continue
			var hp: Vector3 = (h as Node3D).global_position
			if Vector2(hp.x - start.x, hp.z - start.z).length() > 30.0: continue
			var d := Vector2(hp.x, hp.z).distance_to(rect.get_center())
			if d < bd: bd = d; best = h
		if best != null: _land[best.get_instance_id()] = {rect = rect, y = float(c[3]), name = r[1]}

## where the swing's release flight first comes down through height y (horizontal point), or INF if it never gets there in 3 s
static func _land_at(N: Vector3, dirv: Vector3, L: float, A: float, y: float) -> Vector3:
	var th := -A * cos(PI * RELEASE)
	var pos := N + dirv * L * sin(th) + Vector3(0, -L * cos(th), 0)
	var sp := minf(16.0, L * A * PI / SWING_T * sin(PI * RELEASE))
	var v := dirv * cos(th) * sp + Vector3(0, sin(th) * sp, 0)
	v.y += 4.0; v += dirv * 2.0   # player.gd's release pop
	var dt := 1.0 / 60.0
	for i in 180:
		var g := 0.7 if absf(v.y) < 2.5 else (1.25 if v.y < 0.0 else 1.0)
		v.y = maxf(v.y - GRAV * dt * g, -30.0)
		var prev := pos
		pos += v * dt
		if v.y < 0.0 and pos.y <= y and prev.y > y:
			return prev.lerp(pos, (prev.y - y) / maxf(prev.y - pos.y, 1e-4))
	return Vector3.INF

## the same flight against the level: where it first comes down on a floor (rays as hook81's planner; a wall stops it), or INF
static func _flight(p, N: Vector3, dirv: Vector3, L: float, A: float, y: float) -> Vector3:
	var th := -A * cos(PI * RELEASE)
	var pos := N + dirv * L * sin(th) + Vector3(0, -L * cos(th), 0)
	var sp := minf(16.0, L * A * PI / SWING_T * sin(PI * RELEASE))
	var v := dirv * cos(th) * sp + Vector3(0, sin(th) * sp, 0)
	v.y += 4.0; v += dirv * 2.0
	var ss: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var ex: Array[RID] = [p.get_rid()]
	if _q == null:
		_q = PhysicsShapeQueryParameters3D.new(); _q.collision_mask = 1
		var sh := SphereShape3D.new(); sh.radius = 0.4; _q.shape = sh
	var dt := 1.0 / 30.0
	for i in 90:
		# hook81's landing magnet plans the flight at the release and again 0.2 and 0.4 s on: it pulls him to a pad he passes when the
		# natural landing is over 2.5 m below that pad (the mast landing deck is 5 m below the mast spire's collar, so a lowish flight
		# past the collar is pulled onto it). A flight it would pull off the landing is a fail here too.
		if not H81.off and (i == 0 or i == 6 or i == 12) and _h81_pulls(p, ss, pos, v): return Vector3.INF
		var g := 0.7 if absf(v.y) < 2.5 else (1.25 if v.y < 0.0 else 1.0)
		v.y = maxf(v.y - GRAV * dt * g, -30.0)
		var prev := pos
		pos += v * dt
		# the body (a ball the width of his capsule at his chest) against walls and lips: a side hit is a fail (he'd hang or
		# ledge-catch there), not a landing
		_q.transform = Transform3D(Basis(), prev + Vector3(0, 1.0, 0)); _q.motion = pos - prev; _q.exclude = ex
		var f := ss.cast_motion(_q)
		if f.size() == 2 and f[1] < 1.0:
			_q.transform = Transform3D(Basis(), prev + Vector3(0, 1.0, 0) + (pos - prev) * f[1])
			var ri := ss.get_rest_info(_q)
			if not ri.is_empty() and (ri.normal as Vector3).y < 0.7: return Vector3.INF
		var ft: Vector3 = preload("res://scripts/level/swing496/swing496.gd").foot(ss, prev, pos, ex, v.y)   # swing496: a floor under his feet beside the line
		if ft != Vector3.INF: return ft
		if v.y >= 0.0: continue
		var fq := PhysicsRayQueryParameters3D.create(prev + Vector3(0, 0.2, 0), pos - Vector3(0, 0.35, 0)); fq.collision_mask = 1; fq.exclude = ex
		var fh := ss.intersect_ray(fq)
		if not fh.is_empty() and (fh.normal as Vector3).y >= 0.7: return fh.position
	return Vector3.INF

## hook81._plan's decision without acting on it: true if it would push him toward a pad (its own steps, floor test and pad finder)
static func _h81_pulls(p, ss: PhysicsDirectSpaceState3D, pos: Vector3, v: Vector3) -> bool:
	var hv := Vector3(v.x, 0, v.z)
	if hv.length() < 1.0: return false
	var fwd := hv.normalized()
	var cand := Vector3.INF; var cand_t := 0.0; var nat_y := -INF; var nat_at := Vector3.INF
	for i in range(1, 51):
		var g := 0.7 if absf(v.y) < 2.5 else (1.25 if v.y < 0.0 else 1.0)
		v.y = maxf(v.y - GRAV * H81.STEP * g, -30.0)
		var prev := pos
		pos += v * H81.STEP
		if v.y >= 0.0: continue
		var nat: Dictionary = H81._floor(ss, p, prev + Vector3(0, 0.2, 0), pos - Vector3(0, 0.35, 0))
		if not nat.is_empty(): nat_y = nat.position.y; nat_at = nat.position; break
		if cand != Vector3.INF or i % 2 != 0: continue
		var found: Vector3 = H81._pad(ss, p, pos, v, fwd)
		if found != Vector3.INF: cand = found; cand_t = i * H81.STEP
	return cand != Vector3.INF and nat_y < cand.y - H81.MAX_DROP and cand_t >= 0.3 and not preload("res://scripts/level/swing495/swing495.gd").keep(p, nat_at, cand)   # swing495: as hook81 now

static func _on(q: Vector3, rect: Rect2, y: float) -> bool:
	return q != Vector3.INF and rect.has_point(Vector2(q.x, q.z)) and q.y > y - 0.5 and q.y < y + 1.5

## distance along the ray (o, d) to the rect's near and far edges, or [] if the ray misses it
static func _span(o: Vector2, d: Vector2, r: Rect2) -> Array:
	var t0 := -1e9; var t1 := 1e9
	for ax in 2:
		var lo: float = r.position[ax]; var hi: float = r.end[ax]
		if absf(d[ax]) < 1e-5:
			if o[ax] < lo or o[ax] > hi: return []
			continue
		var a := (lo - o[ax]) / d[ax]; var b := (hi - o[ax]) / d[ax]
		t0 = maxf(t0, minf(a, b)); t1 = minf(t1, maxf(a, b))
	if t1 < maxf(t0, 0.0): return []
	return [t0, t1]

## player.gd `_start_swing`, after the normal start (its arc and run-in carry are set): raise a short arc on a route's last hook
static func tune(p, h: Node3D) -> void:
	if not ON or p._no_swing_carry or p.swing_hook != h or p.level == null: return
	var t_us := Time.get_ticks_usec()
	_table(p.level)
	var e = _land.get(h.get_instance_id())
	if e == null: return
	var N := h.global_position
	var dirv: Vector3 = p.swing_dirv; var L: float = p.swing_L; var A0: float = p.swing_A
	var rect: Rect2 = e.rect; var y: float = e.y
	var sp := _span(Vector2(N.x, N.z), Vector2(dirv.x, dirv.z), rect)
	if sp.is_empty(): return   # not swinging toward the landing (a different way off this hook)
	var near := maxf(float(sp[0]), 0.0)
	var aim := near + minf(AIM, (float(sp[1]) - near) * AIM_FRAC)
	var reach := func(A: float) -> float:
		var q := _land_at(N, dirv, L, A, y)
		return -1e9 if q == Vector3.INF else Vector2(q.x - N.x, q.z - N.z).dot(Vector2(dirv.x, dirv.z))
	if reach.call(A0) >= aim: return   # it reaches: untouched
	# the most this press can carry: the arc whose release speed is the speed he brings (no net gain: the swing turns his own speed
	# upward, it never flings him faster than he came in)
	var carry := (p.velocity as Vector3).length()
	# a press just after letting go of the route's previous hook (he came down on the deck between them and the deck slowed him):
	# the speed he let go with counts, as swing380's chain carry (which skips a press this steep under the hook)
	if p.has_meta(&"s380_rel"):
		var r: Dictionary = p.get_meta(&"s380_rel")
		if r.h != h and float(Engine.get_physics_frames() - int(r.f)) / Engine.physics_ticks_per_second <= CHAIN_WIN:
			carry = maxf(carry, (r.v as Vector3).length())
	var a_cap := minf(carry * CAP_K / (L * PI / SWING_T * sin(PI * RELEASE)), A_MAX)
	if a_cap <= A0 + 0.01: return
	var A := a_cap
	if reach.call(a_cap) >= aim:
		var lo := A0; var hi := a_cap
		for i in 12:
			var mid := (lo + hi) * 0.5
			if reach.call(mid) >= aim: hi = mid
			else: lo = mid
		A = hi
	# the flight against the level: a short arc can come down on something between the hook and the landing (the mast spire's
	# collar beside the mast landing). Raise it a little more (within the cap) until it comes down ON the landing. If no arc within
	# the cap lands there, the swing is left as it was: a raised arc that still misses only lands him somewhere else that is wrong
	# (the mast walk-in came down on the spire collar, and hook81's ledge pop there snapped the lens 3.7-4 m into his back)
	var a_aim := A
	while not _on(_flight(p, N, dirv, L, A, y), rect, y):
		if A >= a_cap - 0.001:
			if TRACE: print("   [s463] %s no arc within the cap (%.0f deg, carry %.1f) lands: untouched" % [e.name, rad_to_deg(a_cap), carry])
			return
		A = minf(A + deg_to_rad(1.5), a_cap)
	# the arc through his position: phase k0 where -A cos(pi k0) = -A0; undo player.gd's carry ease (its arc point moved)
	var k_old: float = p.swing_t0 / SWING_T
	var th_old := -A0 * cos(PI * k_old)
	var at_old := N + dirv * L * sin(th_old) + Vector3(0, -L * cos(th_old), 0)
	var k0 := acos(clampf(A0 / A, -1.0, 1.0)) / PI
	p.swing_A = A; p.swing_t = k0 * SWING_T; p.swing_t0 = p.swing_t
	if not p._no_snap_smooth: p.vis_off = (p.vis_off as Vector3) - (p.global_position - at_old)   # (the body is on the new arc's start point now)
	if (p.vis_off as Vector3).length() < 0.02: p.vis_off = Vector3.ZERO
	if TRACE: print("   [s463] %d us" % (Time.get_ticks_usec() - t_us))
	if TRACE: print("   [s463] %s A %.0f -> %.0f (cap %.0f) k0 %.2f -> %.2f carry=%.1f reach %.1f -> %.1f aim %.1f (analytic A %.0f) lands %s" % [e.name, rad_to_deg(A0), rad_to_deg(A), rad_to_deg(a_cap), k_old, k0, carry, reach.call(A0), reach.call(A), aim, rad_to_deg(a_aim), _flight(p, N, dirv, L, A, y)])
