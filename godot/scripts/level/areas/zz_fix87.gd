extends RefCounted
## fix87 (beta pass 13: two recurring fall spots). `--no-fix87` turns it off; `--fix87-log` prints what was done.
## Final world coordinates, level 1.
##  - Junkyard Lookout south edge (slab x -8..8, z 176..188; the beta bot fell off it 7 times a pass at x -1..6): the
##    fence has a 5 m south gap (x 1.5..6.5) that only exists for the hidden ledge (x 2.7..5.3, 2.4 m up, a double jump
##    away, traversal case junk_lookout_ledge), so it is a route and stays open, but it was five times wider than the
##    ledge and walking along the edge stepped straight into it. Now: fence rails close the gap's two flanks
##    (x 1.5..2.7 and 5.3..6.5, always-up zone rails like the rest of the fence), and a low scrap barrier
##    (a 0.8 m crate-and-plank wall with yellow caution posts, a solid collider, too low for the rail guards and
##    easy to jump) stands across the 2.6 m mouth. You cannot walk off there any more; the hidden ledge is still
##    a jump over the barrier and a double jump onward.
##  - Terrace tier 3 checkpoint (-85, 4.9, 4) (fix69): the bot lost its footing off the north lip (z 9) at x -83.4,
##    5 m from the respawn. The north lip is the double-jump arrival from tier 2, so it cannot be railed. The
##    checkpoint moves to z 2.0: 7 m from the north lip and 5 m from the south lip, which fix74/fix80 rail from
##    x -91.8 to -82.8 (it stands at x -85).
##  - Also (beta pass 14): Mast landing checkpoint cp11 moves to the deck middle (34, 3.1, -48) and the landing deck's lips
##    get always-up rails (hook mouth z -52.4..-46.8 east and the west steps stay open); tier 3's north lip gets flank rails
##    (arrival mouth x -87..-81.5 open); the Lookout's side rails become always-guarded; the north dock has a rope gate that sinks while the lift is docked.
const LX := 188.0
const Edges := preload("res://scripts/level/areas/x_geo_edges28.gd")

static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--no-fix87"): return
	var dbg := args.has("--fix87-log")
	for c in L.checkpoints:
		if Vector2(c.pos.x + 85.0, c.pos.z - 4.0).length() < 1.0 and absf(c.pos.y - 4.9) < 0.7:
			c.pos = Vector3(-85.0, c.pos.y, 2.0)
			if dbg: print("[fix87] tier3 checkpoint moved to z 2")
			break
	# Mast landing checkpoint cp11 (33.3, 3.1, -49): the bot still left the deck at (35.4, 3, -50.1), over the east lip (x 38).
	# It moves to the deck's middle (34, -48) and the deck edge gets always-up rails (the first try, 2 m west, fell off the
	# west lip 27 times); the hook-landing mouth z -52.4..-46.8 on the east and the west steps stay open.
	for c in L.checkpoints:
		if Vector2(c.pos.x - 33.3, c.pos.z + 49.0).length() < 1.0 and absf(c.pos.y - 3.1) < 0.7:
			c.pos = Vector3(34.0, c.pos.y, -48.0)
			if dbg: print("[fix87] mast landing checkpoint moved")
			break
	for sg in [[37.82, -53.82, 37.82, -52.4], [37.82, -46.8, 37.82, -42.18],      # east flanks
			[30.18, -53.82, 30.18, -49.6], [30.18, -46.4, 30.18, -42.18],         # west, round the steps up
			[30.18, -53.82, 37.82, -53.82], [30.18, -42.18, 37.82, -42.18]]:      # north and south
		L.railing(sg[0], sg[1], sg[2], sg[3], 3.0)
		var sb2: Node = L.get_child(L.get_child_count() - 1)
		if sb2 is StaticBody3D: sb2.set_meta("rails66_zone", true)
	# Terrace tier 3 north lip (z 9): flanks railed, the double-jump arrival mouth x -87..-81.5 stays open
	for sg in [[-91.8, -87.0], [-81.5, -78.3]]:
		L.railing(sg[0], 8.82, sg[1], 8.82, 4.8)
		var sb3: Node = L.get_child(L.get_child_count() - 1)
		if sb3 is StaticBody3D: sb3.set_meta("rails66_zone", true)
	if not L.islands.has("junk_lookout"):
		if dbg: print("[fix87] lookout not found")
		return
	var JK := preload("res://scripts/level/junkyard/junk_kit.gd")
	for s in [[1.5, 2.7], [5.3, 6.5]]:
		L.railing(s[0], LX, s[1], LX, 0.0)
		var sb: Node = L.get_child(L.get_child_count() - 1)
		if sb is StaticBody3D: sb.set_meta("rails66_zone", true)
	var z := LX - 0.45
	L.box(Vector3(4.0, 0.4, z), Vector3(2.6, 0.8, 0.5), JK.mat("rust"), true)
	L.box(Vector3(4.0, 0.84, z), Vector3(2.7, 0.1, 0.6), JK.mat("plank"), false)
	var yel := JK.paint(JK.YELLOW)
	for px in [2.75, 5.25]:
		L.box(Vector3(px, 0.75, z), Vector3(0.14, 0.5, 0.14), yel, false)
	if dbg: print("[fix87] lookout south gap narrowed and barred")
	# the rest of the lookout fence: always-up guards, so a jump or dash does not carry Vesk over a side rail
	var sj: Node = L.get_node_or_null("Spread_junk")
	var base := Vector3.ZERO if sj != null else Vector3(0, 0, 45)
	var host: Node = sj if sj != null else L
	var n := 0
	for ch in host.get_children():
		if not (ch is StaticBody3D) or ch.get_child_count() != 1: continue
		var cs: Node = ch.get_child(0)
		if not (cs is CollisionShape3D and cs.shape is BoxShape3D and absf(cs.shape.size.y - 1.1) < 0.01): continue
		var p: Vector3 = (ch as Node3D).position + (Vector3(0, 0, 45) if sj == null else Vector3.ZERO)
		if absf(p.y - 0.55) < 0.05 and p.x > -8.5 and p.x < 8.5 and p.z > 130.5 and p.z < 143.5:
			ch.set_meta("rails66_zone", true); n += 1
	if dbg: print("[fix87] lookout fence rails made always-guarded: ", n, " (Spread_junk ", sj != null, ")")
	# the north mouth is where the lift docks: a rope gate that sinks while the lift is at the dock and rises when
	# it pulls away (like the pad's end gate), so walking north off the lookout with the lift away no longer drops
	var gate := Node3D.new(); gate.name = "Fix87DockGate"; gate.set_script(preload("res://scripts/level/areas/fix87_gate.gd"))
	L.add_child(gate)
	Edges.rope_rail(L, gate, Vector3(-2.9, 0, 176.15), Vector3(2.9, 0, 176.15), 1.1, true, true)
