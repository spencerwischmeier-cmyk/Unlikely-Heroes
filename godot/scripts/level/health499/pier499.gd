extends RefCounted
## pier499 (health499 #1): the rest of pier_b's open west edge, north of the perch block (80, 4, -3.0..-1.2).
## edge493 curbed this edge's stretch south of the block (z -8.8..-4.4) but its scan stopped at z -4.4, and the
## stretch between the block's north face (z -3.0) and geo26's railing (from z -1.2) stayed open. The drawn deck skin
## (Batch288) runs on about 3 m past the real edge there too (bounds395 RIM_AT 82, 4, -1 marks it, PC only), over a
## 99 m drop. monkey497 left the floor at (79.7, 3.9, -2.1..-2.5) in 4 of 10 20-minute runs (seeds 4991, 4992 twice,
## 4998 phone), one of the two most-hit open edges outside a route.
## Fix: the same late197 curb (1.1 m, rails31's ZONE_LAYER, Vesk only) on that stretch, found and built by edge493's
## own edge/air tests: it is only laid where nothing at all stands 0.6 and 1.4 m out, so the slot beside the block and
## the jump onto it stay as they are. A run off stops; a jump still clears it. Nothing drawn. `--no-health499-pier`.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-health499-pier")

const E := preload("res://scripts/level/edge493/edge493.gd")
## [a point on the deck, outward direction, half-length along the edge]
const AT := [
	[Vector3(81.5, 4.0, -2.4), Vector3(-1, 0, 0), 1.6],   # z -4.0..-0.8 (the block's face at -3.0, geo26's rail from -1.2)
]
const STEP := 0.25

## called from late197._go after edge493 (l197 = the late197 node, root = its guard parent)
static func seal(l197, ss: PhysicsDirectSpaceState3D, root: Node3D) -> int:
	if not ON: return 0
	var n := 0
	for a in AT:
		var p: Vector3 = a[0]; var nrm: Vector3 = (a[1] as Vector3).normalized(); var half: float = a[2]
		var along := Vector3.UP.cross(nrm)
		var run: Array = []
		var t := -half
		while t <= half + 0.001:
			var e := E._edge(l197, ss, p + along * t, nrm, p.y)
			if e != Vector3.INF and E._air(l197, ss, e, nrm, p.y): run.append(e)
			else:
				n += _close(l197, root, run, nrm, p.y)
				run = []
			t += STEP
		n += _close(l197, root, run, nrm, p.y)
	if l197.log_on or OS.get_cmdline_user_args().has("--health499-log"): print("[health499] pier curbs %d" % n)
	return n

## a run of open edge points -> one late197 curb (resampled to late197's own 0.5 m step)
static func _close(l197, root: Node3D, run: Array, nrm: Vector3, y: float) -> int:
	if run.size() * STEP < 0.75: return 0
	var a: Vector3 = run[0]; var b: Vector3 = run[run.size() - 1]
	var pts: Array = []
	var k := int(ceil(a.distance_to(b) / 0.5))
	for i in k + 1: pts.append(a.lerp(b, float(i) / maxf(k, 1)))
	if l197.log_on or OS.get_cmdline_user_args().has("--health499-log"):
		print("[health499] pier curb %s -> %s" % [a.snapped(Vector3.ONE * 0.1), b.snapped(Vector3.ONE * 0.1)])
	return l197._seal(root, pts, nrm, y, "health499", y, "curb")
