extends RefCounted
## clutter151 data: the keep / remove / move proposal for the Depot bays (FINAL world coordinates, centres of the things).
## Each entry: id, bay (1..3), act ("remove" | "move"), what, at, r (match radius, m), why (plain words, used in proposal.md);
## move: to (new centre); what:
##   "prop"   a placed model or box group (a child of the docks node) whose centre is within r of `at`; `hint` must appear in its
##            model names (crates, barrels, cable_spool, pipes ...), `maxd` caps its size so a wall or a floor can never match
##   "fx"     particles or lights within r of `at` (steam, smoke, fire glow)
##   "chaos"  panic leftovers (skycar wreck, rubble, cones, luggage) from the scatter pass within r of `at`
##   "life"   an ambient person / stall spot from life_data.gd (`hint` = its kind) within r of `at`
## Flip one entry off by setting `on = false`. Nothing here runs unless the game starts with --clutter151.
const ITEMS := [
	# ---- BAY 1: the end of Container Canyon (door at x 114, z 39.5) ----
	{id = "b1_pennants_jog", bay = 1, act = "remove", what = "prop", at = Vector3(99.6, 4.95, 33.85), r = 1.5, hint = "", maxd = 9.0,
		why = "pennant string cuts through the two-high container stacks"},
	{id = "b1_pennants_door", bay = 1, act = "remove", what = "prop", at = Vector3(102.5, 6.3, 39.5), r = 1.5, hint = "", maxd = 10.0,
		why = "pennant string runs through the three-high stack beside the door"},
	{id = "b1_crate_pair", bay = 1, act = "remove", what = "prop", at = Vector3(120.55, 0.85, 44.6), r = 0.9, hint = "crates", maxd = 3.0,
		why = "second crate pile touching the first, right beside the barrels"},
	{id = "b1_luggage_canyon", bay = 1, act = "remove", what = "chaos", at = Vector3(101.0, 0.0, 37.0), r = 6.5, hint = "",
		why = "dropped luggage, a luggage cart and cones fill the narrow corridor you walk to the door"},
	# ---- BAY 2: the north yard (door at x 114, z 20.5) ----
	{id = "b2_skycar", bay = 2, act = "remove", what = "chaos", at = Vector3(100.0, 1.0, 18.0), r = 9.0, hint = "", decals = true,
		why = "crashed sky car, rubble and cones sit in the forklift's lanes in front of the door"},
	{id = "b2_vendor", bay = 2, act = "remove", what = "life", at = Vector3(104, 0, 20), r = 1.5, hint = "vendor",
		why = "the fruit stall stands in the forklift lane right in front of the door (the yard is a work area)"},
	{id = "b2_chat", bay = 2, act = "remove", what = "life", at = Vector3(97, 0, 22), r = 1.5, hint = "chat",
		why = "two chatters stand inside the cable spool and the forklift lane"},
	{id = "b2_spool", bay = 2, act = "remove", what = "prop", at = Vector3(98.6, 0.65, 22.4), r = 1.0, hint = "cable_spool", maxd = 3.0,
		why = "cable spool pushed into the container wall and the forklift lane"},
	{id = "b2_pipes", bay = 2, act = "move", what = "prop", at = Vector3(96.0, 1.3, 11.5), to = Vector3(96.0, 1.3, 12.8), r = 1.0, hint = "pipes", maxd = 5.0,
		why = "pipe stack sits on top of the fuel line along the north edge"},
	{id = "b2_pipes_steam", bay = 2, act = "move", what = "fx", at = Vector3(96.0, 2.8, 11.5), to = Vector3(96.0, 2.8, 12.8), r = 0.8, hint = "",
		why = "steam puff follows the moved pipes"},
	# ---- BAY 3: the sky berth door (door at x 141.7, z 30) and the depot end ----
	{id = "b3_steps_cones", bay = 3, act = "remove", what = "chaos", at = Vector3(123.0, 0.0, 33.3), r = 5.0, hint = "cone|rubble",
		why = "cones and rubble crowd the foot of the Line 1 steps (the fire, rubble and sandbags under the mezzanine stay)"},
	{id = "b3_berth_luggage", bay = 3, act = "remove", what = "chaos", at = Vector3(152.0, 0.0, 30.0), r = 11.5, hint = "",
		why = "luggage lying across the path from the door to the freighter (the pile at the gangway stays)"},
	{id = "b3_stand_barrels", bay = 3, act = "remove", what = "prop", at = Vector3(140.45, 0.65, 36.05), r = 0.9, hint = "barrels", maxd = 3.5,
		why = "barrels half inside the button stand and on the forklift's turning corner"},
	{id = "b3_mezz_barrels", bay = 3, act = "remove", what = "prop", at = Vector3(140.65, 5.6, 24.8), r = 0.9, hint = "barrels", maxd = 3.5,
		why = "barrels on the mezzanine edge crowd the sprocket row and the railing"},
	{id = "b3_lane_crate", bay = 3, act = "remove", what = "prop", at = Vector3(133.5, 0.85, 38.8), r = 0.9, hint = "crates", maxd = 3.0,
		why = "crate pile touching the second forklift lane"},
]
