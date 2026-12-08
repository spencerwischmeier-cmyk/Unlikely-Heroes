extends RefCounted
## fix74 (beta pass 11: more quick re-falls after a respawn). `--no-fix74` turns it off. Final world coordinates, level 1.
##  - Signal Mast gallery checkpoint (14, 8.1, -41) sat 2 m from the south lip and 3 m from the west lip (the route
##    comes in from the east steps and climbs the ledges round the tower): it moves to (23.5, 8.1, -44.5), 5 m from
##    the nearest edge, facing the first ledge. No rails: the gallery is entered and left by the east steps and ledges.
##  - Mast landing checkpoint (35, 3.1, -50) sat 3 m from the east lip (the top fall cluster, about (40, -50)):
##    it moves to (33.3, 3.1, -49), 4.7 m from the east lip and 5 m from the south, facing the steps up to the gallery.
##    The east lip stays open (it is where the docks hook swing arrives).
##  - Terrace tier 3 (deck x -92..-78, z -3..7): the south lip is the glide take-off (glide_gap starts at x -81) and
##    the way in from tier 2 is the north edge, so the lip cannot be closed. The west 6.4 m of it (x -91.8..-85.4),
##    where the bot kept walking off, gets a rail (rail66 pattern); the glide take-off x -85.4..-78 stays open.
## `--fix74-log` prints what was done.
const MOVES := [
	[Vector3(14, 8.1, -41), Vector3(23.5, 8.1, -44.5), 2.43],
	[Vector3(35, 3.1, -50), Vector3(33.3, 3.1, -49), -1.09],
]

static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--no-fix74"): return
	var dbg := args.has("--fix74-log")
	for m in MOVES:
		var hit := false
		for c in L.checkpoints:
			if Vector2(c.pos.x - m[0].x, c.pos.z - m[0].z).length() < 1.5 and absf(c.pos.y - m[0].y) < 0.7:
				c.pos = m[1]; c["yaw"] = m[2]; hit = true; break
		if dbg: print("[fix74] checkpoint %s -> %s: %s" % [m[0], m[1], "moved" if hit else "NOT FOUND"])
	L.railing(-91.82, -2.82, -85.4, -2.82, 4.8)
	var sb: Node = L.get_child(L.get_child_count() - 1)
	if sb is StaticBody3D: sb.set_meta("rails66_zone", true)
	if dbg: print("[fix74] tier3 south-west rail")
