extends RefCounted
## swing495 (`--no-swing495` = off): the swingshot cases that still failed after swing463/471/484/swingcam493 (H302).
## Probe: swing380_probe.gd (`--swing380-probe --swing380-trace --swing495-path --hook81-log`, and `--swing495-more` for the
## dropped / very late / late-second-press ways in). See /mnt/project-files/manager/swing495/report.md.
##
## 1. keep(): hook81's landing magnet must not pull a good landing off its route's landing.
##    Measured (mast jump rep1, mast camlag rep2): the mast's last swing lets go on a flight whose natural landing is the mast
##    landing deck (y 20, inside the route's landing area), but the spire collar (y ~27) passes within 3.2 m beside it. hook81's
##    rule "a floor over 2.5 m below a pad that passes near" read the deck as "fell short of the collar" and pushed him up to
##    4.7 m/s sideways toward the collar. He then either missed the collar AND the deck (fell to the y 8 roof below) or landed
##    on the collar top (y 26.2), off the route. hook81 is for flights that come up short; a flight that already comes down on
##    the platform its route is built for is not short.
##    Rule (hook81._plan, 1 line before its push): if the natural landing is inside one of the swing routes' landing areas (the
##    traversal table's rects, as swing463 reads them) at that area's floor height, and the pad is not, there is no push.
##    Flights that come down anywhere else are planned exactly as before.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-swing495")
static var _s463: Script = null   # (loaded on first use: swing463 preloads this file)

static func keep(p, nat_at: Vector3, pad: Vector3, say := false) -> bool:
	if not ON or nat_at == Vector3.INF or pad == Vector3.INF or p.level == null: return false
	if _s463 == null: _s463 = load("res://scripts/level/swing463/swing463.gd")
	var S463 = _s463
	S463._table(p.level)
	for e in (S463._land as Dictionary).values():
		var r: Rect2 = e.rect; var y: float = e.y
		if _in(nat_at, r, y) and not _in(pad, r, y):
			if say and OS.get_cmdline_user_args().has("--hook81-log"): print("[swing495] keep: natural landing %s is on %s, no pull to %s" % [nat_at.snapped(Vector3.ONE * 0.1), e.name, pad.snapped(Vector3.ONE * 0.1)])
			return true
	return false

static func _in(q: Vector3, r: Rect2, y: float) -> bool:
	return r.has_point(Vector2(q.x, q.z)) and q.y > y - 0.5 and q.y < y + 1.5

## 2. rel_k(): a route's last swing that would throw him clean over its landing lets go later in the arc instead.
##    Measured (`--swing495-more`: late4 = the first grove press only within 4 m of under hook 0; drop1 / drop2 = ran off the grove
##    crown and pressed once 1 / 2.5 m under it): the press under hook 0 gives a short dead-hang first swing (A 4-31 deg: the swing
##    "begins far too low"), he lets go short of hook 1 and the immediate second press is made 5-9 m behind hook 1. That arc is big
##    (A 42-50 deg, L 8.5-14 m) and lets go at 11-15 m/s, so the flight passes clean over the Hive Grove (24 m deep, 8 m below)
##    and he falls into the sky: 9 of 9 such attempts died, 0.4-17 m past the grove's far edge.
##    Rule (player.gd _step_swing, 1 line + the release check reads this): on a route's last hook (swing463's table), if the
##    swing's natural release (k 0.8) comes down past the far edge of the landing area, the release moves later in the same arc
##    (k up to K_LATE), to the first phase whose flight, checked against the level as swing463 does, comes down ON the area.
##    A later release on the same pendulum is higher and SLOWER (speed ~ sin(pi k)): the swing never gains speed or height it did
##    not have, the arc shape and timing are unchanged until the release, and a press of jump still lets go at once as before.
##    A release that already lands on (or short of) the area is never touched; nor is one where no phase up to K_LATE lands.
##    `--no-swing495-over` turns this part off alone.
const K_LATE := 0.95
const S608 := preload("res://scripts/level/swing608/swing608.gd")
const S692 := preload("res://scripts/level/s692/s692.gd")
const SWING_T := 1.05
const GRAV := 28.0
const RUN := 8.4   # player.gd
const FAR_MARGIN := 3.0   # m inside the far edge the later release must come down (analytic, at the area's floor height)
static var OVER_ON: bool = ON and not OS.get_cmdline_user_args().has("--no-swing495-over")
static var TRACE: bool = OS.get_cmdline_user_args().has("--swing463-trace") or OS.get_cmdline_user_args().has("--swing495-trace")

static func rel_k(p, base: float) -> float:
	if not OVER_ON or p.swing_hook == null or p.level == null: return base
	var key := [p.swing_hook.get_instance_id(), snappedf(p.swing_t0, 0.0001), p.swing_L, p.swing_A]
	var m: Dictionary = p.get_meta(&"s495_rel", {})
	if m.get("key") == key: return float(m.k)
	var k := _pick(p, base)
	p.set_meta(&"s495_rel", {"key": key, "k": k})
	return k

static func _pick(p, base: float) -> float:
	if _s463 == null: _s463 = load("res://scripts/level/swing463/swing463.gd")
	var S463 = _s463
	S463._table(p.level)
	var h: Node3D = p.swing_hook
	var e = (S463._land as Dictionary).get(h.get_instance_id())
	if e == null: e = S608.land(p.level, h)   # swing608: the gardens hook 5 lands on the cableway station
	if e == null: return base
	var N: Vector3 = load("res://scripts/level/s661/s661.gd").pivot(p, h.global_position)   # s661: an arc beside the hook
	var dirv: Vector3 = p.swing_dirv; var L: float = p.swing_L; var A: float = p.swing_A
	var rect: Rect2 = e.rect; var y: float = e.y
	var sp: Array = S463._span(Vector2(N.x, N.z), Vector2(dirv.x, dirv.z), rect)
	if sp.is_empty(): return base
	var far := float(sp[1]); var near := maxf(float(sp[0]), 0.0)
	var reach := func(kk: float) -> float:
		var q := _land_at(N, dirv, L, A, y, kk)
		return 1e9 if q == Vector3.INF else Vector2(q.x - N.x, q.z - N.z).dot(Vector2(dirv.x, dirv.z))
	var r0: float = reach.call(base)
	if r0 <= far: return base   # lands on (or short of) the area: untouched
	# s692: a release that lands with the stick held as it is now and at rest comes first (`--no-s692`)
	var wish := S692.held(p)
	if wish.length() > 1.0:
		var both := func(k2: float) -> bool:
			var q := _land_at(N, dirv, L, A, y, k2, wish)
			if q == Vector3.INF or Vector2(q.x - N.x, q.z - N.z).dot(Vector2(dirv.x, dirv.z)) > far - S692.HELD_MARGIN: return false
			return S463._on(_flight(S463, p, N, dirv, L, A, y, k2, wish), rect, y) and S463._on(_flight(S463, p, N, dirv, L, A, y, k2), rect, y)
		var kh := base + 0.02
		while kh <= K_LATE + 0.0001:
			var rh: float = reach.call(kh)
			if rh <= far - FAR_MARGIN and rh >= near and both.call(kh):
				if TRACE: print("   [s692] %s over: release k %.2f -> %.2f lands with the stick held" % [e.name, base, kh])
				return kh
			kh += 0.02   # (two level-checked flights a step: half as many steps)
		var kb := S692.early(base, reach, both, near, far, FAR_MARGIN)
		if kb != base:
			if TRACE: print("   [s692] %s over: release k %.2f -> %.2f (earlier) lands with the stick held" % [e.name, base, kb])
			return kb
	var kk := base + 0.01
	while kk <= K_LATE + 0.0001:
		var rk: float = reach.call(kk)
		if rk <= far - FAR_MARGIN and rk >= near and S463._on(_flight(S463, p, N, dirv, L, A, y, kk), rect, y):
			if TRACE: print("   [s495] %s over: release k %.2f -> %.2f (A %.0f L %.1f) reach %.1f -> %.1f far %.1f" % [e.name, base, kk, rad_to_deg(A), L, r0, reach.call(kk), far])
			return kk
		kk += 0.01
	# swing608: no later phase lands: the automatic release comes earlier on the same arc (`--no-swing608`)
	var ke := S608.early(base, reach, func(k2: float) -> bool: return S463._on(_flight(S463, p, N, dirv, L, A, y, k2), rect.grow(-S608.SIDE), y), near, far, FAR_MARGIN)
	if ke != base:
		if TRACE: print("   [s608] %s over: release k %.2f -> %.2f (A %.0f L %.1f) reach %.1f -> %.1f far %.1f" % [e.name, base, ke, rad_to_deg(A), L, r0, reach.call(ke), far])
		return ke
	if TRACE: print("   [s495] %s over: reach %.1f far %.1f, no later release lands: untouched" % [e.name, r0, far])
	return base

## the release state at phase k (player.gd _step_swing and its release pop)
static func _rel(N: Vector3, dirv: Vector3, L: float, A: float, k: float) -> Array:
	var th := -A * cos(PI * k)
	var pos := N + dirv * L * sin(th) + Vector3(0, -L * cos(th), 0)
	var sp := minf(16.0, L * A * PI / SWING_T * sin(PI * k))
	var v := dirv * cos(th) * sp + Vector3(0, sin(th) * sp, 0)
	v.y += 4.0
	var hv := Vector3(v.x, 0, v.z)
	if hv.length() > 1e-4: v += hv.normalized() * 2.0
	return [pos, v]

## swing463._land_at with the release phase as a parameter
static func _land_at(N: Vector3, dirv: Vector3, L: float, A: float, y: float, k: float, wish := Vector3.ZERO) -> Vector3:
	var r := _rel(N, dirv, L, A, k)
	var pos: Vector3 = r[0]; var v: Vector3 = r[1]
	var dt := 1.0 / 60.0
	for i in 180:
		if wish != Vector3.ZERO: v = S692.steer(v, wish, RUN, dt)
		var g := 0.7 if absf(v.y) < 2.5 else (1.25 if v.y < 0.0 else 1.0)
		v.y = maxf(v.y - GRAV * dt * g, -30.0)
		var prev := pos
		pos += v * dt
		if v.y < 0.0 and pos.y <= y and prev.y > y:
			return prev.lerp(pos, (prev.y - y) / maxf(prev.y - pos.y, 1e-4))
	return Vector3.INF

## swing463._flight (against the level, hook81's planner included) with the release phase as a parameter
static var _q: PhysicsShapeQueryParameters3D = null
static func _flight(S463, p, N: Vector3, dirv: Vector3, L: float, A: float, y: float, k: float, wish := Vector3.ZERO) -> Vector3:
	var r := _rel(N, dirv, L, A, k)
	var pos: Vector3 = r[0]; var v: Vector3 = r[1]
	var ss: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var ex: Array[RID] = [p.get_rid()]
	if _q == null:
		_q = PhysicsShapeQueryParameters3D.new(); _q.collision_mask = 1
		var sh := SphereShape3D.new(); sh.radius = 0.4; _q.shape = sh
	var H81 := preload("res://scripts/hook81.gd")
	var dt := 1.0 / 30.0
	for i in 90:
		if not H81.off and (i == 0 or i == 6 or i == 12) and S463._h81_pulls(p, ss, pos, v): return Vector3.INF
		if wish != Vector3.ZERO: v = S692.steer(v, wish, RUN, dt)
		var g := 0.7 if absf(v.y) < 2.5 else (1.25 if v.y < 0.0 else 1.0)
		v.y = maxf(v.y - GRAV * dt * g, -30.0)
		var prev := pos
		pos += v * dt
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
