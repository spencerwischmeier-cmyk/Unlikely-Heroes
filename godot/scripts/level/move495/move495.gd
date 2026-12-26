extends RefCounted
## move495 (`--no-move495` = off): Vesk's feet grip the ground. Visual only: it poses his legs after every other layer and
## picks the stride rate; velocity, timers, jump arcs, hitboxes and collision are never touched.
## Why: his run clip steps about 0.45 m but the game moved him 6 m per stride, so the planted foot skated at 6-7 m/s.
##   STRIDE  walking / running: cadence follows the speed (CADENCE), each leg follows his existing walk / run_alt clips with
##           the stance squeezed to the time a foot can really stay put, and a planted foot is held to its spot on the floor.
##   LAND    landing into a run: the run starts just before touchdown, timed so the leading foot meets the floor.
##   STAND   standing: the feet stay put while he turns or settles, and he takes a small step once they are too far off.
## Every hand-over (run -> jump, stop -> idle, a wrench swing on the run ...) carries the shown foot spot over and eases it out, so nothing pops.
## Hooks: vesk_anim.gd (pick: rate, preland; _go: landing phase), player.gd (_animate, after _keep_feet_up).

static var ON: bool = not OS.get_cmdline_user_args().has("--no-move495")

const F1157 := preload("res://scripts/level/f1157/f1157.gd")
const O637 := preload("res://scripts/level/o637/o637.gd")   # o637: one read per leg, the rest worked out
const LOCO := { "run": 0.033, "m/walk": 0.267 }      # clip phase where the left foot lands (vesk_anim.gd PHASE)
const STAND := ["idle", "land", "m/look", "m/breath", "m/hit"]
const SWINGS := ["m/slash_r", "m/slash_l"]           # (the spinning finisher keeps its own legs)
const CADENCE := [[0.0, 0.7], [1.5, 1.15], [2.5, 1.5], [4.0, 1.8], [6.0, 1.95], [8.4, 2.1], [12.0, 2.4], [18.0, 2.8]]   # m/s -> strides/s
const REACH := 0.70            # longest ground a planted foot covers (m)
const DUTY := 0.6              # most of a stride one foot stays down (slow walk)
const N := 48                  # samples per clip
# source clip, stance start of the left / right foot, stance length (all clip phase)
const SRC := { "walk": ["m/walk", 0.29, 0.80, 0.44], "run": ["run_alt", 0.0, 0.54, 0.19] }
const STEP_D := 0.10           # standing: step once a foot is this far (m) ...
const STEP_A := 0.5            # ... or turned this much (rad) from where the pose wants it
const STEP_T := 0.2
const LIFT := 0.07

class Foot:
	var thigh := -1; var shin := -1; var foot := -1; var toe := -1
	var l1 := 0.0; var l2 := 0.0
	var toe_local := Vector3.ZERO      # toe joint in the foot bone's frame
	var rest_y := 0.0
	var shown := Vector3.ZERO          # toe spot shown last tick: world axes, from the player's origin
	var shown_q := Quaternion.IDENTITY
	var err := Vector3.ZERO            # carried-over offset, eased out
	var err_q := Quaternion.IDENTITY
	var plant := Vector3.ZERO
	var plant_q := Quaternion.IDENTITY
	var down := false                  # held to the floor
	var lifted := false                # has been off the floor since it last came down
	var landed := false                # came down this tick (foley353 plays the footstep and clears it)
	var floor_y := 0.0                 # the floor under it, from his origin (eased over a step-up)
	var kn := Vector3.ZERO             # which way the knee pointed last tick (skeleton space)
	var kw := 0.0                      # move496: how much of it is kept when another pose takes the leg over
	var step := -1.0                   # standing: 0..1 through a step
	var from := Vector3.ZERO
	var from_q := Quaternion.IDENTITY

var p: CharacterBody3D
var skel: Skeleton3D
var ok := false
var _no499 := OS.get_cmdline_user_args().has("--no-move499")
var feet: Array[Foot] = []
var tab := {}                  # "walk" / "run" -> [per foot: { toe, knee, q }]
var mode := ""                 # "stride", "stand" or "" (the clip's own legs)
var fresh := true
var normal := Vector3.UP
var leg_sp := 0.0             # the speed and strides a second his stride is shaped for
var leg_fs := 1.0
var bumped := false           # that speed is still coming down after he ran into something
var phase := 0.0              # where he is in the stride: 0 = left foot lands, 0.5 = right
var axis_yaw := 0.0            # stride direction from the model's facing
var landing := -1.0            # clip phase offset (strides before the touchdown) for the next run start
var stats := { short = 0.0 }   # furthest a leg fell short of its spot (m), for the logger

func setup(player: CharacterBody3D) -> void:
	if not ON: return
	p = player; skel = p.skel
	for s in ["L", "R"]:
		var f := Foot.new()
		f.thigh = skel.find_bone("thigh." + s); f.shin = skel.find_bone("shin." + s); f.foot = skel.find_bone("foot." + s)
		f.toe = skel.find_bone("mixamorig_%sToeBase" % ("Left" if s == "L" else "Right"))
		if f.thigh < 0 or f.shin < 0 or f.foot < 0 or f.toe < 0: return      # another hero's skeleton: leave his legs alone
		f.l1 = skel.get_bone_global_rest(f.thigh).origin.distance_to(skel.get_bone_global_rest(f.shin).origin)
		f.l2 = skel.get_bone_global_rest(f.shin).origin.distance_to(skel.get_bone_global_rest(f.foot).origin)
		f.toe_local = skel.get_bone_rest(f.toe).origin
		f.rest_y = skel.get_bone_global_rest(f.toe).origin.y
		feet.append(f)
	for k in SRC:
		if not p.anim.has_animation(SRC[k][0]): return
		tab[k] = _sample(p.anim.get_animation(SRC[k][0]))
		_ends(k)
	ok = true

## the legs of a clip, sampled in skeleton space
func _sample(a: Animation) -> Array:
	var tr := {}
	for i in a.get_track_count():
		var b := skel.find_bone(String(a.track_get_path(i).get_concatenated_subnames()))
		if b < 0: continue
		var e: Array = tr.get(b, [-1, -1])
		if a.track_get_type(i) == Animation.TYPE_POSITION_3D: e[0] = i
		elif a.track_get_type(i) == Animation.TYPE_ROTATION_3D: e[1] = i
		tr[b] = e
	var out: Array = []
	for f: Foot in feet:
		var row := { toe = PackedVector3Array(), knee = PackedVector3Array(), q = [] }
		for k in N:
			var t := a.length * k / N
			var g := {}
			for b in [f.thigh, f.shin, f.foot, f.toe]: g[b] = _fk(a, tr, b, t)
			row.toe.append(g[f.toe].origin)
			# which way the knee points, from the hip-ankle line
			var h: Vector3 = g[f.thigh].origin; var n: Vector3 = g[f.foot].origin; var u := (n - h).normalized()
			var kn: Vector3 = g[f.shin].origin - h
			row.knee.append((kn - u * kn.dot(u)).normalized())
			row.q.append((g[f.foot] as Transform3D).basis.get_rotation_quaternion())
		out.append(row)
	return out

## o637: where each foot's stance starts and ends in a clip, one entry a foot
func _ends(k: String) -> void:
	for i in 2:
		var row: Dictionary = tab[k][i]
		row.s0 = _tab(row.toe, SRC[k][1 + i]); row.s1 = _tab(row.toe, SRC[k][1 + i] + SRC[k][3])

func _fk(a: Animation, tr: Dictionary, b: int, t: float) -> Transform3D:
	var l := skel.get_bone_rest(b)
	if tr.has(b):
		if tr[b][0] >= 0: l.origin = a.position_track_interpolate(tr[b][0], t)
		if tr[b][1] >= 0: l.basis = Basis(a.rotation_track_interpolate(tr[b][1], t))
	var par := skel.get_bone_parent(b)
	return l if par < 0 else _fk(a, tr, par, t) * l

# ------------------------------------------------------------------ vesk_anim.gd hooks

static func cadence(speed: float) -> float:
	for i in range(1, CADENCE.size()):
		if speed <= CADENCE[i][0]: return remap(speed, CADENCE[i - 1][0], CADENCE[i][0], CADENCE[i - 1][1], CADENCE[i][1])
	return CADENCE[-1][1]

func rate(r: float, clip: String, speed: float) -> float:
	return cadence(speed) * p.anim.get_animation(clip).length if ok else r

## falling back into a run: true once the run clip has taken over, just before touchdown
func preland(vy: float) -> bool:
	if not ok or vy > -2.0 or p.swing_hook != null or p.riding or p.vault_dur > 0.0 or p.dash_t > 0.0 or p.long_jump: return false
	var hs := Vector2(p.velocity.x, p.velocity.z).length()
	if hs < 1.5: return false
	# already reaching for the floor: until he is there (move499: a fast fall starts this 1.3-2 m up, over the 1.2 m limit,
	# and swapped the run and the fall every tick until he landed; `--no-move499` = that again)
	var on495: bool = LOCO.has(p.cur_anim) and mode == "stride"
	if on495:
		var near: bool = p._air_height() < (1.2 if _no499 else maxf(1.2, -vy * 0.1 + 0.4))
		if near or not F1157.ON: return near
	var ray := PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0, 0.1, 0), p.global_position + Vector3(p.velocity.x * 0.1, vy * 0.1 - 0.05, p.velocity.z * 0.1))
	ray.collision_mask = p.collision_mask
	ray.exclude = [p.get_rid()]
	var hit := p.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or (hit.normal as Vector3).y < 0.6: return false
	if on495: return true      # f1157: the floor is ahead of him, not under him: still reaching for it
	landing = clampf((p.global_position.y - (hit.position as Vector3).y) / -vy, 0.0, 0.12) * cadence(hs)
	return true

## clip phase for a run / walk that starts from another pose (-1 = keep vesk_anim's own)
func start_phase(clip: String) -> float:
	if not ok or feet[0].shown == Vector3.ZERO: return -1.0
	if mode == "stride" and not LOCO.has(p.cur_anim): return fposmod(LOCO[clip] + phase, 1.0)      # out of a wrench swing or a skid: same stride
	var lead := landing
	landing = -1.0
	# out of a landing the foot further ahead lands first; from standing it pushes off while the other swings through
	if lead < 0.0:
		if not p.grounded: return -1.0
		lead = -0.2
	var d := Vector3(p.velocity.x, 0, p.velocity.z)
	return fposmod(LOCO[clip] - lead + (0.0 if feet[0].shown.dot(d) >= feet[1].shown.dot(d) else 0.5), 1.0)

# ------------------------------------------------------------------ legs (last thing in player._animate)

func pose(dt: float) -> void:
	if not ok: return
	var clip := String(p.cur_anim)
	var hv := Vector3(p.velocity.x, 0, p.velocity.z)
	var speed := hv.length()
	var want := ""
	if SWINGS.has(clip) and p.melee_t > 0.0 and p.grounded and not p.riding and not p.low and p.dash_t <= 0.0 and speed > (2.0 if mode == "stride" else 3.5): want = "stride"
	elif not p.riding and p.swing_hook == null and p.vault_dur <= 0.0 and not p.sliding and not p.low and p.dash_t <= 0.0 and p.melee_t <= 0.0:
		if LOCO.has(clip) and speed > 0.3: want = "stride"
		elif p.grounded and speed < 0.8 and (STAND.has(clip) or clip == "m/stop" or LOCO.has(clip)): want = "stand"
		# out of a skid the other way: he is up to speed again before the skid pose ends, so his legs run already
		if clip == "m/stop" and p.grounded and speed > 4.0 and hv.dot(p.wish_dir()) > 0.5 * speed: want = "stride"
	normal = normal.lerp(p.get_floor_normal() if p.is_on_floor() else Vector3.UP, 1.0 - exp(-14.0 * dt)).normalized()
	var xf := skel.global_transform
	var rot := xf.basis.orthonormalized().get_rotation_quaternion()
	var org: Vector3 = p.global_position
	var changed := want != mode or fresh
	mode = want
	# where the clip itself has the feet
	var clip_pos: Array[Vector3] = []; var clip_q: Array[Quaternion] = []
	for f in feet:
		clip_pos.append(xf * skel.get_bone_global_pose(f.toe).origin - org)
		clip_q.append(rot * skel.get_bone_global_pose(f.foot).basis.get_rotation_quaternion())
	if fresh:
		fresh = false
		for i in 2: feet[i].shown = clip_pos[i]; feet[i].shown_q = clip_q[i]
	if changed and p.m496.ON: for f in feet: f.kw = 1.0
	# planted spots stay on the floor while he moves on
	for f in feet: f.plant -= hv * dt; f.from -= hv * dt
	var k_err := exp(-(16.0 if mode == "" else 12.0) * dt)
	if mode == "stride": _stride(dt, speed, hv, changed, k_err)
	elif mode == "stand": _stand(dt, changed, clip_pos, clip_q)
	else:
		for i in 2:
			var f := feet[i]
			if changed: f.err = f.shown - clip_pos[i]; f.err_q = (f.shown_q * clip_q[i].inverse()).normalized()
			f.down = false; f.step = -1.0
			f.err *= k_err; f.err_q = Quaternion.IDENTITY.slerp(f.err_q, k_err)
			f.shown = clip_pos[i] + f.err; f.shown_q = f.err_q * clip_q[i]
			if f.err.length() > 0.004 or f.kw > 0.02: _solve(f, xf, rot, org, Vector3.ZERO)

	for f in feet:
		f.kw *= exp(-16.0 * dt)
		f.kn = skel.get_bone_global_pose(f.shin).origin - skel.get_bone_global_pose(f.thigh).origin

func _ground(o: Vector3) -> float:
	return p.m496.ground(o, p.model.position.y - clampf((normal.x * o.x + normal.z * o.z) / maxf(normal.y, 0.5), -0.16, 0.16))   # move496: stairs

func _tab(a: PackedVector3Array, ph: float) -> Vector3:
	var x := fposmod(ph, 1.0) * N
	var i := int(x) % N
	return a[i].lerp(a[(i + 1) % N], x - floorf(x))

func _tabq(a: Array, ph: float) -> Quaternion:
	var x := fposmod(ph, 1.0) * N
	var i := int(x) % N
	return (a[i] as Quaternion).slerp(a[(i + 1) % N], x - floorf(x))

func _stride(dt: float, speed: float, hv: Vector3, changed: bool, k_err: float) -> void:
	var back := false
	var f_s := cadence(speed)          # strides per second right now
	if LOCO.has(p.cur_anim):
		var a: Animation = p.anim.get_animation(p.cur_anim)
		phase = p.anim.current_animation_position / a.length - LOCO[p.cur_anim]
		back = p.anim.speed_scale < 0.0
		f_s = maxf(absf(p.anim.speed_scale) / a.length, 0.3)
	else:             # a wrench swing or the end of a skid on the run: the legs run on under it
		if changed: phase = 0.2 + (0.0 if feet[0].shown.dot(hv) >= feet[1].shown.dot(hv) else 0.5)
		phase = fposmod(phase + f_s * dt, 1.0)
	# move499: running into a wall drops his speed in one tick; the stride's shape follows over about 0.07 s, or the same
	# moment of the stride is a different pose and a foot jumps 0.4 m
	if leg_sp - speed > 1.0 and p.is_on_wall(): bumped = true
	if changed or _no499 or leg_sp - speed < 0.1: bumped = false
	if not bumped: leg_sp = speed; leg_fs = f_s
	else:
		var k := 1.0 - exp(-14.0 * dt)
		leg_sp = lerpf(leg_sp, speed, k); leg_fs = lerpf(leg_fs, f_s, k)
	var duty := minf(DUTY, REACH * leg_fs / maxf(leg_sp, 0.1))
	var travel := leg_sp * duty / leg_fs
	var kr := smoothstep(2.2, 4.2, leg_sp)
	# stride line: the way he moves, seen from his facing (backwards: the reverse of it)
	var face: float = p.model.rotation.y
	var to := clampf(angle_difference(face, atan2(hv.x, hv.z) + (PI if back else 0.0)), -1.2, 1.2)
	axis_yaw = to if changed else lerp_angle(axis_yaw, to, 1.0 - exp(-16.0 * dt))
	var turn := Quaternion(Vector3.UP, face + axis_yaw)
	var fwd := turn * Vector3.BACK
	var side := turn * Vector3.RIGHT
	var xf := skel.global_transform
	var rot := xf.basis.orthonormalized().get_rotation_quaternion()
	var org: Vector3 = p.global_position
	var sc: float = xf.basis.y.length() / maxf(p.body.scale.y, 0.5)
	var hip: float = ((xf * skel.get_bone_global_pose(feet[0].thigh).origin + xf * skel.get_bone_global_pose(feet[1].thigh).origin) * 0.5 - org).dot(fwd)
	for i in 2:
		var f := feet[i]
		var x := fposmod(phase + 0.5 * i, 1.0)
		var stance: bool = x < duty and p.grounded
		var pos := Vector3.ZERO; var knee := Vector3.ZERO
		var q := Quaternion.IDENTITY
		for m in 2:                                 # walk, run
			var w := kr if m == 1 else 1.0 - kr
			if w < 0.001: continue
			var src: Array = SRC["run" if m == 1 else "walk"]
			var row: Dictionary = tab["run" if m == 1 else "walk"][i]
			var c0: float = src[1 + i]; var cd: float = src[3]
			var t := c0 + (cd * x / duty if x < duty else cd + (1.0 - cd) * (x - duty) / (1.0 - duty))
			var v := _tab(row.toe, t)
			var s0: Vector3 = row.s0 if O637.ON else _tab(row.toe, c0); var s1: Vector3 = row.s1 if O637.ON else _tab(row.toe, c0 + cd)
			# stretch front-to-back so the stance covers exactly the ground he covers; a share of the clip's overshoot stays
			var z := 0.0
			if x < duty: z = lerpf(0.5, -0.5, x / duty) * travel
			elif v.z > s0.z: z = 0.5 * travel + (v.z - s0.z) * sc * 0.6
			elif v.z < s1.z: z = -0.5 * travel + (v.z - s1.z) * sc * 0.6
			else: z = remap(v.z, s1.z, s0.z, -0.5, 0.5) * travel
			var y := 0.0
			if x >= duty: y = maxf(0.0, v.y - lerpf(s1.y, s0.y, (x - duty) / (1.0 - duty))) * sc
			pos += (side * v.x * sc + fwd * (hip - 0.03 + z) + Vector3(0, y + f.rest_y * sc, 0)) * w
			knee += _tab(row.knee, t) * w
			var tq := _tabq(row.q, t)
			q = tq if m == 0 or kr > 0.999 else q.slerp(tq, w)
		q = turn * q
		var gy := _ground(pos)
		f.floor_y = lerpf(f.floor_y, gy, 1.0 - exp(-28.0 * dt)) if p.m496.step_t < 0.25 else gy
		pos.y += f.floor_y
		if changed:
			f.err = f.shown - pos; f.err_q = (f.shown_q * q.inverse()).normalized(); f.down = false; f.step = -1.0
		if stance:
			if not f.down:
				f.down = true; f.plant = pos + f.err
				f.landed = f.lifted; f.lifted = false
			f.err.x = f.plant.x - pos.x; f.err.z = f.plant.z - pos.z      # held to its spot
			f.err.y *= exp(-45.0 * dt)
		else:
			f.down = false
			f.err *= k_err
			if pos.y + f.err.y > _ground(pos) + f.rest_y * sc + 0.07: f.lifted = true
		f.err_q = Quaternion.IDENTITY.slerp(f.err_q, k_err)
		if F1157.ON and not stance: f.err = F1157.reach(f.shown, pos + f.err, speed, dt) - pos      # f1157: a foot swings, it doesn't skip
		f.shown = pos + f.err; f.shown_q = (f.err_q * q).normalized()
		_solve(f, xf, rot, org, turn * knee)

func _stand(dt: float, changed: bool, clip_pos: Array[Vector3], clip_q: Array[Quaternion]) -> void:
	var xf := skel.global_transform
	var rot := xf.basis.orthonormalized().get_rotation_quaternion()
	var sc: float = xf.basis.y.length() / maxf(p.body.scale.y, 0.5)
	if changed and p.cur_anim == "m/stop":      # the skid is over: the foot he slid on comes down flat
		(feet[0] if feet[0].shown.y < feet[1].shown.y else feet[1]).landed = true
	for i in 2:
		var f := feet[i]
		var o := feet[1 - i]
		var goal := clip_pos[i]
		goal.y = maxf(goal.y, _ground(goal) + f.rest_y * sc)
		if changed:
			f.plant = f.shown; f.plant_q = f.shown_q; f.step = -1.0; f.down = true
		var ground := _ground(f.plant) + f.rest_y * sc
		if f.step < 0.0:
			var off := Vector2(goal.x - f.plant.x, goal.z - f.plant.z).length()
			var turned := (f.plant_q.inverse() * clip_q[i]).get_angle()
			turned = minf(turned, TAU - turned)
			var need := maxf(off / STEP_D, turned / STEP_A)
			var other := maxf(Vector2(clip_pos[1 - i].x - o.plant.x, clip_pos[1 - i].z - o.plant.z).length() / STEP_D, 0.0)
			# a foot still in the air comes down at once; otherwise one foot at a time, the worse one first
			if f.plant.y > ground + 0.05 or (need > 1.0 and o.step < 0.0 and need >= other) or need > 4.0:
				f.step = 0.0; f.from = f.plant; f.from_q = f.plant_q
		if f.step >= 0.0:
			f.step = minf(1.0, f.step + dt / STEP_T)
			var e := smoothstep(0.0, 1.0, f.step)
			f.plant = f.from.lerp(goal, e)
			f.plant.y += sin(PI * f.step) * LIFT * clampf(Vector2(goal.x - f.from.x, goal.z - f.from.z).length() / 0.15, 0.3, 1.0)
			f.plant_q = f.from_q.slerp(clip_q[i], e)
			if f.step >= 1.0: f.step = -1.0
		else:
			f.plant.y = lerpf(f.plant.y, ground, 1.0 - exp(-30.0 * dt))
		f.shown = f.plant; f.shown_q = f.plant_q
		_solve(f, xf, rot, p.global_position, Vector3.ZERO)

## puts the toe joint on f.shown with the foot turned to f.shown_q; the heel comes up when the leg can't reach otherwise.
## `knee` (world) is the way the knee points; zero keeps the clip's.
func _solve(f: Foot, xf: Transform3D, rot: Quaternion, org: Vector3, knee: Vector3) -> void:
	if not O637.ON: _solve_old(f, xf, rot, org, knee); return
	if not O637.CHECK: _solve_new(f, xf, rot, org, knee); return
	var ids := [f.thigh, f.shin, f.foot]
	var was := O637.locals(skel, ids)
	_solve_old(f, xf, rot, org, knee)
	var a := O637.joints(skel, ids + [f.toe])
	O637.put(skel, ids, was)
	_solve_new(f, xf, rot, org, knee)
	O637.compare("leg", a, O637.joints(skel, ids + [f.toe]))

## o637: _solve_old with the hip's and thigh's place read once; the shin and foot follow from the turns made here
func _solve_new(f: Foot, xf: Transform3D, rot: Quaternion, org: Vector3, knee: Vector3) -> void:
	var toe := xf.affine_inverse() * (org + f.shown)
	var q := (rot.inverse() * f.shown_q).normalized()
	var th := skel.get_bone_global_pose(f.thigh)
	var hip := th.origin
	var full := (f.l1 + f.l2) * 0.995
	var ball := q * f.toe_local
	var ankle := toe - ball
	if hip.distance_to(ankle) > full:
		var ax := ball.cross(Vector3.UP).normalized()       # pitch about the ball of the foot, heel up
		var lo := 0.0; var hi := 0.9
		for n in 6:
			var mid := (lo + hi) * 0.5
			if hip.distance_to(toe - Quaternion(ax, -mid) * ball) > full: lo = mid
			else: hi = mid
		q = (Quaternion(ax, -hi) * q).normalized()
		ankle = toe - q * f.toe_local
	var d := ankle - hip
	var dist := d.length()
	if dist > full:
		stats.short = maxf(stats.short, (dist - full) * xf.basis.y.length())
		d *= full / dist; dist = full
	dist = maxf(dist, absf(f.l1 - f.l2) + 1.0)
	var u := d.normalized()
	var kn := rot.inverse() * knee if knee != Vector3.ZERO else skel.get_bone_global_pose(f.shin).origin - hip
	kn -= u * kn.dot(u)
	if kn.length() < 0.001: kn = Vector3.BACK - u * u.z
	kn = kn.normalized()
	if f.kw > 0.02:      # the knee swings round, it doesn't flip
		var was := f.kn - u * f.kn.dot(u)
		if was.length() > 1.0: kn = kn.rotated(u, kn.signed_angle_to(was.normalized(), u) * f.kw)
	var c := clampf((f.l1 * f.l1 + dist * dist - f.l2 * f.l2) / (2.0 * f.l1 * dist), -1.0, 1.0)
	var mid_p := hip + u * f.l1 * c + kn * f.l1 * sqrt(1.0 - c * c)
	var tq := th.basis.get_rotation_quaternion()
	var lq := skel.get_bone_pose_rotation(f.thigh)
	var tn := (Quaternion((tq * Vector3.UP).normalized(), (mid_p - hip).normalized()) * tq).normalized()
	var sq := tn * skel.get_bone_pose_rotation(f.shin)
	var sn := (Quaternion((sq * Vector3.UP).normalized(), (hip + u * dist - mid_p).normalized()) * sq).normalized()
	skel.set_bone_pose_rotation(f.thigh, (lq * tq.inverse() * tn).normalized())      # (lq * tq^-1 = the parent's turn, undone)
	skel.set_bone_pose_rotation(f.shin, (tn.inverse() * sn).normalized())
	skel.set_bone_pose_rotation(f.foot, (sn.inverse() * q).normalized())

func _solve_old(f: Foot, xf: Transform3D, rot: Quaternion, org: Vector3, knee: Vector3) -> void:
	var inv := xf.affine_inverse()
	var toe := inv * (org + f.shown)
	var q := (rot.inverse() * f.shown_q).normalized()
	var hip := skel.get_bone_global_pose(f.thigh).origin
	var full := (f.l1 + f.l2) * 0.995
	var ankle := toe - q * f.toe_local
	if hip.distance_to(ankle) > full:
		var ax := (q * f.toe_local).cross(Vector3.UP).normalized()       # pitch about the ball of the foot, heel up
		var lo := 0.0; var hi := 0.9
		for n in 6:
			var mid := (lo + hi) * 0.5
			if hip.distance_to(toe - Quaternion(ax, -mid) * (q * f.toe_local)) > full: lo = mid
			else: hi = mid
		q = (Quaternion(ax, -hi) * q).normalized()
		ankle = toe - q * f.toe_local
	var d := ankle - hip
	var dist := d.length()
	if dist > full:
		stats.short = maxf(stats.short, (dist - full) * xf.basis.y.length())
		d *= full / dist; dist = full
	dist = maxf(dist, absf(f.l1 - f.l2) + 1.0)
	var u := d.normalized()
	var kn := rot.inverse() * knee if knee != Vector3.ZERO else skel.get_bone_global_pose(f.shin).origin - hip
	kn -= u * kn.dot(u)
	if kn.length() < 0.001: kn = Vector3.BACK - u * u.z
	kn = kn.normalized()
	if f.kw > 0.02:      # the knee swings round, it doesn't flip
		var was := f.kn - u * f.kn.dot(u)
		if was.length() > 1.0: kn = kn.rotated(u, kn.signed_angle_to(was.normalized(), u) * f.kw)
	var c := clampf((f.l1 * f.l1 + dist * dist - f.l2 * f.l2) / (2.0 * f.l1 * dist), -1.0, 1.0)
	var mid_p := hip + u * f.l1 * c + kn * f.l1 * sqrt(1.0 - c * c)
	_aim(f.thigh, (mid_p - hip).normalized())
	_aim(f.shin, (hip + u * dist - mid_p).normalized())
	_set_q(f.foot, q)

func _aim(b: int, dir: Vector3) -> void:
	var g := skel.get_bone_global_pose(b).basis.get_rotation_quaternion()
	_set_q(b, Quaternion((g * Vector3.UP).normalized(), dir) * g)

func _set_q(b: int, q: Quaternion) -> void:
	var par := skel.get_bone_global_pose(skel.get_bone_parent(b)).basis.get_rotation_quaternion()
	skel.set_bone_pose_rotation(b, (par.inverse() * q).normalized())
