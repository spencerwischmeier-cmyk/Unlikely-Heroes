extends RefCounted
## edge97 (beta passes 12-17: recurring fall spots). `--no-edge97` turns it off; `--edge97-log` prints what was done;
## `--edge97-at=x,y,z,yaw_deg` starts Vesk there (for stills).
## Final world coordinates, level 1.
##  - Balloon Barge (pier_barge, deck x 54..62, z -40..-28, y 3). Its railing (w_routes `_fence`) is a plain edge railing, so
##    rails31 only raised its guard collider during fights and a jump or dash carried Vesk over it (cp32 sits 2.6 m
##    from the south rail and respawns kept re-falling, ~30 falls per 300 s). The railing bodies get `rails66_zone`
##    (always-up guards, like rail66's tier 4 and fix87's mast deck).
##  - The 5 m east mouth (x 62, z -38..-33) is the landing for the Pier C balloon-line hooks (fix80), so it stays open
##    to anything arriving from above, but walking along the deck edge stepped straight off the lip. A low scrap kerb
##    (0.45 m, white bar with the rail kit's cyan glow line and two yellow caution posts, solid, easily jumped) now
##    runs across the mouth just inside the lip. The same kerb closes the tether mouth in the west (x 54, z -36..-32):
##    the tether grind starts on the deck behind it, so grabbing the rail works as before, but walking out of the
##    mouth (another ~5 falls per 300 s, the respawn at cp32 is 4 m from it) now stops at the kerb.
##  - Junkyard Lookout (slab x -8..8, z 176..188). The south gap (x 1.5..6.5) is the route to the hidden ledge
##    (traversal case junk_lookout_ledge), so it stays open; fix87 already narrowed and barred it. The beta monkey
##    still got out over the fence: it climbs the fuel tanks beside the east rail (2.4 m), double jumps over the
##    rail guard (which tops out 3 m above the foot) and even stands on the guard's top. Each lookout rail now has a
##    taller invisible twin above its guard (3..9 m, Vesk-only layer like rails31's zone guards), so the fence
##    reads as one tall safety field. The gap and the lift mouth stay open.
##    The lift beside it gets side railings and a tall guard on its north mouth (edge97_lift.gd).
const TALL_TOP := 9.0
const BARGE := Rect2(53.0, -41.0, 10.0, 14.0)

static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:      # stills: --edge97-at=x,y,z,yaw_degrees puts Vesk there at the start
		if a.begins_with("--edge97-at="):
			var v := a.substr(12).split_floats(",")
			if v.size() >= 4: L.start_pos = Vector3(v[0], v[1], v[2]); L.start_yaw = deg_to_rad(v[3])
	if args.has("--no-edge97"): return
	var dbg := args.has("--edge97-log")
	_barge(L, dbg)
	_lookout(L, dbg)

## true for a railing collider (thin upright box 1.1 m tall) whose centre lies in the rect at height y (+0.55)
static func _is_rail(n: Node, r: Rect2, y: float) -> bool:
	if not (n is StaticBody3D) or n.get_child_count() != 1: return false
	var cs: Node = n.get_child(0)
	if not (cs is CollisionShape3D and cs.shape is BoxShape3D and absf(cs.shape.size.y - 1.1) < 0.01): return false
	var p: Vector3 = (n as Node3D).position
	return absf(p.y - (y + 0.55)) < 0.05 and r.has_point(Vector2(p.x, p.z))

## a low scrap kerb across a rail mouth at x from z0 to z1 (0.45 m: solid, easily jumped)
static func _kerb(L, x: float, z0: float, z1: float) -> void:
	var JK := preload("res://scripts/level/junkyard/junk_kit.gd")
	var zc := (z0 + z1) * 0.5
	L.box(Vector3(x, 3.225, zc), Vector3(0.3, 0.45, z1 - z0 - 0.0), L.mat_white, true)
	L.box(Vector3(x, 3.46, zc), Vector3(0.12, 0.04, z1 - z0), L.glow_cyan, false)
	var yel := JK.paint(JK.YELLOW)
	for pz in [z0 + 0.1, z1 - 0.1]:
		L.box(Vector3(x, 3.5, pz), Vector3(0.14, 0.9, 0.14), yel, false)

static func _barge(L, dbg: bool) -> void:
	var n := 0
	for ch in L.get_children():
		if _is_rail(ch, BARGE, 3.0):
			ch.set_meta("rails66_zone", true); n += 1
	_kerb(L, 61.8, -38.0, -33.0)     # east mouth: the balloon-line hook landing
	_kerb(L, 54.3, -36.0, -32.0)     # west mouth: the tether grind starts on the deck behind it (54.6, 3.45, -34.5)
	if dbg: print("[edge97] barge rails always-guarded: ", n, ", mouth kerbs built")

## taller twins for the lookout fence
static func _lookout(L, dbg: bool) -> void:
	if not L.islands.has("junk_lookout"): return
	var sj: Node = L.get_node_or_null("Spread_junk")
	var n := 0
	# the fence (local coordinates inside Spread_junk, z 131..143) and fix87's gap flanks (final coordinates, z 188)
	var srcs: Array = []
	if sj != null: srcs.append([sj, Rect2(-8.5, 130.5, 17.0, 13.0), 0.0])
	srcs.append([L, Rect2(-8.5, 175.5, 17.0, 13.0), 0.0])
	for s in srcs:
		for ch in s[0].get_children():
			if not _is_rail(ch, s[1], 0.0): continue
			var sh: BoxShape3D = ch.get_child(0).shape
			var g := StaticBody3D.new()
			g.collision_layer = 1 << 10     # rails31's ZONE_LAYER: only Vesk ever collides with it
			g.collision_mask = 0
			g.set_meta("edge97_tall", true)
			var cs := CollisionShape3D.new(); var bx := BoxShape3D.new()
			bx.size = Vector3(sh.size.x, TALL_TOP - 3.0, sh.size.z)
			cs.shape = bx; g.add_child(cs)
			(s[0] as Node).add_child(g)
			g.position = (ch as Node3D).position + Vector3(0, (3.0 + TALL_TOP) * 0.5 - 0.55, 0)
			n += 1
	if dbg: print("[edge97] lookout tall guards: ", n)
	var lf := Node.new(); lf.name = "Edge97Lift"; lf.set_script(preload("res://scripts/level/areas/edge97_lift.gd")); lf.set("L", L)
	L.add_child(lf)
