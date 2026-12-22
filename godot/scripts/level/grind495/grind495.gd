extends RefCounted
## grind495 (2026-12-21): how a rail ride looks (`--no-grind495` turns all of it off). grind315 made the catches, exits and
## hops work; riding all 14 rails tick by tick (grind495_probe.gd) showed what was left:
##   - Balance: Vesk stood bolt upright on every slope and bend (up to 44 degrees off the rail's own slope on the vine zip,
##     38 on the plaza zip, no bank at all on bends that ask for 30), so his boots cut into the rail or hung off it. Now his
##     body pitches with the rail, banks into the bend ahead, wobbles for a moment as he lands on it and keeps a small
##     sway, and his boots are held on the bar (the grind clip carries them a few cm up).
##   - View: it turned after the ride at 1.1/s, so on a bend it ended up to 58 degrees off the line and the way ahead (and
##     the landing) was out of sight. Off the line by more than a few degrees it now turns quicker, toward where the rail is
##     about to go. Down the steep zips the follow also trailed his drop by a metre, which put him under the bottom of the
##     picture; it now moves down (and up) with the rail. The turn never acts while he aims or moves the view himself, and not with camera recentring off.
##   - Running on: caught up to a metre short of a rail's start, he skipped forward to it in one frame (75-107 cm on 9 of the
##     14 rails). His body (and the view) now ease over that part too.
##   - Railings: a zip that leaves a deck runs past the deck's edge railing, and the boom, just above its top bar, sometimes
##     caught on it: the lens shot from 4.8 to 1.9 m and he was out of the picture for up to a third of the plaza zip.
##     On a rail the edge railings that run alongside it (rails31's list) are left out of the boom's casts. One the rail
##     crosses stays in (the lens would end up behind it), and the boom eases in ahead of it instead of snapping.
## Looks only: speeds, catches, jumps and exits are untouched (player.gd: two lines in _step_rail,
## one in _animate; camera_rig.gd: the boom's two exclude lists and the length it eases to).
## Report: /mnt/project-files/manager/grind495/report.md.

static var ON: bool = not OS.get_cmdline_user_args().has("--no-grind495")

const GRAV := 28.0
const TILT_MAX := deg_to_rad(40.0)     # most his body leaves upright by
const DOWN_SHARE := 0.4                # of the rail's slope he pitches with, going down
const UP_SHARE := 0.7                  # and going up
const BANK_MAX := deg_to_rad(24.0)
const BANK_LEAD := 0.12                # s: he leans just before the bend
const TILT_RATE := 14.0
const OUT_RATE := 9.0                  # back upright once he is off the rail
const WOBBLE := deg_to_rad(8.0)        # the landing wobble, dies out over about a second
const SWAY := deg_to_rad(1.6)
const VIEW_LEAD := 0.45                # s ahead on the rail the view turns to
const VIEW_RATE := 3.2                 # 1/s, on top of the old 1.1, once well off the line
const VIEW_FROM := deg_to_rad(4.0)     # off the line by less: the old turn only
const VIEW_FULL := deg_to_rad(28.0)
const VIEW_MAX := deg_to_rad(95.0)     # a second

static var _up := Vector3.UP           # his body's up, world
static var _t := 0.0                   # s on this rail
static var _was := false
static var _side := 1.0                # the wobble starts away from the side he came from
static var _drop := 0.0                # m his body is lowered onto the bar
static var _turn := 0.0                # rad/s the view is turning

static func _tan(r: Dictionary, off: float) -> Vector3:
	var o := clampf(off, 0.3, maxf(float(r.length) - 0.3, 0.3))
	return (r.path.global_transform.basis * (r.curve.sample_baked(o + 0.3) - r.curve.sample_baked(o - 0.3))).normalized()

## player.gd _step_rail, after its own slow turn: the view comes round to the line ahead
static func view(p, dt: float) -> void:
	if not ON: return
	var want := 0.0
	var cam = p.cam
	cam.cam_y += p.velocity.y * dt * smoothstep(0.0, 0.25, _t)     # the follow moves with the rail's climb or drop
	if p.aim_hold <= 0.0 and cam.recenter:
		var t: Vector3 = _tan(p.rail, p.rail_off + p.rail_dir * p.rail_speed * VIEW_LEAD) * p.rail_dir
		if Vector2(t.x, t.z).length() > 0.2:
			var off := angle_difference(cam.yaw, atan2(t.x, t.z))
			var idle := clampf((cam.look_idle - 0.5) / 0.8, 0.0, 1.0)
			want = clampf(off * VIEW_RATE * smoothstep(VIEW_FROM, VIEW_FULL, absf(off)), -VIEW_MAX, VIEW_MAX) * idle
	else: _turn = 0.0
	if cam.look_idle < 0.05: _turn = 0.0      # his own hand on the view: let go at once
	_turn = lerpf(_turn, want, 1.0 - exp(-9.0 * dt))
	cam.yaw += _turn * dt

## camera_rig.gd _boom_polish: the boom's exclude list, plus the edge railings round him that run alongside his rail
const RAILING_R := 9.0
const RAILING_ALONG := 6.0       # m of rail, from the railing on the way he rides, that has to run alongside it
const RAILING_TURN := cos(deg_to_rad(20.0))
static var _near: Array[RID] = []
static var _cross: Array = []    # shapes of the ones his rail crosses: [inverse transform, padded box]
static var _near_f := -9999
static func boom_ex(ex: Array[RID]) -> Array[RID]:
	var p = Game.player
	if not ON or p == null or not p.riding: return ex
	var now := Engine.get_physics_frames()
	if now - _near_f > 15 or now < _near_f:
		_near_f = now; _near.clear(); _cross.clear()
		var r31: Node = Game.main.get_node_or_null("Rails31") if Game.main else null
		if r31 and r31.get("edges") is Dictionary:
			for id in preload("res://scripts/level/ride508/ride508.gd").near(r31.edges, AABB(p.global_position, Vector3.ZERO).grow(RAILING_R)):      # ride508: those round him
				var b = instance_from_id(id)
				if not (b is StaticBody3D) or not b.is_inside_tree() or not (b.collision_layer & 1): continue
				for c in b.get_children():
					if not (c is CollisionShape3D) or not (c.shape is BoxShape3D): continue
					var h: Vector3 = (c.shape as BoxShape3D).size * 0.5
					var l: Vector3 = c.global_transform.affine_inverse() * p.global_position
					if (l - l.clamp(-h, h)).length() >= RAILING_R: continue
					if _alongside(p, c, h): _near.append(b.get_rid())
					elif not preload("res://scripts/level/rail498/rail498.gd").passes(b.get_rid()): _cross.append([c.global_transform.affine_inverse(), AABB(-h, h * 2.0).grow(RAILING_LENS)])
	if _near.is_empty(): return ex
	var out: Array[RID] = ex.duplicate()
	out.append_array(_near)
	return out

## camera_rig.gd _boom_polish, the length the boom eases to: in ahead of a railing the rail crosses. Where the boom will be over
## the next moments (he follows the rail, the view comes round with it) and how much of it stays clear of the railing.
const RAILING_LENS := 0.26       # m the boom's own probe stops from a railing
const RAILING_AHEAD := 0.6       # s
const RAILING_STEPS := 6
const RAILING_MIN := 1.5         # m, no closer than this ahead of time
static func boom_in(from: Vector3, dir: Vector3, want: float, len: float) -> float:
	var p = Game.player
	if not ON or p == null or not p.riding or _cross.is_empty(): return len
	var here: Vector3 = p.rail.path.to_global(p.rail.curve.sample_baked(p.rail_off))
	var t0: Vector3 = _tan(p.rail, p.rail_off) * p.rail_dir
	var near := want
	for i in range(1, RAILING_STEPS + 1):
		var off: float = p.rail_off + p.rail_dir * p.rail_speed * RAILING_AHEAD * i / RAILING_STEPS
		if off < 0.0 or off > p.rail.length: break
		var t: Vector3 = _tan(p.rail, off) * p.rail_dir
		var a: Vector3 = from + p.rail.path.to_global(p.rail.curve.sample_baked(off)) - here
		var turn := angle_difference(atan2(t0.x, t0.z), atan2(t.x, t.z)) * 0.6
		var b := a + dir.rotated(Vector3.UP, turn) * want
		for r in _cross:
			var la: Vector3 = r[0] * a
			var hit = (r[1] as AABB).intersects_segment(la, r[0] * b)
			if hit != null: near = minf(near, la.distance_to(hit))
	return minf(len, maxf(near - 0.1, minf(RAILING_MIN, len))) if near < want else len

## does this railing run along his rail, from where the rail is closest to it to a boom's length on? The same answer all ride
## long, so the boom never changes its mind on the way.
static func _alongside(p, c: CollisionShape3D, h: Vector3) -> bool:
	var long: Vector3 = c.global_transform.basis.x if h.x > h.z else c.global_transform.basis.z
	var flat := Vector2(long.x, long.z).normalized()
	var at: float = p.rail.curve.get_closest_offset(p.rail.path.to_local(c.global_position))
	for i in 4:
		var t: Vector3 = _tan(p.rail, at + p.rail_dir * RAILING_ALONG * i / 3.0)
		if absf(Vector2(t.x, t.z).normalized().dot(flat)) < RAILING_TURN: return false
	return true

## player.gd _step_rail, the first tick on a rail: running on, he is caught up to a metre short of its start and his spot skips
## to it; the part of that skip along the rail, for the body to ease over like the part across
static func snap(p, off: Vector3, tan: Vector3, dt: float) -> Vector3:
	if not ON: return Vector3.ZERO
	return tan * (off.dot(tan) + p.rail_dir * p.rail_speed * dt)

## player.gd _animate, once the body's lean and squash are set
static func body(p, dt: float) -> void:
	if not ON: return
	var want := Vector3.UP
	var drop := 0.0
	if p.riding:
		if not _was:
			_t = 0.0; _turn = 0.0
			var rt: Vector3 = _tan(p.rail, p.rail_off).cross(Vector3.UP)
			_side = -1.0 if p.vis_off.dot(rt) * p.rail_dir > 0.0 else 1.0
		_t += dt
		var v: float = p.rail_speed
		var tan: Vector3 = _tan(p.rail, p.rail_off) * p.rail_dir
		var right: Vector3 = tan.cross(Vector3.UP).normalized()
		# the bend: how fast the line's heading turns, a little ahead of him
		var at: float = p.rail_off + p.rail_dir * v * BANK_LEAD
		var a: Vector3 = _tan(p.rail, at - p.rail_dir * 0.6) * p.rail_dir
		var b: Vector3 = _tan(p.rail, at + p.rail_dir * 0.6) * p.rail_dir
		var bend := angle_difference(atan2(a.x, a.z), atan2(b.x, b.z)) / 1.2      # rad/m, + to his left
		var bank := clampf(atan(v * v * bend / GRAV), -BANK_MAX, BANK_MAX)
		bank += WOBBLE * _side * exp(-3.6 * _t) * sin(_t * TAU * 1.9)
		bank += SWAY * (sin(_t * TAU * 0.7) * 0.7 + sin(_t * TAU * 1.63 + 1.0) * 0.3) * clampf(_t, 0.0, 1.0)
		# the grind clip already crouches forward: square to a steep drop he would dive off his face, so he sits back on it
		var nose := asin(clampf(tan.y, -1.0, 1.0))
		nose *= UP_SHARE if nose > 0.0 else DOWN_SHARE
		var fl := Vector3(tan.x, 0, tan.z).normalized()
		want = Vector3.UP.rotated(right, nose).rotated(fl, -bank)
		var ang := Vector3.UP.angle_to(want)
		if ang > TILT_MAX: want = Vector3.UP.slerp(want, TILT_MAX / ang)
		drop = _gap(p)
	_was = p.riding
	_drop = lerpf(_drop, drop, 1.0 - exp(-12.0 * dt))
	_up = _up.slerp(want, 1.0 - exp(-(TILT_RATE if p.riding else OUT_RATE) * dt)).normalized()
	if not p.riding and _up.y > 0.9999 and _drop < 0.002: _up = Vector3.UP; return
	var up: Vector3 = (p.model.global_basis.orthonormalized().inverse() * _up).normalized()
	var q := Quaternion(Vector3.UP, up)
	var bd: Node3D = p.body
	bd.position = q * bd.position - up * _drop
	bd.basis = Basis(q) * bd.basis

## how far the grind clip holds his lower boot above where it stands at rest (m)
static func _gap(p) -> float:
	if p._feet.is_empty() or p._feet[0] < 0: return 0.0
	var lo := INF
	for i in p._feet: lo = minf(lo, p.skel.get_bone_global_pose(i).origin.y)
	return clampf((lo - p._feet_rest) * p.skel.global_basis.get_scale().y, 0.0, 0.2)
