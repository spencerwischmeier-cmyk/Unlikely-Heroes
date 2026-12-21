extends RefCounted
## edge493 (H295, health493 #1): pier_b's open west edge at (80, 4, -8..-5). A drawn deck skin (Batch288) runs on
## about 3 m past the real collision there, over a 99 m drop. late197 walks this edge but leaves it open as "jump",
## because a raised block 2-4 m out (x 76-79.4, z -5.1..-3.1) counts as a perch a jump away. Until look272 (5735461)
## made look64's dressing shuffle seeded, a look64 pier-edge piece happened to stand at the end of that block and
## stopped a run there (bounds395: "passed, ran 2.9 m"). Since then Vesk runs past the block's end and falls
## (bounds395 spot 79.9, 4.0, -3.1, dir -135: "fell, ran 7.1 m", 3 of 3 runs).
## Fix: a late197 curb (1.1 m, rails31's ZONE_LAYER, Vesk only) on the stretches of that edge that open onto air.
## A run off stops; the jump to the block still clears it (as late197 does by swing hooks). Nothing drawn, no signs
## moved. `--no-edge493` turns it off.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-edge493")

## [a point on the deck, outward direction, half-length along the edge]
const AT := [
	[Vector3(81.5, 4.0, -6.6), Vector3(-1, 0, 0), 2.2],   # z -8.8..-4.4 (from -9.2 south a wall stands on the edge)
]
const STEP := 0.25

## called from late197._go once its own guards are up (l197 = the late197 node, root = its guard parent)
static func seal(l197, ss: PhysicsDirectSpaceState3D, root: Node3D) -> int:
	if not ON: return 0
	var n := 0
	for a in AT:
		var p: Vector3 = a[0]; var nrm: Vector3 = (a[1] as Vector3).normalized(); var half: float = a[2]
		var along := Vector3.UP.cross(nrm)
		var run: Array = []
		var t := -half
		while t <= half + 0.001:
			var e := _edge(l197, ss, p + along * t, nrm, p.y)
			if e != Vector3.INF and _air(l197, ss, e, nrm, p.y): run.append(e)
			else:
				n += _close(l197, root, run, nrm, p.y)
				run = []
			t += STEP
		n += _close(l197, root, run, nrm, p.y)
	if l197.log_on: print("[edge493] curbs %d" % n)
	return n

## the real edge: step out from the deck until the collision floor drops away
static func _edge(l197, ss: PhysicsDirectSpaceState3D, q: Vector3, nrm: Vector3, y: float) -> Vector3:
	if not l197._floor(ss, q, y, 0.6): return Vector3.INF
	var s := 0.0
	while s < 4.0:
		if not l197._floor(ss, q + nrm * (s + 0.05), y, 0.6): return Vector3(q.x, y, q.z) + nrm * s
		s += 0.05
	return Vector3.INF

## nothing at all just outside (no floor, block or perch from 2.5 m over the deck to 6 m under it), and nothing
## standing on the edge already
static func _air(l197, ss: PhysicsDirectSpaceState3D, e: Vector3, nrm: Vector3, y: float) -> bool:
	for d in [0.6, 1.4]:
		var o: Vector3 = e + nrm * d
		l197._q.from = Vector3(o.x, y + 2.5, o.z); l197._q.to = Vector3(o.x, y - 6.0, o.z)
		if not ss.intersect_ray(l197._q).is_empty(): return false
	return true

## a run of open edge points -> one late197 curb (handed to rails31 with late197's own guards)
static func _close(l197, root: Node3D, run: Array, nrm: Vector3, y: float) -> int:
	if run.size() * STEP < 0.75: return 0
	# late197._seal spaces its run at its own STEP (0.5): resample ours to that so the length comes out right
	var a: Vector3 = run[0]; var b: Vector3 = run[run.size() - 1]
	var pts: Array = []
	var k := int(ceil(a.distance_to(b) / 0.5))
	for i in k + 1: pts.append(a.lerp(b, float(i) / maxf(k, 1)))
	if l197.log_on: print("[edge493] curb %s -> %s" % [a.snapped(Vector3.ONE * 0.1), b.snapped(Vector3.ONE * 0.1)])
	return l197._seal(root, pts, nrm, y, "edge493", y, "curb")
