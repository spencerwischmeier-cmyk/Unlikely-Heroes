extends RefCounted
## o702 (2026-12-22, `--no-o702` = off): the costliest always-on scripts left after the crowd (o620), the physics tick
## (o621), Vesk and the camera (o637), found with perf193's profiler in a plaza walk, the docks fight and the Crane Bot
## arena (table: /mnt/project-files/manager/o702/report.md). What they do is unchanged:
##   cam269       hides a Crane Bot part, arena drop or yard crate that fills the picture. It merged the boxes of all ~290
##                pieces every frame. Now the pieces that can come within its reach of the lens are listed every 0.1 s (0.5 s
##                for things far away; sooner when the lens moves fast; the boss's cable pieces always: o717) and only
##                those are looked at. When they fill the picture the old sums run as before.
##   sky cars     craft452's rule that a car keeps its distance from the car ahead ran for all ~100 cars every frame; now
##                every EVERY seconds with the time saved up (a car's speed eases at most 7 m/s a second).
##   docks/anim   loose sprockets off screen and lamps between two flips are passed over in tight loops; the far airships
##                craft452 places right after are not placed here first; the power lines' glow is worked out once a drawn
##                frame and written on a change.
## `--o702-check` works the old answer out beside the new one and prints the differences every 10 s.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o702")
static var CHECK: bool = ON and OS.get_cmdline_user_args().has("--o702-check")

# ------------------------------------------------------------------ cam269
const SOON := 0.1          # s: how often a thing near the lens has its pieces listed again
const LATE := 0.5          # s: one far away
const SPEED := 40.0        # m/s a piece and the lens may close on each other in between

## cam269's unit `u` with only the pieces that can be within `reach` of the lens before they are next listed; null when it
## has none. `left`: how long the list still holds
static func near(u: Dictionary, lens: Vector3, reach: float, dt: float) -> Variant:
	var left: float = u.get("o702_t", 0.0) - dt
	# o717: the lens's own way since the list was made comes off the time too (it whips round at 40 m/s and more by itself)
	if left <= 0.0 or lens.distance_to(u.o702_at) > left * SPEED + u.o702_spare:
		var ms: Array = []
		var gap := 1e6
		var out := 1e6          # the nearest piece left off the list
		for m in u.ms:
			if not is_instance_valid(m): continue
			var bx: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
			var off := (lens - lens.clamp(bx.position, bx.end)).abs()
			var g := maxf(off.x, maxf(off.y, off.z)) - reach - 0.1
			if (m as Node3D).top_level: ms.append(m); continue      # o717: the boss's cable pieces, stretched anew each time: 5-23 m in a frame
			gap = minf(gap, g)
			if g < SOON * SPEED: ms.append(m)
			else: out = minf(out, g)
		u.o702 = { ms = ms, hid = false } if not ms.is_empty() else null
		left = clampf(gap / SPEED, SOON, LATE)
		u.o702_at = lens
		u.o702_spare = out - left * SPEED
	u.o702_t = left
	if CHECK: _check(u, lens, reach)
	return u.o702

static func _check(u: Dictionary, lens: Vector3, reach: float) -> void:
	var ok := true
	for m in u.ms:
		if not is_instance_valid(m) or (m as MeshInstance3D).layers == 0 or (u.o702 != null and (u.o702.ms as Array).has(m)): continue
		if ((m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()).grow(reach + 0.1).has_point(lens): ok = false
	count("boss part", ok)

# ------------------------------------------------------------------ sky cars
const EVERY := 0.045       # s between looks at the car ahead
static var _saved := 0.0

## the seconds craft452's following rule has to step by this frame, 0 when it can wait
static func follow(dt: float) -> float:
	if not ON: return dt
	_saved += dt
	if _saved < EVERY: return 0.0
	var s := minf(_saved, 0.25)
	_saved = 0.0
	return s

# ------------------------------------------------------------------ docks/anim
static var _lamps := {}    # docks/anim's instance id -> when each lamp is to be looked at again
const P495 := preload("res://scripts/level/perf495/perf495.gd")

## docks/anim's blinker loop; false when the old one has to run
static func blink(o: Object, lamps: Array, t: float) -> bool:
	if not ON or not P495.ON: return false
	var id := o.get_instance_id()
	if not _lamps.has(id) or (_lamps[id] as PackedFloat64Array).size() != lamps.size():
		var z := PackedFloat64Array(); z.resize(lamps.size())
		_lamps[id] = z
	var next: PackedFloat64Array = _lamps[id]
	for i in next.size():
		if t < next[i]: continue
		var bk: Dictionary = lamps[i]
		var ph: float = fposmod(t / bk.period + bk.ph, 1.0)
		var e: float = bk.peak if ph < bk.on else bk.low
		next[i] = P495.blink_until(t, bk, ph)
		if bk.mat.emission_energy_multiplier != e: bk.mat.emission_energy_multiplier = e
	_lamps[id] = next
	if CHECK:
		for bk in lamps: count("lamp", is_equal_approx(bk.mat.emission_energy_multiplier, bk.peak if fposmod(t / bk.period + bk.ph, 1.0) < bk.on else bk.low))
	return true

const P303 := preload("res://scripts/level/phys303/phys303.gd")
const C498 := preload("res://scripts/level/crowd498/crowd498.gd")

## docks/anim's loose sprockets, on a tick when Vesk can touch none of them: the ones near enough to be drawn, and on
## screen, are turned. `cl` = the lens in `o`'s space
static func spin(o: Node3D, list: Array, cl: Vector3, t: float) -> bool:
	if not ON or cl == Vector3.INF: return false
	C498.off(cl)      # (has it look at this frame's camera)
	var inv := o.global_transform.affine_inverse()
	var apex := inv * C498._apex
	var fwd := inv.basis * C498._fwd
	var k := C498._cos if C498._cam else -2.0
	for s in list:
		if s.taken: continue
		var p: Vector3 = s.pos
		var v := p - apex
		var out := v.dot(fwd) < v.length() * k
		if out and not CHECK: continue
		var n: Node3D = s.node
		if cl.distance_squared_to(p) >= P303.draw_r2(n, s): continue
		if out:
			var cam := o.get_viewport().get_camera_3d()
			count("sprocket", cam == null or not cam.is_position_in_frustum(o.to_global(p)))
			continue
		var at := n.position
		at.y = p.y + sin(t * 2.0 + p.z) * 0.12
		n.transform = Transform3D(Basis.from_euler(Vector3(0, t * 2.4 + p.x, 0)), at)
	return true

## craft452 places these far airships itself from now on, after docks/anim in the same tick
static func took(lanes: Array) -> void:
	if ON: for e in lanes: e.ln.o702 = true

static func glow(pl: Dictionary, e: float) -> void:
	if ON and pl.get("o702_e") == e: return
	pl.o702_e = e
	pl.mat.emission_energy_multiplier = e

# ------------------------------------------------------------------ --o702-check
static var _n := {}
static var _t := 0
static func count(what: String, same: bool) -> void:
	var c: Array = _n.get_or_add(what, [0, 0])
	c[0] += 1
	if not same: c[1] += 1
	var now := Time.get_ticks_msec()
	if now - _t > 10000:
		_t = now
		print("[o702-check] ", ", ".join(_n.keys().map(func(k): return "%s %d of %d differ" % [k, _n[k][1], _n[k][0]])))
