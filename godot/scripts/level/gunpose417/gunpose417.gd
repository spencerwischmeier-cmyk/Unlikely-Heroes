extends RefCounted
## gunpose417: Vesk's blaster sits in his gauntlet and points where he shoots, in every pose.
##
## Three small fixes on top of player._pose_gun_arm / _update_weapon (no new clips, no gameplay change):
##  - socket: the dome hero's blaster offset is carried in the HAND's frame instead of the body's, so the gun
##    stays put in the gauntlet when the hand turns (melee, landings, glides), and sits on the claw (the old
##    body-frame shift left a ~5 cm gap).
##  - aim bend: while aiming, the forearm turns the last bit so the barrel lines up with the aim point (the
##    arm only followed camera pitch, so shots to the side or down left the barrel 20-58 deg off the shot line).
##  - rails: the arm holds the blaster out while grinding (it dropped to the grind clip, whose hand sits in
##    the upper arm), and aims while grinding and firing.
## Off with --no-gunpose417.

static var ON := not OS.get_cmdline_user_args().has("--no-gunpose417")

## The holder's place in the hand bone's frame (unit axes), in metres. From the probe: the old body-frame
## shift sat at (0.23, 0.09, -0.02) in the firing poses; the gap vector says the nearest gun point floated
## ~4.9 cm off the gauntlet along +x; 2 cm in and 2 cm toward the claw tips leaves ~3 cm without the
## gun's back end sinking into the upper arm (4 cm in did, in walk/run/fire).
const SOCK := Vector3(0.21, 0.11, -0.015)
const BEND_MAX := 1.3      # rad (75 deg): the most the forearm turns to meet the aim line
const BEND_RATE := 22.0    # how fast the bend follows the aim point (it jumps when the crosshair crosses a near prop)
const RAIL_CARRY := 0.6    # arm hold while grinding without aiming

const SNAP_RATE := 60.0    # /s: bend weight, arm hold and aim line while the trigger is held (~90% in 40 ms)
const OUT_RATE := 6.0      # /s: bend weight letting go after aiming
static var _w := 0.0       # bend weight (eases in with aiming)
static var _dir := Vector3.ZERO   # smoothed aim direction, world
static var _used := 0.0

## The arm-hold target: player passes its own (0 in melee, swings and on rails).
static func want(p, base: float) -> float:
	if not ON or p.melee_t > 0.0 or p.swing_hook: return base
	if p.riding: return 1.0 if p.aim_hold > 0.0 else RAIL_CARRY
	return base

static func _firing(p) -> bool:
	return p.aim_hold > 0.0 and Input.is_action_pressed("fire")

## How fast the player's arm hold follows its target: a shot raises the arm at once (was 14/s for everything).
static func arm_rate(p, cur: float, want: float) -> float:
	if ON and want > cur and _firing(p): return SNAP_RATE
	return 14.0

## Turn the forearm so the gun's barrel meets the aim line. Call after the arm is posed.
static func bend(p, dt: float) -> void:
	if not ON: return
	var aiming: bool = p.aim_hold > 0.0 and p.melee_t <= 0.0 and p.swing_hook == null
	# beta 59: on a shot the bend snaps in (the barrel lines up within a few frames: the ease-in left it 18-26 deg off
	# for the first shots), and after aiming it lets go slowly; melee and swings still take it off quickly
	var firing := _firing(p)
	var rate := 16.0
	if aiming: rate = SNAP_RATE if firing else 16.0
	elif p.melee_t <= 0.0 and p.swing_hook == null: rate = OUT_RATE
	else: rate = 20.0
	_w = lerpf(_w, 1.0 if aiming else 0.0, 1.0 - exp(-rate * dt))
	var w: float = _w * float(p.arm_hold)
	if w < 0.02: _dir = Vector3.ZERO; return
	var sk: Skeleton3D = p.skel
	var gb: int = p.gun_bone
	if gb < 0 or p.arm_bones.size() < 3: return
	var hb := sk.get_bone_parent(gb)
	var fb: int = p.arm_bones[1]
	if hb < 0 or fb < 0: return
	var sb := sk.global_transform.basis.orthonormalized()
	var pg := sk.get_bone_global_pose(sk.get_bone_parent(fb)).basis.orthonormalized()
	# twice: turning about the elbow moves the gun, so the second pass takes up what the first left
	for it in 2:
		var hx := sk.global_transform * sk.get_bone_global_pose(hb)
		var gt: Transform3D = hx * sk.get_bone_rest(gb)
		var fwd := gt.basis.y.normalized()
		var to: Vector3 = p.aim_point - (hx.origin + hx.basis.orthonormalized() * (SOCK if p._dome else Vector3.ZERO))   # from where the gun sits
		if to.length() < 0.6: return
		if it == 0:
			var want_d := to.normalized()
			_dir = want_d if _dir == Vector3.ZERO else _dir.slerp(want_d, 1.0 - exp(-(SNAP_RATE if firing else BEND_RATE) * dt)).normalized()
		var d := _dir if it == 0 else _dir.slerp(to.normalized(), 0.5).normalized()
		var ang := fwd.angle_to(d)
		var axis := fwd.cross(d)
		if ang < 0.002 or axis.length() < 1e-5: return
		var room := BEND_MAX * w - (0.0 if it == 0 else minf(_used, BEND_MAX * w))
		var a := minf(ang * w, room) if it == 0 else minf(ang, room)
		if it == 0: _used = a
		if a <= 0.0: return
		var qs := sb.inverse() * Basis(axis.normalized(), a) * sb
		var fg := sk.get_bone_global_pose(fb).basis.orthonormalized()
		sk.set_bone_pose_rotation(fb, (pg.inverse() * (qs * fg).orthonormalized()).get_rotation_quaternion())

## The dome hero's holder origin: the gauntlet socket in the hand frame (old: a body-frame shift).
static func origin(p, t: Transform3D, old: Vector3) -> Vector3:
	if not ON: return old
	var sk: Skeleton3D = p.skel
	var hb := sk.get_bone_parent(p.gun_bone)
	if hb < 0: return old
	var hx := sk.global_transform * sk.get_bone_global_pose(hb)
	var kick: Vector3 = old - (t.origin - p.body.global_transform.basis.x.normalized() * 0.22 + p.body.global_transform.basis.y.normalized() * 0.08)
	return hx.origin + hx.basis.orthonormalized() * SOCK + kick

