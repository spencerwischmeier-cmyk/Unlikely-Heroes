extends RefCounted
## move496 (`--no-move496` = off): Vesk's hands and body on ledges, steps, vaults and walls. Visual only: it poses bones and
## the drawn body after every other layer; catch reach, timing windows, velocity and collision are never touched.
##   LEDGE   the ledge catch (player._ledge_assist): left hand planted on the lip while he rises past it, the right foot
##           stepping up onto it, the body tipped over the edge. The blaster stays in his right hand, muzzle up.
##   VAULT   the left hand planted on top of whatever he goes over.
##   WALL    hands stop on a wall instead of going through it, the blaster tips up when there is no room in front of him,
##           feet stay on his side of the wall while he is in the air.
##   STEP    a step-up hides exactly the move the game made (it used to hide 0.2 m of a 0.07 m move, so he jerked back).
##   SPIN    a flip cut short (a wall kick or a landing half way round) unwinds instead of snapping upright.
##   GLIDE   the glide clip's end meets its start (its arms jumped 0.9 m every loop).
## SHOTS never change: _muzzle() keeps giving the spot the gun would have without this piece (gun_at), and from the tick
## fire is pressed the gun arm and the body are drawn that way too (aim_hold > 0: nothing here moves them).
## Hooks in player.gd: _step_up (stepped, the only place it touches vis_off), _muzzle (gun_at), _animate (plain first, body before
## move495's legs, arms after them).

static var ON: bool = not OS.get_cmdline_user_args().has("--no-move496")

const O637 := preload("res://scripts/level/o637/o637.gd")   # o637: one query for the rays, the shot spot only when the gun arm moved
const PALM := 0.10              # hand joint to the wall (m)
const TOE := 0.07
const GUN := 0.85               # hand to muzzle, and a little (m)
const LOW := 0.3                # a lip lower than this over his feet is stepped onto, not grabbed (m)
const REACH := 0.97             # share of the arm's length he can stretch to
const SWING := 14.0             # fastest the elbow turns about the arm (rad/s)
const SPIN := 0.4               # a body turn over this in one tick (rad) is a cut, not a move
const UNWIND := 0.28            # s to unwind it
const LOOP_FIX := 0.35          # share of the glide clip eased back to its start

class Arm:
	var up := -1; var fore := -1; var hand := -1
	var l1 := 0.0; var l2 := 0.0
	var off := Vector3.ZERO      # where the hand is shown, from where the clip has it (world)
	var goal := Vector3.ZERO     # `off` follows this (two eases in a row: the hand starts and stops softly)
	var n := Vector3.ZERO        # pushes the elbow clear of a wall (eased)
	var el := Vector3.ZERO       # where the elbow pointed last tick (skeleton space)
	var swing := 0.0             # 1 while the elbow is still catching up
	var bend := 0.0              # elbow turned about the shoulder-hand line from where the clip has it (rad, eased)
	var slow := 0.0              # > 0 just after letting go: the hand trails instead of flying off
	var grip := 0.0              # 0..1 how far the hand has turned palm down onto the lip

var p: CharacterBody3D
var skel: Skeleton3D
var ok := false
var arms: Array[Arm] = []        # left, right
var ledge_was := 0.0
var vault_was := 0.0
var hold := ""                   # "ledge", "vault" or ""
var hold_t := 0.0
var into := Vector3.ZERO
var lip := Vector3.ZERO          # the edge he goes over, in front of him
var grab := Vector3.ZERO         # where the left hand goes
var held := false                # hand still on it
var tip := 0.0                   # 0..1 over the edge
var bow := 0.45                  # how far that tips him (rad)
var back := Vector3.ZERO         # leaning back off a wall (axis * angle, model space)
var step_t := 9.0                # since the last step-up
var steps := 0                   # step-ups so far (the logger)
var raise := 0.0                 # blaster tipped up (rad)
var gun_moved := false           # the drawn gun is not where it would be without this piece ...
var gun_at := Vector3.ZERO       # ... its muzzle would be here (world)
var body_moved := false
var body0 := Transform3D.IDENTITY   # the drawn body before this piece turned it
var last_q := Quaternion.IDENTITY
var last_b := Quaternion.IDENTITY
var kick_was := Vector3.ZERO
var carry0 := Quaternion.IDENTITY  # what a cut spin left over
var carry_t := 9.0

func setup(player: CharacterBody3D) -> void:
	p = player; skel = p.skel
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--move496-log"): p.add_child(load("res://scripts/level/move496/move496_log.gd").new())
	if not ON: return
	for s in ["Left", "Right"]:
		var a := Arm.new()
		a.up = skel.find_bone("mixamorig_%sArm" % s); a.fore = skel.find_bone("mixamorig_%sForeArm" % s); a.hand = skel.find_bone("mixamorig_%sHand" % s)
		if a.up < 0 or a.fore < 0 or a.hand < 0: return      # another hero's skeleton: leave him alone
		a.l1 = skel.get_bone_global_rest(a.up).origin.distance_to(skel.get_bone_global_rest(a.fore).origin)
		a.l2 = skel.get_bone_global_rest(a.fore).origin.distance_to(skel.get_bone_global_rest(a.hand).origin)
		arms.append(a)
	if p.anim.has_animation("glide"): _close_loop(p.anim.get_animation("glide"))
	ok = p.m495.ok

## eases the last part of a looping clip back to its first frame. The hips-to-blaster chain keeps its own keys (it barely
## jumps, and the shots leave from there).
func _close_loop(a: Animation) -> void:
	if a.has_meta("move496"): return
	a.set_meta("move496", true)
	var t0 := a.length * (1.0 - LOOP_FIX)
	var chain := {}
	var up := arms[1].hand
	while up >= 0: chain[String(skel.get_bone_name(up))] = true; up = skel.get_bone_parent(up)
	for i in a.get_track_count():
		if chain.has(String(a.track_get_path(i).get_concatenated_subnames())): continue
		var ty := a.track_get_type(i)
		if (ty != Animation.TYPE_ROTATION_3D and ty != Animation.TYPE_POSITION_3D) or a.track_get_key_count(i) < 2: continue
		var first: Variant = a.track_get_key_value(i, 0)
		for k in a.track_get_key_count(i):
			var w := smoothstep(t0, a.length, a.track_get_key_time(i, k))
			if w <= 0.0: continue
			var v: Variant = a.track_get_key_value(i, k)
			a.track_set_key_value(i, k, (v as Quaternion).slerp(first, w) if ty == Animation.TYPE_ROTATION_3D else (v as Vector3).lerp(first, w))

## a step-up moved him from `was` to `p.global_position` in one tick: how much of it the body has to hide
func stepped(was: Vector3, hv: Vector3, dt: float) -> Vector3:
	step_t = 0.0
	var move: Vector3 = p.global_position - was
	var own := Vector3(hv.x, 0, hv.z) * dt                          # his own run this tick is no snap
	var jump := Vector3(move.x, 0, move.z) - own
	if ok:
		for f in p.m495.feet: f.plant -= jump; f.from -= jump; f.floor_y -= move.y          # planted feet stay on their spot
	return Vector3(jump.x, move.y, jump.z)

## the floor under a foot (from his origin) just after a step-up: the tread it is really over, not the body's easing height
func ground(o: Vector3, g: float) -> float:
	if step_t > 0.25 or not ok: return g
	var at: Vector3 = p.global_position + Vector3(o.x, 0, o.z)
	var h := _ray(p.get_world_3d().direct_space_state, at + Vector3(0, 0.3, 0), at - Vector3(0, 0.5, 0))
	return lerpf((h.position as Vector3).y - p.global_position.y, g, smoothstep(0.15, 0.25, step_t)) if h and h.normal.y > 0.7 else g

# ------------------------------------------------------------------ before move495's legs: the body

func body(dt: float) -> void:
	if not ok: return
	step_t += dt
	_holds(dt)
	var b: Node3D = p.body
	body0 = b.transform
	var shooting: bool = p.aim_hold > 0.0
	if shooting: tip = 0.0; back = Vector3.ZERO; carry_t = UNWIND      # level on this very tick
	# tipped over the edge while he climbs
	var over: bool = hold == "ledge" and hold_t < 0.2 and not shooting
	tip = lerpf(tip, 1.0 if over else 0.0, 1.0 - exp(-(18.0 if over else 9.0) * dt))
	if tip > 0.005:                                      # the lower the lip, the deeper he bows to it
		_tilt(b, Vector3.RIGHT, tip * bow, 0.75)
		b.position.y -= tip * 0.16
	_clear_wall(b, dt)
	# a flip that was cut short unwinds
	# (the whole turn counts, facing and body: a wall kick also swings his facing half round)
	var face := Quaternion(Vector3.UP, p.model.rotation.y)
	var q := (face * b.quaternion).normalized()
	var kicked: bool = p.kick_n != kick_was and p.kick_n != Vector3.ZERO
	kick_was = p.kick_n
	if (kicked or last_b.angle_to(b.quaternion) > SPIN) and not p.riding and p.swing_hook == null and not shooting:
		carry0 = (last_q * q.inverse()).normalized(); carry_t = 0.0
	last_b = b.quaternion
	carry_t += dt
	if carry_t < UNWIND:
		var c := carry0.slerp(Quaternion.IDENTITY, smoothstep(0.0, UNWIND, carry_t))
		var turn := (face.inverse() * c * face).normalized()
		var piv := Vector3(0, 0.85, 0)
		b.position = piv + turn * (b.position - piv)
		b.quaternion = (face.inverse() * c * q).normalized()
	last_q = (face * b.quaternion).normalized()
	_feet(dt)

## turns the drawn body about an axis (model space) through the point `h` above his feet
func _tilt(b: Node3D, axis: Vector3, ang: float, h: float) -> void:
	var q := Quaternion(axis, ang)
	var piv := Vector3(0, h, 0)
	b.position = piv + q * (b.position - piv)
	b.quaternion = (q * b.quaternion).normalized()

## in the air clips lean his head and shoulders forward: against a wall he leans back just enough to stay on his side of it
func _clear_wall(b: Node3D, dt: float) -> void:
	var want := Vector3.ZERO
	if not p.grounded and p.wall_t > 0.0 and hold == "" and p.aim_hold <= 0.0 and not p.riding and p.swing_hook == null and carry_t >= UNWIND:
		var n: Vector3 = p.wall_n
		var sp := p.get_world_3d().direct_space_state
		var xf := skel.global_transform
		var deep := 0.0
		for e in [[arms[0].up, 0.16], [arms[1].up, 0.16], [p.bones.head, 0.24]]:
			if e[0] < 0: continue
			var at: Vector3 = xf * skel.get_bone_global_pose(e[0]).origin
			var ax := Vector3(p.global_position.x, at.y, p.global_position.z)
			var h := _ray(sp, ax, ax - n * 1.2)
			if h: deep = maxf(deep, (e[1] - (at - (h.position as Vector3)).dot(n)) / maxf(at.y - p.global_position.y, 0.6))
		want = (p.model.global_basis.inverse() * Vector3.UP.cross(n)).normalized() * minf(deep, 0.5)
	back = back.lerp(want, 1.0 - exp(-16.0 * dt))
	if back.length() > 0.005: _tilt(b, back.normalized(), back.length(), 0.0)

## notices a catch or a vault starting and keeps the lip it goes over
func _holds(dt: float) -> void:
	if p.ledge_t > 0.0 and ledge_was <= 0.0 and p.ledge_used and not p.riding: _start("ledge", (p.ledge_dir as Vector3).normalized())
	elif p.vault_dur > 0.0 and vault_was <= 0.0:
		var d: Vector3 = p.vault_to - p.vault_from; d.y = 0.0
		if d.length() > 0.01: _start("vault", d.normalized())
	ledge_was = p.ledge_t; vault_was = p.vault_dur
	if hold == "": return
	hold_t += dt
	if held:
		var sh: Vector3 = skel.global_transform * skel.get_bone_global_pose(arms[0].up).origin
		var arm: float = (arms[0].l1 + arms[0].l2) * skel.global_transform.basis.y.length()
		# he lets go once he is past it
		if hold_t > 0.05 and (sh.distance_to(grab) > arm * 1.05 or (sh - grab).dot(into) > 0.25): held = false
	if hold_t > 0.6 or (p.grounded and hold_t > 0.05) or p.riding or p.swing_hook != null: hold = ""; held = false

func _start(kind: String, dir: Vector3) -> void:
	var sp := p.get_world_3d().direct_space_state
	var feet: Vector3 = p.global_position
	var h := {}
	for d in [0.62, 0.8]:
		h = _ray(sp, feet + dir * d + Vector3(0, 1.35, 0), feet + dir * d + Vector3(0, 0.1, 0))
		if h: break
	if h.is_empty(): return
	var y: float = h.position.y
	var a := Vector3(feet.x, y - 0.05, feet.z)
	var e := _ray(sp, a, a + dir * 0.9)
	lip = Vector3(e.position.x, y, e.position.z) if e else h.position
	into = dir
	var left := Vector3.UP.cross(dir)                    # his left, facing the edge
	grab = Vector3.INF
	for w in [0.3, 0.15, 0.0]:                           # a hand's width in from the edge, where there is a top to hold
		var at: Vector3 = lip + left * w + dir * 0.16
		var t := _ray(sp, at + Vector3(0, 0.3, 0), at - Vector3(0, 0.15, 0))
		if t and t.normal.y > 0.8 and absf(t.position.y - y) < 0.1: grab = t.position + Vector3(0, 0.05, 0); break
	if grab == Vector3.INF: return
	hold = kind; hold_t = 0.0
	held = kind == "vault" or y - feet.y > LOW         # a lip at his knees is a step, not a grab
	bow = clampf(remap(y - feet.y, 0.35, 0.85, 0.7, 0.35), 0.35, 0.7)
	if kind == "ledge": p.m495.feet[1].kw = 1.0       # (his knee swings round to the step)

func _ray(sp: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> Dictionary:
	if not O637.ON: return sp.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1, [p.get_rid()]))
	if _rq == null: _rq = PhysicsRayQueryParameters3D.create(a, b, 1, [p.get_rid()])
	else: _rq.from = a; _rq.to = b
	return sp.intersect_ray(_rq)
var _rq: PhysicsRayQueryParameters3D = null

## in the air: the leading foot steps onto the lip, and toes stay out of walls (move495 eases them on and off)
func _feet(dt: float) -> void:
	if p.grounded or p.riding or p.swing_hook != null or p.m495.mode != "": return
	if hold == "" and p.wall_t <= 0.0: return
	var xf := skel.global_transform
	var sp := p.get_world_3d().direct_space_state
	var keep := exp(16.0 * dt)                          # (move495 fades the offset by this much this tick)
	for i in 2:
		var f = p.m495.feet[i]
		var toe: Vector3 = xf * skel.get_bone_global_pose(f.toe).origin
		var want := toe
		if hold == "ledge" and i == 1:
			var side := Vector3.UP.cross(into) * -0.14
			want = lip + side + into * 0.14 + Vector3(0, 0.06, 0)
		else:
			var hip: Vector3 = xf * skel.get_bone_global_pose(f.thigh).origin
			var h := _ray(sp, hip, toe + (toe - hip).normalized() * TOE)
			if h and (absf(h.normal.y) < 0.6 or hold == "vault"): want = toe + h.normal * maxf(0.0, TOE - (toe - (h.position as Vector3)).dot(h.normal))
		if want == toe: continue
		f.err = (f.err as Vector3).lerp(want - toe, 1.0 - exp(-(40.0 if hold == "vault" else 18.0) * dt)) * keep

# ------------------------------------------------------------------ after move495's legs: the arms

func pose(dt: float) -> void:
	if not ok: return
	var free: bool = not p.riding and p.swing_hook == null and p.melee_t <= 0.0
	if O637.ON: _pose_new(dt); return
	var g := arms[1]
	var was := [skel.get_bone_pose_rotation(g.up), skel.get_bone_pose_rotation(g.fore), skel.get_bone_pose_rotation(g.hand)]
	if p.aim_hold > 0.0: raise = 0.0; g.off = Vector3.ZERO; g.goal = Vector3.ZERO; g.n = Vector3.ZERO; g.bend = 0.0; g.swing = 0.0
	else: _blaster(dt, free)
	var sp := p.get_world_3d().direct_space_state
	for i in 2:
		if i == 0 or p.aim_hold <= 0.0: _arm(i, dt, free, sp)
		arms[i].el = skel.get_bone_global_pose(arms[i].fore).origin - skel.get_bone_global_pose(arms[i].up).origin
	_shot_spot(was)

## o637: the same, but the gun arm is compared bone by bone and only if a layer here wrote to it
var _gun_set := false             # this tick turned a bone of the gun arm
func _pose_new(dt: float) -> void:
	var free: bool = not p.riding and p.swing_hook == null and p.melee_t <= 0.0
	var g := arms[1]
	var w0 := skel.get_bone_pose_rotation(g.up); var w1 := skel.get_bone_pose_rotation(g.fore); var w2 := skel.get_bone_pose_rotation(g.hand)
	_gun_set = false
	if p.aim_hold > 0.0: raise = 0.0; g.off = Vector3.ZERO; g.goal = Vector3.ZERO; g.n = Vector3.ZERO; g.bend = 0.0; g.swing = 0.0
	else: _blaster(dt, free)
	var sp := p.get_world_3d().direct_space_state
	for i in 2:
		var a := arms[i]
		if i == 0 or p.aim_hold <= 0.0: _arm(i, dt, free, sp)
		a.el = skel.get_bone_global_pose(a.fore).origin - skel.get_bone_global_pose(a.up).origin
	if O637.CHECK and not _gun_set:      # nobody wrote to it: it must be as it was
		O637.note("gun arm", 0.0, rad_to_deg(w0.angle_to(skel.get_bone_pose_rotation(g.up)) + w1.angle_to(skel.get_bone_pose_rotation(g.fore)) + w2.angle_to(skel.get_bone_pose_rotation(g.hand))))
	if _gun_set or p.body.transform != body0: _shot_spot([w0, w1, w2])
	else: gun_moved = false; body_moved = false

## start of the tick: the layers that aim the gun read the body as it stands, so they get it without this piece's lean
func plain() -> void:
	if body_moved: p.body.transform = body0; body_moved = false

## where the muzzle would be without this piece: that is where a shot leaves from, so no wall contact can move one
func _shot_spot(was: Array) -> void:
	var g := arms[1]
	var ids := [g.up, g.fore, g.hand]
	var now := [skel.get_bone_pose_rotation(g.up), skel.get_bone_pose_rotation(g.fore), skel.get_bone_pose_rotation(g.hand)]
	gun_moved = false
	body_moved = p.body.transform != body0
	if now == was and not body_moved: return
	if p.gun_bone < 0 or p.combat == null: return
	var b: Transform3D = p.body.transform
	for i in 3: skel.set_bone_pose_rotation(ids[i], was[i])
	p.body.transform = body0
	p._update_weapon(0.0)
	gun_at = p._muzzle()
	for i in 3: skel.set_bone_pose_rotation(ids[i], now[i])
	p.body.transform = b
	gun_moved = true

func _arm(i: int, dt: float, free: bool, sp: PhysicsDirectSpaceState3D) -> void:
	var a := arms[i]
	var xf := skel.global_transform
	var sh: Vector3 = xf * skel.get_bone_global_pose(a.up).origin
	var hd: Vector3 = xf * skel.get_bone_global_pose(a.hand).origin
	var off := Vector3.ZERO
	var on := held and i == 0 and free
	var n := Vector3.ZERO
	if on: off = grab - hd
	elif i == 0 and free and hold == "ledge": off = sh + into * 0.3 - Vector3(0, 0.45, 0) - hd      # pushed off: the arm stays down and out
	elif free:
		var ax := Vector3(p.global_position.x, sh.y, p.global_position.z)      # (the shoulder itself may lean over the wall)
		var h := _ray(sp, ax, hd + (hd - ax).normalized() * PALM)
		if h and absf(h.normal.y) < 0.6:
			n = h.normal
			off = n * maxf(0.0, PALM - (hd - (h.position as Vector3)).dot(n))
	a.slow = 0.2 if on else maxf(0.0, a.slow - dt)
	var k := 1.0 - exp(-(18.0 if a.slow > 0.0 and not on else 45.0) * dt)
	a.goal = a.goal.lerp(off, k); a.off = a.off.lerp(a.goal, k)
	a.grip = lerpf(a.grip, 1.0 if on else 0.0, 1.0 - exp(-20.0 * dt))
	a.n = a.n.lerp(n, 1.0 - exp(-14.0 * dt))
	if a.off.length() < 0.004 and a.grip < 0.02 and a.n.length() < 0.02 and absf(a.bend) < 0.02 and a.swing < 0.5: return
	if i == 1: _gun_set = true
	_solve(a, xf, hd + a.off, a.n, dt)
	if a.grip > 0.02:      # fingers over the edge, palm down
		var rot := xf.basis.orthonormalized().get_rotation_quaternion()
		var g := rot * skel.get_bone_global_pose(a.hand).basis.get_rotation_quaternion()
		var f := (into + Vector3(0, -0.25, 0)).normalized()
		p.m495._set_q(a.hand, rot.inverse() * Quaternion.IDENTITY.slerp(Quaternion((g * Vector3.UP).normalized(), f), a.grip) * g)

## no room for the blaster in front of him and not shooting: muzzle up
func _blaster(dt: float, free: bool) -> void:
	var a := arms[1]
	var xf := skel.global_transform
	var want := 0.0
	if free and p.arm_hold > 0.5:
		if hold != "": want = 1.25
		else:
			var sh: Vector3 = xf * skel.get_bone_global_pose(a.up).origin
			var el: Vector3 = xf * skel.get_bone_global_pose(a.fore).origin
			var f: Vector3 = p.model.global_basis.z.normalized()
			var ln: float = a.l2 * xf.basis.y.length() + GUN
			var from := Vector3(sh.x, el.y, sh.z)
			var h := _ray(p.get_world_3d().direct_space_state, from, from + f * (ln + (el - from).dot(f)))
			if h and absf(h.normal.y) < 0.6:
				want = acos(clampf(((h.position as Vector3).distance_to(from) - (el - from).dot(f)) / ln, 0.15, 1.0))
	raise = lerpf(raise, want, 1.0 - exp(-14.0 * dt))
	if raise < 0.01: return
	_gun_set = true
	var turn := Quaternion(Vector3.LEFT, raise)              # skeleton space: he faces +Z
	var g := skel.get_bone_global_pose(a.fore).basis.get_rotation_quaternion()
	p.m495._set_q(a.fore, turn * g)

## two-bone reach: the hand joint to `to` (world); the elbow keeps the clip's side, pushed clear of a wall with normal `n`
func _solve(a: Arm, xf: Transform3D, to: Vector3, n: Vector3, dt: float) -> void:
	var rot := xf.basis.orthonormalized().get_rotation_quaternion()
	var s := skel.get_bone_global_pose(a.up).origin
	var d := xf.affine_inverse() * to - s
	var dist := clampf(d.length(), absf(a.l1 - a.l2) + 2.0, (a.l1 + a.l2) * REACH)
	var u := d.normalized()
	var hq := skel.get_bone_global_pose(a.hand).basis.get_rotation_quaternion()
	var el := (skel.get_bone_global_pose(a.fore).origin - s).normalized()
	el -= u * el.dot(u)
	if el.length() < 0.01: el = Vector3.DOWN - u * -u.y
	el = el.normalized()
	var clear := el + (rot.inverse() * n) * 0.8
	clear -= u * clear.dot(u)
	a.bend = lerp_angle(a.bend, el.signed_angle_to(clear.normalized(), u) if clear.length() > 0.05 else a.bend, 1.0 - exp(-24.0 * dt))
	el = el.rotated(u, a.bend)
	var was := a.el - u * a.el.dot(u)
	if was.length() > 1.0:       # the elbow swings round, it doesn't flip
		var by := was.signed_angle_to(el, u)
		if absf(by) > SWING * dt: el = el.rotated(u, (absf(by) - SWING * dt) * -signf(by)); a.swing = 1.0
		else: a.swing = 0.0
	var c := clampf((a.l1 * a.l1 + dist * dist - a.l2 * a.l2) / (2.0 * a.l1 * dist), -1.0, 1.0)
	var mid := s + u * a.l1 * c + el * a.l1 * sqrt(1.0 - c * c)
	p.m495._aim(a.up, (mid - s).normalized())
	p.m495._aim(a.fore, (s + u * dist - mid).normalized())
	p.m495._set_q(a.hand, hq)
