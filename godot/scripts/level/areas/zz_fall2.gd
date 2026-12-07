extends RefCounted
## fall2 (beta pass 17 fall fixes). `--no-fall2` turns it off; `--fall2-log` prints what was done. Final world coordinates, level 1.
## Also hosts the `--fall2-monkey` spot test (fall2_monkey.gd) and `--fall2-map=x0,x1,z0,z1` (ASCII floor map).
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--fall2-monkey"):
		var n := Node.new(); n.set_script(preload("res://scripts/level/areas/fall2_monkey.gd")); L.add_child(n)
	for a in args:
		if a.begins_with("--fall2-map="):
			var m := Node.new(); m.set_script(preload("res://scripts/level/areas/fall2_map.gd")); m.set("spec", a.substr(12)); L.add_child(m)
	for a in args:
		if a.begins_with("--fall2-edges="):
			var m2 := Node.new(); m2.set_script(preload("res://scripts/level/areas/fall2_edges.gd")); m2.set("spec", a.substr(14)); L.add_child(m2)
	if args.has("--no-fall2"): return
	var dbg := args.has("--fall2-log")
	_rail_all(L, TIER3_RAILS)
	_rail_all(L, PIER_C_RAILS)
	_rail_all(L, GARDENS_RAILS)
	# Gardens cp17 (-63.5, 8.9, -43) was 2.5 m from the east drop (x -61): 5 m in from the east edge and the stream's west bank
	_move_cp(L, Vector3(-63.5, 8.9, -43.0), Vector3(-67.0, 8.9, -43.0), dbg)
	# the tier-3 checkpoint (-85, 4.9, 2) -> the deck's middle, 6 m from the north and south lips
	_move_cp(L, Vector3(-85.0, 4.9, 2.0), Vector3(-85.0, 4.9, 3.0), dbg)
	_move_cp(L, Vector3(-85.0, 4.9, 4.0), Vector3(-85.0, 4.9, 3.0), dbg)
	if dbg: print("[fall2] tier 3 railed")

## [x1, z1, x2, z2, y] in final world coordinates; always-up guard rails (rails66_zone)
##  - west edge x -91.8, z -2.8..5.6 (z 5.6..8.8 meets the stairs up to the west landing, left open)
##  - east edge x -78.2, z -2.8..8.8 (nothing to reach over there: the 6 m platform at x -74 is 4 m off and no route)
##  - south lip east of x -82.8: flanks round the 2 m glide take-off mouth x -81.9..-80.1 (traversal case glide_gap
##    starts at x -81), the mouth itself gets a low scrap kerb
##  - north lip: the double-jump arrival mouth narrows from x -87..-81.5 to x -86.6..-82.6
const TIER3_RAILS := [
	[-91.8, -2.8, -91.8, 5.6, 4.8], [-78.2, -2.8, -78.2, 8.82, 4.8],
	[-82.8, -2.82, -81.9, -2.82, 4.8], [-80.1, -2.82, -78.2, -2.82, 4.8],
	[-87.0, 8.82, -86.6, 8.82, 4.8], [-82.6, 8.82, -81.5, 8.82, 4.8],
]

static func _rail_all(L, list: Array) -> void:
	for sg in list:
		L.railing(sg[0], sg[1], sg[2], sg[3], sg[4])
		var sb: Node = L.get_child(L.get_child_count() - 1)
		if sb is StaticBody3D: sb.set_meta("rails66_zone", true)

static func _move_cp(L, from: Vector3, to: Vector3, dbg: bool) -> void:
	for c in L.checkpoints:
		if Vector2(c.pos.x - from.x, c.pos.z - from.z).length() < 1.0 and absf(c.pos.y - from.y) < 0.7:
			c.pos = Vector3(to.x, c.pos.y, to.z)
			if dbg: print("[fall2] checkpoint ", from, " -> ", to)
			return

## Pier C (deck x 90.3..105.7, z -45.7..-30, y 6; measured with --fall2-edges): rails 0.3 m in from the lips, always up.
## Mouths: the south rail-in x 92.5..97.5, the west hook apron (x 85..90.3, z -40.5..-35.5; its west end stays open for the hook run).
const PIER_C_RAILS := [
	[90.6, -45.4, 105.4, -45.4, 6.0], [105.4, -45.4, 105.4, -30.3, 6.0],
	[97.5, -30.3, 105.4, -30.3, 6.0], [90.6, -30.3, 92.5, -30.3, 6.0],
	[90.6, -45.4, 90.6, -40.2, 6.0], [90.6, -35.8, 90.6, -30.3, 6.0],
	[85.4, -40.2, 90.6, -40.2, 6.0], [85.4, -35.8, 90.6, -35.8, 6.0],
]
## Roof Gardens lawn deck (x -80..-61, z -50..-36, y 8.8): east lip x -61 (z -50..-40.4; the bridge to the east platform leaves
## at z -38.8..-36.2), west x -80 (the pad jump mouth z -46.4..-40.8 stays open, traversal gd_pad0), south z -36, north z -50 with the pillar jump mouth x -75..-68 left open; the bridge gets side rails.
const GARDENS_RAILS := [
	[-61.3, -49.7, -61.3, -40.8, 8.8], [-79.7, -49.7, -79.7, -46.4, 8.8], [-79.7, -40.8, -79.7, -36.3, 8.8], [-79.7, -36.3, -61.7, -36.3, 8.8],
	[-79.7, -49.7, -75.0, -49.7, 8.8], [-68.0, -49.7, -61.3, -49.7, 8.8],
	[-60.9, -39.1, -56.2, -39.1, 8.8], [-60.9, -35.9, -56.2, -35.9, 8.8],
]
