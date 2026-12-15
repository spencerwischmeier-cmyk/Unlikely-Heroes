extends RefCounted
## bosscam402 (beta pass 52/53 fix-back, `--no-bosscam402`, PC only): the lens never sits on Vesk's back.
## In the Crane Bot fight the boss lean (cam136: the pivot leans up to 3 m toward the boss) and the fight lean (cam92: up to
## 2 m toward the threats) move the camera's pivot ahead of Vesk. With the boss ahead and Vesk running back toward the lens
## (the usual dodge), he passed the pivot and the lens sat 0.3-1 m off his back with a full-length boom: beta pass 52 frames
## 611-615 (his back filled the picture) and pass 53's roller-at-the-lens case. No boom rule did it (cam331 skips the boss,
## and the boom was 2.4-3.7 m in those frames); bosscam402_log.gd shows it as "behind-pivot".
## pivot() runs in camera_rig.gd after the eased pivot is built and before the boom is cast. When Vesk is between the
## pivot and the lens and the lens would be closer than MIN_GAP to him (along the view, using last tick's boom), the pivot
## slides back along the camera's own line (last tick's arm) by the shortfall. Same line, so the picture and every wall/stack
## the boom meets stay the same: a boom that had room simply ends that much farther back, and one held by a wall ends where it
## was (the slide never takes the pivot nearer than KEEP to last tick's lens, so it never starts a cast inside the wall).
## The rig eases the pivot back toward its framing target from there at its usual rate.
const Device := preload("res://scripts/device.gd")
const MIN_GAP := 2.4            # m, along the view: lens to Vesk
const KEEP := 1.2               # m: the slide stays this far short of last tick's lens
static var ON := not OS.get_cmdline_user_args().has("--no-bosscam402")
static var held := 0            # ticks the pivot was slid back (logger)

static func pivot(rig, pos: Vector3, g: Vector3) -> Vector3:
	if not ON or Device.phone(): return g
	var arm: SpringArm3D = rig.arm
	var dir: Vector3 = arm.global_basis.z.normalized()          # pivot -> lens
	var hl := Vector2(dir.x, dir.z).length()
	if hl < 0.3: return g                                       # looking almost straight down/up: nothing to slide along
	var back := Vector3(dir.x, 0.0, dir.z) / hl
	var room := maxf(arm.spring_length * hl - MIN_GAP, 0.0)
	var b := Vector3(pos.x - g.x, 0.0, pos.z - g.z).dot(back)    # > 0: Vesk is between the pivot and the lens
	if b <= room: return g
	var sl := minf((b - room) / hl, maxf(arm.spring_length - KEEP, 0.0))
	if sl <= 0.0: return g
	held += 1
	return g + dir * sl
