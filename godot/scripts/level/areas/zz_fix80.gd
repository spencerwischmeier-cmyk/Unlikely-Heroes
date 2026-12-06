extends RefCounted
## fix80 (beta pass 12: remaining fall spots). `--no-fix80` turns it off; `--fix80-log` prints what was done. World coordinates, level 1.
##  - Terrace tier 3 south lip: fix74 railed x -91.8..-85.4; beta still saw falls at x -83.6..-84.7. The rail now runs on
##    to x -82.8. The glide_gap take-off (traversal case, local (-51, 4.9, -2.2), world x -81) stays 1.8 m clear.
##  - The lip at x ~62.3, z -31..-37, y 3 is the east side of the Balloon Barge (x 54..62). The rail there already stops
##    for the 5 m gap z -38..-33: that is the landing for the Pier C balloon-line hooks (hooks at x 75, 85) and the fall
##    spot is hook landings that came up short. It is a route, so it is NOT railed.
##  - Barge checkpoint cp32 (58, 3.1, -34) sat between the open hook landing (east) and the open tether mouth (west):
##    it moves to (58, 3.1, -30.6), 4.2 m from both mouths, facing the tether mouth.
##  - Pier C checkpoint cp9 (96, 6.1, -38): moves to (97.5, 6.1, -38.5), about 8 m from the north, south and east lips,
##    facing west towards the hook launch at x 85.
const MOVES := [
	[Vector3(58, 3.1, -34), Vector3(58, 3.1, -30.6), -2.28],
	[Vector3(96, 6.1, -38), Vector3(97.5, 6.1, -38.5), -PI / 2],
]

static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--no-fix80"): return
	var dbg := args.has("--fix80-log")
	for m in MOVES:
		var hit := false
		for c in L.checkpoints:
			if Vector2(c.pos.x - m[0].x, c.pos.z - m[0].z).length() < 1.0 and absf(c.pos.y - m[0].y) < 0.7:
				c.pos = m[1]; c["yaw"] = m[2]; hit = true; break
		if dbg: print("[fix80] checkpoint %s -> %s: %s" % [m[0], m[1], "moved" if hit else "NOT FOUND"])
	L.railing(-85.4, -2.82, -82.8, -2.82, 4.8)
	var sb: Node = L.get_child(L.get_child_count() - 1)
	if sb is StaticBody3D: sb.set_meta("rails66_zone", true)
	if dbg: print("[fix80] tier3 south rail extended")
