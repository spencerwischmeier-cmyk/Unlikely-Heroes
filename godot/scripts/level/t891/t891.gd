extends RefCounted
## t891 (2026-12-23): the walkway up the spire (the last dish crank) can be walked on to. PC only, `--no-t891` = as before.
## The railing round the bottom step climbs at 31 degrees, and its collider was a box tilted with it: the top end leaned back
## 0.4 m into the mouth of the walkway, unseen. That left 0.75 m between it and the bridge's other railing, and Vesk is 0.76 m
## wide: he stopped dead there every time until he jumped. Same railing, with upright ends.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-t891") and preload("res://scripts/device.gd").tier() == "pc"

## a railing's collider from a to b (floor points), `w` thick and `h` high, its ends straight up; in the space a and b are in
static func upright(a: Vector3, b: Vector3, w: float, h: float) -> ConvexPolygonShape3D:
	var side := Vector3.UP.cross(b - a).normalized() * w * 0.5
	var pts := PackedVector3Array()
	for p: Vector3 in [a, b]:
		for s in [side, -side]: pts.append(p + s); pts.append(p + s + Vector3(0, h, 0))
	var sh := ConvexPolygonShape3D.new(); sh.points = pts
	return sh
