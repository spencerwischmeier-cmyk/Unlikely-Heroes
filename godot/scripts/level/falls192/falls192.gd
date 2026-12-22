extends RefCounted
## falls192 (beta falls tour: the same spots every run). `--no-falls192` turns it off; `--falls192-log` prints what was done.
## Nothing visible is added: invisible guards on rails31's zone layer (Vesk-only, like walk162's viaduct guard) and moved checkpoints.
## Final world coordinates, level 1. Measured with `--walk162-hammer=cps --mk-seed=<n>` (the beta monkey restarted at every checkpoint).
##  - Mast landing deck (cp11, x 30..38, z -54..-42, y 3): open on all sides, so the monkey fell 5 of 8 times within 2 s of the respawn.
##    late197 (merged first) already guards the crate stretch of the west lip, most of the east lip and a corner of the south lip; this
##    adds only what it leaves open: the rest of the west and south lips, and a 0.8 m invisible kerb across the east mouth
##    (z -49.2..-44.7, where the hook swing and the balloon tether land; traversal case rail_balloon passes with it).
##  - Terrace tier 4 (cp4): the 1 m gaps either side of the water-tower steps in the south rail (z -26) are closed.
##  - Roof Gardens east walkway (x -56..-50, y 8.8): its south end (z -40) and the east lip south of its rail get guards; the bridge
##    mouth on the west side stays open.
##  - Checkpoints that sat 1.5-3 m from an open edge move to the middle of their deck: cp24 (mast deck), cp28 (viaduct, next to the
##    collapsed gap), cp32 (balloon barge).
##  - Cableway station (cp31): guards over its rail (a jump cleared the 1.1 m fence); late197 owns the west gap's curb.
const ZONE_LAYER := 1 << 10

static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--no-falls192"): return
	var dbg := args.has("--falls192-log")
	# [x0, z0, x1, z1, floor y, from (m over the floor), to]
	var gs := [
		[29.95, -54.0, 29.95, -49.2, 3.0, 0.0, 6.0], [29.95, -46.7, 29.95, -42.0, 3.0, 0.0, 6.0],
		[30.0, -53.95, 36.2, -53.95, 3.0, 0.0, 6.0],
		[37.95, -49.2, 37.95, -44.7, 3.0, 0.0, 0.8],
		[-77.0, -26.1, -76.0, -26.1, 4.0, 0.0, 6.0], [-74.0, -26.1, -73.0, -26.1, 4.0, 0.0, 6.0],
		[-55.5, -39.95, -50.0, -39.95, 8.8, 0.0, 6.0], [-50.1, -40.0, -50.1, -36.7, 8.8, 0.0, 6.0],
		# cableway station (x -31..-23, z -44..-36, y 6.6): always-up guards over its rail (1.1 m up), gaps w z -42..-38 and e z -42..-39 left
		[-31.0, -44.0, -23.0, -44.0, 6.6, 1.1, 4.0], [-31.0, -36.0, -23.0, -36.0, 6.6, 1.1, 4.0],
		[-31.0, -44.0, -31.0, -42.0, 6.6, 1.1, 4.0], [-31.0, -38.0, -31.0, -36.0, 6.6, 1.1, 4.0],
		[-23.0, -44.0, -23.0, -42.0, 6.6, 1.1, 4.0], [-23.0, -39.0, -23.0, -36.0, 6.6, 1.1, 4.0],
	]
	for g in gs: _guard(L, g)
	preload("res://scripts/level/swing503/swing503.gd").start(L)   # swing503: late197's hook-edge curb where a hook is out past a guard (--no-swing503)
	_cp(L, Vector3(46.0, 13.1, -63.0), Vector3(47.5, 13.1, -66.0), dbg)
	_cp(L, Vector3(1.5, 0.1, 76.0), Vector3(0.0, 0.1, 83.0), dbg)
	_cp(L, Vector3(58.0, 3.1, -30.6), Vector3(57.5, 3.1, -34.5), dbg)
	if dbg: print("[falls192] %d guards" % gs.size())

static func _guard(L, g: Array) -> void:
	var a := Vector2(g[0], g[1]); var b := Vector2(g[2], g[3])
	var len := a.distance_to(b)
	if len < 0.05: return
	var along_x := absf(b.x - a.x) > absf(b.y - a.y)
	var h: float = g[6] - g[5]
	var sb := StaticBody3D.new(); sb.name = "Falls192Guard"; sb.collision_layer = ZONE_LAYER; sb.collision_mask = 0
	var cs := CollisionShape3D.new(); var bx := BoxShape3D.new()
	bx.size = Vector3(len if along_x else 0.3, h, 0.3 if along_x else len); cs.shape = bx; sb.add_child(cs)
	L.add_child(sb)
	sb.global_position = Vector3((a.x + b.x) * 0.5, float(g[4]) + float(g[5]) + h * 0.5, (a.y + b.y) * 0.5)
	preload("res://scripts/level/swing503/swing503.gd").note(sb, a, b, float(g[4]), float(g[5]))

static func _cp(L, from: Vector3, to: Vector3, dbg: bool) -> void:
	for c in L.checkpoints:
		if Vector2(c.pos.x - from.x, c.pos.z - from.z).length() < 1.0 and absf(c.pos.y - from.y) < 0.7:
			c.pos = Vector3(to.x, c.pos.y, to.z)
			if dbg: print("[falls192] checkpoint ", from, " -> ", to)
			return
	if dbg: print("[falls192] checkpoint NOT FOUND ", from)
