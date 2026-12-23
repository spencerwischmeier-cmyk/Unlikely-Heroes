extends RefCounted
## f1043 (`--no-f1043`; PC only): no unfair hits in the Crane Bot fight. Its damage, speed, health, wind-ups and choice of
## attack are unchanged. Measured with f1043_log.gd (manager/f1043/report.md):
##   SLAM     the red ring was drawn under Vesk however far off he stood, but the boom only reaches REACH m: from farther away the
##            magnet came down up to 7 m short of its ring, on ground that looked safe. The ring now lies where the magnet will land.
##            It also came down beside a ring in reach (up to 1.4 m), when Vesk had run round the crane: the turret was still turning, and
##            as the magnet fell it turned after him again. Once the ring stands still (0.4 s) the boom now swings onto it and stays there.
##   BLAST    f760's rule for the Chief's deck holds here too: a Roller's blast is stopped by something solid that covers all of Vesk.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f1043") and preload("res://scripts/device.gd").tier() == "pc"
const LAND := 12.0
const REACH := 10.5       # m from the crane's middle: how far cranebot.gd lets the boom lean out (its own clamp)

## cranebot.gd, slam: where the ring goes. `lock` is Vesk's place, `at` the crane's
static func ring(lock: Vector3, at: Vector3) -> Vector3:
	if not ON: return lock
	var off := Vector3(lock.x - at.x, 0, lock.z - at.z)
	return lock if off.length() <= REACH else Vector3(at.x, lock.y, at.z) + off.normalized() * REACH

## the magnet is falling: the turret keeps to the ring, not to Vesk
static func falling(state: String) -> bool:
	return ON and state == "drop"

## how fast turret and boom close on their aim (per second): `was`, or quick enough to be on the ring when the magnet lets go
static func steer(state: String, st_t: float, was: float) -> float:
	return LAND if ON and (state == "drop" or state == "slam" and st_t < 0.4) else was

## f760.gd: is this in the Crane Bot's arena, while he is up?
static func arena(b: Node3D) -> bool:
	if not ON: return false
	var c := b.get_tree().get_first_node_in_group("boss") as Node3D
	return c != null and not c.get("dead") and (c.get("area") as Rect2).grow(2.0).has_point(Vector2(b.global_position.x, b.global_position.z))
