extends RefCounted
## finds247: late file. Finds audit (scripts/level/finds247/). `--no-finds247` = off (the small moves of finds247.gd);
## `--finds247-probe[=out]` = the per-find audit; `--finds247-cases` adds traversal cases (`--traverse=finds247_w1,...`) that
## take the level's own jump / climb routes to each washer and require the pickup (off unless asked, so --traverse=all stays 122).

static func build(L) -> void:
	var a := Array(OS.get_cmdline_user_args())
	if a.any(func(x): return String(x).begins_with("--finds247-probe")):
		var g: Node = load("res://scripts/level/finds247/finds247_probe.gd").new(); g.name = "Finds247Probe"; L.add_child(g)
	if a.has("--no-finds247") or not ResourceLoader.exists("res://scripts/level/finds247/finds247.gd"): return
	load("res://scripts/level/finds247/finds247.gd").apply(L)

static func traversal_cases(moves: Dictionary) -> Dictionary:
	if not OS.get_cmdline_user_args().has("--finds247-cases"): return {}
	var c := {}
	# the base routes of traversal_test.gd (gull_ledge, container_washer, junk_shelf), now requiring the washer on the landing
	c["finds247_w1"] = [Vector3(-38.3, 9.9, -12.3), atan2(-4.2, -4.2), moves.dj, 11.8, Rect2(-43.8, -17.8, 2.6, 2.6), false, 3.5, ["washer:w1"]]
	c["finds247_w2"] = [Vector3(50.6, 4.1, -4), -PI / 2, moves.dj, 6.4, Rect2(44.5, -5.2, 5, 2.4), false, 3.5, ["washer:w2"]]
	c["finds247_w3"] = [Vector3(-13.6, 2.5, 73.4), atan2(-2.6, -2.8), moves.sj, 3.6, Rect2(-17.3, 69.5, 2.2, 2.2), false, 3.5, ["washer:w3"]]
	# the areas' own landing cases onto a washer's perch
	var g: Dictionary = load("res://scripts/level/areas/gardens.gd").traversal_cases(moves)
	var y: Dictionary = load("res://scripts/level/areas/yard.gd").traversal_cases(moves)
	for e in [[g, "gd_crown", "w_gd1"], [g, "gd_hive2", "w_gd2"], [y, "yard_stack3", "yard_w1"]]:
		if not (e[0] as Dictionary).has(e[1]): continue
		var k: Array = (e[0][e[1]] as Array).duplicate()
		while k.size() < 7: k.append(false if k.size() == 5 else 3.5)
		k.append(["washer:" + e[2]])
		c["finds247_" + e[2]] = k
	# those two land on the perch but short of the washer (crown 1.5 m, stack top 2.4 m): then a short walk on the perch (final coordinates,
	# from where the landing case ends)
	var walk := [[0.0, "move_forward", true], [0.3, "move_forward", false]]
	c["finds247_w_gd1_walk"] = [Vector3(-90.9, 19.1, -42.9), atan2(-0.7, -1.3), walk, 19.0, Rect2(-93.6, -45.8, 5.6, 5.6), true, 2.5, ["washer:w_gd1"]]
	c["finds247_yard_w1_walk"] = [Vector3(-56.6, 4.9, -115.1), PI, walk, 4.8, Rect2(-57.8, -119.0, 2.4, 5.0), true, 2.5, ["washer:yard_w1"]]
	# the Depot mezzanine: off the top of the Line 2 belt, along the deck to the washer (pre-spread coordinates)
	c["finds247_dw1"] = [Vector3(104.6, 5.1, 19.5), atan2(2.5, -2.5), [[0.0, "move_forward", true], [1.0, "move_forward", false]], 5.0, Rect2(104.5, 14.6, 6.5, 11.0), false, 3.0, ["washer:dw1"]]
	return c
