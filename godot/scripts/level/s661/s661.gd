extends RefCounted
## s661 (`--no-s661` = off): two ways a swing started too low to reach the next platform (Spencer: "the swing begins far too low and
## it's impossible to swing to a platform"). Probe: s661_spots.gd (`--s661-spots`, `--s661-play`), report manager/s661/report.md.
##
## 1. start(): the second swing of a route. He lets go of the first hook at 12-15 m/s heading for the landing and takes the last hook
##    2-5 m from under it, a little to one side. player.gd (and swing380, which only covers under 2 m) takes the arc's plane from that
##    offset: mostly SIDEWAYS, 18-35 deg, so his speed is lost and he is let go at 6 m/s off to the side, short of the platform. Every
##    first press from further back or beside the launch edge did this (it fell from 49 of 69 spots on Pier C, 27 of 31 on the Roof Gardens walkway).
##    Now, only if the normal arc is predicted to miss the route's landing: the arc runs along his own travel, beside the hook (the
##    rope keeps the length it has, no snap), turned at most TURN toward the landing, and only as big as the landing needs, never
##    faster than he came. If no such arc lands, the swing is left as it was.
## 2. too_low(): a hook more than MAX_UP over his feet is not offered. From there (the Crew Chief's deck under the pylon top's hook, the
##    Hive Grove floor under its own hook) the arc never reaches the deck the hook serves. The routes' lowest real start is 9.6 m.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-s661")
static var TRACE: bool = OS.get_cmdline_user_args().has("--swing463-trace")
const MAX_UP := 12.5
const MIN_SPD := 6.0      # as swing380
const TURN := 45.0        # deg
const LAT_MAX := 5.5      # m: how far beside the hook the arc may run
const A_MAX := 1.3        # as swing463
const SWING_T := 1.05     # player.gd
const RELEASE := 0.8      # player.gd
const CHAIN_WIN := 0.5    # as swing380
const AIM := 2.5          # m past the landing's near edge, or AIM_FRAC of its depth if that is less (as swing463): he drifts a little short
const AIM_FRAC := 0.35
const FAR := 0.5          # m short of its far edge
const RIM := 0.5          # m: the landing areas are drawn this much wider than the real floors
const CAP_K := 1.05       # as swing463 / swing471: the release is at most this many times the speed he brings
const MAX_FLIGHTS := 10   # level checks per press
## the gardens promenade pair, which swing463's table leaves out: its last hook and the cable car station floor it lands on (measured)
const GARDENS_HOOK := Vector3(-34, 15.3, -40)
const GARDENS := {rect = Rect2(-31, -44, 8, 8), y = 6.6, name = "hooks_gardens"}
static var _s463: Script = null   # (loaded on first use, as swing495)
static var _s495: Script = null

static func too_low(d_y: float) -> bool: return ON and d_y > MAX_UP

## a new swing: forget the last one's side offset, keep the body ease as it was before the start code moved it
static func begin(p) -> void:
	p.set_meta(&"s661", {"off": Vector3.ZERO, "vis": p.vis_off})

## the point the arc hangs from: the hook, or beside it for a swing start() made
static func pivot(p, N: Vector3) -> Vector3:
	return N + (p.get_meta(&"s661").off as Vector3) if p.has_meta(&"s661") else N

static func _landing(p, h: Node3D) -> Dictionary:
	if _s463 == null:
		_s463 = load("res://scripts/level/swing463/swing463.gd"); _s495 = load("res://scripts/level/swing495/swing495.gd")
	_s463._table(p.level)
	if (_s463._land as Dictionary).has(h.get_instance_id()): return _s463._land[h.get_instance_id()]
	return GARDENS if h.global_position.distance_to(GARDENS_HOOK) < 1.0 else {}

## player.gd `_start_swing`, last: the normal arc is set
static func start(p, h: Node3D) -> void:
	var t_us := Time.get_ticks_usec()
	if not ON or p.swing_hook != h or p.level == null or not p.has_meta(&"s380_rel"): return
	var r: Dictionary = p.get_meta(&"s380_rel")
	if r.h == h or float(Engine.get_physics_frames() - int(r.f)) / Engine.physics_ticks_per_second > CHAIN_WIN: return
	var hv := Vector3(p.velocity.x, 0, p.velocity.z)
	var spd := hv.length()
	if spd < MIN_SPD: return
	var e := _landing(p, h)
	if e.is_empty(): return
	var N := h.global_position; var rect: Rect2 = (e.rect as Rect2).grow(-RIM); var y: float = e.y
	if _s463._on(_s495._flight(_s463, p, N, p.swing_dirv, p.swing_L, p.swing_A, y, _s495.rel_k(p, RELEASE)), rect, y): return   # it reaches: untouched
	var rel: Vector3 = p.global_position - N
	var down := -rel.y
	if down < 1.5: return
	var goal := Vector3(rect.get_center().x - p.global_position.x, 0, rect.get_center().y - p.global_position.z)
	var turn := clampf(hv.signed_angle_to(goal, Vector3.UP), -deg_to_rad(TURN), deg_to_rad(TURN))
	var carry := (p.velocity as Vector3).length() * CAP_K   # (the rise counts too, as swing463: pressed right after letting go, half his speed is upward)
	var flights := 0
	for i in 6:
		var a := turn * i / 5.0
		var vdir := (hv / hv.length()).rotated(Vector3.UP, a)
		var s := rel.dot(vdir)
		var lat := Vector3(rel.x, 0, rel.z) - vdir * s
		if lat.length() > LAT_MAX: continue
		var Q := N + lat
		var L := Vector2(s, down).length()
		var th := atan2(s, down)
		var span: Array = _s463._span(Vector2(Q.x, Q.z), Vector2(vdir.x, vdir.z), rect)
		if span.is_empty(): continue
		var near := maxf(float(span[0]), 0.0); var far := float(span[1])
		near += minf(AIM, (far - near) * AIM_FRAC); far -= FAR
		var cap := minf(carry * cos(a) / (L * PI / SWING_T * sin(PI * RELEASE)), A_MAX)
		var A := maxf(absf(th) * 1.1, 0.35)
		if A > cap or _reach(Q, vdir, L, cap, y) < near: continue   # his speed can't carry him there
		if _reach(Q, vdir, L, A, y) < near:   # the smallest arc that reaches (a bigger arc always goes further)
			var hi := cap
			for j in 5:
				var mid := (A + hi) * 0.5
				if _reach(Q, vdir, L, mid, y) >= near: hi = mid
				else: A = mid
			A = hi
		while A <= cap:
			var k0 := acos(clampf(-th / A, -1.0, 1.0)) / PI
			if _reach(Q, vdir, L, A, y) > far: break
			if k0 <= 0.7 and not _guarded(p, Q, vdir, L, A, y):
				flights += 1
				if _s463._on(_s495._flight(_s463, p, Q, vdir, L, A, y, RELEASE), rect, y):
					p.swing_L = L; p.swing_A = A; p.swing_dirv = vdir
					p.swing_t = k0 * SWING_T; p.swing_t0 = p.swing_t
					var m: Dictionary = p.get_meta(&"s661")
					m.off = lat; p.vis_off = m.vis   # (the new arc starts where he is: nothing to ease)
					if TRACE: print("   [s661] %s spd=%.1f turn=%.0f side=%.1f A=%.0f k0=%.2f L=%.1f %d us" % [e.name, spd, rad_to_deg(a), lat.length(), rad_to_deg(A), k0, L, Time.get_ticks_usec() - t_us])
					return
				if flights >= MAX_FLIGHTS: return
			A += deg_to_rad(3.0)
	if TRACE: print("   [s661] %s no arc lands (spd %.1f, %d checked): untouched %d us" % [e.name, spd, flights, Time.get_ticks_usec() - t_us])

## true if the release flight runs into one of the Vesk-only guards over the railings (swing463's flight only looks at the level itself)
static var _q: PhysicsShapeQueryParameters3D = null
static func _guarded(p, Q: Vector3, vdir: Vector3, L: float, A: float, y: float) -> bool:
	if _q == null:
		_q = PhysicsShapeQueryParameters3D.new()
		var sh := SphereShape3D.new(); sh.radius = 0.4; _q.shape = sh
	_q.collision_mask = int(p.collision_mask) & ~1
	var ss: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var r: Array = _s495._rel(Q, vdir, L, A, RELEASE)
	var pos: Vector3 = r[0]; var v: Vector3 = r[1]
	for i in 60:
		var g := 0.7 if absf(v.y) < 2.5 else (1.25 if v.y < 0.0 else 1.0)
		v.y -= 28.0 / 30.0 * g
		_q.transform = Transform3D(Basis(), pos + Vector3(0, 0.4, 0))   # his feet: they meet a guard's top first (a cast misses one he starts in)
		if not ss.intersect_shape(_q, 1).is_empty(): return true
		pos += v / 30.0
		if v.y < 0.0 and pos.y < y: return false
	return false

## how far along the arc's line the release flight comes down at the landing's height (no level)
static func _reach(Q: Vector3, vdir: Vector3, L: float, A: float, y: float) -> float:
	var q: Vector3 = _s463._land_at(Q, vdir, L, A, y)
	return (q - Q).dot(vdir) if q != Vector3.INF else -1.0
